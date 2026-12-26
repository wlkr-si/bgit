#!/bin/bash
set -uo pipefail
B=$(realpath "$1")
W=$(mktemp -d "${PROOF_DIR:-/dev/shm}/bgit-unsaid-XXXXXX"); W=$(realpath "$W")
d=$W; while [ "$d" != / ]; do d=$(dirname "$d"); [ -e "${d%/}/.git" ] && { echo "$d is a repository"; exit 1; }; done
cd "$W"
export GIT_CEILING_DIRECTORIES=$W GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 HOME=$W GIT_AUTHOR_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_NAME=T GIT_COMMITTER_EMAIL=t@example.invalid
cat > shim.c <<'E'
#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <stdlib.h>
#include <string.h>
#include <stdio.h>
#include <unistd.h>
int close(int fd) {
    static int (*real)(int);
    if (!real) real = dlsym(RTLD_NEXT, "close");
    char link[64], to[4096];
    snprintf(link, sizeof link, "/proc/self/fd/%d", fd);
    ssize_t n = readlink(link, to, sizeof to - 1);
    const char *want = getenv("FAIL_CLOSE");
    if (n > 0 && want) {
        to[n] = 0;
        if (strstr(to, want)) { real(fd); errno = EDQUOT; return -1; }
    }
    return real(fd);
}
E
gcc -w -shared -fPIC -o shim.so shim.c -ldl
bad=0
say() { if eval "$1"; then echo "ok    $2"; else echo "WRONG $2"; bad=$((bad + 1)); fi; }
git init -qb main o; cd o; echo one > f; git add f; git commit -qm 1; git branch other; echo two > f; git commit -qam 2; cd ..
git clone -q o a; cd a
git switch -q other 2>/dev/null || git switch -qc other origin/other; git switch -q main
LD_PRELOAD=$W/shim.so FAIL_CLOSE=bgit-desk "$B" switch other > ../say 2>&1; rc=$?
echo "      files: $(ls) holds: $(cat f)"
say '[ $rc != 0 ]' "switch when closing the written file reports an error: exit $rc $(head -1 ../say | cut -c1-120)"
rm -f .git/index.lock
git checkout -qf main
cd ../o; echo three > f; git commit -qam 3; cd ../a
rm -f .git/FETCH_HEAD; mkdir .git/FETCH_HEAD
"$B" fetch > ../say 2>&1; rc=$?
say '[ $rc != 0 ]' "fetch when FETCH_HEAD cannot be written: exit $rc $(head -1 ../say | cut -c1-120)"
rmdir .git/FETCH_HEAD
"$B" fetch > ../say 2>&1; rc=$?
say '[ $rc = 0 ] && grep -q "$(git -C ../o rev-parse HEAD)" .git/FETCH_HEAD' "and the next fetch writes it: exit $rc"
cd /; rm -rf "$W"
[ $bad = 0 ]
