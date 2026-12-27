=== setup
export LC_ALL=C TZ=UTC GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid
unset GIT_EDITOR GIT_CONFIG_COUNT XDG_CONFIG_HOME
export GIT_SSH_COMMAND="$GIT_SSH"
seed() { git init -q -b main .; echo base > f; git add f; git commit -qm base; }
hook() { mkdir -p .git/hooks; printf '#!/bin/sh\n%s\n' "$2" > .git/hooks/$1; chmod +x .git/hooks/$1; }
export -f seed hook
state () 
{ 
    plain_state;
    echo "--fetch";
    cat .git/FETCH_HEAD 2> /dev/null;
    echo "--orig";
    cat .git/ORIG_HEAD 2> /dev/null;
    echo "--files";
    ls
}
export -f state

=== check fetch-main state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); $G fetch origin main 2>&1

=== check fetch-main-again state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); git fetch -q; $G fetch origin main 2>&1

=== check fetch-new-branch state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); $G fetch origin side 2>&1

=== check fetch-prune-main state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); git fetch -q; (cd ../s; git push -q ../far :side); $G fetch -p origin main 2>&1

=== check fetch-keeps-head-unset state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; git remote set-head -d origin; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); $G fetch origin main 2>&1

=== check pull-into-empty state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; cd ..; rm -rf in; mkdir in; cd in; git init -q -b main .; git remote add origin "ssh://x$(cd ../far; pwd)"; $G pull origin main 2>&1

=== check pull-no-upstream state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; git branch -q --unset-upstream; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); $G pull origin main 2>&1

=== check pull-named state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); $G pull origin main 2>&1

=== check pull-other state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); $G pull origin side 2>&1

=== check pull-nothing state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; $G pull origin main 2>&1

=== check pull-quiet state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); $G pull -q origin main 2>&1

=== refuse fetch-missing
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .
--- then
$G fetch origin nope

=== check fetch-tag state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags)
$G fetch origin v1

=== check fetch-refspec state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .
$G fetch origin main:other

=== check pull-merges
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); echo x > g; git add g; git commit -qm mine; $G pull --no-rebase origin main; echo rc=$?; git log --format='%s %an %ad' | sed 's/ of [^ ]*//'; git show --stat --format=%N; git ls-files -s; git status --short

=== check pull-rebases state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); echo x > g; git add g; git commit -qm mine; $G pull --rebase origin main; echo rc=$?; git log --format=%s -3

=== check pull-several-at-once
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); echo x > g; git add g; git commit -qm mine; $G pull --no-rebase origin main v2; echo rc=$?; git log --format='%s %an %ad' | sed 's/ of [^ ]*//'; git show --stat --format=%N; git ls-files -s; git status --short

=== check pull-clash-put-back state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); echo x > g; git add g; git commit -qm mine; echo c > f; git commit -qam clash; echo z > g; $G pull --no-rebase --autostash origin main; echo rc=$?; $G merge --abort; echo rc=$?; cat f g

=== check pull-replay-clash-put-back state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); echo x > g; git add g; git commit -qm mine; echo c > f; git commit -qam clash; echo z > g; $G pull --rebase --autostash origin main; echo rc=$?; $G rebase --abort; echo rc=$?; cat f g

=== check pull-keeps-the-first-autostash state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); echo x > g; git add g; git commit -qm mine; echo z > g; git add g; $G pull --no-rebase --squash --autostash origin main; echo y > f; $G pull --no-rebase --squash --autostash origin main; echo rc=$?; cat f

=== hold pull-diverged-moves-nothing
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo b >> f; git commit -qam two; git tag v1; git tag -a -m t v2; git branch side; git push -q ../far main side --tags); echo x > g; git add g; git commit -qm mine; ! $B pull origin main && [ "$(git log -1 --format=%s)" = mine ] && [ -z "$(git status --porcelain)" ]

=== check pull-empty-with-staged state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); git init -q -b main .; git remote add origin "ssh://x$(cd ../far; pwd)"; echo mine > g; git add g; $G pull origin main; echo rc=$?; git stash list

=== check rename-current state
seed; $G branch -M trunk 2>&1

=== check rename-same-name state
seed; $G branch -M main 2>&1

=== check rename-over state
seed; git branch -q other; echo n > f; git commit -qam n; $G branch -M other 2>&1

=== check rename-over-named state
seed; git branch -q other; echo n > f; git commit -qam n; $G branch -M main other 2>&1

=== check rename-force-spelled state
seed; git branch -q other; echo n > f; git commit -qam n; $G branch -f -m other 2>&1

=== refuse rename-over-without-force
seed; git branch -q other; echo n > f; git commit -qam n
--- then
$G branch -m other

=== check up-to-date state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; echo n>f; git commit -qam n; git push -q "host:$(dirname "$PWD")/far.git" main; $G push -q origin main; echo rc=$?

