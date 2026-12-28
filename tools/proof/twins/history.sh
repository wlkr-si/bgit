=== setup
export LC_ALL=C TZ=UTC GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid
unset GIT_EDITOR GIT_CONFIG_COUNT XDG_CONFIG_HOME
export Z=$(dirname "$PWD") GIT_SSH_COMMAND="$GIT_SSH"
seed() { git init -q -b main .; echo base > f; git add f; git commit -qm base; }
far() { git init -q --bare -b main ../far; git -C ../far config uploadpack.allowFilter true; git remote add origin "ssh://x$(cd ../far && pwd)"; git push -q -u origin main 2>/dev/null; }
hook() { mkdir -p .git/hooks; printf '#!/bin/sh\n%s\n' "$2" > .git/hooks/$1; chmod +x .git/hooks/$1; }
export -f seed far hook
printf '#!/bin/sh\nwhile [ $# -gt 1 ]; do shift; done\nexec sh -c "$1"\n' > "$Z/ssh"; chmod +x "$Z/ssh"
export shal=$'\nseed; for i in 1 2 3 4; do echo $i > f; echo $i > n$i; git add .; git commit -qm c$i; done; git init -q --bare -b main ../far; git -C ../far config uploadpack.allowFilter true; git push -q ../far main; git push -q ../far main~2:refs/heads/old\ncd ..; git clone -q --depth 1 "ssh://x$PWD/far" cut 2>/dev/null; cd cut; git config remote.origin.fetch "+refs/heads/*:refs/remotes/origin/*"\n( cd ../in; git switch -qc side main~2; echo s > s; git add s; git commit -qm side; git push -q ../far side ) 2>/dev/null; export shal'
export other="seed; far; git init -q --bare -b main ../other; O=\"ssh://x\$(cd ../other; pwd)\"; echo 2 > f; git commit -qam two"
export said="echo rc=\$?; echo \"origin has: \$(git -C ../far log --format=%s main | tr \"\\n\" \" \") other has: \$(git -C ../other log --format=%s main 2>/dev/null | tr \"\\n\" \" \")\""

=== check merge-annotated-tag
seed; git switch -qc side; echo s > s; git add s; git commit -qm side; git tag -a -m note v1; git switch -q main
echo m > m; git add m; git commit -qm main; git merge -q --no-commit v1 >/dev/null 2>&1
$G commit -qm merged

=== refuse amend-latin1
seed; git config i18n.commitEncoding ISO-8859-1; printf "caf\351 one\n" > ../m; echo 2 > f; git commit -qaF ../m; git config --unset i18n.commitEncoding
echo 3 > f; git add f
--- then
$G commit -q --amend --no-edit

=== refuse amend-bytes-without-encoding linux
seed; t=$(git write-tree); h=$( (printf "tree %s\nauthor J\351 <j@e> 1700000000 +0000\ncommitter T <t@e> 1700000000 +0000\n\ncaf\351\n" $t) | git hash-object -t commit -w --stdin); git update-ref refs/heads/main $h
echo 3 > f; git add f
--- then
$G commit -q --amend --no-edit

=== check amend-extra-header
seed; t=$(git write-tree); h=$( (printf "tree %s\nauthor J <j@e> 1700000000 +0000\ncommitter T <t@e> 1700000000 +0000\nchange-id zzzz\n\nmsg\n" $t) | git hash-object -t commit -w --stdin); git update-ref refs/heads/main $h
echo 3 > f; git add f
$G commit -q --amend --no-edit

=== check config-one-line-gpgsign known=messages
seed; printf "[commit] gpgsign = true\n[gpg] program = /bin/false\n" >> .git/config; echo 2 > f; $G commit -qam two; echo committed=$(git log -1 --format=%s)

=== check config-hasconfig-include
seed; git remote add origin https://work.example/x.git; printf "[user]\n\temail = work@example.invalid\n\tname = Work\n" > ../work
printf "[user]\n\tname = Home\n\temail = home@example.invalid\n[includeIf \"hasconfig:remote.*.url:https://work.example/**\"]\n\tpath = %s\n" "$PWD/../work" > ../glob
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL; export GIT_CONFIG_GLOBAL=$PWD/../glob; echo 2 > f; $G commit -qam two; git log -1 --format="%an %ae %s"

