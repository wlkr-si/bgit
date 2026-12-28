=== setup
export LC_ALL=C TZ=UTC GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid
unset GIT_EDITOR GIT_CONFIG_COUNT XDG_CONFIG_HOME
seed() { git init -q -b main .; echo base > f; git add f; git commit -qm base; }
hook() { mkdir -p .git/hooks; printf '#!/bin/sh\n%s\n' "$2" > .git/hooks/$1; chmod +x .git/hooks/$1; }
export -f seed hook


=== check fetch-plain
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; (cd ../other; echo theirs>f; git commit -qam theirs; git push -q origin main); $G fetch -q; echo rc=$?

=== check fetch-df-prune
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; $O push -q origin main:a; git fetch -q; $O push -q origin :a main:a/b; $G fetch -q -p; echo rc=$?

=== check fetch-fd-prune
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; $O push -q origin main:a/b; git fetch -q; $O push -q origin :a/b; $O push -q origin main:a; $G fetch -q -p; echo rc=$?

=== check fetch-after-prune
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; $O push -q origin main:a/b; git fetch -q; $O push -q origin :a/b; $G fetch -q -p; $O push -q origin main:a; $G fetch -q; echo rc=$?

=== check fetch-forced
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; (cd ../other; echo r>f; git commit -q --amend -am rewritten; git push -q -f origin main); $G fetch -q; echo rc=$?

=== check fetch-tags
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; (cd ../other; echo theirs>f; git commit -qam theirs; git push -q origin main); $O tag -a -m v v1; $O tag light; $O push -q origin v1 light; $G fetch -q; echo rc=$?

=== check fetch-tag-kept
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; git tag v1; (cd ../other; echo t>f; git commit -qam t; git tag v1; git push -q origin main v1); $G fetch -q; echo rc=$?; git rev-parse v1

=== check fetch-prune-cfg
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; git config fetch.prune true; $O push -q origin :topic; $G fetch -q; echo rc=$?

=== check pull-ff
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; (cd ../other; echo theirs>f; git commit -qam theirs; git push -q origin main); $G pull -q; echo rc=$?

=== check pull-diverged
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; (cd ../other; echo theirs>f; git commit -qam theirs; git push -q origin main); echo m>m; git add m; git commit -qm m; $G pull -q 2>/dev/null; echo rc=$?

=== check pull-dirty
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; (cd ../other; echo theirs>f; git commit -qam theirs; git push -q origin main); echo dirty>f; $G pull -q 2>/dev/null; echo rc=$?; cat f

=== check pull-local-upstream
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git switch -qc x; git branch -q -u main; git switch -q main; echo n>f; git commit -qam n; git switch -q x; $G pull -q; echo rc=$?

=== check pull-hooks
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; (cd ../other; echo theirs>f; git commit -qam theirs; git push -q origin main); hook post-merge "echo merged \$1"; hook reference-transaction "cat >/dev/null"; rm .git/hooks/reference-transaction; $G pull -q; echo rc=$?

=== check fetch-to-heads
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git branch saved; git config remote.origin.fetch refs/heads/main:refs/heads/saved
$G fetch -q origin

=== check fetch-two-refspecs
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git config --add remote.origin.fetch "+refs/heads/pr/*:refs/remotes/origin/pr/*"
git push -q origin main:new; git update-ref -d refs/remotes/origin/new; $G fetch -q

=== check fetch-negative
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git config --add remote.origin.fetch "^refs/heads/secret"
git push -q origin main:new main:secret; git update-ref -d refs/remotes/origin/new; git update-ref -d refs/remotes/origin/secret; $G fetch -q

=== check pull-noff
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; (cd ../other; echo theirs>f; git commit -qam theirs; git push -q origin main); git config pull.ff false; $G pull -q; echo rc=$?; git log --format='%s %an %ad' | sed 's/ of [^ ]*//'; git show --stat --format=%N; git ls-files -s; git status --short

=== refuse pull-while-merging
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; (cd ../other; echo theirs>f; git commit -qam theirs; git push -q origin main); git switch -qc o; echo n>n; git add n; git commit -qm n; git switch -q main; git merge -q --no-ff --no-commit o
--- then
$G pull -q

