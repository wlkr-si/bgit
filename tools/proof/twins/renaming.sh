=== setup
export LC_ALL=C TZ=UTC GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid
unset GIT_EDITOR GIT_CONFIG_COUNT XDG_CONFIG_HOME
export HOME=$(dirname "$PWD")/home; mkdir -p "$HOME"; export Z=$(dirname "$PWD") GIT_SSH_COMMAND="$GIT_SSH" GIT_CONFIG_GLOBAL=$HOME/.gitconfig
printf '[user]\n\tname = T\n\temail = t@example.invalid\n[gc]\n\tauto = 0\n[maintenance]\n\tauto = false\n[init]\n\tdefaultBranch = main\n[advice]\n\tdetachedHead = false\n' > "$GIT_CONFIG_GLOBAL"
seed() { git init -q -b main .; for i in 1 2 3; do echo base > f$i; done; mkdir d; echo d > d/one; git add .; git commit -qm base; }
far() { git init -q --bare -b main ../far; git remote add origin "ssh://x$(cd ../far && pwd)"; git push -q -u origin main 2>/dev/null; }
other() { git clone -q ../far ../o 2>/dev/null; ( cd ../o; eval "$1" ); rm -rf ../o; }
hook() { mkdir -p .git/hooks; printf '#!/bin/sh\n%s\n' "$2" > .git/hooks/$1; chmod +x .git/hooks/$1; }
export -f seed far other hook
state() { [ -d .git ] || return 0; echo "--HEAD"; cat .git/HEAD; git rev-parse -q --verify HEAD; git for-each-ref; git status --porcelain; cat .git/FETCH_HEAD .git/ORIG_HEAD .git/config 2>/dev/null; ls -A; (cd .git && find logs -type f | sort | while read -r f; do echo "[$f]"; cut -f2- "$f"; done); git fsck 2>&1 | grep -v dangling; }

=== refuse M-worktree-target
seed; git branch -q other; echo n > f; git commit -qam n; git worktree add -q ../w other
--- then
$G branch -M main other

=== refuse M-worktree-source
seed; git branch -q other; echo n > f; git commit -qam n; git worktree add -q ../w other
--- then
$G branch -M other zz

=== check M-in-worktree state
seed; git branch -q other; echo n > f; git commit -qam n; git worktree add -q ../w other; cd ../w; $G branch -M zz 2>&1; git status -sb; cat $(git rev-parse --git-path logs/HEAD); cd ../in; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check M-config-both state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; git branch other; git config branch.other.description keep; git config branch.main.description mine; $G branch -M other 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check M-config-comment state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; printf '# note\n[branch "main"] ; tail\n\tdescription = x\n' >> .git/config; $G branch -M trunk 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check M-unborn state
git init -q -b master .; $G branch -M main; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check m-unborn state
git init -q -b master .; $G branch -m main; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check M-detached state
seed; git branch -q other; echo n > f; git commit -qam n; git switch -q --detach; $G branch -M main zz 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== refuse M-detached-one
seed; git branch -q other; echo n > f; git commit -qam n; git switch -q --detach
--- then
$G branch -M zz

=== check M-packed state
seed; git branch -q other; echo n > f; git commit -qam n; git pack-refs --all; $G branch -M other 2>&1; git gc -q; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check M-into-folder state
{ seed; git branch -q other; echo n > f; git commit -qam n; } >/dev/null 2>&1
$G branch -M other other/deep 2>&1; echo rc=$?

=== check M-folder-to-parent state
{ seed; git branch -q other; echo n > f; git commit -qam n; git branch a/b; } >/dev/null 2>&1
$G branch -M a/b a 2>&1; echo rc=$?

=== refuse M-under-taken
seed; git branch -q other; echo n > f; git commit -qam n; git branch a
--- then
$G branch -M other a/b

=== refuse M-group-taken
seed; git branch -q other; echo n > f; git commit -qam n; git branch a/b
--- then
$G branch -M other a

