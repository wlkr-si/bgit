import hashlib
import http.server
import os
import random
import threading
import zlib


def oid(kind, data):
    return hashlib.sha1(f'{kind} {len(data)}\0'.encode() + data).digest()


def head(kind, size):
    c = (kind << 4) | (size & 15)
    size >>= 4
    out = b''
    while size:
        out += bytes([c | 128])
        c = size & 127
        size >>= 7
    return out + bytes([c])


def number(n):
    out = b''
    while True:
        c = n & 127
        n >>= 7
        if not n:
            return out + bytes([c])
        out += bytes([c | 128])


def copy(start, length):
    c = 128
    rest = b''
    for shift, value in [(i, (start >> 8 * i) & 255) for i in range(4)] + [(i + 4, (length >> 8 * i) & 255) for i in range(3)]:
        if value:
            c |= 1 << shift
            rest += bytes([value])
    return bytes([c]) + rest


def delta(a, b):
    same = 0
    while same < min(len(a), len(b)) and a[same] == b[same]:
        same += 1
    out = number(len(a)) + number(len(b))
    at = 0
    while at < same:
        n = min(same - at, 60000)
        out += copy(at, n)
        at += n
    rest = b[same:]
    while rest:
        out += bytes([len(rest[:127])]) + rest[:127]
        rest = rest[127:]
    return out


def distance(n):
    out = [n & 127]
    n >>= 7
    while n:
        n -= 1
        out.append(128 | (n & 127))
        n >>= 7
    return bytes(reversed(out))


def pack(items):
    out = b'PACK' + (2).to_bytes(4, 'big') + len(items).to_bytes(4, 'big')
    at = {}
    for i, (kind, data, base) in enumerate(items):
        at[i] = len(out)
        packed = zlib.compress(data)
        if kind == 'ref':
            out += head(7, len(data)) + base + packed
        elif kind == 'ofs':
            out += head(6, len(data)) + distance(at[i] - at[base]) + packed
        else:
            out += head({'commit': 1, 'tree': 2, 'blob': 3}[kind], len(data)) + packed
    return out + hashlib.sha1(out).digest()


def line(data):
    return f'{len(data) + 4:04x}'.encode() + data


