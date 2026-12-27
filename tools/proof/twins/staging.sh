=== setup
export LC_ALL=C TZ=UTC GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid
unset GIT_EDITOR GIT_CONFIG_COUNT XDG_CONFIG_HOME
seed() { git init -q -b main .; echo base > f; git add f; git commit -qm base; }
rc() { local x=$?; [ $x = 0 ] && echo rc=0 || echo rc=bad; }

=== check edited-rules state
seed; printf "a\nb\n" > w.txt; git add .; git commit -qm w; git switch -qc o; printf "a\nc\n" > w.txt; git commit -qam c; git switch -q main; echo "*.txt eol=crlf" > .gitattributes; git add .gitattributes; echo "*.txt -text" > .gitattributes; "$G" switch o; rc; od -c w.txt

=== check unstaged-rules state
seed; echo "#" > .gitattributes; printf "a\nb\n" > w.txt; git add .; git commit -qm w; git switch -qc o; printf "a\nc\n" > w.txt; git commit -qam c; git switch -q main; echo "*.txt eol=crlf" > .gitattributes; "$G" switch o; rc; od -c w.txt

=== check untracked-rules state
seed; printf "a\nb\n" > w.txt; git add .; git commit -qm w; git switch -qc o; printf "a\nc\n" > w.txt; git commit -qam c; git switch -q main; echo "*.txt eol=crlf" > .gitattributes; "$G" switch o; rc; od -c w.txt

=== check removed-rules state
seed; echo "*.txt eol=crlf" > .gitattributes; printf "a\nb\n" > w.txt; git add .; git commit -qm w; rm .gitattributes; printf "a\nc\n" > x.txt; "$G" add -A .; rc; git ls-files -s

=== check deleted-rules-add state
seed; echo "*.txt text" > .gitattributes; git add .; git commit -qm w; rm .gitattributes; printf "a\r\nc\r\n" > x.txt; "$G" add x.txt; rc

=== check restore-source state
seed; printf "a\nb\n" > w.txt; git add .; git commit -qm w; echo "*.txt eol=crlf" > .gitattributes; git add .; git commit -qm a; git rm -q .gitattributes; git commit -qm r; "$G" restore --source=HEAD~ .gitattributes w.txt; rc; od -c w.txt; git status --porcelain

=== check restore-source-back state
seed; printf "a\nb\n" > w.txt; echo "*.txt eol=crlf" > .gitattributes; git add .; git commit -qm a; git rm -q .gitattributes; git commit -qm r; rm w.txt; "$G" checkout HEAD~ -- w.txt .gitattributes; rc; od -c w.txt; git status --porcelain

=== check renormal-status state
seed; printf "a\r\nb\r\n" > w; git add w; git commit -qm w; echo "* text" > .gitattributes; git add .gitattributes; git commit -qm t; sleep 1.1; touch w; "$G" status --porcelain; "$G" commit -qam norm; rc

=== check renormal-auto state
seed; printf "a\r\nb\r\n" > w; git add w; git commit -qm w; echo "* text=auto" > .gitattributes; git add .gitattributes; git commit -qm t; sleep 1.1; touch w; "$G" status --porcelain; "$G" commit -qam norm; rc

=== check renormal-ident state
seed; printf "\$Id: zz \$\n" > w; git add w; git commit -qm w; echo "* ident" > .gitattributes; git add .gitattributes; git commit -qm t; sleep 1.1; touch w; "$G" status --porcelain; rc

=== check sub-carried state
seed; git init -q s; (cd s; echo 1>x; git add x; git commit -qm n); git add s 2>/dev/null; git commit -qm s; git branch o; echo edit > s/x; "$G" switch o; rc

=== check sub-diff-clean state
seed; git init -q s; (cd s; echo 1>x; git add x; git commit -qm n); git add s 2>/dev/null; git commit -qm s; echo e >> f; "$G" diff; "$G" status --porcelain; rc

=== refuse sub-diff-dirty
seed; git init -q s; (cd s; echo 1>x; git add x; git commit -qm n); git add s 2>/dev/null; git commit -qm s; echo edit > s/x
--- then
"$G" diff

