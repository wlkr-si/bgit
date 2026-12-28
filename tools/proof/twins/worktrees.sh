=== setup
export LC_ALL=C TZ=UTC GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid
unset GIT_EDITOR GIT_CONFIG_COUNT XDG_CONFIG_HOME
seed() { git init -q -b main .; echo base > f; git add f; git commit -qm base; }
hook() { mkdir -p .git/hooks; printf '#!/bin/sh\n%s\n' "$2" > .git/hooks/$1; chmod +x .git/hooks/$1; }
export -f seed hook
W='git -C ../work'

=== check wt-delete state 
seed; git worktree add -qb topic ../work; (cd ../work; echo other > f; git commit -qam other); $G branch -D topic >/dev/null 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad; $W log -1 --format=%s

=== check wt-force state 
seed; git worktree add -qb topic ../work; (cd ../work; echo other > f; git commit -qam other); $G branch -f topic main >/dev/null 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad; $W log -1 --format=%s

=== refuse wt-rename
seed; git worktree add -qb topic ../work; (cd ../work; echo other > f; git commit -qam other)
--- then
$G branch -m topic done

=== check wt-switch state 
seed; git worktree add -qb topic ../work; (cd ../work; echo other > f; git commit -qam other); $G switch topic >/dev/null 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check wt-switch-C state 
seed; git worktree add -qb topic ../work; (cd ../work; echo other > f; git commit -qam other); $G switch -C topic >/dev/null 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad; $W log -1 --format=%s

=== check wt-commit state 
seed; git worktree add -qb topic ../work; (cd ../work; echo other > f; git commit -qam other); cd ../work; echo more > g; $G add g; $G commit -qm more; [ $? = 0 ] && echo rc=0 || echo rc=bad; git log --format=%s; git reflog --format=%gs; git reflog --format=%gs topic; cd ../in

=== check wt-commit-amend state 
seed; git worktree add -qb topic ../work; (cd ../work; echo other > f; git commit -qam other); cd ../work; $G commit -q --amend -m am; [ $? = 0 ] && echo rc=0 || echo rc=bad; git log --format=%s; git reflog --format=%gs; cd ../in

=== check wt-rename-own state 
seed; git worktree add -qb topic ../work; (cd ../work; echo other > f; git commit -qam other); cd ../work; $G branch -m mine; [ $? = 0 ] && echo rc=0 || echo rc=bad; git branch --show-current; git reflog --format=%gs; cd ../in

=== refuse wt-rename-main-from-linked
seed; git worktree add -qb topic ../work; (cd ../work; echo other > f; git commit -qam other)
--- then
(cd ../work && $G branch -m main trunk)

=== check wt-moved state 
seed; git worktree add -qb topic ../work; (cd ../work; echo other > f; git commit -qam other); mv ../work ../moved; $G branch -D topic >/dev/null 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad; $G branch other; git -C ../moved log -1 --format=%s 2>/dev/null; true

=== check wt-pruned state 
seed; git worktree add -qb topic ../work; (cd ../work; echo other > f; git commit -qam other); rm -rf ../work; $G branch -D topic >/dev/null 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad; git worktree prune; $G branch -D topic >/dev/null; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check wt-locked state 
seed; git worktree add -qb topic ../work; (cd ../work; echo other > f; git commit -qam other); git worktree lock ../work; $G branch -d topic >/dev/null 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check wt-rebasing state 
seed; git worktree add -qb topic ../work; (cd ../work; echo other > f; git commit -qam other); (cd ../work; echo n>f; git commit -qam n; echo m > ../in/f; cd ../in; git commit -qam m; cd ../work; git rebase main >/dev/null 2>&1); $G branch -D topic >/dev/null 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad; $G switch topic >/dev/null 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check wt-bisecting state 
seed; git worktree add -qb topic ../work; (cd ../work; echo other > f; git commit -qam other); (cd ../work; echo 2>f; git commit -qam 2; echo 3>f; git commit -qam 3; git bisect start >/dev/null; git bisect bad >/dev/null; git bisect good HEAD~2 >/dev/null); $G branch -D topic >/dev/null 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad; $G branch -f topic main >/dev/null 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== refuse wt-unborn-other
seed; git worktree add -qb topic ../work; (cd ../work; echo other > f; git commit -qam other); git worktree add -q --orphan -b fresh ../fresh
--- then
$G switch -c fresh

=== check wt-symlinked state 
seed; git worktree add -qb topic ../work; (cd ../work; echo other > f; git commit -qam other); ln -s "$(dirname "$PWD")/work" ../link; cd ../link; $G branch -m mine; [ $? = 0 ] && echo rc=0 || echo rc=bad; git branch --show-current; $G switch -qc again; [ $? = 0 ] && echo rc=0 || echo rc=bad; cd ../in

=== check wt-from-subdir state 
seed; git worktree add -qb topic ../work; (cd ../work; echo other > f; git commit -qam other); mkdir ../work/sub; cd ../work/sub; echo z>z; $G add z; $G commit -qm z; [ $? = 0 ] && echo rc=0 || echo rc=bad; git log --format=%s; cd ../../in

=== check wt-perworktree-refs state 
seed; git worktree add -qb topic ../work; (cd ../work; echo other > f; git commit -qam other); git -C ../work update-ref refs/worktree/x HEAD; git update-ref refs/worktree/x HEAD; cd ../work; $G log --format=%s refs/worktree/x; $G rev-list HEAD | head -1; cd ../in

=== check wt-hook-fails state 
seed; git worktree add -qb topic ../work; (cd ../work; echo other > f; git commit -qam other); hook pre-commit "exit 1"; cd ../work; echo p>f; git add f; echo w>f; $G commit -qam x; [ $? = 0 ] && echo rc=0 || echo rc=bad; git show :f; cd ../in