class Server(http.server.BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'
    served = {}

    def log_message(self, *args):
        pass

    def send(self, kind, body):
        self.send_response(200)
        self.send_header('content-type', kind)
        self.send_header('content-length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        tip = self.served['tip'].encode()
        caps = b'side-band-64k ofs-delta symref=HEAD:refs/heads/main agent=proof'
        body = line(b'# service=git-upload-pack\n') + b'0000' + line(tip + b' HEAD\0' + caps + b'\n') + line(tip + b' refs/heads/main\n') + b'0000'
        self.send('application/x-git-upload-pack-advertisement', body)

    def do_POST(self):
        self.rfile.read(int(self.headers.get('content-length') or 0))
        data = self.served['pack']
        body = line(b'NAK\n')
        for i in range(0, len(data), 60000):
            body += line(b'\x01' + data[i:i + 60000])
        self.send('application/x-git-upload-pack-result', body + b'0000')


def text(i):
    return b''.join(b'line %d of the file, padded so it is long enough\n' % j for j in range(200)) + b'version %d\n' % i


def cases():
    chance = random.Random(1)
    v = [text(i) for i in range(400)]
    ids = [oid('blob', x) for x in v]

    def shuffled(items):
        items = list(items)
        chance.shuffle(items)
        return items

    def named(count, step=lambda i: i - 1):
        return [('blob', v[0], None)] + [('ref', delta(v[step(i)], v[i]), ids[step(i)]) for i in range(1, count)]

    chain = named(50)
    yield 'chain of pieces named by id', chain, v[:50], True
    yield 'the same, last first', list(reversed(chain)), v[:50], True
    yield 'the same, shuffled', shuffled(chain), v[:50], True
    yield '400 long, shuffled', shuffled(named(400)), v, True
    mixed = [('blob', v[0], None)]
    for i in range(1, 300):
        mixed.append(('ofs', delta(v[i - 1], v[i]), i - 1) if chance.random() < 0.5 else ('ref', delta(v[i - 1], v[i]), ids[i - 1]))
    yield 'both kinds in one chain', mixed, v[:300], True
    yield 'a tree of pieces, shuffled', shuffled(named(364, lambda i: (i - 1) // 3)), v[:364], True
    twice = [('blob', v[0], None), ('blob', v[0], None), ('ref', delta(v[0], v[1]), ids[0]), ('ref', delta(v[1], v[2]), ids[1])]
    yield 'one piece sent twice', twice, v[:3], True
    yield 'a base that never came', [('blob', v[0], None), ('ref', delta(v[5], v[1]), ids[5])], v[:2], False
    circle = [('blob', v[0], None), ('ref', delta(v[2], v[1]), ids[2]), ('ref', delta(v[1], v[2]), ids[1])]
    yield 'two pieces that need each other', circle, v[:3], False
    for n in (1, 2, 40):
        items = [('blob', v[0], None), ('blob', v[1], None)] + [('ref', delta(v[1], v[1]), ids[1])] * n
        yield f'{n} pieces that build themselves', items, v[:2], 'or refuse'


def run(twins):
    box = twins.box
    server = http.server.ThreadingHTTPServer(('127.0.0.1', 0), Server)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    url = f'http://127.0.0.1:{server.server_port}/x'
    top = os.path.join(box.root, 'packs')
    os.mkdir(top)
    for number_, (name, items, blobs, sound) in enumerate(cases()):
        names = sorted({oid('blob', b).hex(): b for b in blobs})
        tree = b''.join(b'100644 f%06d\0' % i + bytes.fromhex(h) for i, h in enumerate(names))
        commit = b'tree ' + oid('tree', tree).hex().encode() + b'\nauthor a <a@example.invalid> 1700000000 +0000\ncommitter a <a@example.invalid> 1700000000 +0000\n\nx\n'
        whole = [('commit', commit, None), ('tree', tree, None)] + [(k, d, base + 2 if k == 'ofs' else base) for k, d, base in items]
        Server.served = {'tip': oid('commit', commit).hex(), 'pack': pack(whole)}
        place = os.path.join(top, str(number_))
        os.mkdir(place)
        codes, held = {}, {}
        for side, program in (('g', 'git'), ('b', box.bgit)):
            codes[side] = box.run([program, 'clone', '-q', '--bare', url, side], place, timeout=25)
            made = os.path.join(place, side)
            held[side] = box.run(['git', 'cat-file', '--batch-all-objects', '--batch-check'], made, timeout=60)[1] if os.path.isdir(made) else None
        problems = []
        refused = codes['b'][0] not in (0, 'timeout') and not os.path.exists(os.path.join(place, 'b'))
        if sound == 'or refuse' and refused:
            pass
        elif sound:
            if codes['g'][0] != 0:
                problems.append(f'git itself exited {codes["g"][0]}')
            if codes['b'][0] != 0:
                problems.append(f'bgit exited {codes["b"][0]}')
            elif held['g'] != held['b']:
                problems.append('different pieces')
            if held['b'] is not None and twins.fsck(os.path.join(place, 'b')):
                problems.append('fsck of the bgit clone')
        elif not refused:
            problems.append({0: 'bgit took a broken pack', 'timeout': 'bgit hung on a broken pack'}.get(codes['b'][0], 'bgit left a folder behind'))
        detail = ''.join(f'    bgit: {x[:200]}\n' for x in codes['b'][1].decode(errors='replace').splitlines()[:twins.lines]) if problems else ''
        how = f'$G clone --bare of a made-up http server sending {len(whole)} pieces'
        twins.result(name, problems, how if problems else '', detail)
    server.shutdown()
    server.server_close()
