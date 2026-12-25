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
export fin="echo \"log:\"; git log --format=\"%s|%an|%P\" --all | sed \"s/[0-9a-f]\\{40\\}/P/g\"; git status --short --branch; git fsck 2>&1 | grep -v dangling; ls .git | grep -v -e bgit -e ORIG -e FETCH -e COMMIT_EDIT | sort | tr \"\\n\" \" \"; echo; git stash list"
export fin="git for-each-ref --format=\"%(refname) %(symref) %(subject)\"; cat .git/HEAD; git status -sb; git fsck 2>&1 | grep -v dangling"
u () 
{ 
    echo "ssh://x$(cd $1; pwd)"
}
export -f u
export fin="git log --all --format=%s | head -20; git fsck 2>&1 | grep -v -e dangling -e notice; git rev-list --objects --all --missing=print 2>&1 | grep -c \"^?\"; cat .git/shallow 2>/dev/null | wc -l"
more () 
{ 
    local i;
    for i in $(seq 1);
    do
        echo "$2 $i" > f1;
        echo "$2 $i" > d/one;
        git commit -qam "$2 $i";
    done
}
export -f more
u () 
{ 
    echo "ssh://x$(cd ../far; pwd)"
}
export -f u

=== refuse merge-autostash
seed; git switch -qc side; echo s > f1; git commit -qam side; git switch -q main; echo m > f2; git commit -qam m; echo precious > f3
  git merge -q --no-commit --autostash side; cat f3
--- then
$G commit -qm merged

=== refuse merge-conflict-autostash
seed; git config merge.autostash true; git switch -qc side; echo s > f1; git commit -qam side; git switch -q main; echo m > f1; git commit -qam m; echo precious > f3
  git merge side >/dev/null 2>&1; echo both > f1; git add f1
--- then
$G commit -qm merged

=== refuse pull-autostash-setting
seed; far; other "echo x > f1; git commit -qam two; git push -q"; git config merge.autostash true; echo mine > f1; git fetch -q
--- then
$G pull -q

=== check pull-rebase-setting-ff
seed; far; other "echo x > f1; git commit -qam two; git push -q"; git config pull.rebase true; $G pull -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; eval "$fin"

=== refuse pull-rebase-dirty
seed; far; other "echo x > f1; git commit -qam two; git push -q"; git config pull.rebase true; echo mine > f3
--- then
$G pull -q

=== check squash
seed; git switch -qc side; echo s > f1; git commit -qam side; git switch -q main; git merge -q --squash side; GIT_EDITOR=true $G commit -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; eval "$fin"

=== check revert-no-commit
seed; echo s > f1; git commit -qam side; git revert -n HEAD; GIT_EDITOR=true $G commit -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; eval "$fin"

=== check revert-conflict
seed; echo s > f1; git commit -qam a; echo t > f1; git commit -qam b; git revert HEAD~1 >/dev/null 2>&1; echo z > f1; git add f1; GIT_EDITOR=true $G commit -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; eval "$fin"

=== check cherry-n
seed; git switch -qc side; echo s > f1; git commit -qam side; git switch -q main; git cherry-pick -n side; $G commit -qm picked; [ $? = 0 ] && echo rc=0 || echo rc=bad; eval "$fin"

=== check rebase-edit
seed; for i in 1 2 3; do echo $i > f1; git commit -qam c$i; done; GIT_SEQUENCE_EDITOR="sed -i 1,2s/pick/edit/" git rebase -q -i HEAD~3 2>/dev/null; echo more > f2; git add f2; $G commit -q --amend --no-edit; [ $? = 0 ] && echo rc=0 || echo rc=bad; git rebase --continue >/dev/null 2>&1; $G commit -q --amend -m renamed; git rebase --continue >/dev/null 2>&1; eval "$fin"

=== check rebase-conflict
seed; git switch -qc side; echo s > f1; git commit -q --author="Ann <a@x>" -am side; git switch -q main; echo m > f1; git commit -qam m; git switch -q side; git rebase main >/dev/null 2>&1; echo both > f1; git add f1; $G commit -qm fixed; [ $? = 0 ] && echo rc=0 || echo rc=bad; git -c core.editor=true rebase --continue >/dev/null 2>&1; eval "$fin"

=== check rebase-split
seed; for i in 1 2; do echo $i > f1; echo $i > f2; git commit -qam c$i; done; GIT_SEQUENCE_EDITOR="sed -i 1s/pick/edit/" git rebase -q -i HEAD~2 2>/dev/null; git reset -q HEAD^; git add f1; $G commit -qm one; $G commit -qam two; [ $? = 0 ] && echo rc=0 || echo rc=bad; git rebase --continue >/dev/null 2>&1; eval "$fin"

=== check stash
seed; echo a > f1; git add f1; echo b > f2; echo n > new; git stash -q -u; echo c > f3; $G commit -qam c; git stash pop -q; $G commit -qam d; $G add new; $G commit -qm e; [ $? = 0 ] && echo rc=0 || echo rc=bad; eval "$fin"

=== check intent-to-add
seed; echo n > new; git add -N new; echo x > f1; $G commit -qam w; [ $? = 0 ] && echo rc=0 || echo rc=bad; echo m > new2; git add -N new2; echo y > f1; git add f1; $G commit -m w2 | sed "s/ [0-9a-f]\{7\}]/]/"; eval "$fin"; git ls-files -s | cut -c1-6,50-

