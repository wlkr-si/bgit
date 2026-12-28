#!/bin/bash
set -uo pipefail
[ $# -ge 1 ] || { echo "usage: proofs.sh BGIT FOLDER, FOLDER may hold public clones named jq django curl git redis linux" >&2; exit 2; }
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
code() { label="exit code of $*"; PAGER='head -50' GIT_PAGER='head -50' python3 "$here/term.py" 80 "$g" "$@" > /dev/null; x=$?; PAGER='head -50' GIT_PAGER='head -50' python3 "$here/term.py" 80 "$b" "$@" > /dev/null; y=$?; if [ $x = $y ] || { [ $x -gt 1 ] && [ $y -gt 1 ]; }; then same=$((same+1)); echo "same     $label: $x"; else wrong=$((wrong+1)); echo "DIFFERS  $label: $x and $y"; fi; }
at() { export GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1"; }
new() { mkdir -p "$t/$1"; cd "$t/$1"; "$g" init -q -b main .; }
save() { "$g" add -A; "$g" commit -q --allow-empty -m "$1"; }
now=$(date +%s)

echo "# a path of . and .."
new dot; at "1700000000 +0000"; echo 1 > a; mkdir d; echo 1 > d/x; save one; "$g" switch -q -c side; at "1700000100 +0000"; echo 2 > a; save two; "$g" switch -q main; at "1700000200 +0000"; "$g" merge -q --no-ff -m merge side; at "1700000300 +0000"; save empty; at "1700000400 +0000"; echo 3 > d/x; save three
two log --oneline .; two log --oneline -- .; two rev-list --count HEAD -- .; two log --oneline -- . d; two diff --name-only HEAD~4 -- . d; two show --oneline HEAD~1 -- .
cd d; two log --oneline ..; two log --oneline -- ..; two show HEAD:./; two show HEAD:.; cd ..
echo "# placeholders printed as they stand"
two log -1 --format=%f; two log -1 --format=%m; two log -1 '--format=%C(red'; two log -1 --format=%xZZ; two log -2 --format=tformat:; term 80 log -1 '--format=%C(auto)%D'
echo "# merges with -m"
two log --oneline -m --stat; two show -m HEAD~2
echo "# options that mean something else to git log"
two log --count; two log --oneline --reverse -1 --diff-filter=A -- a; two log --oneline --reverse --reverse;  two log --oneline ""; two rev-list d; two diff --cached HEAD~1..HEAD
two show HEAD d/x; two show HEAD nothere
echo "# dates"
new when; at "$now +0000"; save top
"$g" checkout -q --orphan flat; { for s in $( { seq -f %.0f 1593561600 600 1593648000; seq -f %.0f $((now - 344700)) 1800 $now; } ); do printf 'commit refs/heads/flat\ncommitter a <a@b> %d +0000\ndata 1\nx\n' $s; done; } | "$g" fast-import --quiet --force
for d in today "2020-07-01 12:00" "2020-07-01 10pm" "2020-07-01 noon" "2020-07-01T12:00:00+05:30" "2020-07-01 12:00:00 EST" "yesterday noon" "3 days ago" "a week ago" "an hour ago"; do [ "$(uname)" = Darwin ] && case $d in today|*noon) continue;; esac; two rev-list --count "--since=$d" flat; done
echo "# --stat on a terminal without a pager, and narrow"
new stat; seq 1 400 > numbers.txt; echo a > a-file-with-a-rather-long-name-in-a-place.txt; save one; seq 1 3 700 > numbers.txt; echo b > a-file-with-a-rather-long-name-in-a-place.txt; save two
term 120 show --stat; term 50 show --stat; term 80 show --stat; seq 1 3000 > numbers.txt; save three; two show --stat=20; COLUMNS=20 two diff --stat HEAD~1; COLUMNS=0 two diff --stat HEAD~1; (export GIT_PAGER='head -50'; term 0 show --stat)
echo "# exit codes on a terminal, when a pager is in use"
code diff --quiet HEAD~1; code diff --exit-code HEAD~1; code show nothere; code log --graph
echo "# pager settings"
printf '[pager]\n log = cat >/dev/null; echo PAGED\n[color]\n pager = false\n' > "$t/pager"; unset GIT_PAGER; GIT_CONFIG_GLOBAL=$t/pager term 80 log -1 --oneline; GIT_CONFIG_GLOBAL=$t/pager PAGER='sed -n 1,50p' term 80 show --oneline; export GIT_PAGER=cat
echo "# merges of many parents"
new many; { printf 'commit refs/heads/main\ncommitter a <a@b> 1700000000 +0000\ndata 1\nr\nM 100644 inline f\ndata 2\n1\n\n'; for i in $(seq 1 70); do printf 'commit refs/heads/o%d\nmark :%d\ncommitter a <a@b> 1700000%d +0000\ndata 1\na\nfrom refs/heads/main\nM 100644 inline f\ndata 4\n%03d\n\n' $i $i $((100 + i)) $i; done; printf 'commit refs/heads/main\ncommitter a <a@b> 1700000900 +0000\ndata 1\nm\n'; for i in $(seq 1 70); do echo "merge :$i"; done; printf 'M 100644 inline f\ndata 4\nall\n\n'; } | "$g" fast-import --quiet; two show main; two log -1 --cc main
echo "# blame"
new blame; seq 1 9 > f; seq 1 3 > 'naïve.txt'; echo x > swap; at "1700000000 +0000"; save one; at "1700000050 +0000"; rm swap; ln -s f swap; save swap; "$g" switch -q -c other; at "1700000100 +0000"; printf '1\n2\nthree\n4\n5\n6\n7\n8\n9\n' > f; save other; "$g" switch -q main; at "1700000200 +0000"; printf '1\n2\n3\n4\n5\n6\n7\n8\nnine\n' > f; save mine
two blame -p 'naïve.txt'; two blame -p swap; two blame -L 5,3 f
two diff main other main~1; "$g" merge --no-commit other > /dev/null 2>&1; two blame f; "$g" merge --abort
printf 'commit refs/heads/latin\ncommitter a <a@b> 1700000300 +0000\ndata 7\nSt\351ph\n\nM 100644 inline l\ndata 2\nl\n\n' | "$g" fast-import --quiet; two blame -p latin -- l; echo l > l; "$g" add l; printf '' | "$g" commit -q --allow-empty-message --allow-empty -F -; echo m > l; "$g" add l; printf '' | "$g" commit -q --allow-empty-message -F -; two blame -p l
echo "# renames among more than a hundred files with the same bytes"
new same; mkdir o; for i in $(seq 1 102); do : > o/f$i; done; save one; "$g" rm -rqf o; mkdir n; : > n/f1; : > n/zz; : > n/f99; save two; two diff --name-status HEAD~1 HEAD
echo "# a submodule that moved and is not staged"
new outer; "$g" init -q -b main sub; (cd sub; echo 1 > a; "$g" add a; "$g" commit -qm a; echo 2 > a; "$g" commit -qam b); "$g" -c protocol.file.allow=always submodule -q add ./sub sub 2> /dev/null; "$g" add -A; "$g" commit -qm s; (cd sub; "$g" checkout -q HEAD~1); two diff
echo "# smaller"
new small; echo a > a; at "1700000000 +0000"; "$g" add a; printf 'tab\there\n' | "$g" commit -q -F -; "$g" tag t; two log --format=short; printf '[log]\n decorate = full\n' > "$t/dec"; GIT_CONFIG_GLOBAL=$t/dec two rev-list '--format=%h%d' HEAD
printf 'x\n' > 漢字の長い名前.txt; echo y >> a; save cjk; printf '[core]\n quotePath = false\n' > "$t/q"; GIT_CONFIG_GLOBAL=$t/q two show --stat --format=%h; GIT_DIFF_OPTS=-u0 two show --format=%h; GIT_NOTES_REF=refs/notes/x two log -1
rm a; echo t > a; echo '-- . ' > /dev/null; two log --oneline -- '/*'
echo "# the public repositories"
[ -d "$real/jq" ] && cd "$real/jq" && two log --oneline .
[ -d "$real/django" ] && cd "$real/django" && two diff --name-status origin/stable/6.0.x 1.8.7
[ -d "$real/curl" ] && cd "$real/curl" && two blame --porcelain -L1,30 lib/vtls/openssl.c
[ -d "$real/git" ] && cd "$real/git" && { two blame --porcelain commit-graph.c; two show --abbrev=12 d6f672ee67; }
[ -d "$real/redis" ] && cd "$real/redis" && two show -m ebd3a0e1f
[ -d "$real/linux" ] && cd "$real/linux" && two show 2cde51fbd0f3
echo "$same same, $refused refused, $wrong differ"
[ -d "$real" ] || [ $refused -le 16 ] || echo "FAIL $refused refused where 16 are known"
