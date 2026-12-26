=== setup
export LC_ALL=C TZ=UTC GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid
unset GIT_EDITOR GIT_CONFIG_COUNT XDG_CONFIG_HOME
seed() { git init -q -b main .; echo base > f; git add f; git commit -qm base; }
rc() { local x=$?; [ $x = 0 ] && echo rc=0 || echo rc=bad; }


=== refuse unreadable-add notroot
seed; mkdir -p d/s; echo v1 > d/s/a; git add d; git commit -qm d; echo staged > d/s/a; git add d; echo working > d/s/a; chmod 000 d 
--- then
 "$G" add -A

=== refuse unreadable-commit notroot
seed; mkdir -p d/s; echo v1 > d/s/a; git add d; git commit -qm d; echo n > f; chmod 000 d 
--- then
 "$G" commit -qam x

=== refuse unreadable-mid notroot
seed; mkdir -p d/s/t; echo v1 > d/s/t/a; git add d; git commit -qm d; chmod 000 d/s 
--- then
 "$G" add -A

=== refuse restore-empty-source
seed; echo draft > f 
--- then
 "$G" restore --source= f

=== refuse restore-empty-source-s
seed; echo draft > f 
--- then
 "$G" restore -s "" f

=== refuse restore-slash-file
seed; echo draft > f 
--- then
 "$G" restore f/

=== refuse add-slash-file
seed; echo draft > f 
--- then
 "$G" add f/

=== refuse checkout-slash-file
seed; echo two > f; git commit -qam two; echo draft > f 
--- then
 "$G" checkout HEAD~ -- f/

=== refuse restore-unmerged
seed; echo 1 > g; git add g; git commit -qm g; git switch -qc o; echo o > f; git commit -qam o; git switch -q main; echo m > f; git commit -qam m; git merge o >/dev/null 2>&1; echo draft > g 
--- then
 "$G" restore .

=== refuse checkout-unmerged
seed; echo 1 > g; git add g; git commit -qm g; git switch -qc o; echo o > f; git commit -qam o; git switch -q main; echo m > f; git commit -qam m; git merge o >/dev/null 2>&1; echo draft > g 
--- then
 "$G" checkout -- f g

=== check restore-staged-unmerged state 
seed; git switch -qc o; echo o > f; git commit -qam o; git switch -q main; echo m > f; git commit -qam m; git merge o >/dev/null 2>&1; "$G" restore --staged f >/dev/null 2>&1; rc

=== check restore-staged-unborn state
{ git init -q -b main .; echo v > f; git add f; echo w > f; } >/dev/null 2>&1
"$G" restore --staged f 2>&1; echo rc=$?

=== check restore-staged-sparse state
{ seed; echo v2 > f; git commit -qam two; git update-index --skip-worktree f; } >/dev/null 2>&1
"$G" restore --source=HEAD~ --staged f 2>&1; echo rc=$?

=== check restore-gone-assumed state
{ seed; echo n > n; git add n; git commit -qm n; git update-index --assume-unchanged n; echo draft > n; } >/dev/null 2>&1
"$G" restore --source=HEAD~ -- n 2>&1; echo rc=$?

=== check restore-gone-skipped state
{ seed; echo n > n; git add n; git commit -qm n; git update-index --skip-worktree n; echo draft > n; } >/dev/null 2>&1
"$G" restore --source=HEAD~ -- n 2>&1; echo rc=$?

=== refuse add-outside
seed; echo secret > ../k 
--- then
 "$G" add -f ../k

=== refuse add-dotgit
seed 
--- then
 "$G" add -f .git/config

=== refuse add-dotgit-case
seed; mkdir d; echo x > d/.Git; echo y > d/y 
--- then
 "$G" add -A

=== refuse add-git-short
seed; mkdir d; echo x > "d/git~1" 
--- then
 "$G" add -A

=== refuse add-gitmodules-link
seed; ln -s f .gitmodules 
--- then
 "$G" add -A

=== refuse add-beyond-link
seed; mkdir d; echo v1 > d/a; git add d; git commit -qm d; echo staged > d/a; git add d; mv d ../e; ln -s ../e d 
--- then
 "$G" add d/a

=== refuse add-force-beyond-link
seed; mkdir ../e; echo secret > ../e/k; ln -s ../e l; git add l 
--- then
 "$G" add -f l/k

=== refuse add-in-submodule
seed; git init -q s; (cd s; echo 1>x; git add x; git commit -qm n; echo 2>y); git add s 2>/dev/null; git commit -qm s 
--- then
 "$G" add -f s/y

