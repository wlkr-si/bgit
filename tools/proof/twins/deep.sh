=== setup
export LC_ALL=C GIT_AUTHOR_NAME=a GIT_AUTHOR_EMAIL=a@example.invalid GIT_COMMITTER_NAME=a GIT_COMMITTER_EMAIL=a@example.invalid
fresh() { git init -q -b main "$1"; echo hello > "$1/a.txt"; git -C "$1" add a.txt; git -C "$1" commit -q -m first; }

=== hold two-hundred-thousand-folders-deep slow seconds=900
fresh r
python3 -I - r <<'END'
import hashlib, os, sys, zlib
repo = sys.argv[1]
def put(kind, data):
    raw = b"%s %d\0" % (kind, len(data)) + data
    h = hashlib.sha1(raw).hexdigest()
    d = os.path.join(repo, ".git", "objects", h[:2])
    os.makedirs(d, exist_ok=True)
    p = os.path.join(d, h[2:])
    if not os.path.exists(p):
        with open(p, "wb") as f:
            f.write(zlib.compress(raw, 1))
    return bytes.fromhex(h)
blob = put(b"blob", b"x\n")
node = put(b"tree", b"100644 f\0" + blob)
for i in range(200000):
    node = put(b"tree", b"40000 d\0" + node)
with open(os.path.join(repo, ".git", "refs", "heads", "main")) as f:
    head = f.read().strip()
who = b"a <a@example.invalid> 1700000000 +0000"
commit = put(b"commit", b"tree " + node.hex().encode() + b"\nparent " + head.encode() + b"\nauthor " + who + b"\ncommitter " + who + b"\n\ndeep\n")
with open(os.path.join(repo, ".git", "refs", "heads", "deep"), "w") as f:
    f.write(commit.hex() + "\n")
END
cd r
for words in "log --stat deep" "show deep" "diff main deep" "log -p deep" "switch deep" "gc --all" "log -- d deep" "blame deep -- d/f" "show deep:d" "status"; do
  r=0; $G $words > /dev/null 2>&1 || r=$?; echo "$words: $r"; [ $r -lt 128 ]
done
