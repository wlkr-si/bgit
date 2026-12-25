#!/bin/bash
. "$(dirname "$0")/lib.sh"
shim=$Z/fault.so
cc -shared -fPIC -o "$shim" "$(dirname "$0")/../broken/fault.c" -ldl || exit 1
make_it() {
  rm -rf "$Z/r"; mkdir -p "$Z/r"; cd "$Z/r"; seed
  for b in one a/two; do git branch $b; for i in 1 2 3; do git update-ref -m "$b step $i" refs/heads/$b "$(git commit-tree -m $b$i HEAD^{tree})"; done; done
}
for move in 'one new-one' 'one one/deeper' 'a/two a' 'a/two z'; do
  set -- $move; old=$1; new=$2
  make_it; LD_PRELOAD=$shim FAULT_PROG=bgit FAULT_AT=0 FAULT_LOG=$Z/steps $B branch -m $old $new >/dev/null 2>&1
  total=$(wc -l < "$Z/steps"); rm "$Z/steps"; bad=0
  for n in $(seq 1 $total); do
    make_it; { (LD_PRELOAD=$shim FAULT_PROG=bgit FAULT_AT=$n FAULT_HOW=kill $B branch -m $old $new) >/dev/null 2>&1; } 2>/dev/null
    $B branch after >/dev/null 2>"$Z/err" || { bad=1; echo "   step $n: next bgit: $(head -1 "$Z/err")"; continue; }
    for i in 1 2 3; do cat $(find .git/logs/refs -type f) | grep -q "$old step $i" || { bad=1; echo "   step $n: history line $old step $i is gone: $(find .git/logs/refs -type f | tr '\n' ' ')"; break; }; done
    find .git -name 'bgit-draft-*' -o -name '.bgit-moving*' | grep -q . && { bad=1; echo "   step $n: left behind $(find .git -name 'bgit-draft-*' -o -name '.bgit-moving*' | head -2 | tr '\n' ' ')"; }
    git fsck >/dev/null 2>&1 || { bad=1; echo "   step $n: fsck"; }
  done
  if [ $bad = 0 ]; then echo "ok    branch -m $old $new killed at each of $total steps"; else echo "FAIL  branch -m $old $new"; FAILED=1; fi
done
check mending-keeps-another-lock 'seed; echo n>f; git add f; hook pre-commit "kill -9 \$PPID; sleep 1"; $c commit -qam x >/dev/null 2>&1; rm .git/hooks/pre-commit; d=$(ls .git/bgit-paused-* | head -1); [ -n "$d" ] && [ "$(stat -c %i $d)" = "$(stat -c %i .git/index.lock)" ] && rm .git/index.lock && touch .git/index.lock && [ "$(stat -c %i $d)" != "$(stat -c %i .git/index.lock)" ] && { $c branch after >/dev/null 2>&1 || true; } && [ -e .git/index.lock ] && [ -z "$(ls .git | grep -E "bgit-(draft|paused)")" ]'
