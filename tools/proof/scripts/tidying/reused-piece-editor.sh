#!/bin/bash
. "$(dirname "$0")/lib.sh"
echo "A draft was staged three weeks ago and then replaced, so nothing points to it. Today the file gets those words again, commit -a opens the editor, and git gc runs while it is open. No fault is put in."
for where in loose packed-by-git packed-by-bgit; do for c in git "$B"; do
  new a; echo first > idea; git add idea; git commit -qm idea
  echo "the good draft" > idea; git add idea; echo "a worse one" > idea; git add idea; git commit -qm worse
  case $where in packed-by-git) git repack -Adq; git show :idea >/dev/null; echo "the good draft" | git hash-object -t blob --stdin | git pack-objects -q .git/objects/pack/pack >/dev/null 2>&1; git prune-packed;; packed-by-bgit) "$B" gc -q;; esac
  find .git/objects -type f -exec touch -d '21 days ago' {} +
  echo "the good draft" > idea
  GIT_EDITOR="git gc -q; echo again >" "$c" commit -aq; rc=$?
  echo "== $where, $(basename "$c") commit -a: rc $rc; HEAD:idea says '$(git show HEAD:idea 2>&1 | head -1 | cut -c1-90)'; fsck: $(git fsck --full 2>&1 | grep -v dangling | head -2 | tr '\n' ' ')"
  [ "$c" = git ] || { [ $rc = 0 ] && [ "$(git show HEAD:idea 2>&1)" = 'the good draft' ] && git fsck --full >/dev/null 2>&1; } || echo "FAIL $where"
  "$c" status -s | head -3; git branch old HEAD~1; "$c" switch -q old 2>&1 | head -1; echo "   the folder now says: $(cat idea); back again: $("$c" switch main 2>&1 | tail -1 | cut -c1-120)"
done; done
