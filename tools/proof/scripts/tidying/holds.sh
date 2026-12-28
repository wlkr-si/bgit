#!/bin/bash
. "$(dirname "$0")/lib.sh"
echo "## 1. what the editor of commit -a inherits"
new a; mkdir m; for i in $(seq 150); do echo $i > m/$i; done; git add .; git commit -qm m; for i in $(seq 150); do echo b$i > m/$i; done
GIT_EDITOR='ls -l /proc/self/fd | grep -c objects; ls .git/objects/pack | grep keep; echo x >' "$B" commit -aq; rc=$?; echo "rc $rc"; must 0; packs; ls .git/objects/pack | grep -q keep && echo "FAIL commit -a left a .keep"; [ "$(git show HEAD:m/7)" = b7 ] || echo "FAIL commit -a saved nothing"
echo "## 2. SIGINT, SIGTERM and SIGKILL during a fetch, at every step from the .keep to the end, then only git is used"
new o; for i in $(seq 200); do echo $i > n$i; done; git add .; git commit -qm many
for tool in bgit git; do
  new a; git remote add origin "ssh://nowhere$W/o"; cp -r "$W/a" "$W/a0"
  P=$B; [ $tool = git ] && P=git
  rm -f ../log; FAULT_AT=0 FAULT_ARG=fetch FAULT_LOG=$W/log PROG=$tool F $P fetch -q origin
  first=$(grep -m1 '\.keep' ../log | cut -d' ' -f1); last=$(tail -1 ../log | cut -d' ' -f1); echo " $tool: .keep at step $first of $last"; [ -n "$first" ] || { echo "FAIL $tool fetch makes no .keep"; continue; }
  for sig in INT TERM KILL; do
    left=0; stuck=0; runs=0
    for k in $(seq $((first+1)) $last); do
      rm -rf "$W/a"; cp -r "$W/a0" "$W/a"; cd "$W/a"; runs=$((runs+1))
      FAULT_AT=$k FAULT_ARG=fetch FAULT_HOW=run FAULT_CMD="kill -$sig \$PPID; sleep .3" PROG=$tool F $P fetch -q origin >/dev/null 2>&1
      ls .git/objects/pack/*.keep >/dev/null 2>&1 && left=$((left+1))
      git repack -adq 2>/dev/null; git gc -q --prune=now 2>/dev/null
      if ls .git/objects/pack/*.keep >/dev/null 2>&1; then stuck=$((stuck+1)); example=$(cat .git/objects/pack/*.keep); fi
    done
    echo " $tool SIG$sig: $runs runs, .keep left after $left, still there after git repack -ad and git gc in $stuck, says: ${example:-}"
    [ $tool = git ] || [ $sig = KILL ] || [ $left = 0 ] || echo "FAIL $tool leaves a .keep after SIG$sig"; [ $runs -gt 0 ] || echo "FAIL no runs"
    example=
  done
  rm -rf "$W/a0"
done