=== check fetch-prune-remote-setting
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; git config remote.origin.prune true; $O push -q origin :topic; $G fetch -q; echo rc=$?

=== check fetch-instead-of
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git fetch -q; git clone -q "host:$(dirname "$PWD")/far.git" ../other; O="git -C ../other"; (cd ../other; echo theirs>f; git commit -qam theirs; git push -q origin main); git config url."$(git config remote.origin.url)".insteadOf short:repo; git config remote.origin.url short:repo; $G fetch -q; echo rc=$?

=== check fetch-annotated-backwards
seed; git init -q -b main ../src; (cd ../src; echo 1 > g; git add g; git commit -qm one; git branch c1; git tag -am t1 t1; echo 2 > g; git commit -qam two; git branch c2; git tag -am t2 t2; git tag -am tt2 tt2 t2 2>/dev/null; git switch -qc cs c1; echo s > g; git commit -qam side; git tag -am ts ts; git tag -am tb tb HEAD:g; git tag tl HEAD:g; git tag -am te te HEAD^{tree}); git fetch -q ../src 'refs/heads/*:refs/had/*' 'refs/tags/*:refs/had/*'; for to in refs/foo/x refs/remotes/o/x refs/notes/x refs/tags/x; do for a in c1 c2 cs t1 t2 tt2 ts tb tl te; do for b in c1 c2 cs t1 t2 tt2 ts tb tl te; do n=heads; case $b in t*) n=tags;; esac; git update-ref $to refs/had/$a; echo "$to $a $b"; $G fetch --no-tags ../src refs/$n/$b:$to 2>&1; echo rc=$?; git rev-parse $to; done; done; done

=== check fetch-annotated-forced
seed; git init -q -b main ../src; (cd ../src; echo 1 > g; git add g; git commit -qm one; git branch c1; git tag -am t1 t1; echo 2 > g; git commit -qam two; git branch c2; git tag -am t2 t2; git tag -am tt2 tt2 t2 2>/dev/null; git switch -qc cs c1; echo s > g; git commit -qam side; git tag -am ts ts; git tag -am tb tb HEAD:g; git tag tl HEAD:g; git tag -am te te HEAD^{tree}); git fetch -q ../src 'refs/heads/*:refs/had/*' 'refs/tags/*:refs/had/*'; for a in c2 t2 ts tb; do for b in c1 t1 tt2 tl; do n=heads; case $b in t*) n=tags;; esac; git update-ref refs/foo/x refs/had/$a; echo "$a $b"; $G fetch --no-tags ../src +refs/$n/$b:refs/foo/x 2>&1; echo rc=$?; git update-ref refs/foo/x refs/had/$a; $G -c fetch.showForcedUpdates=false fetch --no-tags ../src refs/$n/$b:refs/foo/x 2>&1; echo rc=$?; git rev-parse refs/foo/x; done; done

=== check fetch-tags-mapped-back
seed; git init -q -b main ../src; (cd ../src; echo 1 > g; git add g; git commit -qm one; git branch c1; git tag -am t1 t1; echo 2 > g; git commit -qam two; git branch c2; git tag -am t2 t2; git tag -am tt2 tt2 t2 2>/dev/null; git switch -qc cs c1; echo s > g; git commit -qam side; git tag -am ts ts; git tag -am tb tb HEAD:g; git tag tl HEAD:g; git tag -am te te HEAD^{tree}); git fetch -q ../src 'refs/heads/*:refs/had/*' 'refs/tags/*:refs/had/*'; git remote add o ../src; git config remote.o.fetch 'refs/tags/*:refs/rt/*'; git config remote.o.tagOpt --no-tags; $G fetch o 2>&1; git -C ../src tag -f t2 t1 >/dev/null; $G fetch o 2>&1; echo rc=$?; $G fetch . refs/rt/t1:refs/rt/tt2 2>&1; echo rc=$?; $G remote update 2>&1; echo rc=$?; git for-each-ref refs/rt; $G remote show -n o 2>&1