=== check M-no-log state
seed; git branch -q other; echo n > f; git commit -qam n; rm .git/logs/refs/heads/main; $G branch -M other 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check M-log-off state
seed; git branch -q other; echo n > f; git commit -qam n; git config core.logAllRefUpdates false; $G branch -M other 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check M-missing state
seed; git branch -q other; echo n > f; git commit -qam n; $G branch -M nope zz 2>&1 | wc -l; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== refuse M-three
seed; git branch -q other; echo n > f; git commit -qam n
--- then
$G branch -M a b c

=== refuse M-none
seed; git branch -q other; echo n > f; git commit -qam n
--- then
$G branch -M

=== check M-same-other state
seed; git branch -q other; echo n > f; git commit -qam n; $G branch -M other other 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check M-previous state
seed; git branch -q other; echo n > f; git commit -qam n; git switch -q other; $G branch -M main zz; git switch -q - 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check M-upstream state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; git branch t origin/main; $G branch -M t u 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check M-followed state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; git branch --track loc main 2>/dev/null >&2; $G branch -M main trunk 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check M-reset-head state
seed; git branch -q other; echo n > f; git commit -qam n; git reflog expire --expire=now --all; $G branch -M zz 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check fetch-forced state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); git fetch -q; (cd ../s; git reset -q --hard HEAD~1; echo z > z; git add z; git commit -qm z; git push -qf ../far main); $G fetch origin main 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check fetch-slash state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; git branch a/b; git push -q ../far a/b); $G fetch origin a/b 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check fetch-other-remote state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); git remote rename origin up 2>/dev/null; $G fetch up main 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check fetch-tagopt state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); git config remote.origin.tagOpt --tags; $G fetch origin main 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check fetch-notags state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); git config remote.origin.tagOpt --no-tags; $G fetch origin main 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check fetch-prune-setting state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); git fetch -q; (cd ../s; git push -q ../far :side); git config fetch.prune true; $G fetch origin main 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check fetch-single state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git branch side; git push -q ../far main side); git clone -q --single-branch "ssh://x$(cd ../far; pwd)" .; $G fetch origin side 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check fetch-head-word state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags)
$G fetch origin HEAD

=== check fetch-quiet state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); $G fetch -q origin main 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== refuse fetch-d-f
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; git push -q ../far main:x); git fetch -q; (cd ../s; git push -q ../far :x; git push -q ../far main:x/y)
--- then
$G fetch origin x/y

=== check fetch-two-names state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags)
$G fetch origin main side

=== check fetch-shallow state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; for i in 1 2 3; do echo $i > f; git add f; git commit -qm $i; done; git push -q ../far main); git clone -q --depth 1 "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo 4 > f; git commit -qam 4; git push -q ../far main); $G fetch origin main 2>&1; cat .git/shallow; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check pull-forced state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); git pull -q; (cd ../s; git reset -q --hard HEAD~1; git push -qf ../far main); $G pull origin main 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check pull-dirty-elsewhere state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); echo u > u; $G pull origin main 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check pull-dirty-same state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); echo mine > f; $G pull origin main >/dev/null 2>&1; cat f; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check pull-staged-same state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); echo mine > f; git add f; $G pull origin main >/dev/null 2>&1; cat f; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check pull-untracked-in-way state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo theirs > new; git add new; git commit -qm new; git push -q ../far main); echo mine > new; $G pull origin main >/dev/null 2>&1; cat new; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check pull-worktree state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; git worktree add -qb wt ../w; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); cd ../w; $G pull origin main 2>&1; git log --oneline; cd ../in; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check pull-rebase-setting state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; git config pull.rebase true; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); $G pull origin main 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check pull-ff-only-flag state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); $G pull --ff-only origin main 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check pull-ahead state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; echo l > l; git add l; git commit -qm l; $G pull origin main 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check pull-stat-off state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); git config merge.stat false; $G pull origin main 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check pull-renames state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; mkdir d; git mv f d/f; printf 'x\n' > n; chmod +x n; git add n; git commit -qm mv; git push -q ../far main); $G pull origin main 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check pull-hook state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); hook post-merge 'echo merged $@ >> ../../ran'; $G pull origin main 2>&1; cat ../ran; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check pull-detached state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); git switch -q --detach
$G pull origin main

