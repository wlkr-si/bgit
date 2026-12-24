#!/usr/bin/env python3
import gzip, hashlib, os, random, shutil, socket, subprocess, sys, tempfile, time, zlib

bgit = os.path.abspath(os.environ["BGIT"])
top = os.path.realpath(tempfile.mkdtemp(prefix="bgit-server."))
root = os.path.join(top, "served", "root")
os.makedirs(root)
env = dict(os.environ, GIT_CEILING_DIRECTORIES=top, GIT_CONFIG_GLOBAL="/dev/null", GIT_CONFIG_NOSYSTEM="1",
           GIT_AUTHOR_NAME="a", GIT_AUTHOR_EMAIL="a@example.com", GIT_COMMITTER_NAME="a", GIT_COMMITTER_EMAIL="a@example.com")
with socket.socket() as s:
    s.bind(("127.0.0.1", 0))
    port = s.getsockname()[1]
log = open(os.path.join(top, "log"), "w")
server = subprocess.Popen([bgit, "serve", "--root", root, "--listen", "127.0.0.1:%d" % port], env=env, stdout=log, stderr=log, start_new_session=True)
bad = 0

def say(good, what):
    global bad
    print(("safe:   " if good else "UNSAFE: ") + what, flush=True)
    bad |= 0 if good else 1

def peak():
    for line in open("/proc/%d/status" % server.pid) if os.path.exists("/proc/%d/status" % server.pid) else []:
        if line.startswith("VmHWM"):
            return int(line.split()[1]) // 1024
    return 0

def send(raw, wait=20):
    c = socket.create_connection(("127.0.0.1", port), timeout=wait)
    try:
        c.sendall(raw)
    except OSError:
        pass
    out = b""
    try:
        while True:
            r = c.recv(65536)
            if not r:
                break
            out += r
    except OSError:
        pass
    c.close()
    return out

def request(method, path, body=b"", kind="", extra=""):
    head = "%s %s HTTP/1.1\r\nHost: 127.0.0.1\r\nConnection: close\r\nContent-Length: %d\r\n" % (method, path, len(body))
    if kind:
        head += "Content-Type: application/x-%s-request\r\n" % kind
    return send((head + extra + "\r\n").encode() + body)

def status(out):
    return out.split(b"\r\n", 1)[0].decode("latin-1") if out else "no answer"

def pkt(b):
    return b"%04x" % (len(b) + 4) + b

def pack(objects):
    kinds = {"commit": 1, "tree": 2, "blob": 3, "tag": 4}
    out = b"PACK\x00\x00\x00\x02" + len(objects).to_bytes(4, "big")
    for kind, data in objects:
        n = len(data)
        c = (kinds[kind] << 4) | (n & 15)
        n >>= 4
        head = bytearray()
        while n:
            head.append(c | 128)
            c = n & 127
            n >>= 7
        head.append(c)
        out += bytes(head) + zlib.compress(data)
    return out + hashlib.sha1(out).digest()

def oid(kind, data):
    return hashlib.sha1(b"%s %d\0" % (kind.encode(), len(data)) + data).hexdigest()

def push(name, ref, new, objects, old="0" * 40):
    body = pkt(("%s %s " % (old, new)).encode() + ref + b"\0 report-status\n") + b"0000" + pack(objects)
    return request("POST", "/%s/git-receive-pack" % name, body, "git-receive-pack")