=== check cwd-becomes-file state
seed; git switch -qc o; echo o > d; git add .; git commit -qm o; git switch -q main; mkdir -p d/e; (cd d/e; "$G" switch o; rc); (cd d/e 2>/dev/null && pwd | sed "s/.*in//")

=== check restore-empty-dir state
seed; rm f; mkdir -p f/a/b; "$G" restore .; rc; cat f; git status --porcelain

=== check symlinks-off state
seed; git switch -qc o; ln -s f l; git add l; git commit -qm l; git switch -q main; git config core.symlinks false; "$G" switch o; rc; cat l; echo; "$G" status --porcelain; printf g > l; "$G" status --porcelain; "$G" add -A; rc; git ls-files -s; "$G" commit -qm g; rm l; "$G" restore --source=HEAD~ l; rc; cat l

=== refuse config-latin1-switch
seed; git init -q --bare ../r.git; git remote add origin ../r.git; git push -q origin main:side; git fetch -q; printf "[user]\n\tname = Jos\351\n[keep]\n\tme = yes\n" >> .git/config
--- then
"$G" switch side

=== refuse config-latin1-track
seed; git init -q --bare ../r.git; git remote add origin ../r.git; git push -q origin main:side; git fetch -q; printf "[user]\n\tname = Jos\351\n[keep]\n\tme = yes\n" >> .git/config
--- then
"$G" branch side origin/side

=== refuse latin1-filter
seed; git config filter.up.clean "tr a-z A-Z"; printf "[user]\n\tname = Jos\351\n" >> .git/config; echo "n filter=up" > .gitattributes; echo hello > n
--- then
"$G" add n

=== refuse latin1-ignore
seed; echo "*.key" > "$R/ig3"; git config core.excludesFile "$R/ig3"; printf "[user]\n\tname = Jos\351\n" >> .git/config; echo secret > a.key
--- then
"$G" add -A

=== refuse latin1-crlf
seed; git config core.autocrlf true; printf "[user]\n\tname = Jos\351\n" >> .git/config; printf "a\r\n" > n
--- then
"$G" add n

=== refuse staged-under-file
seed; git switch -qc o; echo theirs > d; git add d; git commit -qm d; git switch -q main; mkdir d; echo staged-only > d/x; git add d/x; rm -r d
--- then
"$G" switch o

=== refuse staged-under-file-pull
seed; git clone -q . ../far; (cd ../far; echo theirs > d; git add .; git commit -qm a); git remote add origin ../far; git config branch.main.remote origin; git config branch.main.merge refs/heads/main;  git config remote.origin.fetch "+refs/heads/*:refs/remotes/origin/*"; mkdir d; echo staged-only > d/x; git add d/x; rm -r d; git fetch -q
--- then
"$G" pull -q

=== check ita-git-commit state
seed; git switch -qc o; mkdir q; echo o > q/a1; echo z > q/z1; git add .; git commit -qm o; git switch -q main; mkdir q; echo p > q/n; git add -N q/n; "$G" switch o >/dev/null 2>&1; rc; echo more > f; git add f; git commit -qm more; rc; git ls-tree -r HEAD; git fsck --full 2>&1

=== check pull-ita state
seed; git clone -q . ../far; (cd ../far; mkdir q; echo o > q/a1; echo z > q/z1; git add .; git commit -qm a); git remote add origin ../far; git config remote.origin.fetch "+refs/heads/*:refs/remotes/origin/*"; git config branch.main.remote origin; git config branch.main.merge refs/heads/main; mkdir q; echo p > q/n; git add -N q/n; "$G" pull -q; rc; echo more > f; git commit -qm more f; git add f; git commit -qm more; git fsck --full; git ls-tree -r HEAD

=== refuse attr-space-class
seed; git config filter.up.clean "tr a-z A-Z"; git config filter.up.smudge "tr A-Z a-z"; echo "my[[:space:]]photo.psd filter=up -text" > .gitattributes; echo hello > "my photo.psd"
--- then
"$G" add -A

