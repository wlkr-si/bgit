#!/bin/bash
set -uo pipefail
B=$(realpath "$1")
W=$(mktemp -d "${PROOF_DIR:-/dev/shm}/bgit-gcpid-XXXXXX"); W=$(realpath "$W")
d=$W; while [ "$d" != / ]; do d=$(dirname "$d"); [ -e "${d%/}/.git" ] && { echo "$d is a repository"; exit 1; }; done
cd "$W"
export GIT_CEILING_DIRECTORIES=$W GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 HOME=$W GIT_AUTHOR_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_NAME=T GIT_COMMITTER_EMAIL=t@example.invalid
git init -qb main r; cd r; echo 1 > f; git add f; git commit -qm 1
mkdir -p .git/objects/12; : > .git/objects/12/34567890123456789012345678901234567890
"$B" gc > /dev/null 2>&1; echo "refused gc: rc $?"
journal=$(grep -c ' gc\.pid$' .git/bgit.lock 2>/dev/null)
echo "lines in the journal naming gc.pid afterwards: ${journal:-0}"
cd /; rm -rf "$W"
[ "${journal:-0}" = 0 ]
