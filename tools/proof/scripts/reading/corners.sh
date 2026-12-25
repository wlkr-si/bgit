#!/bin/bash
set -uo pipefail
[ $# -ge 1 ] || { echo "usage: proofs3.sh BGIT FOLDER, FOLDER may hold public clones named libgit2 boost" >&2; exit 2; }
b=$1; real=${2:-/nonexistent}; here=$(cd "$(dirname "$0")" && pwd); g=${GIT_BIN:-git}
t=$(mktemp -d "${TMPDIR:-/tmp}"/bgit-reading.XXXXXX); trap 'rm -rf "$t"' EXIT
export GIT_CEILING_DIRECTORIES=$t:$real GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_ATTR_NOSYSTEM=1 GIT_OPTIONAL_LOCKS=0 GIT_PAGER=cat LC_ALL=C.UTF-8 TERM=xterm-256color TZ=America/Chicago
export GIT_AUTHOR_NAME=a GIT_AUTHOR_EMAIL=a@example.com GIT_COMMITTER_NAME=a GIT_COMMITTER_EMAIL=a@example.com
unset COLUMNS PAGER
same=0 wrong=0 refused=0
judge() {
  if cmp -s "$t/g" "$t/b" && { [ $x = $y ] || { [ $x != 0 ] && [ $y != 0 ]; }; }; then same=$((same+1)); echo "same     $label"; return; fi
  if [ $y != 0 ] && [ $x = 0 ] && [ ! -s "$t/b" ] && ! grep -q "blood trap" "$t/be"; then refused=$((refused+1)); echo "refused  $label: $(head -1 "$t/be" | cut -c1-120)"; return; fi
  wrong=$((wrong+1)); echo "DIFFERS  $label  (exit $x and $y, $(wc -l < "$t/g" | tr -d ' ') and $(wc -l < "$t/b" | tr -d ' ') lines)"
  diff -a "$t/g" "$t/b" | grep -a '^[<>]' | awk '/^</&&!a{print;a=1} /^>/&&!c{print;c=1}' | cut -c1-160 | cat -v | sed 's/^</    git  /; s/^>/    bgit /'
  grep -a "blood trap" "$t/be" | head -1 | cut -c1-120 | sed 's/^/    /'
}
two() { label="$*"; "$g" "$@" > "$t/g" 2> "$t/ge"; x=$?; "$b" "$@" > "$t/b" 2> "$t/be"; y=$?; judge; }
term() { local c=$1; shift; label="[terminal $c wide] $*"; python3 "$here/term.py" $c "$g" "$@" > "$t/g"; x=$?; python3 "$here/term.py" $c "$b" "$@" > "$t/b"; y=$?; : > "$t/be"; judge; }
code() { local p; for p in "$g" "$b"; do PAGER='head -50' GIT_PAGER='head -50' python3 "$here/term.py" 80 "$p" "$@" > /dev/null; x=$?; echo "    $(basename "$p") $*: exit $x"; done; }
at() { export GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1"; }
new() { mkdir -p "$t/$1"; cd "$t/$1"; "$g" init -q -b main .; }
save() { "$g" add -A; "$g" commit -q --allow-empty -m "$1"; }
now=$(date +%s)



echo "# a file named from inside a folder"
new para; mkdir docs; echo a > README; echo a > docs/n; save one; echo b >> README; save two; echo b >> docs/n; save three; cd docs; two show --oneline HEAD~1 ../README; two show --oneline HEAD ../README; two diff --stat HEAD~2 ../README; two log --oneline HEAD ../README; cd ..; two show --oneline HEAD docs/../README
echo "# diff where there is no folder of files"
new src; echo a > a; mkdir d; echo b > d/b; save one; echo c >> a; save two; "$g" clone -q --bare "$t/src" "$t/bare.git"; cd "$t/bare.git"; two diff HEAD; two diff --stat; two diff --quiet; two diff HEAD~1 HEAD; cd "$t/src/.git"; two diff HEAD
echo "# many submodules"
new super; { printf 'commit refs/heads/main\ncommitter a <a@b> 1700000000 +0000\ndata 1\nx\n'; for i in $(seq 1 150); do echo "M 160000 0123456789012345678901234567890123456789 libs/m$i"; done; for k in $(seq 1 200); do printf 'commit refs/heads/main\ncommitter a <a@b> %d +0000\ndata 1\nx\nM 160000 %040d libs/m%d\n' $((1700000000 + k)) $k $((k % 150 + 1)); done; } | "$g" fast-import --quiet; "$g" read-tree HEAD; for i in $(seq 1 150); do printf '[submodule "m%d"]\n\tpath = libs/m%d\n\turl = ../m%d\n\tbranch = .\n\tfetchRecurseSubmodules = on-demand\n' $i $i $i; done > .gitmodules
for p in "$g" "$b"; do s=$(date +%s%N); "$p" log --stat --oneline > /dev/null; echo "    $(basename "$p") log --stat of 201 commits: $((($(date +%s%N) - s) / 1000000)) ms"; done; two log --stat --oneline
echo "# links in .gitattributes"
new links; printf '*.txt binary\n' > .gitattributes; ln -s to l.txt; save one; rm l.txt; ln -s other l.txt; two diff; save two; two show --format=%h; two log --oneline -Gother
echo "# .gitattributes that is gone from the folder"
new gone; printf '*.x -diff\n' > .gitattributes; echo a > f.x; save one; rm .gitattributes; echo b >> f.x; two diff -- f.x; two diff HEAD -- f.x; two log -p --format=%h
echo "# other languages and places"
cd "$t/src"; unset LC_ALL; export LANG=en_US.UTF-8; two log -1 --date=format:%c; two log -1 --date=format:%x; two log -1 --date=format:%X; two log -1 --date=format:%b
export LC_ALL=C.UTF-8
echo "# smaller"
printf '[log]\n abbrevCommit = true\n' > "$t/ab"; GIT_CONFIG_GLOBAL=$t/ab two log -1 --pretty=raw; cd "$t"; mkdir outer3; cd outer3; "$g" init -q; "$g" init -q sub; (cd sub; echo 1 > a; "$g" add a; "$g" commit -qm a; echo 2 > a; "$g" commit -qam b); "$g" -c protocol.file.allow=always submodule -q add ./sub sub 2> /dev/null; "$g" add -A; "$g" commit -qm s; (cd sub; "$g" checkout -q HEAD~1); two diff --raw
echo "# the public repositories"
[ -d "$real/libgit2" ] && cd "$real/libgit2" && two diff --stat HEAD~200 HEAD
if [ -d "$real/boost" ]; then cd "$real/boost"; for p in "$g" "$b"; do s=$(date +%s%N); timeout 200 "$p" log --stat --oneline -1000 | sha1sum | cut -c1-12 | tr '\n' ' '; echo "$(basename "$p") boost log --stat -1000: $((($(date +%s%N) - s) / 1000000)) ms"; done; fi
echo "$same same, $refused refused, $wrong differ"
