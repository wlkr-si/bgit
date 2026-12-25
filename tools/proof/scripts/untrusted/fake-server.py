#!/usr/bin/env python3
import os, subprocess, sys

def pkt(b):
    return b"%04x" % (len(b) + 4) + b

repo = os.environ["FAKE_REPO"]
leave_out = os.environ.get("FAKE_LEAVE_OUT", "").split()
out = sys.stdout.buffer

def git(*a, **k):
    return subprocess.run(["git", "-C", repo, *a], capture_output=True, check=True, **k).stdout

head = git("rev-parse", "HEAD").strip()
out.write(pkt(head + b" HEAD\0side-band-64k ofs-delta symref=HEAD:refs/heads/main agent=fake\n"))
out.write(pkt(head + b" refs/heads/main\n"))
out.write(b"0000")
out.flush()
have = []
while True:
    n = sys.stdin.buffer.read(4)
    if len(n) < 4:
        sys.exit(0)
    size = int(n, 16)
    if size < 4:
        continue
    line = sys.stdin.buffer.read(size - 4)
    if line.startswith(b"have "):
        have.append(line[5:45].decode())
    if line.startswith(b"done"):
        break
known = [h for h in have if subprocess.run(["git", "-C", repo, "cat-file", "-e", h], capture_output=True).returncode == 0]
rows = git("rev-list", "--objects", "HEAD", *["^" + h for h in known]).decode().split("\n")
ids = [r.split(" ")[0] for r in rows if r]
ids = [i for i in ids if i not in leave_out]
pack = git("pack-objects", "--stdout", "-q", input="\n".join(ids).encode() + b"\n")
out.write(pkt(("ACK %s\n" % known[-1]).encode()) if known else pkt(b"NAK\n"))
for i in range(0, len(pack), 60000):
    out.write(pkt(b"\x01" + pack[i:i + 60000]))
out.write(b"0000")
out.flush()
