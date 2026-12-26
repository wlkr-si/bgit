=== setup
export LC_ALL=C TZ=UTC GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid
unset GIT_EDITOR GIT_CONFIG_COUNT XDG_CONFIG_HOME
seed() { git init -q -b main .; echo base > f; git add f; git commit -qm base; }
rc() { local x=$?; [ $x = 0 ] && echo rc=0 || echo rc=bad; }


=== check link-deep-restore state 
seed; mkdir -p a/b/c; echo v1 > a/b/c/g; git add a; git commit -qm deep; mkdir ../ext; mv a/b/c ../ext/c; rmdir a/b; ln -s ../../ext a/b; echo draft > a/b/c/g; "$G" restore --source=HEAD~ -- a >/dev/null 2>&1; rc; cat ../ext/c/g

=== refuse link-deep-restore-dot
seed; mkdir -p a/b/c; echo v1 > a/b/c/g; git add a; git commit -qm deep; mkdir ../ext; mv a/b/c ../ext/c; rmdir a/b; ln -s ../../ext a/b; echo draft > a/b/c/g 
--- then
 "$G" restore .

=== check link-deep-checkout state 
seed; mkdir -p a/b/c; echo v1 > a/b/c/g; git add a; git commit -qm deep; mkdir ../ext; mv a/b/c ../ext/c; rmdir a/b; ln -s ../../ext a/b; echo draft > a/b/c/g; "$G" checkout HEAD~ -- . >/dev/null 2>&1; rc; cat ../ext/c/g

=== check link-deep-add state 
seed; mkdir -p a/b/c; echo v1 > a/b/c/g; git add a; git commit -qm deep; mkdir ../ext; mv a/b/c ../ext/c; rmdir a/b; ln -s ../../ext a/b; echo draft > a/b/c/g; "$G" add -A >/dev/null 2>&1; rc; cat ../ext/c/g

=== check link-deep-commit-a state 
seed; mkdir -p a/b/c; echo v1 > a/b/c/g; git add a; git commit -qm deep; mkdir ../ext; mv a/b/c ../ext/c; rmdir a/b; ln -s ../../ext a/b; echo draft > a/b/c/g; "$G" commit -qam x >/dev/null 2>&1; rc; git ls-tree -r --name-only HEAD; cat ../ext/c/g

=== refuse link-deep-switch
seed; mkdir -p a/b/c; echo v1 > a/b/c/g; git add a; git commit -qm deep; mkdir ../ext; mv a/b/c ../ext/c; rmdir a/b; ln -s ../../ext a/b; echo draft > a/b/c/g; git branch o HEAD~; git stash list 
--- then
 "$G" switch o

=== check link-deep-switch-f state 
seed; git branch o; mkdir -p a/b; echo v1 > a/b/g; git add a; git commit -qm deep; mkdir ../ext; mv a/b ../ext/b; rmdir a; ln -s ../ext a; echo draft > a/b/g; "$G" switch -f o >/dev/null 2>&1; rc; cat ../ext/b/g

=== check file-to-dir-add-dot state 
seed; rm f; mkdir f; echo d > f/n; "$G" add . >/dev/null 2>&1; rc; "$G" commit -qm r; git fsck --full --strict; git ls-tree -r HEAD

=== check file-to-dir-commit-a state 
seed; rm f; mkdir f; echo d > f/n; "$G" commit -qam r >/dev/null 2>&1; rc; git ls-tree -r HEAD

=== check dir-to-file-add state 
seed; mkdir d; echo 1 > d/a; echo 2 > d/b; git add .; git commit -qm d; rm -r d; echo x > d; "$G" add -A >/dev/null 2>&1; "$G" commit -qm r; git fsck --full --strict; git ls-tree -r HEAD

=== check dir-to-link-nested state 
seed; mkdir -p d/e other; echo 1 > d/e/a; echo 2 > other/a; git add .; git commit -qm d; rm -r d/e; ln -s ../other d/e; "$G" add -A >/dev/null 2>&1; "$G" commit -qm r; git fsck --full --strict; git ls-tree -r HEAD