=== refuse lfs-space-switch
seed; git config filter.lfs.clean "tr a-z A-Z"; git config filter.lfs.smudge "tr A-Z a-z"; git switch -qc o; echo "my[[:space:]]photo.psd filter=lfs diff=lfs merge=lfs -text" > .gitattributes; echo hello > "my photo.psd"; git add -A; git commit -qm p; git switch -q main
--- then
"$G" switch o

=== refuse attr-quoted-filter
seed; git config filter.up.clean "tr a-z A-Z"; echo "\"my photo.psd\" filter=up" > .gitattributes; echo hello > "my photo.psd"
--- then
"$G" add -A

=== check attr-quoted state
seed; echo "\"my run.bat\" eol=crlf" > .gitattributes; printf "a\nb\n" > "my run.bat"; git add -A; git commit -qm a; git switch -qc o; printf "a\nc\n" > "my run.bat"; git commit -qam c; "$G" switch -q main; rc; od -c "my run.bat"

=== check ignore-braces state
seed; echo "*.{log,tmp}" > .gitignore; echo 1 > notes.log; echo 2 > notes.md; "$G" add -A; rc; git status --porcelain --ignored

=== refuse deep
seed; p=$(printf "d/%.0s" $(seq 1 210)); mkdir -p "$p"; echo x > "$p/x"
--- then
"$G" add -A

=== check gitattributes-minus-text state
seed; git config core.autocrlf true; git switch -qc o; echo "* -text" > .gitattributes; echo x > x; git -c core.autocrlf=false add .; git commit -qm a; git switch -q main; "$G" switch o; rc; git status --porcelain; od -c .gitattributes

=== check gitattributes-minus-text-pull state
seed; git clone -q . ../far; (cd ../far; echo "* -text" > .gitattributes; git add .; git commit -qm a); git config core.autocrlf true; git remote add origin ../far; git config remote.origin.fetch "+refs/heads/*:refs/remotes/origin/*"; git config branch.main.remote origin; git config branch.main.merge refs/heads/main; "$G" pull -q; rc; git status --porcelain

=== check gitattributes-own-eol state
seed; git switch -qc o; echo "* text eol=crlf" > .gitattributes; echo x > x; git add .; git commit -qm a; git switch -q main; "$G" switch o; rc; od -c .gitattributes; od -c x

=== refuse submodule-dirty
seed; git init -q s; (cd s; echo 1>x; git add x; git commit -qm n); git add s 2>/dev/null; git commit -qm s; echo edit > s/x
--- then
"$G" status --porcelain

=== refuse submodule-untracked
seed; git init -q s; (cd s; echo 1>x; git add x; git commit -qm n); git add s 2>/dev/null; git commit -qm s; echo edit > s/new
--- then
"$G" status --porcelain

=== check bracket-restore-gone state
seed; mkdir -p "app/[id]"; echo p > "app/[id]/page.tsx"; git add .; git commit -qm p; rm "app/[id]/page.tsx"; "$G" restore "app/[id]/page.tsx"; rc

=== check bracket-restore-other state
seed; mkdir -p "app/[id]" app/i; echo p > "app/[id]/page.tsx"; echo q > app/i/page.tsx; git add .; git commit -qm p; rm "app/[id]/page.tsx"; echo draft > app/i/page.tsx; "$G" restore "app/[id]/page.tsx"; rc

=== check bracket-add-gone state
seed; mkdir -p "app/[id]"; echo p > "app/[id]/page.tsx"; git add .; git commit -qm p; rm "app/[id]/page.tsx"; "$G" add "app/[id]/page.tsx"; rc

=== check bracket-restore-source state
seed; mkdir -p "app/[id]"; echo p > "app/[id]/page.tsx"; git add .; git commit -qm p; git rm -rq app; git commit -qm gone; "$G" checkout HEAD~ -- "app/[id]/page.tsx"; rc

=== check bracket-status-gone state
seed; mkdir -p "app/[id]"; echo p > "app/[id]/page.tsx"; git add .; git commit -qm p; rm "app/[id]/page.tsx"; "$G" status --porcelain "app/[id]/page.tsx"; rc