=== check many-new state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; for i in $(seq 40); do git branch b$i; git branch g$((i%5))/x$i; done; git push -q ../far --all); $G fetch 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check many-mixed state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; for i in $(seq 40); do git branch b$i; done; git push -q ../far --all); git fetch -q; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); (cd ../s; for i in $(seq 1 20); do git branch -f b$i main; done; for i in $(seq 60); do git branch c$i; git tag t$i; done; git push -q ../far --all --tags); $G fetch 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check many-again state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; for i in $(seq 40); do git branch b$i; done; git push -q ../far --all); $G fetch -q; git pack-refs --all; $G fetch 2>&1; git gc -q; git for-each-ref | wc -l; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check many-prune-to-folder state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; for i in $(seq 30); do git branch b$i; done; git push -q ../far --all); git fetch -q; (cd ../s; for i in $(seq 30); do git push -q ../far :b$i; git branch -D b$i; git branch b$i/in; done; git push -q ../far --all) >/dev/null 2>&1; $G fetch -p 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check many-packed-with-tags state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; git tag -a -m t zz; git pack-refs --all; (cd ../s; for i in $(seq 30); do git branch b$i; done; git push -q ../far --all); $G fetch 2>&1; git show-ref -d; cat .git/packed-refs | grep '\^'; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== refuse many-latin1 linux
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; h=$(git rev-parse HEAD); for x in 351b 350c 352a; do git update-ref "refs/heads/$(printf "x\\$x")" $h; done; git pack-refs --all; (cd ../s; for i in $(seq 30); do git branch b$i; done; git push -q ../far --all)
--- then
$G fetch -q

=== check layout-unset state
seed; git branch -q topic; git branch -q up; printf '[branch "topic"]\n\tremote = .\n\t[branch "main"]\n  \n[branch "topic"]\n\tmerge = refs/heads/up\n[merge]\n\tff = true\n' >> .git/config; $G branch --unset-upstream topic 2>&1; echo rc=$?; cat .git/config

=== check layout-half state
seed; git branch -q topic; git branch -q up; printf '[branch "topic"]\n\tremote = .\n' >> .git/config; $G branch --unset-upstream topic 2>&1; echo rc=$?; git switch -q --detach; $G branch --unset-upstream 2>&1; echo rc=$?; cat .git/config

=== check layout-follow state
seed; git branch -q topic; git branch -q up; printf '[branch "topic"]\n\trebase = true\n[merge]\n\tff = true\n[branch "topic"]\n\tmerge = refs/heads/main\n[branch "topic"]\n\tdescription = d\n' >> .git/config; $G branch -u up topic 2>&1; echo rc=$?; cat .git/config

=== check layout-copy state
seed; git branch -q topic; git branch -q up; printf '[branch "topic"] # why\n\tremote = .\n[merge]\n\tff = true\n[branch "topic"]\n\tmerge = refs/heads/up\n' >> .git/config; $G branch -c topic new 2>&1; echo rc=$?; cat .git/config

=== refuse layout-open-end
seed; git branch -q topic; git branch -q up; printf '[branch "topic"]\n\tdescription = d' >> .git/config
--- then
$G branch -c topic new

=== check layout-crowded state
seed; git branch -q topic; git branch -q up; printf '[branch "topic"] rebase = true\n' >> .git/config; $G branch -u up topic; echo rc=$?; cat .git/config

