#!/bin/bash
set -u
B=$BGIT FAILED=0
Z=$(mktemp -d "${TMPDIR:-/tmp}/flush.XXXXXX")
Z=$(cd "$Z" && pwd -P)
trap 'rm -rf "$Z"; exit $FAILED' EXIT
seed() { git init -q -b main .; echo base > f; git add f; git commit -qm base; }
cat > "$Z/spy.c" <<'C'
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
static void say(const char *what, const char *path) {
    int log = open(getenv("SPY"), O_WRONLY | O_APPEND | O_CREAT, 0644);
    if (log >= 0) { dprintf(log, "%s %s\n", what, path); close(log); }
}
static void by_fd(int fd) {
    char from[64], to[4096];
    snprintf(from, sizeof from, "/proc/self/fd/%d", fd);
    ssize_t n = readlink(from, to, sizeof to - 1);
    if (n > 0) { to[n] = 0; say("sync", to); }
}
int fsync(int fd) { by_fd(fd); return ((int (*)(int))dlsym(RTLD_NEXT, "fsync"))(fd); }
int fdatasync(int fd) { by_fd(fd); return ((int (*)(int))dlsym(RTLD_NEXT, "fdatasync"))(fd); }
int rename(const char *a, const char *b) { char line[8192]; snprintf(line, sizeof line, "%s %s", a, b); say("rename", line); return ((int (*)(const char *, const char *))dlsym(RTLD_NEXT, "rename"))(a, b); }
C
cc -shared -fPIC -o "$Z/spy.so" "$Z/spy.c" -ldl || exit 1

judge() {
  local name=$1 before=$2
  local tip moved missing= seen=0
  tip=$(git rev-parse HEAD)
  moved=$(grep -n "^rename .*refs/heads/main.lock " "$Z/log" | head -1 | cut -d: -f1)
  [ -n "$moved" ] || { echo "FAIL  $name: never saw the branch move"; FAILED=1; return; }
  head -n "$moved" "$Z/log" > "$Z/first"
  for id in $(git rev-list --objects "$before..$tip" | cut -c1-40); do
    f=".git/objects/${id:0:2}/${id:2}"
    [ -f "$f" ] || continue
    seen=$((seen + 1))
    ino=$(stat -c %i "$f")
    if ! grep -qx "$id" "$Z/flushed" 2>/dev/null && ! grep -q "^sync .*/$f$" "$Z/first"; then
      src=$(grep "^rename .*/$f$" "$Z/first" | awk '{print $2}' | tail -1)
      [ -n "$src" ] && grep -qx "sync $src" "$Z/first" || missing="$missing ${id:0:8}:file"
    fi
    grep -q "^sync .*/.git/objects/${id:0:2}$" "$Z/first" || missing="$missing ${id:0:8}:folder"
  done
  [ $seen -gt 0 ] || missing=" nothing was looked at"
  [ -z "$missing" ] && echo "ok    $name" || { echo "FAIL  $name: not flushed before the branch moved:$missing"; FAILED=1; }
}

run() {
  local name=$1 before_cmd=$2 cmd=$3
  rm -rf "$Z/r"; mkdir -p "$Z/r"; cd "$Z/r"; seed; rm -f "$Z/log"
  eval "$before_cmd"
  local before; before=$(git rev-parse HEAD)
  SPY="$Z/log" LD_PRELOAD="$Z/spy.so" $B $cmd >"$Z/out" 2>&1 || { echo "FAIL  $name: $(head -2 "$Z/out")"; FAILED=1; return; }
  judge "$name" "$before"
}
run "pieces bgit add wrote" 'echo one>a; mkdir d; echo two>d/b; SPY="$Z/log" LD_PRELOAD="$Z/spy.so" $B add -A' 'commit -qm x'
run "pieces git add wrote" 'echo one>a; mkdir d; echo two>d/b; git add -A' 'commit -qm x'
run "pieces git wrote, commit -a" 'echo one>a; git add a; echo two>a' 'commit -qam x'
run "pieces git wrote, amend" 'echo one>a; git add a' 'commit -q --amend -m x'
run "pieces git write-tree wrote" 'echo one>a; mkdir d; echo two>d/b; git add -A; git write-tree >/dev/null' 'commit -qm x'
run "a file already packed by gc is left alone" 'echo one>a; git add a; git commit -qm a; git gc -q; echo two>a; git add a' 'commit -qm x'
run "a file that became a folder" 'rm f; mkdir f; echo draft>f/new; git add -A' 'commit -qm x'
run "a folder that became a file" 'mkdir d; echo 1>d/a; git add d; git commit -qm d; rm -r d; echo now>d; git add -A' 'commit -qm x'