=== check nested-over-file state
seed; echo x > d; git add d; git commit -qm d; git switch -qc o; git rm -q d; mkdir -p d/x; echo a > d/a; echo y > d/x/y; git add d; git commit -qm dir; git switch -q main; "$G" switch o; rc

=== check interrupted-commit state
seed; echo e > f; printf "#!/bin/sh\nsleep 1\n" > .git/hooks/pre-commit; chmod +x .git/hooks/pre-commit; if [ "$G" = git ]; then timeout -s INT 0.4 git commit -qam x; else timeout -s INT 0.4 "$G" commit -qam x; fi; sleep 1.2; ls .git | grep lock$; git add f; rc

=== check interrupted-term state
seed; echo e > f; printf "#!/bin/sh\nsleep 1\n" > .git/hooks/pre-commit; chmod +x .git/hooks/pre-commit; timeout -s TERM 0.4 "$G" commit -qam x; sleep 1.2; ls .git | grep lock$; git add f; rc

=== check config-one-line state
seed; printf "[core] autocrlf = true\n" >> .git/config; printf "a\r\nb\r\n" > n; "$G" add n; rc; git show :n | od -c

=== check excludesfile-samesec state
seed; printf "*.key\n" > "$R/ig2"; printf "[Core] excludesFile = $R/ig2\n" >> .git/config; echo s > a.key; "$G" add -A; rc

=== check config-system state
seed; echo "*.key" > "$R/ig5"; printf "[core]\n\texcludesFile = $R/ig5\n" > "$R/sys"; unset GIT_CONFIG_NOSYSTEM; export GIT_CONFIG_SYSTEM=$R/sys; echo s > a.key; "$G" add -A; rc

=== check status-dot-and-name state
seed; mkdir a; echo 1 > a/x; git add .; git commit -qm a; echo 2 > a/x; echo 2 > f; "$G" status --porcelain a .; rc

=== check ita-restore-dot state
seed; echo precious > n; git add -N n; echo e > f; "$G" restore .; rc; cat n; git status --porcelain

=== check config-mode state
seed; git init -q --bare ../r.git; git remote add origin ../r.git; git push -q origin main:side; git fetch -q; chmod 600 .git/config; "$G" switch side; rc; stat -c %a .git/config

=== check config-link state
seed; git init -q --bare ../r.git; git remote add origin ../r.git; git push -q origin main:side; git fetch -q; mv .git/config ../shared; ln -s ../../shared .git/config; "$G" switch side; rc; [ -L .git/config ] && echo link; grep -c side ../shared

=== check empty-dir-in-way state
seed; git switch -qc o; echo o > d; git add .; git commit -qm o; git switch -q main; mkdir -p d/e; "$G" switch o; rc

=== check empty-dirs-inside state
seed; mkdir d; echo 1 > d/a; git add .; git commit -qm d; git switch -qc o; git rm -rq d; echo file > d; git add d; git commit -qm f; git switch -q main; mkdir d/empty; "$G" switch o; rc

=== check ignored-in-dir state
{ seed; echo "*.o" > .gitignore; mkdir d; echo 1 > d/a; git add .; git commit -qm d; git switch -qc o; git rm -rq d; echo file > d; git add d; git commit -qm f; git switch -q main; echo obj > d/a.o; } >/dev/null 2>&1
"$G" switch o 2>&1; echo rc=$?

=== check status-folder-over-file state
seed; rm f; mkdir f; echo 1 > f/x; "$G" status --porcelain; rc

=== check cwd-gone state
seed; mkdir a; echo 1 > a/x; git add .; git commit -qm a; git branch keep; git switch -qc o; git rm -rq a; git commit -qm g; git switch -q keep; (cd a; "$G" switch o); rc

=== check nested-over-file2 state
seed; echo x > d; git add d; git commit -qm d; git switch -qc o; git rm -q d; mkdir -p d/x d/z; echo a > d/x/a; echo y > d/z/y; git add d; git commit -qm dir; git switch -q main; "$G" switch o; rc