try:
    for i in range(100):
        try:
            socket.create_connection(("127.0.0.1", port), timeout=1).close()
            break
        except OSError:
            time.sleep(0.05)
    else:
        say(False, "the server did not start: " + open(os.path.join(top, "log")).read())
        sys.exit(1)
    blob = b"hello\n"
    tree = b"100644 a\0" + bytes.fromhex(oid("blob", blob))
    who = b"a <a@example.com> 1700000000 +0000"
    commit = b"tree " + oid("tree", tree).encode() + b"\nauthor " + who + b"\ncommitter " + who + b"\n\nx\n"
    good = [("blob", blob), ("tree", tree), ("commit", commit)]
    head = oid("commit", commit)
    out = push("good", b"refs/heads/main", head, good)
    say(b"ok refs/heads/main" in out, "an honest push is taken: " + status(out))

    before = set()
    for d, _, files in os.walk(top):
        for f in files:
            if not d.startswith(os.path.join(root, "good.git")):
                before.add(os.path.join(d, f))
    for name in ["..", "%2e%2e", "..%2fout", "%2fetc", ".hidden", "-x", "a%00b", "a..b", "x.lock", "a" * 101, "..\\out", "%5c..%5cout", "good.git%2f..%2f.."]:
        a = request("GET", "/%s/info/refs?service=git-receive-pack" % name)
        b = push(name, b"refs/heads/main", head, good)
        if b"200 OK" in a.split(b"\r\n", 1)[0] or b"ok refs/heads/main" in b:
            say(False, "a repository called %s was accepted" % name)
    after = set()
    for d, _, files in os.walk(top):
        for f in files:
            if not d.startswith(os.path.join(root, "good.git")):
                after.add(os.path.join(d, f))
    extra = sorted(x[len(top):] for x in after - before if not x.endswith(".bgit.lock"))
    say(not extra, "bad repository names made nothing" + (": " + " ".join(extra[:5]) if extra else ""))

    for ref in [b"refs/heads/../../../../escaped", b"refs/heads/..", b"refs/../config", b"HEAD", b"refs/heads/a.lock/b", b"refs/heads/.x", b"refs/heads/a\nb", b"refs/heads/a b", b"refs/kept/x/y", b"refs/KEPT/x/y", b"refs/heads/" + b"a" * 300]:
        out = push("good", ref, head, good)
        if b"ok " + ref in out:
            say(False, "a branch called %r was accepted" % ref)
    say(not os.path.exists(os.path.join(top, "escaped")) and not os.path.exists(os.path.join(root, "escaped")), "bad branch names made nothing outside")

    ghost = b"tree " + oid("tree", b"100644 gone\0" + b"\x11" * 20).encode() + b"\nauthor " + who + b"\ncommitter " + who + b"\n\nx\n"
    out = push("good", b"refs/heads/ghost", oid("commit", ghost), [("commit", ghost)])
    say(b"ok refs/heads/ghost" not in out, "a push whose folder was not sent is refused")
    holed = b"100644 gone\0" + b"\x22" * 20
    ghost = b"tree " + oid("tree", holed).encode() + b"\nauthor " + who + b"\ncommitter " + who + b"\n\nx\n"
    out = push("good", b"refs/heads/holed", oid("commit", ghost), [("tree", holed), ("commit", ghost)])
    say(b"ok refs/heads/holed" not in out, "a push whose file was not sent is refused")
    out = push("good", b"refs/heads/unsent", "3" * 40, [])
    say(b"ok refs/heads/unsent" not in out, "a push of a version never sent is refused")

    bomb = gzip.compress(b"\0" * (1 << 30), 9)
    out = request("POST", "/good/git-upload-pack", bomb, "git-upload-pack", "Content-Encoding: gzip\r\n")
    say(b" 400 " in out.split(b"\r\n", 1)[0] and peak() < 600, "a 1 GB gzip bomb of %d KB: %s, server peak %d MB" % (len(bomb) // 1024, status(out), peak()))

    out = send(b"POST /good/git-receive-pack HTTP/1.1\r\nHost: 127.0.0.1\r\nContent-Type: application/x-git-receive-pack-request\r\nContent-Length: 1000000000000\r\n\r\nx", 10)
    say(b" 413 " in out.split(b"\r\n", 1)[0], "a body said to be 1 TB: " + status(out))
    out = send(b"GET /healthz HTTP/1.1\r\nHost: 127.0.0.1\r\nX: " + b"a" * 20_000_000 + b"\r\n\r\n", 10)
    say(b" 200 " not in out.split(b"\r\n", 1)[0] and peak() < 600, "a 20 MB header: %s, server peak %d MB" % (status(out), peak()))
    out = send(b"POST /good/git-upload-pack HTTP/1.1\r\nHost: 127.0.0.1\r\nContent-Type: application/x-git-upload-pack-request\r\nTransfer-Encoding: chunked\r\n\r\n" + (b"100000\r\n" + b"a" * 0x100000 + b"\r\n") * 40, 20)
    say(b" 413 " in out.split(b"\r\n", 1)[0], "40 MB of chunks to fetch: " + status(out))

    for header in ["Origin: http://evil.example", "Referer: http://evil.example", "Sec-Fetch-Site: cross-site"]:
        out = send(("GET /good/info/refs?service=git-upload-pack HTTP/1.1\r\nHost: 127.0.0.1\r\n%s\r\nConnection: close\r\n\r\n" % header).encode())
        say(b" 403 " in out.split(b"\r\n", 1)[0], "a web page is turned away (%s)" % header.split(":")[0])
    out = send(b"GET /good/info/refs?service=git-upload-pack HTTP/1.1\r\nHost: rebound.evil.example\r\nConnection: close\r\n\r\n")
    say(b" 421 " in out.split(b"\r\n", 1)[0], "another host name is turned away: " + status(out))

    r = random.Random(1)
    want = pkt(("want %s side-band-64k\n" % head).encode()) + b"0000" + pkt(b"done\n")
    whole = pkt(("%s %s refs/heads/fuzz\0 report-status\n" % ("0" * 40, head)).encode()) + b"0000" + pack(good)
    for i in range(1500):
        route, base = r.choice([("git-upload-pack", want), ("git-receive-pack", whole)])
        data = bytearray(base)
        for _ in range(r.randint(1, 8)):
            k = r.randrange(len(data))
            how = r.randrange(4)
            if how == 0:
                data[k] = r.randrange(256)
            elif how == 1:
                del data[k:]
            elif how == 2:
                data[k:k] = os.urandom(r.randint(1, 40))
            else:
                data[k:k + 4] = r.choice([b"ffff", b"0000", b"0001", b"fff0", b"\xff\xff\xff\xff"])
            if not data:
                data = bytearray(b"0")
        request("POST", "/good/%s" % route, bytes(data), route)
        if server.poll() is not None:
            say(False, "the server stopped at damaged message %d (exit %s)" % (i, server.returncode))
            break
    say(server.poll() is None and b" 200 " in request("GET", "/healthz"), "still answering after 1500 damaged messages, peak %d MB" % peak())
    fsck = subprocess.run(["git", "-C", os.path.join(root, "good.git"), "fsck", "--full", "--strict"], env=env, capture_output=True, timeout=120)
    say(fsck.returncode == 0, "git fsck on what the server kept: " + (fsck.stderr.decode("utf-8", "replace").strip().split("\n")[0] or "clean"))
finally:
    server.kill()
    server.wait()
    shutil.rmtree(top, ignore_errors=True)
sys.exit(bad)
