#!/bin/bash
set -euo pipefail
B=$(readlink -f "$1")
T=$(mktemp -d "${PROOF_DIR:-/tmp}/fan-gone.XXXXXX")
trap 'rm -rf "$T"' EXIT
export GIT_CEILING_DIRECTORIES=$T GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 HOME=$T
export GIT_AUTHOR_NAME=a GIT_AUTHOR_EMAIL=a@b GIT_COMMITTER_NAME=a GIT_COMMITTER_EMAIL=a@b
git init -q "$T/a"
cd "$T/a"
test "$(git rev-parse --show-toplevel)" = "$T/a"
: > ../errs
( while [ ! -e ../stop ]; do rmdir .git/objects/?? 2>/dev/null || true; done ) &
loop=$!
bad=0
for i in $(seq ${ROUNDS:-600}); do
  rm -rf .git/index .git/objects/?? 2>/dev/null || true
  for n in $(seq 90); do echo "$i $n" > f$n; done
  "$B" add . 2>>../errs || bad=$((bad+1))
done
touch ../stop
wait $loop
echo "$bad of ${ROUNDS:-600} adds failed"
sed 's/bgit_[0-9_]*/bgit_N/g;s,/objects/[0-9a-f][0-9a-f]/,/objects/NN/,' ../errs | sort | uniq -c | head -3
git fsck --full 2>&1 | { grep -v ^notice || true; } | head -3
[ $bad -le $((${ROUNDS:-600} / 100)) ] || echo "FAIL $bad adds failed; more than one in a hundred is too many, and git fails in two or three"
[ "$(git ls-files | wc -l)" -ge 90 ] || echo "FAIL nothing was added"