=== check only-intent
seed; echo n > new; git add -N new; $G commit -m w; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check template
seed; echo "TEMPLATE" > t; git config commit.template t; echo x > f1; git add f1; printf "#!/bin/sh\necho said >> \$1\n" > ../ed; chmod +x ../ed; GIT_EDITOR=$PWD/../ed $G commit -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; git log -1 --format=%B

=== check template-untouched
seed; echo "TEMPLATE" > t; git config commit.template t; echo x > f1; git add f1; GIT_EDITOR=true $G commit -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; git log -1 --format=%s

=== check useconfigonly
seed; git config user.useConfigOnly true; echo x > f1; $G commit -qam z; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== hold init-template
set +e
mkdir -p ../tpl/hooks; printf "#!/bin/sh\necho secret found; exit 1\n" > ../tpl/hooks/pre-commit; chmod +x ../tpl/hooks/pre-commit; git config --global init.templateDir $(cd ../tpl; pwd)
if $G init -q r; then exit 1; fi
[ ! -e r/.git ]

=== refuse clone-template
seed; far; mkdir -p ../tpl/hooks; printf "#!/bin/sh\nexit 1\n" > ../tpl/hooks/pre-commit; chmod +x ../tpl/hooks/pre-commit; git config --global init.templateDir $(cd ../tpl; pwd); $G clone -q ssh://x$(cd ../far; pwd) ../w; echo "clone rc $?"; git config --global --unset init.templateDir; cd ../w; echo a > a; git add a
--- then
$G commit -qm a

=== refuse default-remote-name
seed; far; git config --global clone.defaultRemoteName upstream
--- then
$G clone -q ssh://x$(cd ../far

=== check init-default-branch
git config --global init.defaultBranch trunk; $G init -q r; cat r/.git/HEAD; git config --global init.defaultBranch main

=== refuse fetch-all-setting
seed; far; git clone -q --bare ../far ../far2; git remote add two ssh://x$(cd ../far2; pwd); git config fetch.all true
--- then
$G fetch -q

=== refuse prune-tags
seed; far; git tag old; git config fetch.prune true; git config fetch.pruneTags true
--- then
$G fetch -q

=== check post-hooks
seed; far; for h in post-checkout post-commit post-merge post-rewrite pre-push; do hook $h "echo $h \"\$@\" >> ../ran"; done; echo x > f1; $G commit -qam a; $G commit -q --amend -m b; $G push -q; $G switch -q -c new; sed "s/[0-9a-f]\{40\}/X/g" ../ran

=== hold clone-post-checkout
set +e
seed; far; mkdir ../h; printf "#!/bin/sh\necho post-checkout \$@ >> $PWD/../ran\n" > ../h/post-checkout; chmod +x ../h/post-checkout; git config --global core.hooksPath $(cd ../h; pwd)
if $G clone -q ssh://x$(cd ../far; then exit 1; fi
[ ! -e ../w ]

=== check hook-environment
seed; far; for h in pre-commit commit-msg prepare-commit-msg post-commit pre-push post-rewrite post-merge; do hook $h "echo \"$h \$* cwd=\$PWD zero=\$0\"; env | grep ^GIT_ | grep -v -e EXEC_PATH -e CEIL -e CONFIG -e SSH | sort"; done; mkdir sub; echo x > f1; cd sub; $G commit -qam a 2>&1; $G commit -q --amend -m b 2>&1; $G push -q 2>&1 | sed "s/[0-9a-f]\{40\}/X/g"

=== check hook-environment-worktree
seed; git worktree add -q ../wt -b wt; hook pre-commit "echo \"cwd=\$PWD\"; env | grep ^GIT_ | grep -v -e EXEC_PATH -e CEIL -e CONFIG -e SSH | sort; git rev-parse --show-toplevel"; cd ../wt; echo x > f1; git add f1; $G commit -qm a 2>&1; git log -1 --format=%s