=== check dir-to-repo state 
seed; mkdir d; echo 1 > d/a; git add .; git commit -qm d; rm d/a; git init -q d; (cd d; echo z > z; git add z; git commit -qm z); "$G" add -A >/dev/null 2>&1; rc; git ls-files -s | cut -c1-6

=== check link-to-dir-switch state 
seed; git switch -qc o; ln -s f l; git add l; git commit -qm l; git switch -qc p; git rm -q l; mkdir l; echo 1 > l/a; git add l; git commit -qm d; "$G" switch o >/dev/null 2>&1; rc; "$G" switch p >/dev/null 2>&1; rc; cat f

=== check file-dir-switch-both-ways state 
seed; git switch -qc o; rm f; mkdir f; echo 1 > f/a; git add -A; git commit -qm d; "$G" switch main >/dev/null 2>&1; rc; "$G" switch o >/dev/null 2>&1; rc

=== check untracked-cache state 
seed; git update-index --untracked-cache; git status -s; echo n > n; "$G" add n >/dev/null 2>&1; rc; echo m > m; git status --porcelain

=== refuse split-index
seed; git update-index --split-index; echo n > n 
--- then
 "$G" add n

=== check index-v4 state 
seed; git update-index --index-version 4; mkdir d; echo n > d/n; "$G" add d >/dev/null 2>&1; rc

=== check status-conflict state 
seed; echo b > g; git add g; git commit -qm g; git switch -qc o; echo o > f; rm g; echo n > n; git add -A; git commit -qm o; git switch -q main; echo m > f; echo g2 > g; echo n2 > n; git add -A; git commit -qm m; git merge o >/dev/null 2>&1; "$G" status; "$G" status --porcelain; "$G" status -s; "$G" status --porcelain=v2

=== check status-conflict-resolved state 
seed; echo b > g; git add g; git commit -qm g; git switch -qc o; echo o > f; rm g; echo n > n; git add -A; git commit -qm o; git switch -q main; echo m > f; echo g2 > g; echo n2 > n; git add -A; git commit -qm m; git merge o >/dev/null 2>&1; echo r > f; echo r > n; "$G" add f n g >/dev/null 2>&1; rc; "$G" status; "$G" status --porcelain

=== check status-rename-mod state 
seed; mkdir d; seq 1 50 > d/a; git add .; git commit -qm a; git mv d/a d/b; echo x >> d/b; "$G" status; "$G" status --porcelain; "$G" status --porcelain=v2

=== check status-unborn state 
git init -q -b main .; echo 1 > a; git add a; mkdir d; echo 2 > d/b; "$G" status; "$G" status --porcelain

=== check status-exec state 
seed; chmod +x f; "$G" status; "$G" status --porcelain; git config core.filemode false; "$G" status --porcelain

=== check exec-bit state 
seed; chmod +x f; git commit -qam x; chmod -x f; "$G" restore f >/dev/null 2>&1; rc

=== check filemode-false state 
seed; git config core.filemode false; chmod +x f; echo n > f; "$G" add f >/dev/null 2>&1; rc

=== refuse marked-dir-to-file
seed; mkdir d; echo 1 > d/a; git add .; git commit -qm d; git switch -qc o; git rm -qr d; echo file > d; git add d; git commit -qm f; git switch -q main; git update-index --skip-worktree d/a; echo draft > d/a 
--- then
 "$G" switch o

=== refuse untracked-file-for-folder
seed; git switch -qc o; mkdir d; echo 1 > d/a; git add .; git commit -qm d; git switch -q main; echo mine > d 
--- then
 "$G" switch o

=== refuse untracked-folder-for-file
seed; git switch -qc o; echo 1 > d; git add .; git commit -qm d; git switch -q main; mkdir d; echo mine > d/x 
--- then
 "$G" switch o

=== check untracked-ignored state
{ seed; git switch -qc o; echo 1 > i; git add i; git commit -qm i; git switch -q main; echo i > .git/info/exclude; echo mine > i; } >/dev/null 2>&1
"$G" switch o 2>&1; echo rc=$?
