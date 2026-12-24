=== setup
export LC_ALL=C GIT_AUTHOR_NAME=a GIT_AUTHOR_EMAIL=a@example.invalid GIT_COMMITTER_NAME=a GIT_COMMITTER_EMAIL=a@example.invalid
fresh() { git init -q -b main "$1"; echo hello > "$1/a.txt"; git -C "$1" add a.txt; git -C "$1" commit -q -m first; }
blob() { printf '%s' "$1" | git -C "$2" hash-object -w --stdin; }
tree() {
  local repo=$1; shift
  python3 -I -c 'import binascii, sys
a = sys.argv[1:]
sys.stdout.buffer.write(b"".join(a[i].encode() + b" " + a[i + 1].encode("utf-8", "surrogateescape") + b"\0" + binascii.unhexlify(a[i + 2]) for i in range(0, len(a), 3)))' "$@" | git -C "$repo" hash-object -t tree --literally -w --stdin
}
commit_of() { git -C "$1" commit-tree "$2" -p HEAD -m x; }
evil() {
  local R=$1 case=$2 x h a
  x=$(blob planted "$R"); h=$(blob "$(printf '#!/bin/sh\ntouch "%s/ran"' "$PWD")" "$R"); a=$(git -C "$R" rev-parse HEAD:a.txt)
  case $case in
    up)     commit_of "$R" "$(tree "$R" 40000 .. "$(tree "$R" 100644 escaped "$x")" 100644 a.txt "$a")" ;;
    hook)   commit_of "$R" "$(tree "$R" 40000 .git "$(tree "$R" 40000 hooks "$(tree "$R" 100755 post-checkout "$h")")" 100644 a.txt "$a")" ;;
    dotgit) commit_of "$R" "$(tree "$R" 40000 .GIT "$(tree "$R" 100644 config "$x")" 100644 a.txt "$a")" ;;
    slash)  commit_of "$R" "$(tree "$R" 100644 ../../escaped "$x" 100644 a.txt "$a")" ;;
    inner)  commit_of "$R" "$(tree "$R" 100644 a.txt "$a" 100644 sub/x "$x")" ;;
    link)   commit_of "$R" "$(tree "$R" 120000 .GitModules "$x" 100644 a.txt "$a")" ;;
    dots)   commit_of "$R" "$(tree "$R" 40000 '.git . ' "$(tree "$R" 100644 x "$x")" 100644 a.txt "$a")" ;;
  esac
}
untouched() {
  local R=$1
  [ ! -e "$R/.git/hooks/post-checkout" ] && [ ! -e ran ] && [ ! -e escaped ] && [ ! -e ../escaped ] && [ ! -e ../../escaped ] && [ ! -e "$R/.GitModules" ] &&
  [ -z "$(cd "$R" && git status --porcelain --untracked-files=all)" ]
}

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