=== refuse add-in-nested
seed; git init -q s; (cd s; echo 1>x; git add x; git commit -qm n; echo 2>y) 
--- then
 "$G" add s/y

=== check add-force-nested state 
seed; git init -q n; (cd n; echo 1>x; git add x; git commit -qm n); "$G" add -f n >/dev/null 2>&1; rc

=== check add-force-ignored-dot state 
seed; echo i > .gitignore; echo 1 > i; "$G" add -f . >/dev/null 2>&1; rc

=== check add-force-ignored-dir state 
seed; echo "d/" > .gitignore; mkdir -p d/e; echo 1 > d/e/i; "$G" add -f d >/dev/null 2>&1; rc

=== check add-force-tracked state 
seed; echo two > f; "$G" add -f f >/dev/null 2>&1; rc

=== check checkout-B-current state 
seed; git switch -qc o; echo o > f; echo n > n; git add .; git commit -qm o; git switch -q main; "$G" checkout -B main o >/dev/null 2>&1; rc; git status --porcelain; git reflog --format=%gs main; git reflog --format=%gs HEAD

=== check switch-C-current state 
seed; git switch -qc o; echo o > f; echo n > n; git add .; git commit -qm o; git switch -q main; "$G" switch -C main o >/dev/null 2>&1; rc; git status --porcelain

=== check switch-C-other state 
seed; git switch -qc o; echo o > f; echo n > n; git add .; git commit -qm o; git switch -q main; git branch third; "$G" switch -C third o >/dev/null 2>&1; rc; git status --porcelain; git reflog --format=%gs third; git reflog --format=%gs HEAD

=== check switch-C-current-dirty state 
seed; git switch -qc o; echo o > f; echo n > n; git add .; git commit -qm o; git switch -q main; echo n2 > n; git add n; echo draft > d; "$G" switch -C main o >/dev/null 2>&1; rc; git status --porcelain

=== refuse switch-C-blocked
seed; git switch -qc o; echo o > f; echo n > n; git add .; git commit -qm o; git switch -q main; echo draft > f 
--- then
 "$G" switch -C main o

=== refuse switch-new-blocked
seed; git switch -qc o; echo o > f; echo n > n; git add .; git commit -qm o; git switch -q main; echo draft > f 
--- then
 "$G" switch -c new o

=== refuse switch-c-over-group
seed; git switch -qc o; echo o > f; echo n > n; git add .; git commit -qm o; git switch -q main; git branch g/h 
--- then
 "$G" switch -c g o

=== refuse switch-merging
seed; git switch -qc o; echo o > o; git add o; git commit -qm o; git switch -q main; git branch third; echo m > m; git add m; git commit -qm m; git merge --no-commit o >/dev/null 2>&1 
--- then
 "$G" switch third

=== check checkout-new-merging state
{ seed; git switch -qc o; echo o > o; git add o; git commit -qm o; git switch -q main; git branch third; echo m > m; git add m; git commit -qm m; git merge --no-commit o >/dev/null 2>&1; } >/dev/null 2>&1
"$G" checkout -b new 2>&1; echo rc=$?

=== refuse switch-picking
seed; git switch -qc o; echo o > o; git add o; git commit -qm o; git switch -q main; git branch third; echo m > m; git add m; git commit -qm m; git cherry-pick -n o >/dev/null 2>&1; git rev-parse o > .git/CHERRY_PICK_HEAD 
--- then
 "$G" switch third

=== refuse switch-rebasing
seed; git switch -qc o; echo o > o; git add o; git commit -qm o; git switch -q main; git branch third; echo m > m; git add m; git commit -qm m; GIT_SEQUENCE_EDITOR="sed -i.bak s/^pick/edit/" git rebase -qi HEAD~1 >/dev/null 2>&1 
--- then
 "$G" switch third

=== check force-conflict state
{ seed; git switch -qc o; echo o > o; git add o; git commit -qm o; git switch -q main; git branch third; echo m > m; git add m; git commit -qm m; echo other > o; git add o; git commit -qm c; git merge o >/dev/null 2>&1; } >/dev/null 2>&1
"$G" checkout -f third 2>&1; echo rc=$?

=== refuse ita-switch-f
seed; git branch o; echo precious > n; git add -N n 
--- then
 "$G" switch -f o

=== refuse ita-switch
seed; git switch -qc o; echo o > n; git add n; git commit -qm n; git switch -q main; echo precious > n; git add -N n 
--- then
 "$G" switch o

=== check ita-switch-elsewhere state 
seed; git branch o; echo precious > n; git add -N n; "$G" switch o >/dev/null 2>&1; rc

