#!/bin/bash
set -uo pipefail
B=$(realpath "$1")
W=$(mktemp -d "${PROOF_DIR:-/dev/shm}/bgit-gcpid-XXXXXX"); W=$(realpath "$W")
d=$W; while [ "$d" != / ]; do d=$(dirname "$d"); [ -e "${d%/}/.git" ] && { echo "$d is a repository"; exit 1; }; done
cd "$W"
export GIT_CEILING_DIRECTORIES=$W GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 HOME=$W GIT_AUTHOR_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_NAME=T GIT_COMMITTER_EMAIL=t@example.invalid
git init -qb main r; cd r; echo 1 > f; git add f; git commit -qm 1
mkdir -p .git/objects/12; : > .git/objects/12/34567890123456789012345678901234567890
said=$("$B" gc 2>&1 >/dev/null); rc=$?; echo "refused gc: rc $rc, $said"
left=$(find .git -name 'gc.pid*' -o -name '*.lock' -o -name '*.keep')
echo "left behind: ${left:-nothing}"
cd /; rm -rf "$W"
[ -z "$left" ] && [ $rc != 0 ] && [[ $said == bgit:* ]]
