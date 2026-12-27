=== setup
export LC_ALL=C TZ=UTC GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid
unset GIT_EDITOR GIT_CONFIG_COUNT XDG_CONFIG_HOME
seed() { git init -q -b main .; echo base > f; git add f; git commit -qm base; }
hook() { mkdir -p .git/hooks; printf '#!/bin/sh\n%s\n' "$2" > .git/hooks/$1; chmod +x .git/hooks/$1; }
export -f seed hook


=== check fetch-plain state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; (cd ../other; echo theirs>f; git commit -qam theirs; git push -q origin main); $G fetch -q; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check fetch-df-prune state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; $O push -q origin main:a; git fetch -q; $O push -q origin :a main:a/b; $G fetch -q -p; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check fetch-fd-prune state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; $O push -q origin main:a/b; git fetch -q; $O push -q origin :a/b; $O push -q origin main:a; $G fetch -q -p; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check fetch-after-prune state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; $O push -q origin main:a/b; git fetch -q; $O push -q origin :a/b; $G fetch -q -p; $O push -q origin main:a; $G fetch -q; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check fetch-forced state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; (cd ../other; echo r>f; git commit -q --amend -am rewritten; git push -q -f origin main); $G fetch -q; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check fetch-tags state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; (cd ../other; echo theirs>f; git commit -qam theirs; git push -q origin main); $O tag -a -m v v1; $O tag light; $O push -q origin v1 light; $G fetch -q; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check fetch-tag-kept state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; git tag v1; (cd ../other; echo t>f; git commit -qam t; git tag v1; git push -q origin main v1); $G fetch -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; git rev-parse v1

=== check fetch-prune-cfg state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; git config fetch.prune true; $O push -q origin :topic; $G fetch -q; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check pull-ff state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; (cd ../other; echo theirs>f; git commit -qam theirs; git push -q origin main); $G pull -q; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check pull-diverged state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; (cd ../other; echo theirs>f; git commit -qam theirs; git push -q origin main); echo m>m; git add m; git commit -qm m; $G pull -q 2>/dev/null; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check pull-dirty state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; (cd ../other; echo theirs>f; git commit -qam theirs; git push -q origin main); echo dirty>f; $G pull -q 2>/dev/null; [ $? = 0 ] && echo rc=0 || echo rc=bad; cat f

=== check pull-local-upstream state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git switch -qc x; git branch -q -u main; git switch -q main; echo n>f; git commit -qam n; git switch -q x; $G pull -q; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check pull-hooks state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; (cd ../other; echo theirs>f; git commit -qam theirs; git push -q origin main); hook post-merge "echo merged \$1"; hook reference-transaction "cat >/dev/null"; rm .git/hooks/reference-transaction; $G pull -q; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check fetch-to-heads state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git branch saved; git config remote.origin.fetch refs/heads/main:refs/heads/saved
$G fetch -q origin

=== check fetch-two-refspecs state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git config --add remote.origin.fetch "+refs/heads/pr/*:refs/remotes/origin/pr/*"
$G fetch -q

=== check fetch-negative state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git config --add remote.origin.fetch "^refs/heads/secret"
$G fetch -q

=== check pull-noff
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; (cd ../other; echo theirs>f; git commit -qam theirs; git push -q origin main); git config pull.ff false; $G pull -q; echo rc=$?; git log --format='%s %an %ad' | sed 's/ of [^ ]*//'; git show --stat --format=%N; git ls-files -s; git status --short

=== refuse pull-while-merging
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; (cd ../other; echo theirs>f; git commit -qam theirs; git push -q origin main); git switch -qc o; echo n>n; git add n; git commit -qm n; git switch -q main; git merge -q --no-ff --no-commit o
--- then
$G pull -q

=== check fetch-prune-remote-setting state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; git config remote.origin.prune true; $O push -q origin :topic; $G fetch -q; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check fetch-instead-of state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; (cd ../other; echo theirs>f; git commit -qam theirs; git push -q origin main); git config url."$(git config remote.origin.url)".insteadOf short:repo; git config remote.origin.url short:repo; $G fetch -q; [ $? = 0 ] && echo rc=0 || echo rc=bad