=== check conflict-dangling-link state
seed; ln -s nowhere l; git add l; git commit -qm l; git switch -qc o; ln -sfn else l; git commit -qam o; git switch -q main; ln -sfn more l; git commit -qam m; git merge o >/dev/null 2>&1; ls -l l | sed "s/.*l ->/l ->/"; "$G" add l; rc

=== check conflict-dangling-commit-a state
seed; ln -s nowhere l; git add l; git commit -qm l; git switch -qc o; ln -sfn else l; git commit -qam o; git switch -q main; ln -sfn more l; git commit -qam m; git merge o >/dev/null 2>&1; "$G" commit -qam merged; rc; git ls-tree HEAD

=== check ita-switch-status state
seed; git switch -qc o; echo o > a1; echo z > z1; mkdir q; echo q > q/q; git add .; git commit -qm o; git switch -q main; echo p > n; git add -N n; "$G" switch o; rc; git status --porcelain; git diff --cached --stat; echo more >> n; git add n; git write-tree; git ls-tree -r $(git write-tree)

=== check untracked-file-where-dir state
seed; git switch -qc o; git rm -q f; echo g > g; mkdir d; echo o > d/a; git add .; git commit -qm o; git switch -q main; echo notes > d; "$G" switch o; rc

=== check tracked-dir-now-file state
seed; mkdir d; echo 1 > d/a; git add .; git commit -qm d; git branch o; git switch -q o; git rm -rq d; git commit -qm gone; git switch -q main; rm -r d; echo notes > d; "$G" switch o; rc

=== check kept-new-vs-file state
seed; echo x > x; git add x; git commit -qm x; git rm -q x; mkdir x; echo y > x/y; git add x/y; git branch o; git stash -q 2>/dev/null; git switch -q o; echo f2 > f; git commit -qam f2; git switch -q main; git rm -q x; mkdir x; echo y > x/y; git add x/y; "$G" switch o; rc

=== check ignore-space-class state
seed; printf "a[[:space:]]b\n[[:digit:]]*.log\n" > .gitignore; echo 1 > "a b"; echo 1 > 1x.log; echo 2 > k; "$G" add -A; rc

=== check umask state
seed; git switch -qc o; echo o > o; git add o; git commit -qm o; git switch -q main; (umask 077; "$G" switch o); rc; stat -c %a o

=== check shared-file-mode state
seed; git switch -qc o; echo o > f; git commit -qam o; git switch -q main; chmod 600 f; "$G" switch o; rc; stat -c %a f

=== check hardlink state
seed; git switch -qc o; echo o > f; git commit -qam o; git switch -q main; ln f ../hard; "$G" switch o; rc; cat ../hard

=== check dwim-file state
seed; git init -q --bare ../r.git; git remote add origin ../r.git; git push -q origin main:notes; git fetch -q; echo n > notes; git add notes; git commit -qm n; echo draft > notes; "$G" checkout notes; rc

=== check ita-c-status state
seed; git switch -qc o; mkdir q; echo o > q/a1; echo z > q/z1; git add .; git commit -qm o; git switch -q main; mkdir q; echo p > q/n; git add -N q/n; "$G" switch o >/dev/null 2>&1; rc; "$G" status --porcelain

=== check ita-c-commit state
seed; git switch -qc o; mkdir q; echo o > q/a1; echo z > q/z1; git add .; git commit -qm o; git switch -q main; mkdir q; echo p > q/n; git add -N q/n; "$G" switch o >/dev/null 2>&1; rc; echo more > f; "$G" add f; "$G" commit -qm more; rc; git ls-tree -r HEAD; git fsck --full 2>&1

=== check bracket-restore-dir-gone state
seed; mkdir -p "app/[id]"; echo p > "app/[id]/page.tsx"; git add .; git commit -qm p; rm -r "app/[id]"; "$G" restore "app/[id]"; rc

=== check symlinks-off-2 state
seed; git config core.symlinks false; git switch -qc o; ln -s f l; git update-index --add --cacheinfo 120000,$(printf f | git hash-object -w --stdin),l; rm l; git commit -qm l; git switch -q main; rm -f l; "$G" switch o; rc