=== check sparse-switch state
{ seed; git branch o; mkdir a b; echo 1 > a/1; echo 2 > b/2; git add .; git commit -qm ab; git switch -q o; git sparse-checkout set a >/dev/null 2>&1; } >/dev/null 2>&1
"$G" switch main 2>&1; echo rc=$?

=== refuse sparse-add
seed; mkdir a b; echo 1 > a/1; echo 2 > b/2; git add .; git commit -qm ab; git sparse-checkout set a >/dev/null 2>&1; mkdir -p b; echo n > b/new 
--- then
 "$G" add b/new

=== refuse sparse-status
seed; mkdir a b; echo 1 > a/1; echo 2 > b/2; git add .; git commit -qm ab; git sparse-checkout set a >/dev/null 2>&1 
--- then
 "$G" status

=== refuse switch-extra
seed; git branch o; echo n > f 
--- then
 "$G" switch o -- f

=== refuse checkout-b-extra
seed; echo n > f 
--- then
 "$G" checkout -b new -- f

=== check sub-to-file-add state 
seed; git init -q s; (cd s; echo 1>x; git add x; git commit -qm n); git add s 2>/dev/null; git commit -qm s; rm -rf s; echo file > s; "$G" add -A >/dev/null 2>&1; rc; "$G" status --porcelain

=== check sub-to-file-status state 
seed; git init -q s; (cd s; echo 1>x; git add x; git commit -qm n); git add s 2>/dev/null; git commit -qm s; rm -rf s; echo file > s; "$G" status --porcelain

=== check sub-to-file-commit-a state 
seed; git init -q s; (cd s; echo 1>x; git add x; git commit -qm n); git add s 2>/dev/null; git commit -qm s; rm -rf s; echo file > s; "$G" commit -qam z >/dev/null 2>&1; rc; git ls-tree -r HEAD

=== check sub-to-file-restore state 
seed; git init -q s; (cd s; echo 1>x; git add x; git commit -qm n); git add s 2>/dev/null; git commit -qm s; rm -rf s; echo file > s; "$G" restore s >/dev/null 2>&1; rc

=== check sub-over-file state 
seed; git branch o; echo file > s; git add s; git commit -qm s; git switch -q o; git update-index --add --cacheinfo 160000,$(git rev-parse HEAD),s; git commit -qm sub; git switch -qf main; "$G" switch o >/dev/null 2>&1; rc

=== check sub-removed-empty state 
seed; git branch o; git update-index --add --cacheinfo 160000,$(git rev-parse HEAD),s; git commit -qm sub; mkdir s; "$G" switch o >/dev/null 2>&1; rc

=== check sub-removed-full state 
seed; git init -q s; (cd s; echo 1>x; git add x; git commit -qm n); git add s 2>/dev/null; git commit -qm s; git branch o HEAD~; "$G" switch o >/dev/null 2>&1; rc

=== refuse lock-linked-restore
seed; git branch o; echo n > n; git add n; git commit -qm n; git worktree add -q --detach ../w >/dev/null 2>&1; cd ../w; touch "$(git rev-parse --git-dir)/index.lock"; echo draft > f 
--- then
 "$G" restore f

=== refuse lock-linked-switch
seed; git branch o; echo n > n; git add n; git commit -qm n; git worktree add -q --detach ../w >/dev/null 2>&1; cd ../w; touch "$(git rev-parse --git-dir)/index.lock"; echo draft > f 
--- then
 "$G" switch o

=== refuse lock-linked-add
seed; git branch o; echo n > n; git add n; git commit -qm n; git worktree add -q --detach ../w >/dev/null 2>&1; cd ../w; touch "$(git rev-parse --git-dir)/index.lock"; echo draft > f 
--- then
 "$G" add f

=== refuse lock-restore-staged
seed; echo v > f; git add f; touch .git/index.lock 
--- then
 "$G" restore --staged --worktree f

=== check old-gc-log state
for v in 5.days 2.days never now; do rm -rf .git; git init -q -b main; echo a > a; git add a; git commit -qm a; git repack -q; echo b > b; git add b; git commit -qm b; git repack -q; echo why > .git/gc.log; python3 -c "import os, time; t = time.time() - 345600; os.utime('.git/gc.log', (t, t))"; "$G" -c gc.autopacklimit=1 -c gc.logexpiry="$v" gc --auto 2>&1 | grep -v "Auto\|See" | head -3; sleep 1; ls .git/objects/pack/*.pack | wc -l; done; rm -rf .git; git init -q -b main; git commit -q --allow-empty -m x