=== check config-onbranch-include known=messages
seed; printf "[user]\n\temail = work@example.invalid\n[commit]\n\tgpgsign = true\n[gpg]\n\tprogram = /bin/false\n" > ../work; printf "[includeIf \"onbranch:main\"]\n\tpath = %s\n" "$PWD/../work" >> .git/config
echo 2 > f; $G commit -qam two; git log -1 --format=%s

=== check config-latin1-gpgsign known=messages
seed; printf "[commit]\n\tgpgsign = true\n[gpg]\n\tprogram = /bin/false\n# caf\351\n" >> .git/config; echo 2 > f; $G commit -qam two; echo committed=$(git log -1 --format=%s)

=== check config-worktree-file known=messages
seed; git config extensions.worktreeConfig true; git config --worktree commit.gpgsign true; git config --worktree gpg.program /bin/false; echo 2 > f; $G commit -qam two; echo committed=$(git log -1 --format=%s)

=== check config-continued-line known=messages
seed; printf "[commit]\n\tgpgsign = \\\\\ntrue\n[gpg]\n\tprogram = /bin/false\n" >> .git/config; git config commit.gpgsign >&2; echo 2 > f; $G commit -qam two; echo committed=$(git log -1 --format=%s)

=== check name-crud
seed; export GIT_AUTHOR_NAME="Ada B. Jr."; echo 2 > f; $G commit -qam two; git log -1 --format="[%an]"

=== check date-summer
export TZ=America/New_York; seed; echo 2 > f; $G commit -qam two --date="2026-07-01 12:00:00"; git log -1 --format=%ad --date=raw

=== check date-env-summer
export TZ=America/New_York; seed; echo 2 > f; GIT_AUTHOR_DATE="2026-07-01T12:00:00" $G commit -qam two; git log -1 --format=%ad --date=raw

=== check date-iso-zone
export TZ=America/New_York; seed; echo 2 > f; GIT_AUTHOR_DATE="2026-07-01T12:00:00+0200" $G commit -qam two; git log -1 --format=%ad --date=raw; echo 3 > f; GIT_AUTHOR_DATE="2026-07-01T12:00:00Z" $G commit -qam three; git log -1 --format=%ad --date=raw; echo 4 > f; GIT_AUTHOR_DATE="2026-07-01T12:00:00+02:00" $G commit -qam four; git log -1 --format=%ad --date=raw

=== check message-from-stdin-with-hook
seed; hook pre-commit "cat >/dev/null"; echo 2 > f; git add f; echo words | $G commit -qF -; echo rc=$?; git log -1 --format=%s

=== refuse m-and-F
seed; echo file > ../m; echo 2 > f; git add f
--- then
$G commit -qm arg -F ../m

=== refuse empty-branch-file
seed; : > .git/refs/heads/main; echo 2 > f; git add f
--- then
$G commit -qm two

=== refuse junk-branch-file
seed; echo junk > .git/refs/heads/main; echo 2 > f; git add f
--- then
$G commit -qm two

=== refuse zero-branch-file
seed; head -c 41 /dev/zero > .git/refs/heads/main; echo 2 > f; git add f
--- then
$G commit -qm two

=== refuse shared-repository
umask 022; seed; git config core.sharedRepository group; echo new > n
--- then
$G add n

=== check split-index
seed; git update-index --split-index; echo 2 > g; git add g
$G commit -qm two

=== refuse replace-ref
seed; echo 2 > f; git commit -qam two; echo 3 > f; git commit -qam three; git replace --graft HEAD~1; echo 4 > f; git add f
--- then
$G commit -q --amend --no-edit

=== check revert-no-commit
seed; echo 2 > f; git commit -qam two; git revert -n HEAD; $G commit -qm undo; echo rc=$?; git status | head -3; ls .git | grep -c REVERT

=== check squash-merge
seed; git switch -qc s; echo 2 > f; git commit -qam two; git switch -q main; git merge -q --squash s >/dev/null 2>&1; $G commit -qm sq; echo rc=$?; git log --format=%s; ls .git | grep SQUASH

=== check real-killed-git-fetch
seed; far; git clone -q ../far ../w; cd ../w; for i in $(seq 60); do echo $i > n$i; done; git add .; git commit -qm many; git push -q; id=$(git rev-parse HEAD); cd ../in; git config fetch.unpackLimit 1000
echo $id | git -C ../w pack-objects -q --revs "$PWD/.git/objects/pack/pack" >/dev/null; rm -f .git/objects/pack/pack-*.idx .git/objects/pack/pack-*.rev; ls .git/objects/pack | wc -l; git cat-file -t $id 2>&1; git for-each-ref --format="%(refname) %(objectname:short)" refs/remotes
$G fetch -q; echo rc=$?; git rev-parse origin/main; git fsck 2>&1 | grep -c "missing\|broken"; $G fetch -q; git fetch -q; git switch -q --detach origin/main 2>&1 | tail -1; ls | wc -l