=== check symlinks-off-add state
seed; ln -s f l; git add l; git commit -qm l; git config core.symlinks false; rm l; printf g > l; "$G" add -A; rc

=== check filemode-off state
seed; git config core.filemode false; chmod +x f; echo n > n; chmod +x n; "$G" add -A; rc

=== check dash-add state
seed; echo 3 > "-dash"; "$G" add -- -dash; rc

=== check sub-dir-use state
seed; mkdir -p a/b; echo 1 > a/b/x; echo 2 > a/y; git add .; git commit -qm a; echo 11 > a/b/x; echo 22 > a/y; echo 33 > f; cd a/b; "$G" add .; rc; "$G" restore ../y; rc; "$G" restore --staged .; rc; "$G" checkout -- ../../f; rc; echo n > n; "$G" add -u; "$G" status --porcelain; "$G" status -s; cd ../..

=== refuse abs-path
seed; echo d > f
--- then
"$G" restore "$PWD/f"

=== refuse abs-add
seed; echo d > f
--- then
"$G" add "$PWD/f"

=== check attrs-differ state
seed; printf "a\nb\n" > w.txt; git add .; git commit -qm w; git switch -qc o; echo "*.txt eol=crlf" > .gitattributes; echo z > z.txt; git add .; git commit -qm at; git switch -q main; "$G" switch o; rc; git status --porcelain; "$G" status --porcelain; "$G" switch main; rc; git status --porcelain

=== check sub-bump state
seed; git init -q s; (cd s; echo 1>x; git add x; git commit -qm n); git add s 2>/dev/null; git commit -qm s; git switch -qc o; (cd s; echo 2>x; git commit -qam n2); git add s; git commit -qm s2; (cd s; git checkout -q HEAD~); git switch -q main; "$G" switch o; rc; git status --porcelain; "$G" status --porcelain; git -C s log --format=%s -1

=== check sub-remove state
seed; git branch o; git init -q s; (cd s; echo 1>x; git add x; git commit -qm n); git add s 2>/dev/null; git commit -qm s; "$G" switch o; rc; git status --porcelain

=== check exec-switch state
seed; git switch -qc o; chmod +x f; git commit -qam x; git switch -q main; "$G" switch o; rc

=== check gitignore-crlf state
seed; printf "*.log\r\nsecret.env\r\n" > .gitignore; echo s > secret.env; echo l > a.log; "$G" add -A; rc

=== check gitignore-bom state
seed; printf "\357\273\277secret.env\n*.log\n" > .gitignore; echo s > secret.env; echo l > a.log; "$G" add -A; rc

=== check gitignore-link state
seed; echo secret.env > ../ig; ln -s ../ig .gitignore; echo s > secret.env; "$G" add -A; rc

=== check gitattr-bom state
seed; printf "\357\273\277*.bat eol=crlf\n" > .gitattributes; git add .; printf "a\r\n" > x.bat; "$G" add -A; rc

=== check gitattr-crlf state
seed; printf "*.bat eol=crlf\r\n*.sh eol=lf\r\n" > .gitattributes; git add .; printf "a\r\n" > x.bat; printf "a\r\n" > x.sh; "$G" add -A; rc

=== check excludesfile-quoted state
seed; printf "*.key\n" > "$R/my ig"; git config core.excludesFile "$R/my ig"; echo s > a.key; "$G" add -A; rc

=== check excludesfile-comment state
seed; printf "*.key\n" > "$R/ig2"; printf "[core]\n\texcludesFile = $R/ig2 ; mine\n" >> .git/config; echo s > a.key; "$G" add -A; rc

=== check ignore-braces2 state
seed; echo "src/{a,b}/" > .gitignore; mkdir -p src/a src/c; echo 1 > src/a/x; echo 2 > src/c/x; "$G" add -A; rc

=== check ita-restore-other state
seed; echo precious > n; git add -N n; echo e > f; "$G" restore f; rc; cat n; git status --porcelain