=== check main-rebasing-in-main state 
seed; git switch -qc topic; echo t>f; git commit -qam t; git switch -q main; echo m>f; git commit -qam m; git switch -q topic; git rebase main >/dev/null 2>&1; $G branch -D topic >/dev/null 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad; $G branch -f topic main >/dev/null 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check wt-detached---detach-..-w state 
seed; git worktree add -q --detach ../w; $G branch; $G branch -v; cd ../w; $G branch; $G branch -v; $G status; cat ../in/.git/worktrees/w/logs/HEAD; cd ../in

=== check wt-detached---detach-..-w-HEAD state 
seed; git worktree add -q --detach ../w HEAD; $G branch; $G branch -v; cd ../w; $G branch; $G branch -v; $G status; cat ../in/.git/worktrees/w/logs/HEAD; cd ../in

=== check wt-detached---detach-..-w-main state 
seed; git worktree add -q --detach ../w main; $G branch; $G branch -v; cd ../w; $G branch; $G branch -v; $G status; cat ../in/.git/worktrees/w/logs/HEAD; cd ../in

=== check wt-detached-..-w-main-0 state 
seed; git worktree add -q ../w main~0; $G branch; $G branch -v; cd ../w; $G branch; $G branch -v; $G status; cat ../in/.git/worktrees/w/logs/HEAD; cd ../in

=== check detached-commit state 
seed; git worktree add -q --detach ../w; cd ../w; echo n>n; git add n; git commit -qm n; $G branch -v; $G status; cd ../in

=== check detached-rebase state 
seed; git switch -qc t; echo t>f; git commit -qam t; git switch -q main; echo m>f; git commit -qam m; git switch -q t; git rebase main >/dev/null 2>&1; $G branch; $G branch -v

=== check detached-bisect state 
seed; echo 2>f; git commit -qam 2; echo 3>f; git commit -qam 3; git bisect start >/dev/null; git bisect bad >/dev/null; git bisect good HEAD~2 >/dev/null; $G branch; $G branch -v

=== check verbose-tracking state 
seed; git branch base; git branch -q -u base main; echo 2>f; git commit -qam 2; git branch -q -u main base; git switch -qc gone; git branch gtmp; git branch -q -u gtmp gone; git branch -q -D gtmp; git switch -q main; git worktree add -q ../w base; $G branch -v; $G branch -vv; $G branch -a -v;

=== check new-from-a-branch-and-a-tag
git init -q -b main .; echo a > f; git add f; git commit -qm one; git branch both; echo b > f; git commit -qam two; git tag both; $G worktree add -b new ../wt-both both; echo rc=$?; git for-each-ref; $G worktree add ../wt-both both; echo rc=$?; cat ../wt-both/f

=== refuse add-reset-with-a-filter
seed; git switch -qc old; echo w > w; git add w; git commit -qm 'work on old'; git switch -q main; echo 'f filter=x' > .gitattributes; git add .; git commit -qm attr; git config filter.x.smudge cat; git config filter.x.clean cat
--- then
$G worktree add -B old ../wt main

=== refuse add-new-with-a-filter
seed; echo 'f filter=x' > .gitattributes; git add .; git commit -qm attr; git config filter.x.smudge cat; git config filter.x.clean cat; git config branch.autoSetupMerge always
--- then
$G worktree add -b new ../wt main

=== refuse add-new-in-a-shut-folder notroot
seed; git branch old; echo n > n; git add n; git commit -qm n; mkdir ../shut; chmod 555 ../shut
--- then
$G worktree add -B old ../shut/wt main

=== refuse add-reset-with-a-lock
seed; git branch old; echo n > n; git add n; git commit -qm n; git worktree add -q ../gone; rm -rf ../gone; touch .git/refs/heads/old.lock
--- then
$G worktree add --relative-paths -f -B old ../gone main

=== check add-with-a-branch state
seed; echo n > n; git add n; git commit -qm n; git branch old main~1; git clone -q . ../far; git remote add o ../far; git fetch -q o; git config branch.autoSetupMerge always; for c in "-b a ../a" "-B old ../b main" "-B old2 ../c main~1" "--no-track -b d ../d o/main" "--track -b e ../e o/main" "../f o/main" "--relative-paths -b g ../g" "--no-checkout -b h ../h" "-q -b i ../i" "-f -B old ../j" "-b a ../k"; do $G worktree add $c 2>&1; echo rc=$?; done; git worktree list; cat .git/config; for b in a old g; do git reflog $b; done; git -C ../b status; cat .git/worktrees/b/logs/HEAD | cut -d' ' -f1-2,6-; ls .git/worktrees

=== refuse add-over-a-gone-one-with-a-filter
seed; echo 'f filter=x' > .gitattributes; git add .; git commit -qm attr; git config filter.x.smudge cat; git config filter.x.clean cat; git branch target HEAD~; git worktree add -q --no-checkout ../gone HEAD~; rm -rf ../gone
--- then
$G worktree add -f -B target ../gone main

=== refuse add-over-a-gone-one-in-a-shut-folder notroot
seed; mkdir ../shut; git worktree add -q ../shut/gone; rm -rf ../shut/gone; chmod 555 ../shut
--- then
$G worktree add -f --detach ../shut/gone

=== check add-over-a-gone-one state
seed; git worktree add -q ../gone; git worktree lock ../gone; rm -rf ../gone; $G worktree add ../gone 2>&1; echo rc=$?; $G worktree add -f ../gone 2>&1; echo rc=$?; $G worktree add -f -f -b other ../gone 2>&1; echo rc=$?; git worktree list; ls .git/worktrees; rm -rf ../gone; $G worktree add -f --detach ../gone 2>&1; echo rc=$?; git worktree list; ls .git/worktrees
