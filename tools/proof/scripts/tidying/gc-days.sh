#!/bin/bash
. "$(dirname "$0")/lib.sh"
new o; for i in $(seq 400); do head -c 3000 /dev/urandom | base64 > n$i; done; git add .; git commit -qm many
echo "## 1. a git fetch stopped by Ctrl-C, then bgit gc"
new a; git remote add origin "ssh://nowhere$W/o"
for sig in INT KILL; do
  FAULT_ARG=index-pack FAULT_AT=6 FAULT_HOW=run FAULT_CMD="kill -$sig \$PPID; sleep .2" PROG=git F git fetch -q origin 2>&1 | head -1; echo "  after SIG$sig: $(ls .git/objects/pack | grep tmp)"
  try "$B" gc; try git gc -q; rm -f .git/objects/pack/tmp*
done
echo "## 2. a leftover tmp_pack two hours old, and one dated in the future"
new a; echo x > .git/objects/pack/tmp_pack_abcdef; touch -d '2 hours ago' .git/objects/pack/tmp_pack_abcdef; try "$B" gc; ls .git/objects/pack | grep tmp
echo 4 > f; git commit -qam 4; touch -d '3 years' .git/objects/pack/tmp_pack_abcdef; try "$B" gc; try git gc -q; packs
echo "## 3. bgit gc killed with SIGKILL at every step, then only git"
new a; cp -r "$W/a" "$W/a0"; rm -f ../log; FAULT_AT=0 FAULT_LOG=$W/log F "$B" gc -q; last=$(tail -1 ../log | cut -d' ' -f1); m=0; g=0; c=0
for sig in KILL INT; do m=0; g=0; keep=0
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
echo "## 4. an empty loose file nothing points at (a power cut leaves these with git)"
new a; mkdir -p .git/objects/12; : > .git/objects/12/34567890123456789012345678901234567890; chmod 444 .git/objects/12/*; try "$B" gc; try git gc -q; try git fsck; try git gc -q --prune=now; ls .git/objects/12 2>/dev/null
echo "## 5. a pack with one damaged piece nothing points at"
new a; head -c 4000 /dev/urandom > ../r; h=$(git hash-object -w ../r); git repack -adq; echo $h | git pack-objects -q .git/objects/pack/pack >/dev/null; git prune-packed; p=$(ls -t .git/objects/pack/*.pack | head -1)
for q in .git/objects/pack/*.idx; do git show-index < $q | grep -q $h && p=${q%.idx}.pack; done
python3 - $p <<'E'
import sys,os
p=sys.argv[1]; os.chmod(p,0o644); d=bytearray(open(p,'rb').read()); d[2000]^=0x55; open(p,'wb').write(d)
E
N=2 try git fsck; try "$B" gc; try git gc -q
echo "## 6. after bgit gc, every git tidying, twice over"
new a; for i in $(seq 30); do echo $i > h$i; git add .; git commit -qm h$i; done; "$B" gc -q
for cmd in "maintenance run" "maintenance run --task=gc" "maintenance run --task=commit-graph" "maintenance run --task=incremental-repack" "maintenance run --task=loose-objects" "maintenance run --task=geometric-repack" "maintenance run --task=pack-refs" "maintenance run --task=reflog-expire" "maintenance run --auto" "gc" "gc --aggressive" "gc --cruft" "repack -adb" "repack -d --geometric=2 --write-midx" "repack -Ad" "multi-pack-index write --bitmap" "multi-pack-index write --incremental" "multi-pack-index verify" "multi-pack-index expire" "multi-pack-index repack" "commit-graph write --reachable --changed-paths --split" "commit-graph verify" "prune" "pack-refs --all" "fsck --full --strict"; do
  for turn in 1 2; do
  echo "$cmd $turn" > k; git add k; git commit -qm k; want=$(git rev-list --objects --all --reflog | sort | sha1sum)
  git $cmd >../o1 2>&1; r1=$?; "$B" gc -q >../o2 2>&1; r2=$?; git $cmd >../o3 2>&1; r3=$?; git fsck --full --strict >../o4 2>&1; r4=$?; git commit-graph verify >../o5 2>&1; r5=$?
  [ "$want" = "$(git rev-list --objects --all --reflog | sort | sha1sum)" ] || echo "  LOST after $cmd"
  [ "$r1$r2$r3$r4$r5" = 00000 ] || echo "  git $cmd: before $r1, bgit gc $r2 $(head -1 ../o2), after $r3 $(head -1 ../o3), fsck $r4 $(head -1 ../o4), graph $r5 $(head -1 ../o5)"
  done
done; echo "  done"