=== check latin1-global state
seed; echo "*.key" > "$R/ig4"; printf "[user]\n\tname = Jos\351\n[core]\n\texcludesFile = $R/ig4\n" > "$R/gc"; export GIT_CONFIG_GLOBAL=$R/gc; echo secret > a.key; "$G" add -A; rc

=== check rm-parent-worktree state
seed; echo x > n; git add n; git worktree add -q ../w -b w; cd ../w; echo z > z; "$G" add z; rc; "$G" commit -qm z; rc; "$G" switch -c q main; rc; git status --porcelain; cat f

=== check nested-attr-eol state
seed; mkdir d; printf "a\n" > d/x.bat; echo "*.bat eol=crlf" > d/.gitattributes; git add .; git commit -qm d; git switch -qc o; git rm -rq d; git commit -qm gone; "$G" switch main; rc; od -c d/x.bat; "$G" switch o; rc

=== check long-name state
seed; n=$(printf "%0250d" 1); git switch -qc o; echo l > "$n"; git add .; git commit -qm l; git switch -q main; "$G" switch o; rc

=== check readonly-file state
seed; git switch -qc o; echo o > f; git commit -qam o; git switch -q main; chmod 444 f; "$G" switch o; rc

=== refuse latin1-pull
seed; git clone -q . ../far; (cd ../far; echo z > z; git add .; git commit -qm a); git remote add origin ../far; git config branch.main.remote origin; git config branch.main.merge refs/heads/main; printf "[user]\n\tname = Jos\351\n" >> .git/config
--- then
"$G" pull -q

=== refuse branch-m-latin
seed; printf "[user]\n\tname = Jos\351\n[keep]\n\tme = yes\n" >> .git/config
--- then
"$G" branch -m main trunk

=== check many-add state
seed; for i in $(seq 1 3000); do echo $i > n$i; done; echo "*.bat eol=crlf" > .gitattributes; "$G" add -A; rc; git fsck --full

=== check time-1969 state
seed; touch -d "1969-12-01" f; echo n > n; touch -d "1960-01-01" n; "$G" status --porcelain; rc; "$G" add -A; rc; "$G" commit -qm n; rc

=== check time-2200 state
seed; echo n > n; touch -d "2200-01-01" n; "$G" add n; rc; "$G" status --porcelain; rc

=== refuse exclude-spec-restore
seed; echo k > k; git add k; git commit -qm k; echo d > k; echo d > f
--- then
"$G" restore . ":!k"

=== refuse exclude-spec-add
seed; echo k > k; echo n > n
--- then
"$G" add . ":!k"

=== refuse exclude-spec-add2
seed; echo k > k; echo n > n
--- then
"$G" add -A ":(exclude)k"

=== refuse top-spec
seed; mkdir d; echo n > n; cd d
--- then
"$G" add ":/"

=== hold parallel-add
seed; for i in $(seq 1 25); do echo $i > p$i; done; for i in $(seq 1 25); do { "$G" add p$i 2>../said$i && echo p$i >> ../done; } & done; wait; [ -s ../done ] && [ "$(sort ../done)" = "$(git ls-files | grep p | sort)" ] && [ "$(cat ../said* | grep -c 'index\.lock is there')" = $((25 - $(wc -l < ../done))) ] && [ ! -e .git/index.lock ]

=== refuse filter-global-required
seed; git config filter.lfs.clean "tr a-z A-Z"; git config filter.lfs.smudge "tr A-Z a-z"; echo "*.psd filter=lfs diff=lfs merge=lfs -text" > .gitattributes; echo hello > a.psd
--- then
"$G" add -A

=== refuse staged-over-dir
seed; git switch -qc o; mkdir d; echo theirs > d/a; git add d; git commit -qm d; git switch -q main; echo staged-only > d; git add d; rm d
--- then
"$G" switch o

=== check staged-over-dir-present state linux
seed; git switch -qc o; mkdir d; echo theirs > d/a; git add d; git commit -qm d; git switch -q main; echo staged-only > d; git add d; "$G" switch o; rc; git status --porcelain

