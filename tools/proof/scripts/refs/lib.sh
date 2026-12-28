#!/bin/bash
export LC_ALL=C TZ=UTC
B=${B:-${1:?usage: $0 /path/to/bgit}}
B=$(cd "$(dirname "$B")" && pwd -P)/$(basename "$B")
export B
Z=$(mktemp -d "${TMPDIR:-/tmp}/bgit-refs.XXXXXX")
Z=$(cd "$Z" && pwd -P)
export Z HOME=$Z GIT_CEILING_DIRECTORIES=$Z GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
if env -u GIT_CEILING_DIRECTORIES -u GIT_DIR git -C "$Z" rev-parse -q --git-dir >/dev/null 2>&1; then echo "refusing to run: $Z is inside a Git repository; set TMPDIR to a folder that is in none" >&2; rm -rf "$Z"; exit 2; fi
export GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid
export GIT_AUTHOR_DATE="1700000000 +0000" GIT_COMMITTER_DATE="1700000000 +0000"
unset GIT_EDITOR GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_CONFIG_COUNT GIT_CONFIG_PARAMETERS
printf '#!/bin/sh\nwhile [ $# -gt 1 ]; do shift; done\nexec sh -c "$1"\n' > "$Z/ssh"
chmod +x "$Z/ssh"
export GIT_SSH_COMMAND="$Z/ssh"
FAILED=0
trap 'rc=$?; rm -rf "$Z"; [ $FAILED = 0 ] && [ $rc = 0 ] || exit 1' EXIT

seed() { git init -q -b main . && [ "$(git rev-parse --show-toplevel)" = "$(pwd -P)" ] || { echo "wrong repository at $(pwd)" >&2; exit 2; }; echo base > f; git add f; git commit -qm base; }
hook() { mkdir -p .git/hooks; printf '#!/bin/sh\n%s\n' "$2" > .git/hooks/$1; chmod +x .git/hooks/$1; }
export -f seed hook

