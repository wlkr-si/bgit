#!/bin/bash
set -uo pipefail
B=$(realpath "$1"); C=$(cd "$(dirname "$0")" && pwd)
W=$(mktemp -d "${PROOF_DIR:-/dev/shm}/proof-XXXXXX"); cd "$W"
git rev-parse --git-dir >/dev/null 2>&1 && exit 9
export GIT_CEILING_DIRECTORIES=$W GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 HOME=$W GIT_AUTHOR_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_NAME=T GIT_COMMITTER_EMAIL=t@example.invalid
new() { rm -rf "$W/$1"; git init -qb main "$W/$1"; cd "$W/$1"; git config gc.auto 0; git config maintenance.auto false; for i in 1 2 3; do seq $((i*50)) > f; echo $i > g$i; git add .; git commit -qm $i; done; }
try() { echo "  \$ $(echo "$*" | sed "s,$B,bgit,")"; "$@" 2>&1 | head -${N:-4} | cut -c1-200 | sed 's/^/    /'; echo "    rc ${PIPESTATUS[0]}"; }
flip() { python3 - "$1" "$2" <<'E'
import sys,os
p,at=sys.argv[1],int(sys.argv[2]); os.chmod(p,0o644); d=bytearray(open(p,'rb').read()); d[at]^=0x55; open(p,'wb').write(d)
E
}
where() { git show-index < "$1" | awk -v h="$2" '$2==h{print $1}'; }


gcc -w -shared -fPIC -o "$W/f.so" "$C/../../faults/fault.c" -ldl
echo "## a push of 200 files to bgit serve, while git repack -a -d runs on the server's copy"
new a; for i in $(seq 200); do echo n$i > n$i; done; git add .; git commit -qm many
port=$((20000 + RANDOM % 20000))
for turn in 0 1; do
  rm -rf ../srv; mkdir ../srv; k=0; [ $turn = 1 ] && k=$(grep -m1 'create.*refs/heads/main.lock\|link.*refs/heads/main.lock' ../log | cut -d' ' -f1) && echo "at step $k"; [ $turn = 0 ] || [ -n "$k" ] || echo 'FAIL no step of the server locks the branch'
  FAULT_PROG=bgit FAULT_ARG=serve FAULT_AT=$k FAULT_HOW=run FAULT_LOG=$W/log$( [ $turn = 1 ] && echo 2 ) FAULT_CMD="git -C $W/srv/r.git repack -adq" LD_PRELOAD=$W/f.so "$B" serve --root "$W/srv" --listen 127.0.0.1:$port > ../out 2>&1 & s=$!
  sleep 1; git push -q http://127.0.0.1:$port/r.git main 2>&1 | tail -3; r=${PIPESTATUS[0]}; echo "push rc $r"; [ $r = 0 ] || echo 'FAIL the push'; sleep .3; kill $s; wait $s 2>/dev/null
  git -C ../srv/r.git log --oneline | head -2; git -C ../srv/r.git fsck --full 2>&1 | head -3; [ "$(git -C ../srv/r.git log -1 --format=%s main)" = many ] && git -C ../srv/r.git fsck --full >/dev/null 2>&1 || echo 'FAIL the server does not hold what was pushed'; port=$((port+1))
done
cat ../out | head -5
cd /; rm -rf "$W"