=== check husky
seed; mkdir -p .husky/_; cp $Z/husky-run .husky/_/pre-commit; cp $Z/husky-run .husky/_/commit-msg; chmod +x .husky/_/*; echo "test ! -e bad" > .husky/pre-commit; echo "grep -q ^feat \$1" > .husky/commit-msg; git config core.hooksPath .husky/_; echo x > f1; $G commit -qam "nope"; [ $? = 0 ] && echo rc=0 || echo rc=bad; $G commit -qam "feat: ok"; [ $? = 0 ] && echo rc=0 || echo rc=bad; touch bad; echo y > f1; mkdir -p in; cd in; $G commit -qam "feat: b"; [ $? = 0 ] && echo rc=0 || echo rc=bad; git log --format=%s

=== check lint-staged-like
seed; hook pre-commit "git diff --cached --name-only | xargs sed -i s/bad/good/; git add f1; git stash list"; echo bad > f1; $G commit -qam a; [ $? = 0 ] && echo rc=0 || echo rc=bad; git show HEAD:f1; git status --short; echo bad2 > f1; git add f1; echo bad3 > f2; $G commit -qm b; git show HEAD:f1; git status --short

=== check precommit-like
seed; hook pre-commit "git diff --ignore-submodules --binary --exit-code --no-color --no-ext-diff > ../patch || { git checkout -q -- .; touch f2; git apply --whitespace=nowarn ../patch; }"; echo a > f1; git add f1; echo unstaged > f3; $G commit -qm a; [ $? = 0 ] && echo rc=0 || echo rc=bad; cat f3; git status --short; git show --stat --format=%s | cat

=== check signed-off
seed; echo x > f1; $G commit -q -s -a -m "a

b"; git log -1 --format=%B; echo y > f1; $G commit -qsam "x"; $G commit -q --amend -s --no-edit; git log -1 --format=%B

=== check gpgsign-off
seed; git config commit.gpgsign false; echo x > f1; $G commit -qam a; [ $? = 0 ] && echo rc=0 || echo rc=bad; git config tag.gpgsign true; git config gpg.format ssh; git config user.signingkey k; echo y > f1; $G commit -qam b; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check submodule-commit
mkdir ../s; ( cd ../s; seed ); seed; git -c protocol.file.allow=always submodule --quiet add $(cd ../s; pwd) sub 2>/dev/null; $G commit -qm addsub; [ $? = 0 ] && echo rc=0 || echo rc=bad; ( cd sub; echo z > f1; $G commit -qam insub; echo "in rc $?"; git log -1 --format=%s ); $G commit -qam bump; [ $? = 0 ] && echo rc=0 || echo rc=bad; eval "$fin"

=== refuse worktree-week
seed; far; git worktree add -q ../wt -b wt 2>/dev/null; cd ../wt; echo x > f1; $G commit -qam inwt; echo "rc $?"; $G push -q -u origin wt; echo "rc $?"
--- then
$G branch -d main

=== check tags-day
seed; far; other "echo x > f1; git commit -qam two; git tag light; git tag -a -m heavy heavy; git push -q origin main light heavy"; $G fetch -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; git tag; git tag -a -m mine v1; $G push -q origin v1; [ $? = 0 ] && echo rc=0 || echo rc=bad; $G push -q --tags; [ $? = 0 ] && echo rc=0 || echo rc=bad; git ls-remote -q origin | cut -f2; $G push -q origin :v1; [ $? = 0 ] && echo rc=0 || echo rc=bad; git ls-remote -q origin | cut -f2

=== refuse push-rejected
seed; far; other "echo x > f1; git commit -qam two; git push -q"; echo y > f2; git commit -qam mine
--- then
$G push

=== refuse push-no-upstream
seed; far; git switch -qc topic
--- then
$G push

=== check push-delete-then-prune
seed; far; git switch -qc topic; $G push -q -u origin topic; git switch -q main; $G push -q origin --delete topic; [ $? = 0 ] && echo rc=0 || echo rc=bad; $G fetch -p; $G branch -vv | sed "s/[0-9a-f]\{7\}/X/"

=== check fetch-output
seed; far; other "echo x > f1; git commit -qam two; git tag v; git push -q origin main v main:other"; $G fetch 2>&1 | sed "s/[0-9a-f]\{7\}/X/g"; $G fetch 2>&1; cat .git/FETCH_HEAD | cut -c41-

=== check remote-branch-gone
seed; far; git switch -qc t; git push -q -u origin t; git push -q origin :t; $G pull 2>/dev/null; [ $? = 0 ] && echo rc=0 || echo rc=bad; $G status

=== check no-branch
seed; git switch -q --detach; echo x > f1; $G commit -am loose | sed "s/ [0-9a-f]\{7\}]/]/"; $G branch keep; git switch -q main; $G branch

=== refuse usual-settings
cp $Z/usual ../cfg; export GIT_CONFIG_GLOBAL=$PWD/../cfg; seed; far; echo x > f1; $G add f1; echo "add $?"; $G commit -qm a; echo "commit $?"; $G switch -q -c topic; echo "switch $?"; echo y > f1; $G commit -qam b
--- then
$G push -q

=== refuse lfs-repo
seed; git config filter.lfs.clean "sed s/x/P/"; git config filter.lfs.smudge "sed s/P/x/"; git config filter.lfs.required true; echo "*.bin filter=lfs diff=lfs merge=lfs -text" > .gitattributes; echo x > a.bin; git add .; git commit -qm lfs; far; echo code > f1; $G add f1; echo "add $?"; $G commit -qm code; echo "commit $?"; echo more > f1
--- then
$G commit -qam more

=== check busy-while-editing
seed; far; echo x > f1; printf "#!/bin/sh\ntouch %s/up; sleep 40; echo w > \$1\n" $PWD/.. > ../ed; chmod +x ../ed; GIT_EDITOR=$PWD/../ed $G commit -qa >/dev/null 2>&1 & for _ in $(seq 100); do [ -e ../up ] && break; sleep 0.05; done; cd .; $G fetch; echo "fetch $?"; $G branch other; echo "branch $?"; wait; git log -1 --format=%s

=== check term-in-editor
seed; echo x > f1; git add f1; printf "#!/bin/sh\ntouch %s/up; sleep 3; echo w > \$1\n" $PWD/.. > ../ed; chmod +x ../ed; (GIT_EDITOR=$PWD/../ed exec $G commit -q) & p=$!; for _ in $(seq 100); do [ -e ../up ] && break; sleep 0.05; done; kill -TERM $p; wait $p; [ $? = 0 ] && echo rc=0 || echo rc=bad; sleep 4; git log -1 --format=%s

=== check loop-stopped
seed; hook pre-commit "touch ../up; sleep 1"; cat > ../loop <<E
#!/bin/bash
for i in 1 2 3; do echo \$i > f1; $G commit -qam c\$i; echo ran \$i; done
E
setsid python3 -c "
import subprocess,os,signal,time
p=subprocess.Popen([\"bash\",\"../loop\"],preexec_fn=lambda:[signal.signal(s,signal.SIG_DFL) for s in (signal.SIGINT,signal.SIGQUIT)]+[os.setpgid(0,0)])
while not os.path.exists(\"../up\"): time.sleep(.02)
time.sleep(.2); os.killpg(p.pid,signal.SIGINT); print(\"loop ended\",p.wait())"; git log --format=%s

=== check clone-interrupted
seed; far; printf "#!/bin/sh\ntouch %s/up; sleep 2\nwhile [ \$# -gt 1 ]; do shift; done\nexec sh -c \"\$1\"\n" $PWD/.. > ../slowssh; chmod +x ../slowssh; GIT_SSH_COMMAND=$PWD/../slowssh timeout -s INT 1 $G clone -q ssh://x$(cd ../far; pwd) ../w; ls -A ../w 2>/dev/null; $G clone -q ssh://x$(cd ../far; pwd) ../w; echo "again $?"

=== check clone-ignored-hup
seed; far; nohup $G clone -q ssh://x$(cd ../far; pwd) ../w 2>/dev/null; echo $?; git -C ../w log --format=%s

=== refuse autostash-lost
seed; git config merge.autostash true; for n in 1 2; do git switch -qc s$n; echo s$n > f1; git commit -qam s$n; git switch -q main; echo m$n > f2; git commit -qam m$n; echo "precious $n" > f3
  git merge -q --no-commit s$n >/dev/null 2>&1
--- then
$G commit -qm merged$n

=== refuse autostash-gone
seed; git config merge.autostash true; git switch -qc s; echo s > f1; git commit -qam s; git switch -q main; git commit -q --allow-empty -m m; echo "precious" > f3; x=$(git hash-object f3)
  git merge -q --no-commit s >/dev/null 2>&1
--- then
$G commit -m merged

=== refuse autostash-then-next-merge
seed; git config merge.autostash true; for n in 1 2; do git switch -qc s$n; echo s$n > f$n; git commit -qam s$n; git switch -q main; git commit -q --allow-empty -m m$n; done; echo "precious one" > f3
  git merge -q --no-commit s1 >/dev/null 2>&1
--- then
$G commit -qm merged1

=== refuse rerere
seed; git config rerere.enabled true; git switch -qc side; echo s > f1; git commit -qam side; git switch -q main; echo m > f1; git commit -qam m; git merge side >/dev/null 2>&1; echo right > f1; git add f1
--- then
$G commit -qm merged

=== refuse fork-branch-push
seed; far; git clone -q --bare ../far ../fork; f=ssh://x$(cd ../fork; pwd); git push -q $f main:patch; git switch -qc ann-patch; git config branch.ann-patch.remote $f; git config branch.ann-patch.merge refs/heads/patch; echo x > f1; git commit -qam x
--- then
$G push

=== refuse one-remote-not-origin
seed; far; git remote rename origin upstream 2>/dev/null; git config --unset branch.main.remote; git config --unset branch.main.merge; other "echo x > f1; git commit -qam two; git push -q"
--- then
$G fetch -q

=== refuse everyday-forms
seed; far; other "echo x > f1; git commit -qam two; git push -q"; $G fetch -q origin main; echo "fetch origin main $?"
--- then
$G fetch -q --all

=== check lfs-settled
seed; git config filter.lfs.clean "sed s/x/P/"; git config filter.lfs.smudge "sed s/P/x/"; echo "*.bin filter=lfs -text" > .gitattributes; echo x > a.bin; git add .; git commit -qm lfs; sleep 2; echo code > f1; touch -d "1 hour ago" a.bin f2; git status --short; echo more > f1; $G commit -qam more; echo "commit -a $?"; $G status --short; echo "status $?"; sleep 1.2; git update-index -q --refresh; git status >/dev/null; echo again > f1; $G commit -qam again; echo "commit -a $?"

=== check many-new-branches
seed; far; other "for i in \$(seq ${N:-2000}); do echo \"create refs/heads/t/\$i HEAD\"; done | git update-ref --stdin; git push -q origin --all"; s=$(date +%s%N); $G fetch -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; e=$(date +%s%N); echo "first $(( (e-s)/1000000 )) ms" >&2; s=$(date +%s%N); $G fetch -q; e=$(date +%s%N); echo "again $(( (e-s)/1000000 )) ms" >&2; git for-each-ref | wc -l; other "git branch -q new; git push -q origin new; git push -q origin --delete \$(git branch | grep t/1 | head -500)"; s=$(date +%s%N); $G fetch -q -p; [ $? = 0 ] && echo rc=0 || echo rc=bad; e=$(date +%s%N); echo "prune $(( (e-s)/1000000 )) ms" >&2; git for-each-ref | wc -l

=== check pipe-closed
seed; for i in $(seq 3000); do echo "create refs/heads/bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb$i HEAD"; done | git update-ref --stdin; $G branch | head -1; echo "\${PIPESTATUS[0]}"

=== check message-forms
seed; n=0; try() { n=$((n+1)); echo $n > f1; "$@" >/dev/null 2>&1; echo "$n rc $?"; git log -1 --format=%B; }; try $G commit -am "  lead

# not a comment

trail   

"; try $G commit -a -m "a" -m "b"; echo "# only comment" > m; try $G commit -aF m; printf "crlf\r\nline\r\n" > m; try $G commit -aF m; try $G commit --allow-empty-message -am ""; try $G commit --amend --no-edit -a; try $G commit -a --author "Ann <a@x.y>" --date "2020-01-02T03:04:05+0200" -m dated; git log -1 --format="%an %ae %ad"; try $G commit -am "Signed-off-by: T <t@example.invalid>" -s

=== refuse symref-branch
seed; git symbolic-ref refs/heads/master refs/heads/main; git switch -q master; echo x > f1
--- then
$G commit -qam viaalias

=== refuse symref-branch-rename
seed; git symbolic-ref refs/heads/master refs/heads/main
--- then
$G branch -m master old

=== refuse symref-force
seed; git commit -q --allow-empty -m two; git switch -q --detach; git symbolic-ref refs/heads/master refs/heads/main
--- then
$G branch -f master HEAD~1

=== refuse reftable
git init -q --ref-format=reftable -b main .; echo a > a; git add a
--- then
$G commit -qm a

=== check new-project
mkdir p; cd p; $G init -q; echo a > a; $G add .; $G commit -qm first; $G branch -M main; echo "branch -M $?"; git init -q --bare ../far; git remote add origin $(u ../far); $G push -q -u origin main; echo "push $?"; git -C ../far log --format=%s main; git status -sb

=== refuse add-upstream
seed; far; git init -q --bare ../up; other "git push -q ../up main; git switch -qc feature; echo q > q; git add q; git commit -qm f; git push -q ../up feature"; git remote add upstream $(u ../up); $G fetch -q upstream; echo "rc $?"
--- then
$G switch -q feature

=== check two-remotes-same-branch
seed; far; git init -q --bare ../up; other "git push -q ../up main; git switch -qc feature; git push -q ../up feature; git push -q origin feature"; git remote add upstream $(u ../up); $G fetch -q upstream; $G fetch -q; $G switch -q feature 2>/dev/null; [ $? != 0 ] && echo refused; git branch

=== check shallow-push-elsewhere
seed; far; other "for i in 1 2 3; do echo \$i > f1; git commit -qam c\$i; done; git push -q"; git clone -q --depth 1 $(u ../far) ../w; cd ../w; echo z > f2; git commit -qam z; git init -q --bare -b main ../new; $G push -q $(u ../new) main 2>/dev/null; [ $? = 0 ] && echo pushed; git -C ../new fsck 2>&1 | grep -v dangling; git -C ../new log --format=%s main 2>/dev/null | head -9

=== check partial-commit-push
seed; far; other "for i in 1 2 3; do echo \$i > f1; git commit -qam c\$i; done; git push -q"; git clone -q --filter=blob:none $(u ../far) ../w; cd ../w; echo z > f2; $G commit -qam z; [ $? = 0 ] && echo rc=0 || echo rc=bad; $G push -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; git -C ../far log --format=%s; git -C ../far fsck 2>&1 | grep -v dangling

=== check rename-remote-head
seed; far; other "git branch -q trunk; git push -q origin trunk; git -C ../far symbolic-ref HEAD refs/heads/trunk; git push -q origin :main"; $G fetch -q -p; [ $? = 0 ] && echo rc=0 || echo rc=bad; eval "$fin"

=== check amend-pushed
seed; far; echo x > f1; $G commit -qam a; $G push -q; $G commit -q --amend -m b; $G push -q; [ $? != 0 ] && echo refused; $G push -q -f; [ $? = 0 ] && echo rc=0 || echo rc=bad; git -C ../far log --format=%s; $G fetch -q; $G status -sb

=== check lease-stale
seed; far; other "echo o > f3; git commit -qam theirs; git push -q"; echo x > f1; git commit -qam mine; $G push -q --force-with-lease 2>/dev/null; [ $? != 0 ] && echo refused; git -C ../far log --format=%s

=== check tag-moved
seed; far; git tag v; git push -q origin v; echo x > f1; git commit -qam x; git tag -f v >/dev/null; $G push -q origin v 2>/dev/null; [ $? != 0 ] && echo refused; $G push -q -f origin v; [ $? = 0 ] && echo rc=0 || echo rc=bad; git ls-remote -q origin refs/tags/v | cut -f1 | grep -c $(git rev-parse v)

=== refuse partly-staged-merge
seed; git switch -qc s; echo s > f1; echo s > f2; git commit -qam s; git switch -q main; echo m > f1; git commit -qam m; git merge s >/dev/null 2>&1
--- then
$G commit -qm early

=== check merge-editor-message
seed; git switch -qc s; echo s > f1; git commit -qam s; git switch -q main; echo m > f1; git commit -qam m; git merge s >/dev/null 2>&1; echo r > f1; git add f1; GIT_EDITOR=true $G commit -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; git log -1 --format=%B

=== check mail-only-host
seed; unset GIT_AUTHOR_NAME; git config --global --unset user.name; git config --global --unset user.email; echo x > f1; $G commit -qam x 2>/dev/null; [ $? = 0 ] && echo made; git config --global user.name T; git config --global user.email t@example.invalid

=== check case-hook-stdin
seed; far; hook pre-push "cat > ../../pp; echo \"\$1\" >> ../../pp"; git switch -qc a; git tag q; $G push -q origin a q :nothere 2>/dev/null; $G push -q origin a q; sed "s/[0-9a-f]\{40\}/X/g" ../../pp ../pp 2>/dev/null

=== check back-to-earlier
seed; far; other "more 3 a; git push -q"; git pull -q; other "git checkout -q HEAD~3 -- d; git commit -qm back; more 1 b; git checkout -q HEAD~3 -- .; git commit -qm back2; git push -q"; $G fetch -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; git reset -q --hard origin/main; cat d/one; eval "$fin"

=== check shallow-fetch
seed; far; other "more 6 a; git push -q"; git clone -q --depth 2 $(u) ../w; cd ../w; other "git checkout -q HEAD~5 -- d; git commit -qm back; git push -q"; $G fetch -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; eval "$fin"; $G pull -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; cat d/one

=== check shallow-bgit-clone
seed; far; other "more 6 a; git tag t; git push -q origin main t"; $G clone -q --depth 2 $(u) ../w; [ $? = 0 ] && echo rc=0 || echo rc=bad; cd ../w; other "git checkout -q HEAD~5 -- d; git commit -qm back; git push -q"; $G pull -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; eval "$fin"; echo z > f2; $G commit -qam z; $G push -q; echo "push $?"; git -C ../far fsck 2>&1 | grep -v dangling

=== check shallow-old-tag-later
seed; far; other "more 6 a; git push -q"; git clone -q --depth 2 $(u) ../w; cd ../w; other "git tag old HEAD~4; git tag -a -m x oldann HEAD~5; git push -q origin old oldann"; $G fetch -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; git tag; $G fetch -q --tags; [ $? = 0 ] && echo rc=0 || echo rc=bad; git tag; eval "$fin"

=== check shallow-rewritten
seed; far; other "more 6 a; git push -q"; git clone -q --depth 2 $(u) ../w; cd ../w; other "git reset -q --hard HEAD~4; more 2 b; git push -qf"; $G fetch -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; eval "$fin"

=== check single-branch
seed; far; other "more 3 a; git push -q; git switch -qc side; more 2 s; git push -q origin side"; $G clone -q --single-branch -b side $(u) ../w; [ $? = 0 ] && echo rc=0 || echo rc=bad; cd ../w; other "more 2 c; git push -q; git switch -q side; more 2 e; git tag onside; git push -q origin side onside"; $G fetch -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; git tag; git branch -a; eval "$fin"

=== check tags-only
seed; far; other "git switch -qc side; more 2 s; git tag -a -m t v1; git push -q origin v1"; $G fetch -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; git tag; $G fetch -q --tags; [ $? = 0 ] && echo rc=0 || echo rc=bad; git tag; eval "$fin"; $G clone -q $(u) ../w; [ $? = 0 ] && echo rc=0 || echo rc=bad; git -C ../w tag; git -C ../w fsck 2>&1 | grep -v -e dangling -e notice

=== check clone-only-tags
seed; git tag -a -m t v1; git init -q --bare -b main ../far; git push -q ../far v1; $G clone -q $(u) ../w 2>/dev/null; [ $? = 0 ] && echo rc=0 || echo rc=bad; git -C ../w tag; git -C ../w branch -a

=== check tag-of-tag-tree-blob
seed; git tag -a -m a t1; git tag -a -m b t2 t1; git tag tree HEAD^{tree}; git tag -a -m c blob HEAD:f1; far; git push -q --tags; $G clone -q $(u) ../w; [ $? = 0 ] && echo rc=0 || echo rc=bad; git -C ../w tag; other "echo q > q; git tag tree2 \$(git hash-object -w q); more 1 a; git tag -a -m r r1; git push -q origin main tree2 r1"; $G fetch -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; git tag; $G fetch -q --tags; [ $? = 0 ] && echo rc=0 || echo rc=bad; git tag; eval "$fin"

=== check replaced
seed; far; other "more 4 a; git push -q"; git pull -q; git replace HEAD~1 HEAD~3; other "more 1 b; git push -q"; $G fetch -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --no-replace-objects log --format=%s origin/main; $G pull -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; $G commit -q --allow-empty -m z; $G push -q; echo "push $?"; git -C ../far log --format=%s; git -C ../far fsck 2>&1 | grep -v dangling

=== check replace-commit-hidden
seed; far; more 3 a; git push -q; x=$(git commit-tree -m fake HEAD^{tree}); git replace HEAD~1 $x; more 1 b; $G push -q; echo "push $?"; git -C ../far fsck 2>&1 | grep -v dangling; git -C ../far log --format=%s; $G fetch -q; echo "$?"

=== check grafted
seed; far; other "more 4 a; git push -q"; git pull -q; echo "$(git rev-parse HEAD~1)" > .git/info/grafts; other "more 1 b; git push -q"; $G fetch -q 2>/dev/null; [ $? = 0 ] && echo rc=0 || echo rc=bad; $G pull -q 2>/dev/null; [ $? = 0 ] && echo rc=0 || echo rc=bad; rm .git/info/grafts; git log --format=%s; git fsck 2>&1 | grep -v dangling

=== check grafted-push
seed; far; more 4 a; echo "$(git rev-parse HEAD~1)" > .git/info/grafts; $G push -q 2>/dev/null; [ $? = 0 ] && echo rc=0 || echo rc=bad; rm .git/info/grafts; git -C ../far log --format=%s; git -C ../far fsck 2>&1 | grep -v dangling

=== check empty-tree
seed; far; other "git rm -rq .; git commit -qm none; git commit -q --allow-empty -m e; git push -q"; $G pull -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; ls; eval "$fin"

=== check unrelated
seed; far; other "git switch -q --orphan pages; echo p > p; git add p; git commit -qm pages; git push -q origin pages"; $G fetch -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; eval "$fin"

=== check octopus-criss
seed; far; other "for b in x y z; do git switch -qc \$b main; echo \$b > \$b; git add .; git commit -qm \$b; done; git switch -q main; git merge -q -m oct x y z; git push -q"; $G pull -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; ls; eval "$fin"

=== check clock-skew
seed; far; other "GIT_COMMITTER_DATE=\"2000000000 +0000\" git commit -q --allow-empty -m future; GIT_COMMITTER_DATE=\"1000000000 +0000\" git commit -q --allow-empty -m past; more 3 a; git push -q"; $G fetch -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; other "GIT_COMMITTER_DATE=\"900000000 +0000\" git commit -q --allow-empty -m past2; git push -q"; $G pull -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; eval "$fin"

=== check partial
seed; far; other "more 6 a; git push -q"; git clone -q --filter=blob:none $(u) ../w; cd ../w; other "more 1 b; git push -q"; $G fetch -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; $G status -sb

=== check alternates
seed; far; git clone -q -s ../far ../w 2>/dev/null; cd ../w; git remote set-url origin $(u); other "more 2 b; git push -q"; $G pull -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; echo z > f2; $G commit -qam z; $G push -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; eval "$fin"

=== check forced-remote
seed; far; other "more 3 a; git push -q"; $G fetch -q; other "git reset -q --hard HEAD~2; more 1 c; git push -qf"; $G fetch 2>&1 | sed "s/[0-9a-f]\{7\}/X/g"; eval "$fin"

=== check missing-local-ref
seed; far; git branch broken; echo 1111111111111111111111111111111111111111 > .git/refs/heads/broken; other "more 1 a; git push -q"; $G fetch -q 2>/dev/null; [ $? = 0 ] && echo rc=0 || echo rc=bad; git rev-parse -q --verify origin/main~1 >/dev/null; echo $?

=== check hole-in-earlier
seed; far; other "more 6 a; git push -q"; git pull -q; x=$(git rev-parse HEAD~4:d/one); git repack -adq; git unpack-objects -q < $(ls .git/objects/pack/*.pack) 2>/dev/null; mkdir ../p; mv .git/objects/pack/* ../p; for p in ../p/*.pack; do git unpack-objects -q < $p; done; rm -f .git/objects/$(echo $x | cut -c1-2)/$(echo $x | cut -c3-); other "git checkout -q HEAD~4 -- d; git commit -qm back; git push -q"; $G fetch -q 2>/dev/null; [ $? != 0 ] && echo refused; git log -1 --format=%s origin/main; $G pull -q 2>/dev/null; [ $? != 0 ] && echo refused; cat d/one

=== check hole-in-earlier-tree
seed; far; other "more 6 a; git push -q"; git pull -q; x=$(git rev-parse HEAD~4:d); git repack -adq; mkdir ../p; mv .git/objects/pack/* ../p; for p in ../p/*.pack; do git unpack-objects -q < $p; done; rm -f .git/objects/$(echo $x | cut -c1-2)/$(echo $x | cut -c3-); other "git checkout -q HEAD~4 -- d; git commit -qm back; more 1 b; git push -q"; $G fetch -q 2>/dev/null; [ $? != 0 ] && echo refused; git log -1 --format=%s origin/main

=== refuse latin1-packed
seed; far; git branch w1; git tag v1; git tag v2; git update-ref refs/heads/$(printf 'a\351b') HEAD; git pack-refs --all
--- then
$G branch

=== refuse latin1-loose
seed; far; git branch w1; git tag v1; git tag v2; git update-ref refs/heads/$(printf 'a\351b') HEAD
--- then
$G branch

=== check empty-file
seed; far; git branch w1; git tag v1; git tag v2; : > .git/refs/heads/w1; $G branch; echo "branch rc $?"; $G push --tags 2>&1 | tail -2; echo "push --tags rc ${PIPESTATUS[0]}"; git ls-remote --tags origin | wc -l; $G log --oneline --decorate | grep -c main; $G branch -a | wc -l; $G fetch -p; echo "fetch rc $?"

=== check ds-store
seed; far; git branch w1; git tag v1; git tag v2; printf 'Bud1' > .git/refs/heads/.DS_Store; $G branch; echo "branch rc $?"; $G push --tags 2>&1 | tail -2; echo "push --tags rc ${PIPESTATUS[0]}"; git ls-remote --tags origin | wc -l; $G log --oneline --decorate | grep -c main; $G branch -a | wc -l; $G fetch -p; echo "fetch rc $?"

=== check ds-store-top
seed; far; git branch w1; git tag v1; git tag v2; printf 'Bud1' > .git/refs/.DS_Store; $G branch; echo "branch rc $?"; $G push --tags 2>&1 | tail -2; echo "push --tags rc ${PIPESTATUS[0]}"; git ls-remote --tags origin | wc -l; $G log --oneline --decorate | grep -c main; $G branch -a | wc -l; $G fetch -p; echo "fetch rc $?"

=== check garbage
seed; far; git branch w1; git tag v1; git tag v2; echo junk > .git/refs/remotes/origin/x; $G branch; echo "branch rc $?"; $G push --tags 2>&1 | tail -2; echo "push --tags rc ${PIPESTATUS[0]}"; git ls-remote --tags origin | wc -l; $G log --oneline --decorate | grep -c main; $G branch -a | wc -l; $G fetch -p; echo "fetch rc $?"

=== check dangling-symref
seed; far; git branch w1; git tag v1; git tag v2; git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/gone; $G branch; echo "branch rc $?"; $G push --tags 2>&1 | tail -2; echo "push --tags rc ${PIPESTATUS[0]}"; git ls-remote --tags origin | wc -l; $G log --oneline --decorate | grep -c main; $G branch -a | wc -l; $G fetch -p; echo "fetch rc $?"

=== check lock-file
seed; far; git branch w1; git tag v1; git tag v2; touch .git/refs/heads/w1.lock; $G branch; echo "branch rc $?"; $G push --tags 2>&1 | tail -2; echo "push --tags rc ${PIPESTATUS[0]}"; git ls-remote --tags origin | wc -l; $G log --oneline --decorate | grep -c main; $G branch -a | wc -l; $G fetch -p; echo "fetch rc $?"

=== check gone-object
seed; far; git branch w1; git tag v1; git tag v2; echo 1111111111111111111111111111111111111111 > .git/refs/heads/w9; $G branch; echo "branch rc $?"; $G push --tags 2>&1 | tail -2; echo "push --tags rc ${PIPESTATUS[0]}"; git ls-remote --tags origin | wc -l; $G log --oneline --decorate | grep -c main; $G branch -a | wc -l; $G fetch -p; echo "fetch rc $?"

=== refuse tag-moved-in-silence
seed; far; other "for i in \$(seq 16); do git branch b\$i; done; git commit -q --allow-empty -m theirs; git tag v1; git push -q --all; git push -q --tags"; git commit -q --allow-empty -m mine; git tag v1; git update-ref "refs/heads/$(printf "a\\351b")" HEAD; git pack-refs --all
--- then
$G fetch -q

=== refuse branch-kept
seed; far; other "for i in \$(seq 16); do git branch b\$i; done; git push -q --all"; git switch -qc topic; git commit -q --allow-empty -m mine; git switch -q main; git update-ref "refs/heads/$(printf "a\\351b")" HEAD; git pack-refs --all
--- then
$G fetch -q

=== refuse tag-lost
seed; far; other "for i in \$(seq 16); do git branch b\$i; done; git commit -q --allow-empty -m theirs; git tag v1; git push -q --all; git push -q --tags"; git switch -q --detach; echo only here > f1; git commit -qam mine; git tag v1; x=$(git rev-parse v1); git switch -q main; git update-ref "refs/heads/$(printf "a\\351b")" HEAD; git pack-refs --all; git reflog expire --expire=now --all
--- then
$G fetch -q

=== refuse colleague
seed; far; other "git push -q origin HEAD:refs/heads/\$(printf "a\\\\351b") HEAD:zed"; cd ..
--- then
$G clone -q ssh://x$PWD/far w

=== refuse colleague-fetch
seed; far; other "git push -q origin HEAD:refs/heads/\$(printf "a\\\\351b") HEAD:zed"
--- then
$G fetch

=== refuse many-latin1
seed; far; for x in 351b 350c 352a; do git update-ref "refs/heads/$(printf "x\\$x")" HEAD; done; git pack-refs --all; other "for i in \$(seq 16); do git branch b\$i; done; git push -q --all"
--- then
$G fetch -q

=== check few-latin1
seed; far; for x in 351b 350c; do git update-ref "refs/heads/$(printf "x\\$x")" HEAD; done; git pack-refs --all; other "for i in \$(seq 15); do git branch b\$i; done; git push -q --all"; $G fetch -q; for x in 351b 350c; do git rev-parse -q --verify "refs/heads/$(printf "x\\$x")" >/dev/null && echo found || echo "x\\$x not found"; done

=== check many-utf8
seed; far; for x in é z ü 日本; do git branch "x$x"; done; git pack-refs --all; other "for i in \$(seq 16); do git branch é\$i; done; git push -q --all"; $G fetch -q; for x in é z ü 日本; do git rev-parse -q --verify "refs/heads/x$x" >/dev/null && echo found; done; git show-ref | wc -l; git for-each-ref --format="%(refname)" | md5sum