=== check odd-names state
seed; mkdir "sp ace"; echo 1 > "sp ace/a
b"; echo 2 > "back\\slash"; echo 3 > "-dash"; echo 4 > "trail "; echo 5 > "ta	b"; echo 6 > "q\"q"; echo 7 > ":colon"; echo 8 > "é"; "$G" add -A; rc; git status --porcelain; git commit -qm n; echo z > "back\\slash"; echo z > "sp ace/a
b"; "$G" status --porcelain; "$G" restore .; rc

=== check other-letters state
seed; mkdir -p dé/ü; printf 'x\n' > dé/ü/ñ; printf 'y\n' > ä; printf 'z\n' > 日本; "$G" add ä; rc; "$G" add dé/ü/ñ 日本; rc; "$G" commit -m 'Grüße aus 日本' -- ä; rc; "$G" switch -c zweï; rc; "$G" branch; "$G" restore --staged dé; rc; "$G" checkout HEAD -- ä; rc; "$G" add -u nö 2>&1; rc

=== check known-to-git state
seed; echo a > a; echo b > b; mkdir d; "$G" add -u a b 2>&1; echo $?; "$G" add -u a nope 2>&1; echo $?; "$G" add -u f a 2>&1; echo $?; "$G" add -u d 2>&1; echo $?

=== check touched state
seed; echo one > one; git add one; git commit -qm one; touch -t 202001010000 one; "$G" checkout one 2>&1; rc; git diff-files; touch -t 202001020000 one; "$G" restore .; rc; git diff-files; touch -t 202001030000 one; echo x > f; "$G" commit -m two f; rc; git diff-files; touch -t 202001040000 one; "$G" checkout HEAD one 2>&1; rc; git diff-files; touch -t 202001050000 one; "$G" add one; rc; git diff-files; touch -t 202001060000 one; "$G" add -u; rc; git diff-files

=== check nothing-to-commit state
seed; "$G" commit -m none 2>&1; rc; cat .git/COMMIT_EDITMSG; "$G" commit -m again f 2>&1; rc; cat .git/COMMIT_EDITMSG; echo n > n; "$G" commit -m third -- f 2>&1; rc; ls .git

=== check form-of-index state
seed; mkdir -p left/deep right; echo a > left/a; echo b > left/deep/b; echo c > right/c; rm .git/index; "$G" -c index.version=4 add -A; rc; head -c 8 .git/index | od -c; git fsck; git ls-files -s; echo d > left/deep/d; "$G" add left; head -c 8 .git/index | od -c; git ls-files -s; rm .git/index; "$G" -c feature.manyFiles=true add -A; head -c 8 .git/index | od -c; tail -c 20 .git/index | od -c; git ls-files -s; "$G" commit -qm x; git ls-files -s; git fsck

=== check shut-objects state
seed; echo new > new; chmod -R a-w .git/objects; "$G" add new 2>&1; echo $?; echo f >> f; "$G" add f 2>&1; echo $?; chmod -R u+w .git/objects; git add f; chmod -R a-w .git/objects; "$G" commit -m w 2>&1; echo $?; chmod -R u+w .git/objects

=== check empty-submodule state
seed; git init -q sub; (cd sub; echo z > z; git add z; git commit -qm z); git add sub 2>/dev/null; git commit -qm sub; rm -rf sub/.git sub/z; (cd sub; "$G" add . 2>&1; echo $?; "$G" add ../f 2>&1; echo $?)

=== check flags-add-odd state
seed; git switch -q -c q1; echo 1 > f; git commit -qam 1; git switch -q -c q2 main; echo 2 > f; git commit -qam 2; git merge q1 >/dev/null 2>&1; echo u > u; for c in '--refresh .' '--refresh f' '--refresh u' '--refresh nope' '-A --chmod=+x' '-N -v u'; do "$G" add $c 2>&1; echo u >> u; echo "$c rc=$?"; git ls-files -s; done

=== refuse flags-add-later-in-conflict
seed; git switch -q -c q1; echo 1 > f; git commit -qam 1; git switch -q -c q2 main; echo 2 > f; git commit -qam 2; git merge q1 >/dev/null 2>&1
--- then
"$G" add -N f