=== check up-to-date-loud state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; echo n>f; git commit -qam n; git push -q "host:$(dirname "$PWD")/far.git" main; $G push 2>&1 | grep -v "^To "

=== check up-to-date-two state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; echo n>f; git commit -qam n; git push -q "host:$(dirname "$PWD")/far.git" main; git branch t HEAD~; git push -q origin t; git branch -f t main; git push -q "host:$(dirname "$PWD")/far.git" t; $G push -q origin main t; echo rc=$?

=== check up-to-date-tracking-behind state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; echo n>f; git commit -qam n; git push -q "host:$(dirname "$PWD")/far.git" main; git update-ref -d refs/remotes/origin/main; $G push -q origin main; echo rc=$?

=== check forward state
seed; git switch -qc topic; git branch -q -u main; git switch -q main; echo b>f; git commit -qam b; git switch -q topic; $G pull >../o 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad; cat ../o; cat .git/FETCH_HEAD; cat .git/ORIG_HEAD 2>/dev/null

=== check forward-no-origin state
seed; git switch -qc topic; git branch -q -u main; git switch -q main; echo b>f; git commit -qam b; git switch -q topic; git remote add origin host:/nowhere; $G pull >../o 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad; cat ../o; cat .git/FETCH_HEAD; cat .git/ORIG_HEAD 2>/dev/null

=== check up-to-date-2 state
seed; git switch -qc topic; git branch -q -u main; $G pull >../o 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad; cat ../o; cat .git/FETCH_HEAD; cat .git/ORIG_HEAD 2>/dev/null

=== check ahead state
seed; git switch -qc topic; git branch -q -u main; echo t>f; git commit -qam t; $G pull >../o 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad; cat ../o; cat .git/FETCH_HEAD; cat .git/ORIG_HEAD 2>/dev/null

=== check quiet state
seed; git switch -qc topic; git branch -q -u main; git switch -q main; echo b>f; git commit -qam b; git switch -q topic; $G pull -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; git log --format=%s

=== check long-name state
seed; git switch -qc topic; git branch a-long-branch-name; git branch -q -u a-long-branch-name; git switch -q a-long-branch-name; echo b>f; git commit -qam b; git switch -q topic; $G pull >../o 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad; cat ../o; cat .git/FETCH_HEAD; cat .git/ORIG_HEAD 2>/dev/null

=== refuse diverged
seed; git switch -qc topic; git branch -q -u main; git switch -q main; echo b>f; git commit -qam b; git switch -q topic; echo t>g; git add g; git commit -qm t
--- then
$G pull -q

=== refuse gone
seed; git switch -qc topic; git branch gone; git branch -q -u gone; git branch -q -D gone
--- then
$G pull -q

=== step merge-annotated-tag
seed; git switch -qc side; echo s>s; git add s; git commit -qm side; git tag -a -m note v1; git switch -q main; echo m>m; git add m; git commit -qm main; git merge -q --no-commit v1
--- then
$G commit -qm merged

=== step merge-tag-conflict
seed; git switch -qc side; echo s>f; git commit -qam side; git tag -a -m note v1; git switch -q main; echo m>f; git commit -qam main; git merge v1; echo both>f; git add f
--- then
$G commit -qm merged

=== refuse merge-head-junk
seed; git switch -qc o; echo n>n; git add n; git commit -qm o; git switch -q main; echo m>m; git add m; git commit -qm m; git merge -q --no-commit o; echo junk >> .git/MERGE_HEAD
--- then
$G commit -qm x

=== refuse octopus-with-its-own-ancestor
seed; git switch -qc a; echo a>a; git add a; git commit -qm a; git switch -qc b; echo b>b; git add b; git commit -qm b; git switch -q main; echo m>m; git add m; git commit -qm m; git merge -q --no-commit b; git rev-parse a >> .git/MERGE_HEAD
--- then
$G commit -qm x

=== check merge-plain-tag state
seed; git switch -qc side; echo s>s; git add s; git commit -qm side; git tag v1; git switch -q main; echo m>m; git add m; git commit -qm main; git merge -q --no-commit v1 >/dev/null 2>&1; $G commit -qm merged; git log -1 --format=%P

=== refuse push-local-upstream
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git switch -qc topic; git branch -q --set-upstream-to=main; echo secret>f; git commit -qam secret
--- then
$G push

=== check push-remote-dot state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git config remote.pushDefault .; echo n>f; git commit -qam n
$G push

=== check push-local-upstream-named state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git switch -qc topic; git branch -q --set-upstream-to=main; echo secret>f; git commit -qam secret; $G push -q origin 2>/dev/null; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"

=== check push-local-upstream-full state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git switch -qc topic; git branch -q --set-upstream-to=main; echo secret>f; git commit -qam secret; $G push -q origin topic; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"