=== check shallow-side-only
seed; for i in 1 2 3 4; do echo $i > f; echo $i > n$i; git add .; git commit -qm c$i; done; git init -q --bare -b main ../far; git push -q ../far main; cd ..; git clone -q --depth 1 --no-single-branch "ssh://x$PWD/far" cut; cd in; git switch -qc side main~2; echo s > s; git add s; git commit -qm side; git push -q ../far side; cd ../cut
$G fetch -q; echo rc=$?; git log --format=%s origin/side 2>&1 | head -3; git fsck 2>&1 | grep -v "^notice\|dangling" | cut -c1-60

=== check shallow-bgit-clone
seed; for i in 1 2 3 4; do echo $i > f; echo $i > n$i; git add .; git commit -qm c$i; done; git init -q --bare -b main ../far; git push -q ../far main; git push -q ../far main~2:refs/heads/old main~3:refs/tags/t; cd ..; $G clone -q --depth 1 --no-single-branch "ssh://x$PWD/far" cut 2>&1; cd cut; $G fetch -q; echo rc=$?; git -C ../in commit -q --allow-empty -m c5; git -C ../in push -q ../far main;  $G fetch -q; echo rc=$?; git log -1 --format=%s origin/main

=== refuse blobless
seed; for i in 1 2 3; do echo $i > f; echo $i > n$i; git add .; git commit -qm c$i; done; far; cd ..; git clone -q --filter=blob:none "ssh://x$PWD/far" cut; cd in; echo 2 > f; git add .; git commit -qm c9; git push -q origin main 2>/dev/null; cd ../cut
--- then
$G fetch -q

=== check global-sshcommand
seed; far; unset GIT_SSH_COMMAND; printf "[core]\n\tsshCommand = $Z/ssh\n" > ../glob; export GIT_CONFIG_GLOBAL=$PWD/../glob; export GIT_SSH=/bin/false; $G fetch -q; [ $? = 0 ] && echo fetch=0 || echo fetch=bad; $G push -q; [ $? = 0 ] && echo push=0 || echo push=bad

=== check fetch-by-address
seed; far; git -C ../far tag t1; mkdir ../n; cd ../n; seed; $G fetch -q "ssh://x$(cd ../far; pwd)"; echo rc=$?; git tag; cut -f2,3 .git/FETCH_HEAD | sed "s/ of .*//"

=== check odd-names
seed; far; for n in "fix/#12" "a@b" "bang!" "ünï" "a{b" "q's" "d\$x" "per%cent" "plus+" "a,b" "semi;c" "a=b" "p(1)" "a&b" "a|b" "q\"q" "a<b" "@"; do git branch "$n" 2>/dev/null; done; git push -q origin --all 2>/dev/null; git for-each-ref refs/remotes | wc -l
$G branch | sort; $G fetch -q --prune; git for-each-ref refs/remotes | wc -l
for n in "fix/#12" "bang!" "ünï" "a{b" "q's" "a<b"; do git switch -q "$n"; echo "$n" > f; $G commit -qam "on $n"; echo rc=$?; done

=== check long-name
seed; far; n=$(printf "l%.0s" $(seq 200)); git branch $n; git push -q origin $n; $G fetch -q --prune; git for-each-ref refs/remotes | wc -l; git switch -q $n; echo 2 > f; $G commit -qam two; echo rc=$?

=== check submodule
seed; git init -q -b main ../lib; (cd ../lib; seed 2>/dev/null; echo l > l; git add l; git commit -qm lib); git -c protocol.file.allow=always submodule --quiet add ../lib lib 2>&1; git commit -qm sub; cd lib; echo 2 > l; $G commit -qam inner; echo rc=$?; $G branch t; echo rc=$?; git log --format=%s | head -2; cd ..; $G commit -qam outer; echo rc=$?; git ls-tree HEAD lib | cut -c1-6; git fsck 2>&1 | grep -v notice

=== refuse relative-worktree
seed; git worktree add -q --relative-paths -b t ../wt; cd ../wt; echo 2 > f
--- then
$G commit -qam two