=== check word-dash state
seed; git branch -q topic; git branch -q other; git update-ref refs/remotes/far/x HEAD; git switch -q topic; git switch -qc cur; git branch -q -u main topic; git branch -q -u topic cur; for a in '-d -' '-D -' '--unset-upstream -' '-d far/x' '-d nope'; do $G branch $a 2>&1; echo "$a rc=$?"; done

=== check word-head state
seed; git branch -q topic; git branch -q other; git update-ref refs/remotes/far/x HEAD; git switch -q topic; git switch -qc cur; git branch -q -u main topic; git branch -q -u topic cur; $G branch -u other HEAD 2>&1; echo rc=$?; cat .git/config; $G branch --unset-upstream HEAD 2>&1; echo rc=$?; cat .git/config

=== check word-earlier-upstream state
seed; git branch -q topic; git branch -q other; git update-ref refs/remotes/far/x HEAD; git switch -q topic; git switch -qc cur; git branch -q -u main topic; git branch -q -u topic cur; $G branch -u other '@{-1}@{u}' 2>&1; echo rc=$?; $G branch --unset-upstream '@{-1}@{upstream}' 2>&1; echo rc=$?; $G branch -c '@{-1}' copy 2>&1; echo rc=$?; cat .git/config; $G switch -q '@{-1}@{u}' 2>&1; echo rc=$?; $G branch -m '@{-1}@{u}' new 2>&1; echo rc=$?; cat .git/config; git status -sb

=== check word-reflog state
seed; git branch -q other; git switch -qc topic; echo t > g; git add g; git commit -qm t; git update-ref refs/remotes/far/x main; git config remote.far.url x; git config remote.far.fetch '+refs/heads/*:refs/remotes/far/*'; git switch -q other; git branch -q -u main; git switch -q main; git branch -q -u far/x topic; for c in 'switch -d @{-1}' 'switch -q topic' 'switch -q main' 'checkout @{-1}@{u}' 'switch -c n1 topic@{u}' 'switch -q main' 'switch -C main' 'checkout -B main' 'switch -t -c n2 @{-2}'; do $G $c 2>&1; echo "$c rc=$?"; done; cut -f2 .git/logs/HEAD; tail -n 1 .git/logs/refs/heads/n1 .git/logs/refs/heads/n2 | cut -f2

=== check word-follow-before state
seed; git branch -q other; git switch -qc topic; echo t > g; git add g; git commit -qm t; git update-ref refs/remotes/far/x main; git config remote.far.url x; git config remote.far.fetch '+refs/heads/*:refs/remotes/far/*'; git switch -q other; git branch -q -u main; git switch -q main; for c in 'switch -C other topic' 'switch -C other far/x' 'switch -C topic main' 'checkout --orphan zz'; do git config branch.zz.remote .; git config branch.zz.merge refs/heads/main; $G $c 2>&1; echo "$c rc=$?"; done; cat .git/config

=== check word-track-nothing state
seed; git branch -q other; git switch -qc topic; echo t > g; git add g; git commit -qm t; git update-ref refs/remotes/far/x main; git config remote.far.url x; git config remote.far.fetch '+refs/heads/*:refs/remotes/far/*'; git switch -q other; git branch -q -u main; git switch -q main; $G checkout -t 2>&1; echo rc=$?; $G checkout -t -- 2>&1; echo rc=$?

=== refuse word-by-date
seed; git branch -q other; git switch -qc topic; echo t > g; git add g; git commit -qm t; git update-ref refs/remotes/far/x main; git config remote.far.url x; git config remote.far.fetch '+refs/heads/*:refs/remotes/far/*'; git switch -q other; git branch -q -u main; git switch -q main; 
--- then
$G checkout 'topic@{yesterday}' f

=== refuse word-base-of-two
seed; git branch -q other; git switch -qc topic; echo t > g; git add g; git commit -qm t; git update-ref refs/remotes/far/x main; git config remote.far.url x; git config remote.far.fetch '+refs/heads/*:refs/remotes/far/*'; git switch -q other; git branch -q -u main; git switch -q main; 
--- then
$G switch -d main...topic

