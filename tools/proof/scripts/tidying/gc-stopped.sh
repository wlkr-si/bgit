#!/bin/bash
. "$(dirname "$0")/lib.sh"
echo "## 3. bgit gc killed with SIGKILL at every step, then only git"
new a; cp -r "$W/a" "$W/a0"; rm -f ../log; FAULT_AT=0 FAULT_LOG=$W/log F "$B" gc -q; last=$(tail -1 ../log | cut -d' ' -f1); m=0; g=0; c=0
for sig in KILL TERM; do m=0; g=0; keep=0
for k in $(seq 1 $last); do
  rm -rf "$W/a"; cp -r "$W/a0" "$W/a"; cd "$W/a"
  FAULT_AT=$k FAULT_HOW=run FAULT_CMD="kill -$sig \$PPID; sleep .4" F "$B" gc -q >/dev/null 2>&1
  ls .git/objects/pack | grep -q keep && keep=$((keep+1))
  echo n > n; git add n; git commit -qm n
  git maintenance run --task=loose-objects --task=incremental-repack 2>../err; r=$?; if [ -e .git/objects/maintenance.lock ]; then m=$((m+1)); mm="rc $r, says '$(head -1 ../err)'"; fi
  git gc -q 2>../err2 || { g=$((g+1)); gg=$(head -1 ../err2); }
done
echo "  SIG$sig: $last steps; maintenance.lock left and git maintenance does nothing after $m (${mm:-}); git gc failed after $g (${gg:-}); .keep left after $keep"
done