=== check bare-with-worktrees
seed; far; cd ..; git clone -q --bare "ssh://x$PWD/far" p.git; cd p.git; git worktree add -q ../p1 main; cd ../p1; echo 2 > f; $G commit -qam two; echo rc=$?; git log --format=%s; $G push -q origin main; echo rc=$?; git reflog main | wc -l

=== check branch-delete-then-remake-reflog
{ seed; git branch a; $G branch -m a b; git reflog b --format=%gs; $G branch -m b a/c; echo rc=$?; } >/dev/null 2>&1
$G branch -m a/c a 2>&1; echo rc=$?

=== refuse rename-merge-config
seed; far; git switch -qc t; git push -q -u origin t 2>/dev/null; $G branch -m t u; git config branch.u.merge; git config --get-regexp "branch.t"
--- then
$G push

=== refuse config-wiped-by-tracking
seed; far; printf "[user]\n\tname = caf\351\n[alias]\n\tst = status\n" >> .git/config; wc -l < .git/config | tr -d " " >&2
--- then
$G branch topic origin/main

=== check config-wiped-by-switch
seed; far; git branch -q -r >/dev/null; printf "# caf\351\n[alias]\n\tst = status\n" >> .git/config
$G switch -q -c topic origin/main; echo rc=$?; git remote; git config alias.st; cat .git/config >&2

=== check config-mode-kept
umask 022; seed; far; chmod 600 .git/config; $G push -q -u origin main 2>/dev/null; git switch -qc t; $G push -q -u origin t; stat -c %a .git/config

=== check config-symlink-kept
seed; far; mv .git/config ../real; ln -s "$PWD/../real" .git/config; git switch -qc t; $G push -q -u origin t; test -L .git/config && echo link; grep -c "branch \"t\"" ../real

=== refuse push-local-upstream
seed; far; git switch -qc topic; git branch -q --set-upstream-to=main; echo secret > f; git commit -qam secret
--- then
$G push

=== check pull-local-upstream
seed; far; git switch -qc topic; git branch -q --set-upstream-to=main; git switch -q main; echo 2 > f; git commit -qam two; git switch -q topic; git remote remove origin; $G pull -q; echo rc=$?; git log --format=%s

=== refuse pull-other-remote
seed; far; git clone -q ../far ../w; echo 2 > ../w/f; git -C ../w commit -qam two; git -C ../w push -q; git fetch -q; git init -q --bare ../other; git remote add upstream "ssh://x$(cd ../other && pwd)"; git push -q upstream main~0:refs/heads/main 2>/dev/null
--- then
$G pull upstream

=== check pull-single-branch-stale
seed; far; git switch -qc dev; git push -q origin dev 2>/dev/null; cd ..; git clone -q --single-branch -b main "ssh://x$PWD/far" one; cd one; git fetch -q origin dev:refs/remotes/origin/dev; git branch dev origin/dev; git config branch.dev.remote origin; git config branch.dev.merge refs/heads/dev; git switch -q dev
cd ../in; echo 2 > f; git commit -qam two; git push -q origin dev 2>/dev/null; cd ../one; $G pull; echo rc=$?; git log --format=%s

