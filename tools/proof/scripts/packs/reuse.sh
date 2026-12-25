#!/bin/bash
set -uo pipefail
B=$(realpath "$1")
W=$(mktemp -d "${PROOF_DIR:-/dev/shm}/bgit-reuse-XXXXXX"); W=$(realpath "$W")
d=$W; while [ "$d" != / ]; do d=$(dirname "$d"); [ -e "${d%/}/.git" ] && { echo "$d is a repository"; exit 1; }; done
cd "$W"
export GIT_CEILING_DIRECTORIES=$W GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 HOME=$W GIT_AUTHOR_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_NAME=T GIT_COMMITTER_EMAIL=t@example.invalid
bad=0
say() { if eval "$1"; then echo "ok    $2"; else echo "WRONG $2"; bad=$((bad + 1)); fi; }
base() { rm -rf "$W/$1"; git init -qb main "$W/$1"; cd "$W/$1"; git config gc.auto 0; git config maintenance.auto false; echo start > s; git add s; git commit -qm start; }
old() { find "$1" -type f -print0 | python3 -I -c 'import sys,os,time; t=time.time()-21*86400; [os.utime(p,(t,t)) for p in sys.stdin.buffer.read().split(b"\0") if p]'; }
draft() { echo "an old idea" > ../draft; h=$(git hash-object -w ../draft); }
place() {
  case $1 in
    loose) base r; draft ;;
    pack) base r; draft; echo $h | git pack-objects -q .git/objects/pack/pack >/dev/null; git prune-packed ;;
    cruft) base r; draft; old .git/objects; git gc -q --prune=never; ls .git/objects/pack/*.mtimes >/dev/null ;;
    borrowed) base lender; draft; git clone -q --shared . ../r; cd ../r; git config gc.auto 0 ;;
    borrowed-pack) base lender; draft; echo $h | git pack-objects -q .git/objects/pack/pack >/dev/null; git prune-packed; git clone -q --shared . ../r; cd ../r ;;
    borrowed-locked) base lender; draft; git clone -q --shared . ../r; cd ../r ;;
  esac
  old "$W/r/.git/objects"; [ -d "$W/lender" ] && old "$W/lender/.git/objects"
  [ $1 = borrowed-locked ] && chmod -R a-w "$W/lender/.git/objects"
  true
}
tidy() { [ -d "$W/lender" ] && { chmod -R u+w "$W/lender/.git/objects"; git -C "$W/lender" prune --expire=2.weeks.ago; git -C "$W/lender" gc -q; }; git gc -q; git prune --expire=2.weeks.ago; }
for where in loose pack cruft borrowed borrowed-pack borrowed-locked; do
  for how in add commit-a save; do
    rm -rf "$W/lender" "$W/r"; place $where
    case $how in
      add) cp ../draft idea; "$B" add idea > ../say 2>&1; rc=$?; spec=:idea ;;
      commit-a) echo first > idea; git add idea; git commit -qm idea; old .git/objects; cp ../draft idea; GIT_EDITOR="git gc -q; echo again >" "$B" commit -aq > ../say 2>&1; rc=$?; spec=HEAD:idea ;;
      save) cp ../draft idea; "$B" save -m again > ../say 2>&1; rc=$?; spec=HEAD:idea ;;
    esac
    tidy >/dev/null 2>&1
    say '[ $rc = 0 ] && [ "$(git cat-file blob $spec 2>/dev/null)" = "an old idea" ]' "$where, bgit $how, then git tidies: exit $rc $( [ $rc = 0 ] || head -1 ../say | cut -c1-120)"
    chmod -R u+w "$W" 2>/dev/null
  done
done
cd /; chmod -R u+w "$W"; rm -rf "$W"
echo "wrong: $bad"
[ $bad = 0 ]