=== refuse amend-latin1 linux
seed; body="tree %s\nauthor J\351 <j@e> 1700000000 +0000\ncommitter T <t@e> 1700000000 +0000\n\ncaf\351\n"; t=$(git write-tree); h=$(printf "$body" "$t" | git hash-object -t commit -w --stdin); git update-ref refs/heads/main $h; echo 3>f; git add f
--- then
$G commit -q --amend --no-edit

=== step amend-extra-header
seed; body="tree %s\nauthor J <j@e> 1700000000 +0000\ncommitter T <t@e> 1700000000 +0000\nchange-id zzzz\n\nmsg\n"; t=$(git write-tree); h=$(printf "$body" "$t" | git hash-object -t commit -w --stdin); git update-ref refs/heads/main $h; echo 3>f; git add f
--- then
$G commit -q --amend --no-edit

=== step amend-mergetag
seed; body="tree %s\nauthor J <j@e> 1700000000 +0000\ncommitter T <t@e> 1700000000 +0000\nmergetag object 0000000000000000000000000000000000000000\n type commit\n tag v1\n\nmsg\n"; t=$(git write-tree); h=$(printf "$body" "$t" | git hash-object -t commit -w --stdin); git update-ref refs/heads/main $h; echo 3>f; git add f
--- then
$G commit -q --amend --no-edit

=== refuse author-env-latin1
seed; echo n>f; git add f
--- then
GIT_AUTHOR_NAME="$(printf "Jos\351")" $G commit -qm n

=== check amend-signed-shape state
seed; echo n>f; git commit -qam n; echo o>f; git add f; $G commit -q --amend --no-edit; git cat-file commit HEAD

=== check branch-list-name state
{ seed; } >/dev/null 2>&1
$G branch --list topic 2>&1; echo rc=$?

=== refuse branch-remote-name
seed
--- then
$G branch -r topic

=== refuse branch-all-name
seed
--- then
$G branch -a topic

=== refuse branch-verbose-name
seed
--- then
$G branch -v topic

=== refuse branch-delete-nothing
seed
--- then
$G branch -d

=== check branch-delete-remote state
seed; git update-ref refs/remotes/o/x HEAD; $G branch -d -r o/x >/dev/null; echo rc=$?

=== refuse m-and-F
seed; echo file>../m; echo n>f; git add f
--- then
$G commit -qm arg -F ../m

=== check remote-name-with-slash state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git remote rename origin team/a 2>/dev/null; git push -q team/a main:x/y; git fetch -q team/a; $G branch t team/a/main >/dev/null; git config branch.t.remote; git config branch.t.merge; $G branch t2 team/a/x/y >/dev/null; git config branch.t2.merge

=== check dwim-with-slash state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git remote rename origin team/a 2>/dev/null; git push -q team/a main:x/y; git fetch -q team/a; $G switch -q x/y 2>/dev/null; [ $? = 0 ] && echo rc=0 || echo rc=bad; git config branch.x/y.remote; git config branch.x/y.merge

=== refuse dwim-not-a-remote-part
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git remote rename origin team/a 2>/dev/null; git push -q team/a main:x/y; git fetch -q team/a
--- then
$G switch -q a/main

=== check autosetupmerge-false state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git config branch.autoSetupMerge false; $G branch t origin/main >/dev/null; git config branch.t.merge; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check autosetupmerge-always state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git config branch.autoSetupMerge always
$G branch t main

=== check autosetuprebase state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git config branch.autoSetupRebase always
$G branch t origin/main

=== check autosetupmerge-true state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git config branch.autoSetupMerge true; $G branch t origin/main >/dev/null; git config branch.t.merge; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check message-from-stdin-with-hook state
seed; hook pre-commit "cat >/dev/null"; echo n>f; git add f; echo words | $G commit -qF -; echo rc=$?; git log -1 --format=%s

=== check hooks-get-no-input state
seed; hook post-commit "cat"; hook post-checkout "cat"; echo n>f; git add f; echo not-for-hooks | $G commit -qm n; echo not-for-hooks | $G switch -qc o

=== hold push-says-what-the-server-said
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; printf "#!/bin/sh\necho no secrets allowed\nexit 1\n" > ../far.git/hooks/pre-receive; chmod +x ../far.git/hooks/pre-receive; echo n>f; git commit -qam n; ! $G push -q > ../o 2>&1 && grep -q "^remote: no secrets allowed" ../o

=== hold push-says-what-the-server-said-after
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; printf "#!/bin/sh\necho open a request here\n" > ../far.git/hooks/post-receive; chmod +x ../far.git/hooks/post-receive; echo n>f; git commit -qam n; $G push > ../o 2>&1 && grep -q "^remote: open a request here" ../o
