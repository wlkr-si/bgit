#!/bin/bash
. "$(dirname "$0")/lib.sh"; both=${2:-}
cc -shared -fPIC -o $Z/slow.so $HERE/slow-pack.c -ldl; cc -shared -fPIC -o $Z/no.so $HERE/noflock.c
far=$Z/no.so; near="$Z/slow.so $Z/no.so"; [ -z "$both" ] || { far=; near=$Z/slow.so; }
start() { mkdir $Z/$1; cd $Z/$1; seed; git config gc.auto 0; }
tellme() { [ "$rc" = 0 ] && [ "$other" = 0 ] && git fsck >/dev/null 2>&1 && [ "$1" = "$2" ] || echo "FAIL rc $rc, the other side $other, '$2' instead of '$1'"; echo "  packs: $(ls .git/objects/pack 2>/dev/null | sed 's/pack-[0-9a-f]*/pack/' | tr '\n' ' ')"; echo "  git fsck: $(git fsck 2>&1 | grep -v -e dangling -e notice | sed 's/[0-9a-f]\{40\}/X/g' | sort | uniq -c | head -4 | tr '\n' ';')"; }
side() { if [ -n "$both" ]; then LD_PRELOAD=$near "$@"; else unshare -Urm sh -c 'mkdir -p "$0"; mount --bind "$PWD" "$0"; cd "$0"; export LD_PRELOAD="$1"; shift; exec "$@"' $Z/work "$near" "$@"; fi; }
echo "== add and commit"; start a; for i in $(seq 200); do echo "work $i" > w$i; done
side $B add . & p=$!; sleep 1.2; LD_PRELOAD=$far $B branch other; other=$?; git rev-parse -q --verify other >/dev/null || other=none; echo "  other side: bgit branch rc $other"; wait $p; rc=$?; echo "  bgit add rc $rc"; $B commit -qm work | head -3; echo "  bgit commit rc ${PIPESTATUS[0]}, log: $(git log --format=%s | tr '\n' ' ')"; tellme work "$(git log -1 --format=%s 2>&1)"; echo "  after a fresh checkout of w1: $(rm w1; git checkout -- w1 2>&1 | head -1 | cut -c1-80)"
echo "== commit of 200 folders, staged before"; start c; for i in $(seq 200); do mkdir d$i; echo "work $i" > d$i/w; done; $B add .
side $B commit -qm work & p=$!; sleep 1.2; LD_PRELOAD=$far $B branch other; other=$?; git rev-parse -q --verify other >/dev/null || other=none; echo "  other side: bgit branch rc $other"; wait $p; rc=$?; echo "  bgit commit rc $rc, HEAD: $(git log --format=%s 2>&1 | head -2 | tr '\n' ' ' | cut -c1-90)"; tellme work "$(git log -1 --format=%s 2>&1)"
echo "== fetch"; start b; git init -q --bare -b main ../far; git remote add origin "ssh://x$Z/far"; git push -q -u origin main; git clone -q ../far ../o 2>/dev/null; (cd ../o; for i in $(seq 200); do echo "theirs $i" > t$i; done; git add .; git commit -qm theirs; git push -q)
side $B fetch -q & p=$!; sleep 1.2; LD_PRELOAD=$far $B branch other; other=$?; git rev-parse -q --verify other >/dev/null || other=none; echo "  other side: bgit branch rc $other"; wait $p; rc=$?; echo "  bgit fetch rc $rc"; echo "  origin/main: $(git log -1 --format=%s origin/main 2>&1 | head -1 | cut -c1-90)"; tellme theirs "$(git log -1 --format=%s origin/main 2>&1)"