=== check flags-force-keeps state
seed; echo w >> f; echo n > n; git add n; for c in 'switch -f -c one' 'switch --discard-changes -C two' 'switch -f -d'; do $G $c 2>&1; echo "$c rc=$?"; git status -s; done; $G switch -f -C two HEAD 2>&1; echo rc=$?; git status -s

=== check flags-apart state
seed; echo z > f; git add f; git commit -qm z; git update-ref refs/remotes/far/x HEAD; git config remote.far.url x; git config remote.far.fetch '+refs/heads/*:refs/remotes/far/*'; git branch -q other; for c in '--overlay' '--overlay other' '--ours' '--ours other' '-l f' '--no-track' '--no-track other' '--no-track -- f' '--no-track far/x f' '-d --no-track far/x' '--no-overlay -b n' '-f --theirs f' '--orphan n --no-track' '--no-track far/x'; do $G checkout $c 2>&1; echo "$c rc=$?"; done; cat .git/config; $G switch --no-track other 2>&1; echo rc=$?

=== check flags-orphan-leaves state
seed; git switch -q -d; $G switch --orphan n1 2>&1; git switch -q -d main; echo b > f; git commit -qam lost; $G switch --orphan n2 2>&1; git switch -q -d main; $G checkout -l --orphan n3 2>&1; git status -sb

=== check flags-branch-odd state
seed; git branch -q other; for c in '-c main' '-C main main' '-d main' '-D main' '--no-column --column' '--column --no-column'; do $G branch $c 2>&1; echo "$c rc=$?"; done; cut -f2 .git/logs/HEAD; git switch -q -d; $G branch --list HEAD; $G branch --list 'H*'; $G branch --list main; git switch -q --orphan un; $G branch -D un 2>&1; echo rc=$?

=== check carried-put-back state
seed; mkdir d; echo 1 > d/x; echo 1 > k; git add .; git commit -qm d; git branch other; echo 2 > d/x; echo 2 > k; chmod +x k; git add .; echo 1 > d/x; for c in checkout 'checkout main' 'switch other' 'checkout HEAD' 'switch -d'; do (cd d; $G $c 2>/dev/null; echo "$c rc=$?"); done; git rm -q --cached k; $G checkout; rm d/x; $G checkout

=== check status-where-a-file-was state
git init -q -b main .; echo 1 > d; echo 2 > z; git add .; git commit -qm x; rm d; mkdir -p d/e; echo 3 > d/b; for at in d d/e; do for c in 'status' 'status -s' 'status --porcelain=v2' 'commit -m x' 'status -z'; do (cd $at; $G $c 2>&1); echo "$at $c rc=$?"; done; done

=== check sparse-empty-folder state
git init -q -b main .; echo 1 > a; git add .; git commit -qm x; git switch -q -c two; mkdir -p d/e k; echo 2 > d/e/y; echo 3 > k/z; git add .; git commit -qm y; git sparse-checkout set --no-cone '/*' '!/d/'; mkdir -p d/e; $G checkout -f main 2>&1; find . -path ./.git -prune -o -print | sort; git switch -q two; mkdir -p d/e; $G switch main 2>&1; find . -path ./.git -prune -o -print | sort

=== check sparse-folder-for-file state
git init -q -b main .; mkdir d; echo 1 > d/e; echo a > a; git add .; git commit -qm x; git switch -q -c two; git rm -q d/e; mkdir -p d/e; echo t > d/e/y; git add .; git commit -qm y; git switch -q main; git sparse-checkout set --no-cone '/*' '!/d/'; mkdir -p d/e; echo mine > d/e/y; $G switch --discard-changes two 2>&1; echo rc=$?; cat d/e/y; git ls-files -t
