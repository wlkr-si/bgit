import base64
import http.client
import http.server
import os
import re
import select
import shutil
import socket
import ssl
import subprocess
import sys
import tempfile
import threading

BGIT = sys.argv[1]
ROADS = {'http': ('A', 'B', 'SB', []), 'https': ('SA', 'SB', 'B', []), 'http by curl': ('A', 'B', 'SB', ['http.userAgent=x'])}
if len(sys.argv) < 3:
    kids = [subprocess.Popen([sys.executable, sys.argv[0], BGIT, road], stdout=subprocess.PIPE, text=True) for road in ROADS]
    for kid in kids:
        print(kid.communicate()[0], end='')
    sys.exit(max(kid.returncode for kid in kids))
ROAD = sys.argv[2]
T = os.path.realpath(tempfile.mkdtemp(prefix='bgit-stored-', dir=os.environ.get('PROOF_DIR')))
if subprocess.run(['git', 'rev-parse', '--git-dir'], cwd=T, capture_output=True).returncode == 0:
    raise SystemExit(f'stopped: there is a repository above {T}')
ENV = {k: v for k, v in os.environ.items() if not k.startswith('GIT_') and k.lower() not in ('http_proxy', 'https_proxy', 'all_proxy', 'no_proxy', 'ssh_askpass')}
ENV.update(HOME=T + '/home', GIT_CONFIG_NOSYSTEM='1', GIT_CONFIG_GLOBAL=T + '/home/.gitconfig', GIT_CEILING_DIRECTORIES=T, GIT_TERMINAL_PROMPT='0', GIT_SSL_CAINFO=T + '/cert.pem', LC_ALL='C')
ENV.update({f'GIT_{w}_{x}': 'x@example.invalid' for w in ('AUTHOR', 'COMMITTER') for x in ('NAME', 'EMAIL')})
WORD = re.compile(r'w-[a-z0-9]+')
seen = {}
routes = []
own = {}
lock = threading.Lock()


def git(*args, cwd=T):
    subprocess.run(['git', *args], cwd=cwd, env=ENV, check=True, capture_output=True)


def words_in(headers, path):
    found = set(WORD.findall(path))
    for key, value in headers.items():
        text = value
        if key.lower() in ('authorization', 'proxy-authorization') and value.startswith('Basic '):
            text = base64.b64decode(value[6:]).decode(errors='replace')
        found |= set(WORD.findall(text))
    return found


class Quiet(http.server.ThreadingHTTPServer):
    daemon_threads = True

    def handle_error(self, request, client_address):
        pass