=== check fetch-after-killed-fetch
seed; far; git clone -q ../far ../w; echo 2 > ../w/f; git -C ../w commit -qam two; git -C ../w push -q
id=$(git -C ../w rev-parse HEAD); mkdir -p .git/objects/$(echo $id | cut -c1-2); cp ../w/.git/objects/$(echo $id | cut -c1-2)/* .git/objects/$(echo $id | cut -c1-2)/
$G fetch -q; echo rc=$?; git show --stat --format=%s origin/main 2>&1 | head -3; git fsck 2>&1 | grep -c "missing\|broken"; git fetch -q; git fsck 2>&1 | grep -c "missing\|broken"

=== check fetch-shallow-side-branch
eval "$shal"; $G fetch -q; echo rc=$?; git log --format=%s origin/side 2>&1 | head -3; git fsck 2>&1 | grep -v "^notice\|dangling" | cut -c1-60

=== check fetch-shallow-plain-forward
eval "$shal"; cd ../in; git switch -q main; echo 5 > f; git commit -qam c5; git push -q ../far main; git -C ../far update-ref -d refs/heads/side; git -C ../far update-ref -d refs/heads/old; cd ../cut; $G fetch -q; echo rc=$?; git log --format=%s origin/main 2>&1; git fsck 2>&1 | grep -v "^notice\|dangling" | cut -c1-60

=== check fetch-shallow-returning-file
eval "$shal"; cd ../in; git switch -q main; echo 2 > f; git commit -qam back; git push -q ../far main; git -C ../far update-ref -d refs/heads/side; git -C ../far update-ref -d refs/heads/old; git -C ../far repack -adbq; cd ../cut; $G fetch -q; echo rc=$?; git show origin/main:f 2>&1; git fsck 2>&1 | grep -v "^notice\|dangling" | cut -c1-60

=== refuse fetch-blobless
seed; for i in 1 2 3; do echo $i > f; echo $i > n$i; git add .; git commit -qm c$i; done; far; cd ..; git clone -q --filter=blob:none "ssh://x$PWD/far" cut; cd in; echo 9 > n9; git add .; git commit -qm c9; git push -q origin main 2>/dev/null; cd ../cut
--- then
$G fetch -q

=== check fetch-tagopt
seed; far; git config remote.origin.tagOpt --no-tags; git -C ../far tag t1; $G fetch -q; echo rc=$?; git tag

=== check fetch-unreachable-tag
seed; far; git clone -q ../far ../w; (cd ../w; git switch -q --detach; echo x > x; git add x; git commit -qm off; git tag off; git push -q origin off) 2>/dev/null; $G fetch -q; echo rc=$?; git tag

=== check fetch-moved-tag
seed; far; git tag v; echo 2 > f; git commit -qam two; git push -q origin main 2>/dev/null; git -C ../far tag v main; $G fetch -q --tags; echo rc=$?; git log -1 --format=%s v

=== check fetch-global-sshcommand
seed; far; unset GIT_SSH_COMMAND; printf "[core]\n\tsshCommand = echo used-setting >&2; $Z/ssh\n" > ../glob; export GIT_CONFIG_GLOBAL=$PWD/../glob; export GIT_SSH=/bin/false; $G fetch -q; echo rc=$?

=== check fetch-bare-clone
seed; far; cd ..; git clone -q --bare "ssh://x$PWD/far" m.git; cd m.git; $G fetch -q; echo rc=$?; git for-each-ref --format="%(refname)"

=== check fetch-middle-star
seed; far; git config remote.origin.fetch "+refs/heads/ma*:refs/remotes/origin/ma*"; git update-ref -d refs/remotes/origin/main; $G fetch -q; echo rc=$?; git for-each-ref --format="%(refname)"

=== check branch-list-name
{ seed; } >/dev/null 2>&1
$G branch --list topic 2>&1; echo rc=$?
$G branch --list main

=== refuse branch-remote-name
seed; far
--- then
$G branch -r topic

=== refuse branch-all-name
seed
--- then
$G branch -a topic

=== refuse branch-delete-nothing
seed
--- then
$G branch -d

=== check branch-autosetup-off
seed; far; git config branch.autoSetupMerge false; $G branch t origin/main >/dev/null; echo rc=$?; git config branch.t.merge

=== check branch-remote-slash
seed; far; git remote rename origin team/a 2>/dev/null; $G branch t team/a/main >/dev/null; git config branch.t.remote; git config branch.t.merge

=== check pull-unborn-with-staged
seed; far; cd ..; git init -q -b main new; cd new; git remote add origin "ssh://x$(cd ../far; pwd)"; git config branch.main.remote origin; git config branch.main.merge refs/heads/main; echo draft > d; git add d; echo mine > f; $G pull -q; echo rc=$?; cat f d; git status --porcelain

=== check push-tag-named-like-branch
seed; far; git switch -qc rel; git push -q origin rel 2>/dev/null; git tag -a -m x v1; $G push -q origin v1; echo rc=$?; git -C ../far for-each-ref --format="%(refname) %(objecttype)"

=== check push-from-shallow
eval "$shal"; echo mine > mine; git add mine; git commit -qm mine; $G push -q origin HEAD:main; echo rc=$?; git -C ../far log --format=%s main; git -C ../far fsck 2>&1 | grep -v "^notice\|dangling"

=== check push-returning-file
seed; echo 2 > f; git commit -qam two; far; echo base > f; git commit -qam back; $G push -q; echo rc=$?; git -C ../far fsck 2>&1 | grep -v "^notice\|dangling"; git -C ../far show main:f

=== check push-hook-reads-nothing
seed; far; echo 2 > f; git commit -qam two; hook pre-push "exit 0"; $G push -q; echo rc=$?; git -C ../far log -1 --format=%s

=== check push-server-words
seed; far; printf "#!/bin/sh\necho open a request at URL\n" > ../far/hooks/post-receive; chmod +x ../far/hooks/post-receive; echo 2 > f; git commit -qam two; $G push 2>&1 | grep -c "remote: open"

=== check push-denied-words
seed; far; printf "#!/bin/sh\necho no secrets allowed\nexit 1\n" > ../far/hooks/pre-receive; chmod +x ../far/hooks/pre-receive; echo 2 > f; git commit -qam two; $G push > ../o 2>&1; echo rc=$?; grep -c "no secrets" ../o; cat ../o >&2

=== check pushurl-on-the-header-line
eval "$other"; printf "[remote \"origin\"] pushurl = %s\n" "$O" >> .git/config; $G push -q; eval "$said"

=== check pushurl-in-onbranch-include
eval "$other"; printf "[remote \"origin\"]\n\tpushurl = %s\n" "$O" > ../inc; printf "[includeIf \"onbranch:main\"]\n\tpath = %s\n" "$(cd ..; pwd)/inc" >> .git/config; $G push -q; eval "$said"

=== check pushurl-in-worktree-settings
eval "$other"; git config extensions.worktreeConfig true; git config --worktree remote.origin.pushurl "$O"; $G push -q; eval "$said"

=== check pushurl-in-system-settings
eval "$other"; unset GIT_CONFIG_NOSYSTEM; printf "[remote \"origin\"]\n\tpushurl = %s\n" "$O" > ../sys; export GIT_CONFIG_SYSTEM=$(cd ..; pwd)/sys; $G push -q; eval "$said"

=== check pushurl-from-git-c
eval "$other"; git config alias.p '!$G push -q'; git -c remote.origin.pushurl="$O" p; eval "$said"

=== check fetch-refused-says-nothing-changed
seed; far; git push -q origin main:a 2>/dev/null; git fetch -q; git clone -q ../far ../w; (cd ../w; echo 2 > f; git commit -qam two; git push -q origin :a; git push -q origin main:a/b; git push -q origin main:Z main:0) 2>/dev/null; $G fetch >/dev/null 2>&1; git for-each-ref --format="%(refname)" refs/remotes

=== check graph-in-parts-with-changed-paths
seed; for i in 1 2 3; do echo $i > f$i; git add .; git commit -qm c$i; done; git commit-graph write --split=no-merge --changed-paths --reachable
for i in 4 5 6 7 8; do echo $i > g$i; git add .; git commit -qm d$i; git commit-graph write --split=no-merge --changed-paths --reachable; done
[ $(wc -l < .git/objects/info/commit-graphs/commit-graph-chain) = 6 ]
$G log --oneline --graph; $G log --oneline -- f2; $G status; $G merge-base main main~4; $G branch --contains main~3; $G describe --always main~2; $G commit --allow-empty -qm last
git commit-graph verify

=== check describe-when-every-name-is-found
seed() { git init -q -b main .; tree=$(git write-tree); }
c() { n=$1; shift; GIT_AUTHOR_DATE="$((1700000000 + n * 60)) +0000" GIT_COMMITTER_DATE="$((1700000000 + n * 60)) +0000" git commit-tree $tree -m $n "$@"; }
seed
c0=$(c 0); c1=$(c 1 -p $c0); c2=$(c 2 -p $c1 -p $c0); c3=$(c 3 -p $c1 -p $c2); c4=$(c 4 -p $c1 -p $c3); c5=$(c 5 -p $c0); c6=$(c 6 -p $c4); c7=$(c 7 -p $c4 -p $c3); c8=$(c 8 -p $c5 -p $c7)
git update-ref refs/heads/main $c8; git tag t0 $c5; git tag t1 $c2
all() { $G describe --tags; $G describe --tags --long; $G describe --all --match 't*'; $G describe --tags --candidates=1; $G describe --tags --candidates=2; $G describe --tags --first-parent; $G describe --tags --abbrev=0 $c7; $G for-each-ref --format='%(refname) %(describe:tags)'; $G describe; echo rc=$?; }
all; git tag t2 $c1; all; git tag -d t2; git tag t2 $c6; all; git tag -a -m x a0 $c3; all; git tag -a -m x a1 $c5; all
