#!/bin/bash
set -euo pipefail
B=$(readlink -f "$1")
T=$(mktemp -d "${PROOF_DIR:-/dev/shm}/sample.XXXXXX")
trap 'rm -rf "$T"' EXIT
export GIT_CEILING_DIRECTORIES=$T GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 HOME=$T
git init -q "$T/a"
cd "$T/a"
test "$(git rev-parse --show-toplevel)" = "$T/a"
git config gc.auto 0
git config maintenance.auto false
for i in $(seq 400); do echo p$i | git hash-object -w --stdin | git pack-objects -q .git/objects/pack/pack >/dev/null; done
git prune-packed
mkdir m
for i in $(seq 20000); do echo n$i > m/$i; done
cp -a . ../b
cd ../b
calls="openat getdents64 statx newfstatat access utimensat"
args=()
n=0
for c in $calls; do n=$((n+1)); args+=(-ex "catch syscall $c" -ex "ignore $n 1000000000"); done
timeout 900 gdb -batch -nx "${args[@]}" -ex run -ex 'info breakpoints' --args "$B" add . > ../counts 2>&1
echo "system calls in this add (each is counted entering and leaving):"
n=0
for c in $calls; do n=$((n+1)); echo "  $c $(awk -v n=$n '$1==n {f=1} f && /already hit/ {print $4; exit}' ../counts)"; done