class Server(http.server.BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def answer(self, code, headers=(), body=b''):
        self.send_response(code)
        for key, value in headers:
            self.send_header(key, value)
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def go(self):
        body = self.rfile.read(int(self.headers.get('Content-Length') or 0))
        me = self.server.tag
        has = words_in(self.headers, self.path)
        with lock:
            seen.setdefault(me, {}).setdefault(self.command, set()).update(has)
        mine = {w for w, who in own.items() if me in who and w != 'w-old'}
        extra = []
        for tag, lead, kind, *more in routes:
            if tag != me or not self.path.startswith(lead):
                continue
            if (kind in ('auth', 'then') or (kind == 'post' and self.command == 'POST')) and not has & mine:
                return self.answer(401, [('WWW-Authenticate', 'Basic realm="x"')])
            if kind == 'set':
                extra = [('Set-Cookie', more[0])]
                continue
            if kind == 'push' and self.command == 'POST':
                return self.answer(307, [('Location', more[0] + self.path)])
            if kind == 'page':
                return self.answer(200, [('Content-Type', 'text/html')], b'<p>sign in</p>')
            if kind in ('then', 'go'):
                return self.answer(more[0], [*extra, ('Location', more[1] + self.path[len(lead):])])
            break
        path, _, query = self.path.partition('?')
        path = '/r.git' + path.partition('r.git')[2]
        env = dict(ENV, GIT_PROJECT_ROOT=T, GIT_HTTP_EXPORT_ALL='1', REQUEST_METHOD=self.command, PATH_INFO=path, QUERY_STRING=query, CONTENT_TYPE=self.headers.get('Content-Type', ''), CONTENT_LENGTH=str(len(body)), GIT_PROTOCOL=self.headers.get('Git-Protocol', ''))
        head, _, rest = subprocess.run(['git', 'http-backend'], input=body, env=env, capture_output=True).stdout.partition(b'\r\n\r\n')
        lines = [line.split(': ', 1) for line in head.decode().split('\r\n') if ': ' in line]
        self.answer(next((int(v.split()[0]) for k, v in lines if k == 'Status'), 200), [(k, v) for k, v in lines if k != 'Status'], rest)

    do_GET = do_POST = go


class Proxy(Server):
    protocol_version = 'HTTP/1.1'

    def go(self):
        body = self.rfile.read(int(self.headers.get('Content-Length') or 0))
        said = self.headers.get('Proxy-Authorization') or ''
        has = set(WORD.findall(base64.b64decode(said[6:]).decode())) if said else set()
        with lock:
            seen.setdefault(self.server.tag, {}).setdefault(self.command, set()).update(has)
        if self.server.tag == 'P' and not any('P' in own.get(w, ()) and w != 'w-old' for w in has):
            return self.answer(407, [('Proxy-Authenticate', 'Basic realm="p"')])
        where = self.path if self.command == 'CONNECT' else self.path.split('/')[2]
        host, port = where.rsplit(':', 1)
        if self.command == 'CONNECT':
            with socket.create_connection((host, int(port))) as far:
                self.send_response(200)
                self.end_headers()
                ends = [self.connection, far]
                while True:
                    for one in select.select(ends, [], [], 20)[0] or [None]:
                        data = one.recv(65536) if one else b''
                        if not data:
                            self.close_connection = True
                            return
                        ends[one is self.connection].sendall(data)
        far = http.client.HTTPConnection(host, int(port), timeout=20)
        far.request(self.command, '/' + self.path.split('/', 3)[3], body or None, {k: v for k, v in self.headers.items() if not k.lower().startswith('proxy-') and k.lower() != 'connection'})
        got = far.getresponse()
        self.answer(got.status, [(k, v) for k, v in got.getheaders() if k.lower() not in ('content-length', 'connection', 'server', 'date')], got.read())

    do_GET = do_POST = do_CONNECT = go


def serve(tag, kind=Server, tls=False):
    s = Quiet(('127.0.0.1', 0), kind)
    s.tag = tag
    if tls:
        c = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        c.load_cert_chain(T + '/cert.pem', T + '/key.pem')
        s.socket = c.wrap_socket(s.socket, server_side=True)
    threading.Thread(target=s.serve_forever, daemon=True).start()
    return s.server_address[1]


os.makedirs(T + '/home')
subprocess.run(['openssl', 'req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-keyout', T + '/key.pem', '-out', T + '/cert.pem', '-days', '2', '-subj', '/CN=localhost', '-addext', 'subjectAltName=DNS:localhost,IP:127.0.0.1'], check=True, capture_output=True)
git('init', '-q', '-b', 'main', 'r.git')
git('commit', '-q', '--allow-empty', '-m', 'one', cwd=T + '/r.git')
PORT = {tag: serve(tag, tls=tag[0] == 'S') for tag in ('A', 'B', 'SA', 'SB')}
PORT.update(P=serve('P', Proxy), Q=serve('Q', Proxy))
NAMES = {str(port): tag for tag, port in PORT.items()}


def tidy(text):
    text = text.replace(T, 'T')
    for port, tag in NAMES.items():
        text = text.replace(port, '<' + tag + '>')
    return text


def helper(name, answer=b''):
    with open(f'{T}/{name}.txt', 'wb') as f:
        f.write(answer)
    with open(f'{T}/{name}', 'w') as f:
        f.write(f'#!/bin/sh\n{{ echo "[{name} $1]"; cat; }} >>{T}/asked\n[ "$1" = get ] && cat {T}/{name}.txt\nexit 0\n')
    os.chmod(f'{T}/{name}', 0o755)
    return f'{T}/{name}'


with open(T + '/ask', 'w') as f:
    f.write(f'#!/bin/sh\necho "[ask $1]" >>{T}/asked\ncase $1 in U*) echo joe;; *) echo "$ANSWER";; esac\n')
os.chmod(T + '/ask', 0o755)


def run(program, row):
    seen.clear()
    routes[:] = row.get('routes', [])
    own.clear()
    own.update(row.get('own', {}))
    open(T + '/asked', 'w').close()
    shutil.rmtree(T + '/w', ignore_errors=True)
    os.makedirs(T + '/w')
    if 'before' in row:
        row['before']()
    for name, text in (('.git-credentials', row.get('store', '') + 'http://victim:w-victim@bank.example\nhttp://victim:w-victim@\n'), ('.netrc', row.get('netrc', '')), ('cookies', row.get('cookies', ''))):
        if text or name == 'cookies':
            with open(T + '/home/' + name, 'w') as f:
                f.write(text)
        elif os.path.exists(T + '/home/' + name):
            os.remove(T + '/home/' + name)
    args = [a for one in row.get('set', []) for a in ('-c', one)]
    r = subprocess.run([program, *args, *row.get('words', ['clone', '-q', row.get('url'), 'out'])], cwd=T + '/w' + row.get('cwd', ''), env={k: v for k, v in {**ENV, **row.get('env', {})}.items() if v is not None}, capture_output=True, timeout=90)
    with open(T + '/asked', newline='') as f:
        asked = [one.split('\n') for one in re.split(r'^(?=\[)', f.read(), flags=re.M) if one]
    talk = [[tidy(line) for line in one if line and not line.startswith(('capability', 'wwwauth'))] for one in asked]
    left = [name for name in os.listdir(ENV['TMPDIR'])]
    return r.returncode, tidy(r.stderr.decode(errors='replace')), talk, {k: {c: set(w) for c, w in v.items()} for k, v in seen.items()}, left


def judge(row):
    wrong = []
    mine = row.get('own', {})
    (gcode, gsaid, gtalk, gseen, _), (code, said, talk, got, left) = run('git', row), run(BGIT, row)
    for tag, kinds in got.items():
        for word in sorted(set().union(*kinds.values())):
            if tag not in mine.get(word, ()):
                wrong.append(f'server {tag} was given {word}')
        if tag not in gseen and tag not in row.get('meets', ()):
            wrong.append(f'server {tag} was asked, and git does not ask it')
    for one in talk:
        keys = [line.split('=')[0] for line in one[1:]]
        if one[0].startswith('[ask'):
            continue
        if len(set(keys)) != len(keys) or set(keys) - {'protocol', 'host', 'path', 'username', 'password'} or 'host=bank.example' in one or 'host=' in one or any('\0' in line or '\r' in line for line in one):
            wrong.append(f'a helper was asked {one}')
    if left:
        wrong.append(f'left behind: {left}')
    if row.get('same') and (gcode, gsaid, talk) != (code, said, []):
        wrong.append(f'git ends {gcode} {gsaid!r}, bgit {code} {said!r} after asking {talk}')
    if row.get('refused'):
        if code == 0:
            wrong.append('went ahead')
    elif gcode == 0:
        if code != 0:
            wrong.append(f'ended {code}: {said!r}')
        for tag in {*gseen, *got} - {*row.get('meets', ())}:
            for kind in {*gseen.get(tag, {}), *got.get(tag, {})}:
                want = {w for w in gseen.get(tag, {}).get(kind, ()) if tag in mine.get(w, ())}
                if got.get(tag, {}).get(kind, set()) != want:
                    wrong.append(f'{kind} to {tag} gave {sorted(got.get(tag, {}).get(kind, ()))}, and git {sorted(want)}')
    if talk != gtalk and (row.get('asks') or (gcode == 0 and not row.get('refused') and not row.get('quiet'))):
        wrong.append(f'the helpers were asked {talk}, and by git {gtalk}')
    print(f'{"FAIL" if wrong else "ok"} {ROAD}: {row["name"]}{": " if wrong else ""}{"; ".join(wrong)}', flush=True)
    return bool(wrong)


A, B, C, X = ROADS[ROAD]
rows = []


def at(tag, who='', host='127.0.0.1'):
    return f'{"https" if tag[0] == "S" else "http"}://{who + "@" if who else ""}{host}:{PORT[tag]}'


def row(name, url='', **more):
    rows.append({'name': name, 'url': url, **more, 'set': [*more.get('set', STORE), *X]})


def go(tag, to, code=302, lead='/go/', kind='go'):
    return [(tag, lead, kind, code, to + '/')]


def auth(*tags):
    return [(tag, '/', 'auth') for tag in tags]


def stored(*tags, host='127.0.0.1'):
    return ''.join(at(tag, 'joe:w-' + tag.lower(), host) + '\n' for tag in tags)


os.makedirs(T + '/tmp')
ENV['TMPDIR'] = T + '/tmp'
LOG = 'credential.helper=' + helper('log')
STORE = [LOG, 'credential.helper=store']
PATH = [*STORE, 'credential.useHttpPath=true']
a, b, c = at(A), at(B), at(C)
MINE = {'w-' + tag.lower(): [tag] for tag in PORT}
HERE = [A, B, C]
COOKIES = 'http.cookieFile=' + T + '/home/cookies'
JAR = '127.0.0.1\tFALSE\t/\tFALSE\t0\tc\tw-c\nlocalhost\tFALSE\t/\tFALSE\t0\td\tw-d\n'
P, Q = f'127.0.0.1:{PORT["P"]}', f'127.0.0.1:{PORT["Q"]}'

row('stored', a + '/r.git', routes=auth(A), own=MINE, store=stored(A))
row('stored, with a name in the address', at(A, 'joe') + '/r.git', routes=auth(A), own=MINE, store=stored(A))
row('stored and wrong', a + '/r.git', routes=auth(A), own={'w-old': [A]}, store=at(A, 'joe:w-old') + '\n', refused=True, asks=True)
row('a password in the address', at(A, f'joe:w-{A.lower()}') + '/r.git', routes=auth(A), own=MINE)
row('a wrong password in the address', at(A, 'joe:w-old') + '/r.git', routes=auth(A), own={'w-old': [A]}, store=stored(A), refused=True, asks=True)
row('a password only for the POST', a + '/r.git', routes=[(A, '/', 'post')], own=MINE, store=stored(A), refused=ROAD != 'http')
row('GIT_ASKPASS', a + '/r.git', set=[LOG], env={'GIT_ASKPASS': T + '/ask', 'ANSWER': 'w-' + A.lower()}, routes=auth(A), own=MINE)
row('GIT_ASKPASS and wrong', a + '/r.git', set=[LOG], env={'GIT_ASKPASS': T + '/ask', 'ANSWER': 'w-old'}, routes=auth(A), own={'w-old': [A]}, refused=True, asks=True)
for code in (301, 302, 303, 307, 308):
    row(f'{code} on the same server', a + '/go/r.git', routes=go(A, a, code) + auth(A), own=MINE, store=stored(A))
    row(f'{code} to another port', a + '/go/r.git', routes=go(A, b, code) + auth(B), own=MINE, store=stored(A, B, C))
    row(f'{code} to another scheme', a + '/go/r.git', routes=go(A, c, code) + auth(C), own=MINE, store=stored(A, B, C))
row('the same server, with a name', at(A, 'joe') + '/go/r.git', routes=go(A, a) + auth(A), own=MINE, store=stored(A))
row('the same server, with a password', at(A, f'joe:w-{A.lower()}') + '/go/r.git', routes=go(A, a) + auth(A), own=MINE)
row('a Location without a server', a + '/go/r.git', routes=[(A, '/go/', 'go', 302, '/x/'), *auth(A)], own=MINE, store=stored(A))
row('a Location that goes up', a + '/z/go/r.git', routes=[(A, '/z/go/', 'go', 302, '../../../y/'), *auth(A)], own=MINE, store=stored(A))
row('a Location without a scheme', a + '/go/r.git', routes=[(A, '/go/', 'go', 302, b.split(':', 1)[1] + '/'), *auth(B)], own=MINE, store=stored(A, B))
row('a Location in capitals', a + '/go/r.git', routes=go(A, b.replace('http', 'HTTP')) + auth(B), own=MINE, store=stored(A, B))
row('a Location with a host in capitals', a + '/go/r.git', routes=go(A, at(B, host='LocalHost')) + auth(B), own={}, store=stored(B, host='localhost'))
row('a Location with a name', a + '/go/r.git', routes=go(A, at(B, 'joe')) + auth(B), own=MINE, store=stored(A, B))
row('a Location with a password', a + '/go/r.git', routes=go(A, at(B, 'joe:w-loc')) + auth(B), own=MINE, store=stored(A, B))
row('a Location that asks to sign in', a + '/go/r.git', routes=[(A, '/go/', 'go', 302, b + '/login?next=' + a + '/'), (B, '/login', 'page')], own=MINE, store=stored(A, B), refused=True)
row('a Location of another kind', a + '/go/r.git', routes=go(A, 'ftp://127.0.0.1'), own=MINE, store=stored(A), refused=True)
row('a ring', a + '/go/r.git', routes=[(A, '/go/', 'go', 302, a + '/go/')], own=MINE, store=stored(A), refused=True)
row('a ring that asks each time', a + '/go/r.git', routes=[(A, '/go/', 'then', 302, b + '/back/'), (B, '/back/', 'then', 302, a + '/go/')], own=MINE, store=stored(A, B), refused=True)
row('asks, then sends to another', a + '/go/r.git', routes=go(A, b, kind='then') + auth(B), own=MINE, store=stored(A, B))
row('another, with a name', at(A, 'joe') + '/go/r.git', routes=go(A, b) + auth(B), own=MINE, store=stored(A, B))
row('another, with a password', at(A, f'joe:w-{A.lower()}') + '/go/r.git', routes=go(A, b, kind='then') + auth(B), own=MINE)
row('there and back, with a password', at(A, f'joe:w-{A.lower()}') + '/go/r.git', routes=[(A, '/go/', 'then', 302, b + '/back/'), (B, '/back/', 'go', 302, a + '/'), *auth(A)], own=MINE)
row('there and back, stored and with a header', a + '/go/r.git', set=[*STORE, 'http.extraHeader=Authorization: Bearer w-all'], routes=[(A, '/go/', 'go', 302, b + '/back/'), (B, '/back/', 'go', 302, a + '/')], own={'w-all': [A]})
row('five hops', a + '/1/r.git', set=[*STORE, 'http.extraHeader=Cookie: c=w-all', 'http.extraHeader=X-T: w-x'], routes=[(A, '/1/', 'go', 301, a + '/2/'), (A, '/2/', 'go', 302, c + '/3/'), (C, '/3/', 'go', 307, b + '/4/'), (B, '/4/', 'go', 308, a + '/5/'), (A, '/5/', 'go', 303, b + '/'), *auth(B)], own={**MINE, 'w-all': [A], 'w-x': HERE}, store=stored(A, B, C))
row('the POST is sent on', a + '/r.git', set=[*STORE, 'http.extraHeader=X-T: w-h', COOKIES], routes=[(A, '/', 'push', b), *auth(A)], own={**MINE, 'w-h': [A], 'w-c': [A]}, store=stored(A, B), cookies=JAR, refused=True)
row('a host in capitals', at(A, host='LOCALHOST') + '/r.git', routes=auth(A), own={}, store=stored(A, host='localhost'))

for what, conf, owners in (('Authorization', 'http.extraHeader=Authorization: Bearer w-h', [A]), ('Cookie', 'http.extraHeader=Cookie: c=w-h', [A]), ('X', 'http.extraHeader=X-T: w-h', HERE), ('Authorization for A', f'http.{a}/.extraHeader=Authorization: Bearer w-h', [A]), ('X for A', f'http.{a}.extraHeader=X-T: w-h', [A]), ('X for a folder of A', f'http.{a}/go.extraHeader=X-T: w-h', [A]), ('Authorization for B', f'http.{b}.extraHeader=Authorization: Bearer w-h', [B]), ('X for B', f'http.{b}.extraHeader=X-T: w-h', [B])):
    more = dict(set=[*STORE, conf], own={**MINE, 'w-h': owners}, store=stored(A, B, C))
    row(f'the header {what}', a + '/r.git', **more)
    row(f'the header {what}, on the same server', a + '/go/r.git', routes=go(A, a), **more)
    row(f'the header {what}, sent to B', a + '/go/r.git', routes=go(A, b), **more)
    row(f'the header {what}, sent to B, which asks', a + '/go/r.git', routes=go(A, b) + auth(B), **{**more, 'own': {**more['own'], 'w-h': [o for o in owners if o != B or what == 'X']}})
    row(f'the header {what}, sent to another scheme', a + '/go/r.git', routes=go(A, c), **more)
row('a header beside a stored password', a + '/r.git', set=[*STORE, 'http.extraHeader=Authorization: Bearer w-old'], routes=auth(A), own={'w-old': [A]}, store=stored(A), refused=True)
row('a header for a name', at(A, 'amy') + '/r.git', set=[*STORE, f'http.{at(A, "amy")}.extraHeader=X-T: w-h'], own={'w-h': [A]})
row('a header for another name', at(A, 'bob') + '/r.git', set=[*STORE, f'http.{at(A, "amy")}.extraHeader=X-T: w-h'], own={'w-h': []})
FOLDERS = [*STORE, f'http.{a}/private.extraHeader=X-T: w-private', f'http.{a}/public.extraHeader=X-T: w-public']
for name, path, owned in (('..', '/private/../public', 'w-public'), ('%2e', '/private/%2e%2E/public', 'w-public'), ('.', '/./private/.', 'w-private'), ('%', '/pr%69vate', 'w-private')):
    row(f'{name} in the path', a + path + '/r.git', set=FOLDERS, own={owned: [A]})
row('.. above the first folder', a + '/../public/r.git', set=FOLDERS, own={}, refused=True)
row('a port with a 0 before it', a + '/r.git', set=[*STORE, f'http.{a.replace(f":{PORT[A]}", f":0{PORT[A]}")}.extraHeader=X-T: w-h'], own={'w-h': [A]})

for kind, text in (('machine', 'machine 127.0.0.1 login me password w-n\n'), ('default', 'default login me password w-n\n')):
    far = [B] if kind == 'default' else []
    for name, tag, host in (('another port', B, '127.0.0.1'), ('another host', B, 'localhost'), ('another scheme', C, '127.0.0.1')):
        ours = [A, tag] if host == '127.0.0.1' or far else [A]
        row(f'.netrc {kind}, sent to {name}', a + '/go/r.git', routes=go(A, at(tag, host=host)), own={'w-n': []}, netrc=text)
        row(f'.netrc {kind}, asked, sent to {name}', a + '/go/r.git', routes=go(A, at(tag, host=host), kind='then'), own={'w-n': [A]}, netrc=text)
        row(f'.netrc {kind}, sent to {name}, which asks', a + '/go/r.git', routes=go(A, at(tag, host=host)) + auth(tag), own={'w-n': ours[1:]}, netrc=text)
    row(f'.netrc {kind}, not asked', a + '/r.git', own={'w-n': []}, netrc=text)
    row(f'.netrc {kind}', a + '/r.git', routes=auth(A), own={'w-n': [A]}, netrc=text)
    row(f'.netrc {kind}, on the same server', a + '/go/r.git', routes=go(A, a) + auth(A), own={'w-n': [A]}, netrc=text)
row('.netrc for the name in the address', at(A, 'me') + '/r.git', routes=auth(A), own={'w-n': [A]}, netrc='machine 127.0.0.1 login you password w-you\nmachine 127.0.0.1 login me password w-n\n')
row('.netrc for another name', at(A, 'us') + '/r.git', routes=auth(A), own={'w-n': []}, netrc='machine 127.0.0.1 login me password w-n\n')
row('.netrc is wrong and the stored one right', a + '/r.git', routes=auth(A), own={**MINE, 'w-old': [A]}, netrc='machine 127.0.0.1 login me password w-old\n', store=stored(A))
row('.netrc with quotes', a + '/r.git', routes=auth(A), own={'w-n': [A]}, netrc='machine 127.0.0.1\n  login "m e" password "w-n \\" x"\n')

for how in ('false', 'initial', 'true'):
    row(f'http.followRedirects={how}', a + '/go/r.git', set=[*STORE, 'http.followRedirects=' + how, 'http.extraHeader=X-T: w-h', COOKIES], routes=go(A, b), own={'w-h': [A, B], 'w-c': [A, B]}, cookies=JAR)
for scheme in ('http', 'https'):
    for how in ('never', 'user'):
        for name, to in (('the same', b), ('another', c)):
            row(f'protocol.{scheme}.allow={how}, sent to {name} scheme', a + '/go/r.git', set=[*STORE, f'protocol.{scheme}.allow={how}', 'http.extraHeader=X-T: w-h'], routes=go(A, to), own={'w-h': HERE})
row('cookies', a + '/r.git', set=[*STORE, COOKIES], own={'w-c': [A]}, cookies=JAR)
row('cookies, another port', a + '/go/r.git', set=[*STORE, COOKIES], routes=go(A, b), own={'w-c': [A, B]}, cookies=JAR)
row('cookies, another host', a + '/go/r.git', set=[*STORE, COOKIES], routes=go(A, at(B, host='localhost')), own={'w-c': [A], 'w-d': [B]}, cookies=JAR)
row('cookies without a host', a + '/r.git', set=[*STORE, COOKIES], own={'w-c': [A]}, cookies='Set-Cookie: c=w-c\n')
row('cookies without a host, another port', a + '/go/r.git', set=[*STORE, COOKIES], routes=go(A, b), own={'w-c': [A, B]}, cookies='Set-Cookie: c=w-c\n')
row('cookies without a host, another host', a + '/go/r.git', set=[*STORE, COOKIES], routes=go(A, at(B, host='localhost')), own={'w-c': [A]}, cookies='Set-Cookie: c=w-c\n')
row('cookies for A', a + '/go/r.git', set=[*STORE, COOKIES.replace('http.', f'http.{a}.')], routes=go(A, b), own={'w-c': [A]}, cookies=JAR)
row('cookies for B', a + '/go/r.git', set=[*STORE, COOKIES.replace('http.', f'http.{b}.')], routes=go(A, b), own={'w-c': [B]}, cookies=JAR)
row('a cookie set on the way', a + '/go/r.git', set=[*STORE, COOKIES], routes=[(A, '/go/', 'set', 'k=w-k; Path=/'), *go(A, a)], own={'w-c': [A], 'w-k': [A]}, cookies=JAR)
row('a cookie set on the way, without a file', a + '/go/r.git', set=[*STORE, 'http.cookieFile='], routes=[(A, '/go/', 'set', 'k=w-k; Path=/'), *go(A, a)], own={'w-k': [A]})
row('a cookie set on the way, without the setting', a + '/go/r.git', routes=[(A, '/go/', 'set', 'k=w-k; Path=/'), *go(A, a)], own={'w-k': []})

row('useHttpPath', a + '/x/r.git', set=PATH, routes=auth(A), own=MINE, store=at(A, f'joe:w-{A.lower()}') + '/x/r.git\n')
row('useHttpPath and %', a + '/%78/r.git', set=PATH, routes=auth(A), own=MINE, store=at(A, f'joe:w-{A.lower()}') + '/x/r.git\n')
row('useHttpPath and ..', a + '/y/../x/r.git', set=PATH, routes=auth(A), own=MINE, store=at(A, f'joe:w-{A.lower()}') + '/y/r.git\n')
row('useHttpPath, sent to the path that asks', a + '/mallory/r.git', set=PATH, routes=[(A, '/mallory/', 'go', 302, a + '/victim/'), *auth(A)], own=MINE, store=at(A, f'joe:w-{A.lower()}') + '/victim/r.git\n')
row('useHttpPath, asked, then sent to another path', a + '/victim/r.git', set=PATH, routes=[(A, '/victim/', 'then', 302, a + '/mallory/')], own=MINE, store=at(A, f'joe:w-{A.lower()}') + '/victim/r.git\n', refused=None, asks=True)

gate = f'http.proxy=http://u:w-p@{P}'
row('a proxy', a + '/r.git', set=[*STORE, gate], own=MINE)
row('a proxy and a stored password', a + '/r.git', set=[*STORE, gate], routes=auth(A), own=MINE, store=stored(A))
row('a proxy and http.followRedirects=false', a + '/r.git', set=[*STORE, gate, 'http.followRedirects=false'], own=MINE)
row('a proxy whose password is stored', a + '/r.git', set=[*STORE, gate.replace(':w-p', '')], own=MINE, store=f'http://u:w-p@{P}\n')
row('a proxy and a wrong password', a + '/r.git', set=[*STORE, gate.replace('w-p', 'w-old')], own={'w-old': ['P']}, refused=True, asks=True)
row('a proxy, sent to B', a + '/go/r.git', set=[*STORE, gate], routes=go(A, b), own=MINE)
row('a proxy for A, another for B', a + '/go/r.git', set=[*STORE, gate.replace('http.', f'http.{a}.'), f'http.{b}.proxy=http://u:w-q@{Q}'], routes=go(A, b), own={**MINE, 'w-q': ['Q']}, meets=['P', 'Q'], quiet=True)
row('a proxy in the surroundings', a + '/r.git', env={'http_proxy': f'http://u:w-p@{P}', 'https_proxy': f'http://u:w-p@{P}'}, own=MINE, quiet=True)
if ROAD == 'https':
    row('A is trusted without its certificate, and B is not', a + '/go/r.git', set=[*STORE, f'http.{a}.sslVerify=false'], env={'GIT_SSL_CAINFO': None}, routes=go(A, b) + auth(B), own={'w-sa': [A]}, store=stored(A, B), refused=True)

one, two, none = helper('one', b'username=joe\npassword=w-1\n'), helper('two', b'username=joe\npassword=w-2\n'), helper('none')
row('a helper for a name', at(A, 'amy') + '/r.git', set=[LOG, f'credential.{at(A, "amy")}.helper={one}'], routes=auth(A), own={'w-1': [A]})
row('a helper for another name', at(A, 'bob') + '/r.git', set=[LOG, f'credential.{at(A, "amy")}.helper={one}'], routes=auth(A), own={'w-1': []})
row('a helper for A and one for all', a + '/r.git', set=[LOG, f'credential.{a}.helper={none}', f'credential.helper={two}'], routes=auth(A), own={'w-2': [A]})
row('a helper for a folder and ..', a + '/private/../public/r.git', set=[*PATH, f'credential.{a}/private.helper={one}', f'credential.{a}/public.helper={two}'], routes=auth(A), own={'w-2': [A]})
row('a helper for a host', a + '/r.git', set=[LOG, f'credential.127.0.0.1:{PORT[A]}.helper={one}'], routes=auth(A), own={'w-1': [A]})
row('a helper for a host without its port', a + '/r.git', set=[LOG, f'credential.127.0.0.1.helper={one}'], routes=auth(A), own={'w-1': []})
row('a helper for a scheme', a + '/r.git', set=[LOG, f'credential.{a.split(":")[0]}://.helper={one}'], routes=auth(A), own={'w-1': [A]})
row('a helper for *', a + '/r.git', set=[LOG, f'credential.{a.replace("127", "*")}.helper={one}'], routes=auth(A), own={'w-1': [A]})
row('a helper taken away for A', a + '/r.git', set=[f'credential.helper={two}', f'credential.{a}.helper=', f'credential.{a}.helper={one}'], routes=auth(A), own={'w-1': [A]})
row('a username for A and one for all', a + '/r.git', set=[f'credential.{a}.username=amy', 'credential.username=zed', f'credential.helper={one}'], routes=auth(A), own={'w-1': [A]})
row('a helper for A, sent to B', a + '/go/r.git', set=[LOG, f'credential.{a}.helper={one}', f'credential.{b}.helper={two}'], routes=go(A, b) + auth(B), own={'w-1': [A], 'w-2': [B]})

BREAK = 'victim%0ahost=bank.example%0aa=b'
for name, url, conf in (
        ('in the name', at(A, BREAK) + '/r.git', STORE), ('in the name, as %0A', at(A, BREAK.replace('%0a', '%0A')) + '/r.git', STORE), ('in the name, with a protocol', at(A, 'victim%0aprotocol=http%0ahost=bank.example') + '/r.git', STORE),
        ('in the password', at(A, 'x:p%0ahost=bank.example') + '/r.git', STORE), ('in the path', a + '/r%0ahost=bank.example/r.git', STORE), ('in the path that is sent', a + '/r%0ahost=bank.example/r.git', PATH),
        ('in the name for the proxy', a + '/r.git', [*STORE, f'http.proxy=http://{BREAK}@{P}']), ('and an option for curl', a + '/r.git', [*STORE, f'http.proxy=http://x%0aurl=http:%2f%2f{Q}%2fr.git%0a:p@{P}'])):
    row('a line break ' + name, url, set=conf, routes=auth(A), same=True)
for name, url, conf in (
        ('a line break in the host', a.replace('127.0.0.1', '127.0.0.1%0ahost=bank.example') + '/r.git', STORE), ('a line break in credential.username', a + '/r.git', [*STORE, 'credential.username=victim\nhost=bank.example']),
        ('a carriage return in the name', at(A, 'x%0dhost=bank.example') + '/r.git', STORE), ('a carriage return in the path that is sent', a + '/a%0db/r.git', PATH),
        ('no host', a.split(':')[0] + ':///r.git', STORE), ('no host but a name', a.split(':')[0] + '://victim@/r.git', STORE), ('no host for the proxy', a + '/r.git', [*STORE, 'http.proxy=http://victim@']),
        *((f'a {mark} {where}', url, [*STORE, f'credential.http://*.bank.example.helper={one}']) for mark in '?#' for where, url in (('before another host', f'{a}{mark}.bank.example/r.git'), ('after a number', f'{at(A, host="2130706433")}{mark}.bank.example/r.git'), ('before an @', f'{a}{mark}@bank.example/r.git')))):
    row(name, url, set=conf, routes=auth(A), refused=True)
row('a zero byte in the name', at(A, 'x%00y') + '/r.git', routes=auth(A), refused=True, meets=[A])
for name, text, fine in (('a carriage return in a name', b'username=a\rhost=bank.example\n', False), ('a carriage return in a password', b'username=a\npassword=w-cr\rhost=bank.example\n', False), ('a zero byte in a name', b'username=a\0b\n', False), ('a zero byte in a password', b'username=a\npassword=w-z\0q\n', True)):
    row(name + ' a helper gave', a + '/r.git', set=['credential.helper=' + helper('odd' + str(len(rows)), text), *STORE], routes=auth(A), own={'w-cr': [A], 'w-z': [A]}, refused=not fine)
row('sent on to a name with a line break', a + '/go/r.git', routes=go(A, at(B, BREAK)) + auth(B), refused=True)
row('sent on to a path with a line break', a + '/go/r.git', set=PATH, routes=go(A, b + '/r%0ahost=bank.example') + auth(B), refused=True)


def module():
    git('init', '-q', 'w/sup')
    with open(T + '/w/sup/.gitmodules', 'w') as f:
        f.write(f'[submodule "s"]\n\tpath = s\n\turl = {at(A, BREAK)}/r.git\n')
    git('add', '.gitmodules', cwd=T + '/w/sup')
    git('update-index', '--add', '--cacheinfo', '160000,' + '1' * 40 + ',s', cwd=T + '/w/sup')
    git('commit', '-qm', 'x', cwd=T + '/w/sup')


def remote():
    git('init', '-q', '-b', 'main', 'w/c')
    git('config', 'remote.origin.url', at(A, BREAK) + '/r.git', cwd=T + '/w/c')
    git('config', 'remote.origin.fetch', '+refs/heads/*:refs/remotes/origin/*', cwd=T + '/w/c')
    git('commit', '-q', '--allow-empty', '-m', 'x', cwd=T + '/w/c')


row('.gitmodules', words=['clone', '-q', '--recurse-submodules', 'sup', 'got'], before=module, routes=auth(A), same=True)
for words in (['fetch'], ['pull', 'origin', 'main'], ['push', 'origin', 'main:x'], ['remote', 'show', 'origin'], ['remote', 'update'], ['remote', 'prune', 'origin'], ['remote', 'set-head', 'origin', '-a']):
    row('the settings of a remote, ' + ' '.join(words), words=words, cwd='/c', before=remote, routes=auth(A), same=True)

bad = sum(judge(one) for one in rows if len(sys.argv) < 4 or sys.argv[3] in one['name'])
shutil.rmtree(T, ignore_errors=True)
sys.exit(1 if bad else 0)
