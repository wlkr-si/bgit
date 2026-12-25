#!/bin/bash
set -euo pipefail
B=$(readlink -f "$1")
T=$(mktemp -d "${PROOF_DIR:-/tmp}/fan-mend.XXXXXX")
trap 'rm -rf "$T"' EXIT
export GIT_CEILING_DIRECTORIES=$T GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 HOME=$T
git init -q "$T/a"
cd "$T/a"
test "$(git rev-parse --show-toplevel)" = "$T/a"
echo one > f
: > ../errs
python3 -I -c 'import os
while not os.path.exists("../stop"):
    try:
        os.mkdir(".git/objects/5b")
    except OSError:
        pass
    try:
        os.rmdir(".git/objects/5b")
    except OSError:
        pass' &
loop=$!
bad=0
for i in $(seq ${ROUNDS:-600}); do
  printf 'working\n' > .git/bgit.lock
  "$B" add f 2>>../errs || bad=$((bad+1))
done
touch ../stop
wait $loop
echo "$bad of ${ROUNDS:-600} commands after a killed one failed"
sed 's,/objects/[0-9a-f][0-9a-f],/objects/NN,' ../errs | sort | uniq -c | head -3
