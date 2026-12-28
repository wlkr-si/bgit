=== setup
seed() { git init -q -b main; echo base > f; git add f; git commit -qm base; }

=== hold gc-keep
seed; git repack -adq; for p in .git/objects/pack/*.pack; do touch "${p%.pack}.keep"; done; echo secret > f; git commit -qam unique; echo final > f; git commit -qam final; $G gc >/dev/null; [ "$(git show HEAD~:f)" = secret ]; [ -z "$(git count-objects | grep -v ^0)" ]; git rev-parse HEAD:f | git pack-objects -q .git/objects/pack/pack >/dev/null; $G gc >/dev/null; [ "$(git show HEAD~:f)" = secret ]; git fsck --full; $G gc >/dev/null; $G gc --all >/dev/null; [ "$(git log --format=%s | tr '\n' ' ')" = "final unique base " ]; git fsck --full; ls .git/objects/pack/*.keep

=== hold gc-all
seed; for i in 1 2 3 4 5 6; do echo $i > f; git commit -qam $i; done; git rev-list --objects --all | sort > ../before; for i in 1 2 3; do $G gc --all >/dev/null; git fsck --full; git rev-list --objects --all | sort | cmp - ../before; done; [ $(git log --format=%s | wc -l) = 7 ]; ls .git/objects/pack/*.pack; [ -z "$(git count-objects | grep -v ^0)" ]

=== refuse recover-below-a-file
git init -q -b main; mkdir a; echo b > a/b; echo c > a/c; echo k > k; git add .; git commit -qm one; git rm -rqf a; echo a > a; git add a; git commit -qm two
--- then
$G recover HEAD~1 a/b

=== refuse recover-below-a-link
git init -q -b main; mkdir -p a/d; echo b > a/d/b; echo k > k; git add .; git commit -qm one; git rm -rqf a; ln -s k a; git add a; git commit -qm two
--- then
$G recover HEAD~1 k a/d/b

=== hold recover-writes-nothing-before-it-looks
git init -q -b main; mkdir a; echo b > a/b; echo c > a/c; echo k > k; git add .; git commit -qm one; git rm -rqf a; echo a > a; git add a; git commit -qm two; git count-objects > ../before; for c in "HEAD~1 a/b" "--dry-run HEAD~1 a/b" "HEAD~1 k a/c"; do if $G recover $c 2>../err; then exit 1; fi; grep -q 'a is a file now' ../err; done; git count-objects | cmp - ../before; [ -z "$(git fsck --full 2>&1)" ]; [ "$(git log -1 --format=%s)" = two ]; $G recover HEAD~1 a >/dev/null; [ "$(cat a/b a/c k | tr '\n' ' ')" = "b c k " ]; $G recover HEAD~1 a >/dev/null; [ "$(cat a)" = a ]; $G recover HEAD~1 a a/b >/dev/null; [ "$(cat a/b)" = b ]; [ -z "$(git status --porcelain)" ]; [ -z "$(git fsck --full 2>&1)" ]

=== check restore-link
seed; mkdir d; echo base > d/a; git add d; git commit -qm dir; mv d ../ext; ln -s ../ext d; echo draft > d/a; $G restore --source=HEAD~ -- d; echo rc=$?; cat ../ext/a; $G status --porcelain

=== refuse switch-link
seed; git switch -qc other; mkdir d; echo base > d/a; git add d; git commit -qm dir; mv d ../ext; ln -s ../ext d
--- then
$G switch main

=== check switch-skip-worktree
seed; git switch -qc other; echo new > f; git commit -qam new; git switch -q main; git update-index --skip-worktree f; echo draft > f; $G switch other; echo rc=$?; cat f; git branch --show-current

=== check checkout-skip-worktree
seed; git switch -qc other; echo new > f; git commit -qam new; git switch -q main; git update-index --skip-worktree f; echo draft > f; $G checkout other; echo rc=$?; cat f; git branch --show-current

=== check switch-assume-unchanged
seed; git switch -qc other; echo new > f; git commit -qam new; git switch -q main; git update-index --assume-unchanged f; echo draft > f; $G switch other; echo rc=$?; cat f; git branch --show-current

=== check checkout-assume-unchanged
seed; git switch -qc other; echo new > f; git commit -qam new; git switch -q main; git update-index --assume-unchanged f; echo draft > f; $G checkout other; echo rc=$?; cat f; git branch --show-current

=== check restore-empty
seed; echo draft > f; $G restore -- ""; echo rc=$?; cat f

=== check checkout-empty
seed; echo draft > f; $G checkout -- ""; echo rc=$?; cat f

=== check restore-typo
seed; echo draft > f; $G restore -- f typo; echo rc=$?; cat f

=== check file-to-dir
seed; rm f; mkdir f; echo draft > f/new; $G add f/new; git ls-files; $G commit -qm r; echo rc=$?; git ls-tree -r HEAD; git fsck --full; echo $?

=== check dir-to-link
seed; mkdir d e; echo 1 > d/a; git add .; git commit -qm d; rm -r d; ln -s e d; $G add -A; git ls-files -s; $G commit -qm r; git ls-tree -r HEAD; git fsck --full; echo $?

=== check dir-to-file
seed; mkdir d; echo 1 > d/a; echo 2 > d/b; git add .; git commit -qm d; rm -r d; echo x > d; $G add d; git ls-files -s

=== check index-lock-restore
seed; touch .git/index.lock; echo draft > f; $G restore f; echo rc=$?; cat f; ls .git/index.lock

=== check index-lock-commit
seed; echo new > f; git add f; touch .git/index.lock; $G commit -qm change; echo rc=$?; git log -1 --format=%s; ls .git/index.lock

=== check index-lock-switch
seed; git branch o; echo n > n; git add n; git commit -qm n; touch .git/index.lock; $G switch o; echo rc=$?; ls; git branch --show-current; ls .git/index.lock

=== check index-lock-add
seed; echo n > n; touch .git/index.lock; $G add n; echo rc=$?; git ls-files; ls .git/index.lock

=== check head-lock-commit
seed; echo new > f; git add f; touch .git/HEAD.lock; $G commit -qm change; echo rc=$?; git log -1 --format=%s; ls .git/HEAD.lock

=== check commit-a-hook
seed; echo staged > f; git add f; echo working > f; printf "#!/bin/sh\nexit 1\n" > .git/hooks/pre-commit; chmod +x .git/hooks/pre-commit; $G commit -am attempt; echo rc=$?; git show :f; ls .git/index.lock; git status --porcelain

=== check commit-a-hook-adds
seed; echo working > f; printf "#!/bin/sh\necho made > g; git add g\n" > .git/hooks/pre-commit; chmod +x .git/hooks/pre-commit; $G commit -qam a; git ls-tree -r HEAD; git status --porcelain; ls .git/index.lock

=== check hook-stages
seed; echo staged > f; git add f; printf "#!/bin/sh\necho partial > g\ngit add g\necho later > g\n" > .git/hooks/prepare-commit-msg; chmod +x .git/hooks/prepare-commit-msg; $G commit -qm first; git show :g; cat g; git ls-tree -r HEAD

=== check hook-commits
seed; git switch -q --detach; echo first > f; git add f; printf "#!/bin/sh\necho other > f; git add f; git -c core.hooksPath=/dev/null commit -qm competing; echo outer > \"\$1\"\n" > .git/hooks/prepare-commit-msg; chmod +x .git/hooks/prepare-commit-msg; $G commit -qm outer; echo rc=$?; git log --format=%s; git show :f

=== check hook-commits-branch
seed; echo first > f; git add f; printf "#!/bin/sh\necho other > f; git add f; git -c core.hooksPath=/dev/null commit -qm competing; echo outer > \"\$1\"\n" > .git/hooks/prepare-commit-msg; chmod +x .git/hooks/prepare-commit-msg; $G commit -qm outer; echo rc=$?; git log --format=%s; git show :f

=== check fetch-heads
seed; git clone -q . ../src; echo remote > ../src/f; git -C ../src commit -qam remote; echo local > f; git commit -qam local; git branch saved; git remote add origin "$PWD/../src"; git config remote.origin.fetch refs/heads/main:refs/heads/saved; $G fetch origin; echo rc=$?; git log -1 --format=%s saved

=== check wt-delete
seed; git worktree add -qb topic ../work; echo other > ../work/f; git -C ../work commit -qam other; $G branch -D topic; echo rc=$?; git -C ../work log -1 --format=%s; git -C ../work status --porcelain

=== check wt-force
seed; git worktree add -qb topic ../work; echo other > ../work/f; git -C ../work commit -qam other; $G branch -f topic main; echo rc=$?; git -C ../work log -1 --format=%s; git -C ../work status --porcelain

=== check wt-switch
seed; git worktree add -qb topic ../work; echo other > ../work/f; git -C ../work commit -qam other; $G switch topic; echo rc=$?; git branch --show-current

=== check wt-switch-C
seed; git worktree add -qb topic ../work; echo other > ../work/f; git -C ../work commit -qam other; $G switch -C topic; echo rc=$?; git branch --show-current; git -C ../work log -1 --format=%s

=== refuse wt-rename
seed; git worktree add -qb topic ../work; echo other > ../work/f; git -C ../work commit -qam other
--- then
$G branch -m topic done

=== check wt-commit
seed; git worktree add -qb topic ../work; echo other > ../work/f; git -C ../work commit -qam other; cd ../work; echo more > g; $G add g; $G commit -qm more; echo rc=$?; git log --format=%s; git status --porcelain; $G switch -qc z; echo q>>g; $G commit -qam q; git log --format=%s; git fsck

=== check unborn-delete
seed; echo 2 > f; git commit -qam 2; git switch -q --orphan empty; $G branch -d main; echo rc=$?; git branch; git rev-parse --verify -q main

=== check case-rename mac
seed; git branch other; mv f F; $G add -A; git ls-files; $G status --porcelain; $G switch other >/dev/null; cat f; git status --short

=== check case-rename-real mac
seed; git switch -qc r; git mv f F; git commit -qm ren; $G switch main; echo rc=$?; ls; $G switch r; echo rc=$?; ls; git status --short; cat F

=== check unreadable known=messages notroot
seed; mkdir d; echo file > d/a; git add d; git commit -qm dir; echo staged > d/a; git add d/a; echo working > d/a; chmod 000 d; $G add -A >/dev/null; chmod 755 d; git show :d/a; cat d/a

=== check reflog-rename known=messages,branch-reflogs,refs notroot
seed; git branch side; echo p > f; git commit -qam p; git branch -f side main; chmod 000 .git/logs/refs/heads/side; $G branch -m side next; echo rc=$?; chmod 644 .git/logs/refs/heads/*; git reflog show --format=%gs side || git reflog show --format=%gs next

=== check reflog-commit known=branch-reflogs,reflog notroot
seed; chmod 444 .git/logs/refs/heads/main; echo x > f; $G commit -qa --amend -m am; echo rc=$?; git log --format=%s

=== check switch-untracked-dir
seed; git switch -qc o; echo file > x; git add x; git commit -qm x; git switch -q main; mkdir x; echo mine > x/mine; $G switch o; echo rc=$?; cat x/mine; git branch --show-current

=== check switch-dir-file
seed; mkdir d; echo 1 > d/a; git add .; git commit -qm d; git switch -qc o; git rm -rq d; echo now > d; git add d; git commit -qm f; $G switch main; echo rc=$?; cat d/a; $G switch o; echo rc=$?; cat d; git status --porcelain

=== check switch-new-refused
seed; echo 2 > f; git commit -qam 2; echo draft > f; $G switch -c n HEAD~; echo rc=$?; git branch; cat f; ls .git/logs/refs/heads

=== check switch-new-loose
seed; git switch -qc o; echo n > n; git add n; git commit -qm n; git switch -q main; echo mine > n; $G switch o; echo rc=$?; cat n; $G switch -c z o; echo rc=$?; git branch; cat n

=== check stale-lock-kept
seed; echo z > z; $G add z; touch .git/index.lock; $G add z; $G status >/dev/null; ls .git/index.lock

=== check pull-ff
seed; git clone -q . ../c; echo 2 > f; git commit -qam 2; cd ../c; echo keep > k; $G pull -q; git log --format=%s; cat k f; git status --porcelain

=== check rebase-abort-folder
seed; echo two > g; git add g; git commit -qm g; git switch -qc side HEAD~; echo side > f; git commit -qam side; git switch -q main; echo main > f; git commit -qam main; $G rebase side >/dev/null 2>&1; rm f; mkdir f; echo mine > f/keep; $G rebase --abort; echo rc=$?; cat f/keep; ls -d .git/rebase-merge

=== check rebase-skip-folder
seed; echo two > g; git add g; git commit -qm g; git switch -qc side HEAD~; echo side > f; git commit -qam side; git switch -q main; echo main > f; git commit -qam main; $G rebase side >/dev/null 2>&1; rm f; mkdir f; echo mine > f/keep; $G rebase --skip; echo rc=$?; cat f/keep; ls -d .git/rebase-merge

=== check rebase-branch-in-worktree
seed; echo two > g; git add g; git commit -qm g; git switch -qc side HEAD~; echo side > f; git commit -qam side; git switch -q main; echo main > f; git commit -qam main; git worktree add -q ../wt side; $G rebase main side 2>/dev/null; echo rc=$?; git log --format=%s side; git branch up HEAD~; git worktree add -q ../up up; git switch -q --detach side; git switch -qc new main; $G rebase -q --update-refs --onto side~ main~2 >/dev/null 2>&1; echo rc=$?; git log --format=%s up

=== check merge-abort-stash-locked known=leftovers
seed; echo two > g; git add g; git commit -qm g; git switch -qc side HEAD~; echo side > f; git commit -qam side; git switch -q main; echo main > f; git commit -qam main; echo mine > g; $G merge --autostash side >/dev/null 2>&1; echo more > g; touch .git/refs/stash.lock; $G merge --abort 2>&1 | grep -c "cannot store"; cat g; ls .git/MERGE_HEAD

=== check reset-hard-assume-unchanged
seed; echo two > g; git add g; git commit -qm g; git switch -qc side HEAD~; echo side > f; git commit -qam side; git switch -q main; echo main > f; git commit -qam main; git update-index --assume-unchanged f; echo mine > f; $G reset --hard side; echo rc=$?; cat f; git log -1 --format=%s

=== check rebase-dropped-commits
seed; echo two > g; git add g; git commit -qm g; git switch -qc side HEAD~; echo side > f; git commit -qam side; git switch -q main; echo main > f; git commit -qam main; git config rebase.missingCommitsCheck error; GIT_SEQUENCE_EDITOR='sed -i /main/d' $G rebase -i HEAD~2 >/dev/null 2>&1; echo rc=$?; $G rebase --continue >/dev/null 2>&1; echo rc=$?; ls -d .git/rebase-merge; git log --format=%s main

=== check pick-there-and-back-edited
seed; git switch -qc two; echo 1 > f; git commit -qam one; echo base > f; git commit -qam back; git switch -q main; echo mine > f; $G cherry-pick two~ two >/dev/null 2>&1; echo rc=$?; cat f; git log --format=%s; git cherry-pick --quit; rm f; $G cherry-pick two~ two >/dev/null 2>&1; echo rc=$?; cat f

=== check rebase-abort-branch-moved
seed; echo two > g; git add g; git commit -qm g; git switch -qc side HEAD~; echo side > f; git commit -qam side; git switch -q main; echo main > f; git commit -qam main; $G rebase side >/dev/null 2>&1; git update-ref refs/heads/main side; $G rebase --abort; echo rc=$?; git status --short; git log -1 --format=%s main

=== check described-names
seed; echo two > f; git commit -qam two; H=$(git rev-parse --short=8 HEAD~); echo draft > f; for n in typo-g$H v1-g$H v1-x-g$H v1-1x-g$H x-y-z-g$H v1-1-g$H-dirty 1-g$H a--g$H @-1-g$H 'a b-1-g'$H .a-1-g$H a.lock-1-g$H a/-1-g$H 'a*-1-g'$H; do for c in "reset --hard" "reset --keep" "checkout" "checkout --detach" "switch --detach" "restore -s" "branch new" "tag new" "merge" "cherry-pick" "revert" "rebase" "log -1" "show" "worktree add ../w" "stash apply" "notes add -m x" "commit -C" "merge-base HEAD" "push . HEAD:refs/heads/x"; do case $c in checkout|restore*) set -- "$n" -- f;; *HEAD:*) set -- ;; *) set -- "$n";; esac; [ $# = 0 ] && set -- "$n:refs/heads/x" && c="push ."; $G $c "$@" >/dev/null 2>&1 </dev/null && echo "$c $n went ahead"; done; done; cat f; git status -s; git for-each-ref; $G rev-parse --verify -q a..b-1-g$H; U=$(echo $H | tr a-f A-F); for n in v1-1-g$H a/b-0-g$H v1-rc1-12-g$H refs/tags/v-7-g$H a-b-g$H a-1b-g$H a-B-g$H nothere-3-g$H v1-1-g$U a-b-g$U $U a-1-b-g$H~0; do echo "$n"; $G rev-parse $n; $G log -1 --format=%s $n; $G merge-base HEAD $n; $G show -s --format=%s $n; $G branch now $n; git rev-parse now; $G checkout -q -f --detach $n; git log -1 --format=%s; $G checkout -q -f main; $G reset -q --hard $n; git log -1 --format=%s; git reset -q --hard main@{1}; git branch -D now >/dev/null; done; echo draft > f; $G reset -q --hard v1-1-g$H; cat f; git log -1 --format=%s

=== refuse merge-with-its-branch-locked
seed; git switch -qc o; echo g > g; git add g; git commit -qm o; git switch -qc p main; echo p > p; git add p; git commit -qm p; git switch -q main; echo two > f; git commit -qam two; git update-ref ORIG_HEAD HEAD; touch .git/refs/heads/main.lock
--- then
$G merge --no-edit o

=== hold merge-after-a-lock
seed; git switch -qc o; echo g > g; git add g; git commit -qm o; git switch -qc p main; echo p > p; git add p; git commit -qm p; git switch -q main; echo two > f; git commit -qam two; for how in "o" "o p" "-s ours o" "--no-ff o" "--autostash o"; do git update-ref ORIG_HEAD HEAD; for lock in refs/heads/main HEAD; do [ "$how" != "--autostash o" ] || echo draft > f; touch .git/$lock.lock; if $G merge --no-edit $how 2>/dev/null; then exit 1; fi; rm .git/$lock.lock; [ -z "$(git stash list)" ]; [ "$how" != "--autostash o" ] || [ "$(cat f)" = draft ]; [ -e .git/MERGE_HEAD ] || { git checkout -q f; git diff --quiet HEAD; [ -z "$(git ls-files -o)" ]; }; done; git merge --no-edit $how; [ -z "$(git branch --no-merged main | grep -w o)" ]; git reset -q --hard main@{1}; git reset -q --hard "$(git log --format=%H --grep=two -1)"; done

=== check merge-with-hook-and-lock
seed; git switch -qc o; echo g > g; git add g; git commit -qm o; git switch -qc p main; echo p > p; git add p; git commit -qm p; git switch -q main; echo two > f; git commit -qam two; mkdir -p .git/hooks; printf '#!/bin/sh\ntouch .git/refs/heads/main.lock\n' > .git/hooks/commit-msg; chmod +x .git/hooks/commit-msg; $G merge --no-edit o >/dev/null 2>&1; echo rc=$?; rm .git/refs/heads/main.lock .git/hooks/commit-msg; cat .git/MERGE_HEAD .git/MERGE_MODE .git/MERGE_MSG; $G commit -qm after; git log -1 --format=%p | wc -w; git branch --no-merged

=== check pick-with-hook-and-lock
seed; git switch -qc o; echo g > g; git add g; git commit -qm o; git switch -qc p main; echo p > p; git add p; git commit -qm p; git switch -q main; echo two > f; git commit -qam two; mkdir -p .git/hooks; for c in "cherry-pick o" "cherry-pick -e o" "revert --no-edit HEAD" "cherry-pick o p"; do printf '#!/bin/sh\ntouch .git/refs/heads/main.lock\n' > .git/hooks/commit-msg; chmod +x .git/hooks/commit-msg; $G $c >/dev/null 2>&1; echo rc=$?; rm -f .git/refs/heads/main.lock .git/hooks/commit-msg; git status; $G commit --no-edit -qam after 2>/dev/null; git log -3 --format='%s %p' ; git reset -q --hard; done

=== check commit-of-a-merge-with-a-lock
seed; git switch -qc o; echo g > g; git add g; git commit -qm o; git switch -qc p main; echo p > p; git add p; git commit -qm p; git switch -q main; echo two > f; git commit -qam two; git merge -q --no-commit --no-edit o 2>/dev/null; touch .git/refs/heads/main.lock; $G commit -qm x 2>/dev/null; echo rc=$?; rm .git/refs/heads/main.lock; $G commit -qm y; git log -1 --format=%p | wc -w

=== hold stash-drop-beside-stash-store
seed; for ST in git $G; do rm -f ../stored ../over; T=$(git rev-parse HEAD^{tree}); H=$(git rev-parse HEAD); I=$(git commit-tree -p $H -m index $T); one() { git commit-tree -p $H -p $I -m "$1" $W; }; echo work > f; W=$(git stash create | xargs -I% git rev-parse %^{tree}); git checkout -q f; for i in 1 2 3 4 5 6 7 8; do X=$(one first$i); echo $X >> ../stored; git stash store -m first$i $X; done; for i in $(seq 60); do one late$i; done > ../late; (while read X; do ${ST} stash store -m late $X 2>/dev/null && echo $X >> ../stored || true; done < ../late; touch ../over) & while [ ! -e ../over ]; do $G stash drop 2>/dev/null || true; $G stash pop 2>/dev/null || true; git checkout -q f; done | sed -n 's/^Dropped .*(\(.*\))$/\1/p' > ../gone; wait; git stash list --format=%H > ../left; sort ../stored > ../a; sort ../gone ../left > ../b; cmp ../a ../b; [ $(wc -l < ../stored) -gt 30 ]; git stash clear; done

=== hold rebase-autostash-closed-output
seed; git switch -qc side; echo s > s; git add s; git commit -qm s; git switch -q main; echo m > m; git add m; git commit -qm m; git switch -q side; for c in "rebase --autostash main" "rebase --autostash side" "rebase -f --autostash main" "rebase --autostash main side" "pull --rebase --autostash . main"; do echo dirty > f; git add f; echo more >> f; { trap '' PIPE; sleep 0.2; $G $c 2>/dev/null || echo $? > ../rc; } | true || true; [ -s ../rc ]; rm ../rc; [ "$(cat f)" = "$(printf 'dirty\nmore')" ]; [ ! -e .git/rebase-merge ]; [ -z "$(git stash list)" ]; [ "$(git branch --show-current)" = side ]; [ "$(git log -1 --format=%s main..side)" = s ]; git reset -q --hard; done

=== hold rebase-autostash-full-output linux
seed; git switch -qc side; echo s > s; git add s; git commit -qm s; git switch -q main; echo m > m; git add m; git commit -qm m; git switch -q side; echo dirty > f; if $G rebase --autostash main > /dev/full 2>/dev/null; then exit 1; fi; [ "$(cat f)" = dirty ]; [ ! -e .git/rebase-merge ]

=== hold autostash-that-cannot-be-stored
seed; git switch -qc side; echo s > s; git add s; git commit -qm s; git switch -q main; echo m > m; git add m; git commit -qm m; git switch -q side; mkdir -p .git/hooks; printf '#!/bin/sh\necho other > f; git commit -qam o; exit 1\n' > .git/hooks/pre-rebase; chmod +x .git/hooks/pre-rebase; echo dirty > f; touch .git/refs/stash.lock; if $G rebase --autostash main 2>/dev/null; then exit 1; fi; id=$(cat .git/rebase-merge/autostash); if $G rebase --quit 2>/dev/null; then exit 1; fi; [ "$(cat .git/rebase-merge/autostash)" = $id ]; rm .git/refs/stash.lock; $G rebase --quit; [ ! -e .git/rebase-merge ]; [ "$(git show stash@{0}:f)" = dirty ]; git reset -q --hard; git stash clear; echo dirty > f; git merge -q --no-commit --autostash main; touch .git/refs/stash.lock; $G merge --quit 2>/dev/null; rm .git/refs/stash.lock; $G merge --quit; [ "$(git show stash@{0}:f)" = dirty ]

=== check described-names-that-fit-two-things
seed; echo two > f; git commit -qam two; H=$(git rev-parse HEAD~ | cut -c1-4); python3 -c 'import hashlib,sys
b = bytes.fromhex(sys.argv[2])
for i in range(3000000):
    d = b"100644 n%d\0" % i + b
    if hashlib.sha1(b"tree %d\0" % len(d) + d).hexdigest().startswith(sys.argv[1]): print("100644 blob %s\tn%d" % (sys.argv[2], i)); break' $H $(git rev-parse HEAD:f) | git mktree >/dev/null; for n in v1-1-g$H a-b-g$H; do $G rev-parse $n; $G log -1 --format=%s $n; $G merge-base HEAD $n; $G rev-parse $n^{tree}; $G reset -q --hard $n; git log -1 --format=%s; git reset -q --hard main@{1}; done

=== hold merge-autostash-closed-output
seed; git switch -qc side; echo s > s; git add s; git commit -qm s; git switch -qc ahead main; echo m > m; git add m; git commit -qm m; git switch -qc here; for c in "merge --no-edit --autostash side" "merge --autostash -q side" "merge --no-edit --autostash --no-ff side" "merge --squash --autostash side" "merge --no-commit --autostash side" "pull --no-rebase --no-edit --autostash . side" "ff merge --autostash ahead" "ff merge -q --autostash ahead" "ff pull --ff-only --autostash . ahead"; do for how in closed full halfway; do git reset -q --hard ahead; [ "${c#ff }" = "$c" ] || git reset -q --hard main; echo dirty > f; git add f; echo more >> f; case $how in closed) { trap '' PIPE; sleep 0.2; $G ${c#ff } 2>/dev/null || true; } | true || true;; full) [ -e /dev/full ] || continue; $G ${c#ff } > /dev/full 2>/dev/null || true;; halfway) mkdir -p .git/hooks; for h in pre-merge-commit post-merge; do printf '#!/bin/sh\nsleep 0.3\n' > .git/hooks/$h; chmod +x .git/hooks/$h; done; { trap '' PIPE; $G ${c#ff } 2>/dev/null || true; } | { read x || true; } || true; rm .git/hooks/*;; esac; if [ -e .git/MERGE_HEAD ] || [ -e .git/SQUASH_MSG ]; then rm -f .git/SQUASH_MSG; [ ! -e .git/MERGE_AUTOSTASH ] || $G merge --abort 2>/dev/null; fi; [ ! -e .git/MERGE_AUTOSTASH ] || { echo "$c $how"; false; }; [ "$(cat f)" = "$(printf 'dirty\nmore')" ] || { echo "$c $how"; cat f; false; }; [ -z "$(git stash list)" ]; done; done; git reset -q --hard main; echo dirty > f; git add f; $G merge -q --no-edit --autostash side; [ -e s ]; [ "$(cat f)" = dirty ]

=== check list-of-names-with-an-empty-line
export GIT_AUTHOR_NAME=a GIT_AUTHOR_EMAIL=a@b GIT_COMMITTER_NAME=a GIT_COMMITTER_EMAIL=a@b GIT_AUTHOR_DATE='1700000000 +0000' GIT_COMMITTER_DATE='1700000000 +0000'
top=$PWD; mkdir r; cd r; seed; git branch other; touch qx k; git add qx k; git commit -qm more; echo staged > f; git add f; echo unsaved > k; echo n > new; cd ..
say() { for l in '\n' 'f\n\n' '\nf\n' '""\n' '\r\n' '"\\qx"\n' '"\\389"\n' '"f\n' '"f"\n' '"f"x\n' '"\\146"\r\n' 'f' 'f\r' '\r' ''; do printf "$l" > list; try "$@" --pathspec-from-file=../list; done; for l in '\0' 'f\0\0' 'f\0' '"f"\0'; do printf "$l" > list; try "$@" --pathspec-from-file=../list --pathspec-file-nul; done; }
try() { rm -rf x; cp -r r x; cd x; echo "== $(tr '\n\r\0' 'NRZ' < ../list) $*"; "$G" "$@" 2>/dev/null && echo went || echo stopped; git status --porcelain; git log --format=%s --name-status; git stash list; cat f k 2>/dev/null; git branch --show-current; cd "$top"; }
for c in 'add' 'add -u' 'add -A' 'checkout' 'checkout HEAD' 'checkout other' 'checkout f' 'checkout f k' 'checkout other f' 'checkout --ours f' 'restore' 'restore --staged' 'commit -qm z' 'commit -qm z -i' 'reset -q' 'rm -qf' 'rm -q --cached -f' 'stash push' 'stash push -u'; do say $c; done; rm -rf x

=== check list-of-names-and-what-is-said
seed; for l in '\n' '""\n' '"\\qx"\n' '"f\n'; do printf "$l" > ../list; for c in add 'add -u' checkout 'checkout HEAD' restore 'commit -m z' reset 'rm -f' 'stash push'; do $G $c --pathspec-from-file=../list; echo rc=$?; done; done
