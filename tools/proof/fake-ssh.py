#!/usr/bin/env python3
import os, subprocess, sys, shlex

def pkt(b):
    return b"%04x" % (len(b) + 4) + b

def read_pkt(f):
    n = f.read(4)
    if len(n) < 4:
        return None
    size = int(n, 16)
    if size < 4:
        return n
    return n + f.read(size - 4)

command = shlex.split(sys.argv[-1])
service, repo = command[0], os.environ["EVIL_REPO"]
evil = os.environ.get("EVIL_REF", "")
words = os.environ.get("EVIL_WORDS", "").encode().decode("unicode_escape").encode("latin-1")
out = sys.stdout.buffer
server = subprocess.Popen(["git", service[4:], repo], stdin=subprocess.PIPE, stdout=subprocess.PIPE)

lines = []
while True:
    line = read_pkt(server.stdout)
    if line is None or line == b"0000":
        break
    lines.append(line[4:])

if os.environ.get("EVIL_ENDLESS"):
    first = lines[0]
    out.write(pkt(first))
    i = 0
    try:
        while True:
            out.write(pkt(first[:40] + b" refs/heads/n%09d\n" % i))
            i += 1
    except BrokenPipeError:
        os._exit(0)

if evil:
    renamed = []
    for i, line in enumerate(lines):
        body, _, caps = line.partition(b"\0")
        if caps:
            caps = caps.replace(b"symref=HEAD:refs/heads/main", b"symref=HEAD:" + evil.encode())
        body = body.replace(b"refs/heads/main", evil.encode())
        if caps:
            body = body + b"\0" + caps
        if not body.endswith(b"\n"):
            body += b"\n"
        renamed.append(body)
    lines = renamed

for line in lines:
    out.write(pkt(line))
out.write(b"0000")
out.flush()

sent = []
while True:
    line = read_pkt(sys.stdin.buffer)
    if line is None:
        break
    sent.append(line)
    if line[4:].startswith(b"done"):
        break
if not sent or sent == [b"0000"]:
    server.stdin.write(b"0000")
    server.stdin.close()
    server.wait()
    sys.exit(0)
server.stdin.write(b"".join(sent))
server.stdin.close()
reply = server.stdout.read()
server.wait()
if words:
    nak = reply.find(b"0008NAK\n")
    if nak == 0:
        reply = reply[:8] + pkt(b"\x02" + words) + reply[8:]
out.write(reply)
out.flush()
