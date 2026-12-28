set -uo pipefail
B=$(realpath "$1"); HERE=$(cd "$(dirname "$0")" && pwd)
W=$(mktemp -d "${PROOF_DIR:-/dev/shm}/proof-XXXXXX"); cd "$W"
git rev-parse --git-dir >/dev/null 2>&1 && { echo "a repository is above the work folder"; exit 9; }
trap 'chmod -R u+w "$W" 2>/dev/null; cd /; rm -rf "$W"' EXIT
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY
export GIT_CEILING_DIRECTORIES=$W GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 HOME=$W LC_ALL=C GIT_AUTHOR_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_NAME=T GIT_COMMITTER_EMAIL=t@example.invalid
gcc -w -shared -fPIC -o "$W/f.so" "$HERE/../../faults/fault.c" -ldl
new() { rm -rf "$W/$1"; git init -qb main "$W/$1"; cd "$W/$1"; git config gc.auto 0; git config maintenance.auto false; for i in 1 2 3; do seq $((i*50)) > f; echo $i > g$i; git add .; git commit -qm $i; done; }
try() { echo "  \$ $(echo "$*" | sed "s,$B,bgit,;s,$W/,,g")"; "$@" 2>&1 | head -${N:-4} | sed "s,$W/,,g" | cut -c1-260 | sed 's/^/    /'; rc=${PIPESTATUS[0]}; echo "    rc $rc"; }
must() { [ "$rc" = "$1" ] || echo "FAIL rc $rc where $1 is right"; }
F() { FAULT_PROG=${PROG:-bgit} LD_PRELOAD=$W/f.so "$@"; }
packs() { ls .git/objects/pack | sed 's/pack-\(......\)[0-9a-f]*/\1/' | tr '\n' ' '; echo; }
printf '#!/bin/sh\nfor a; do l=$a; done\nunset LD_PRELOAD\nexec sh -c "$l"\n' > "$W/ssh"; chmod +x "$W/ssh"
export GIT_SSH_COMMAND=$W/ssh GIT_SSH_VARIANT=ssh
