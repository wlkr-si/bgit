#!/bin/bash
[ "${2:-}" = inside ] || exec unshare -Urm bash "$0" "$(realpath "$1")" inside
mkdir -p /dev/shm/orphan-packs; mount -t tmpfs -o size=400m none /dev/shm/orphan-packs; export PROOF_DIR=/dev/shm/orphan-packs
. "$(dirname "$0")/lib.sh"
left() { for p in .git/objects/pack/*.pack; do [ -e "$p" ] && { [ -e "${p%.pack}.idx" ] || echo "$p"; }; done | wc -l; }
echo "## a fetch on a disk that fills between the pack and its index (no fault put in: a real full disk)"
new o; mkdir many; for i in $(seq 9000); do echo $i > many/$i; done; git add .; git commit -qm many; git repack -adq; size=$(du -k .git/objects/pack/*.pack | cut -f1); echo "  the pack is $size KB, its index $(du -k .git/objects/pack/*.idx | cut -f1) KB"
for tool in git bgit; do P=$B; [ $tool = git ] && P=git
  new a; git remote add origin "ssh://nowhere$W/o"
  fill() { rm -f $W/fill; have=$(df --output=avail -k $W | tail -1); head -c $(( (have - $1) * 1024 )) /dev/zero > $W/fill; }
  for turn in 1 2 3 4; do fill $((size + 120)); $P fetch -q origin 2>&1 | tail -1 | sed "s,$W/,,g" | cut -c1-150; echo "  $tool try $turn: packs with no index $(left), $(du -sk .git/objects/pack | cut -f1) KB in the pack folder, tmp files $(ls .git/objects/pack | grep -c tmp)"; done
  rm -f $W/fill; echo z > z; $P add z; [ $tool = bgit ] && "$B" gc; git gc -q; git gc -q --prune=now
  [ $tool = git ] || { [ "$(left)" = 0 ] && [ "$(ls .git/objects/pack | grep -c tmp)" = 0 ] && [ "$(git ls-files z)" = z ] && $P fetch -q origin && git fsck --full --connectivity-only >/dev/null 2>&1 && git cat-file -e origin/main:many/9000; } || echo "FAIL bgit fetch on a full disk"
  echo "  $tool, after room was made, bgit gc and git gc --prune=now: packs with no index $(left), $(du -sk .git/objects/pack | cut -f1) KB, tmp files $(ls .git/objects/pack | grep -c tmp)"; git count-objects -v | grep garbage | tr '\n' ' '; echo
done

echo "## bgit gc, stopped by a full disk or by kill -9 just after its pack is named, three times over, then a good bgit gc and git gc --prune=now"
for how in full kill; do
new a; mkdir many; for i in $(seq 3000); do echo $i > many/$i; done; git add .; git commit -qm many
cp -r . $W/c; (cd $W/c; FAULT_AT=0 FAULT_LOG=$W/log F "$B" gc -q); rm -rf $W/c; k=$(grep -m1 'create.*tmp_\(rev\|idx\)_' $W/log | cut -d' ' -f1); [ -n "$k" ] || echo "FAIL no step of gc makes a draft"
for turn in 1 2 3; do FAULT_AT=$k FAULT_HOW=$how F "$B" gc 2>&1 | tail -1 | sed "s,$W/,,g" | cut -c1-150; echo "  try $turn: packs with no index $(left), $(du -sk .git/objects/pack | cut -f1) KB"; done
"$B" gc || echo "FAIL gc once there is room"; git gc -q --prune=now; { [ "$(left)" = 0 ] && git fsck --full >/dev/null 2>&1; } || echo "FAIL after gc"; echo "  after: packs with no index $(left), $(du -sk .git/objects/pack | cut -f1) KB"
done
