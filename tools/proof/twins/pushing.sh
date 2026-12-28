=== setup
export LC_ALL=C TZ=UTC GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid
unset GIT_EDITOR GIT_CONFIG_COUNT XDG_CONFIG_HOME
seed() { git init -q -b main .; echo base > f; git add f; git commit -qm base; }
hook() { mkdir -p .git/hooks; printf '#!/bin/sh\n%s\n' "$2" > .git/hooks/$1; chmod +x .git/hooks/$1; }
many() { for i in $(seq 1 110); do echo "create refs/heads/$1$(printf %03d $i) HEAD"; done | git update-ref --stdin; }
there() { git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"; (cd ../far.git; find . -name '*.lock' -o -name '*.new'; [ ! -d logs ] || find logs -type f | sort | xargs cut -d' ' -f1-3,7-); git --git-dir=../far.git fsck --full; }
bare() { git init -q --bare -b main ../far.git; git -C ../far.git config receive.autogc false; }
export -f seed hook many there bare


=== check mixed state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git clone -q "host:$(dirname "$PWD")/far.git" ../other; (cd ../other; echo theirs>f; git commit -qam theirs; git push -q origin main; git switch -q topic; echo tt>f; git commit -qam tt; git push -q origin topic); echo mine>f; git commit -qam mine; git switch -q topic; echo tm>f; git commit -qam tm; git switch -q main; git fetch -q
$G push -q origin +topic:topic main:main

=== check mixed-fresh state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; echo mine>f; git commit -qam mine; git switch -q topic; echo tm>f; git commit -qam tm; git switch -q main; git clone -q "host:$(dirname "$PWD")/far.git" ../other; (cd ../other; echo theirs>f; git commit -qam theirs; git push -q origin main; git switch -q topic; echo tt>f; git commit -qam tt; git push -q origin topic)
$G push -q origin +topic:topic main:main

=== check mixed-rev state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git clone -q "host:$(dirname "$PWD")/far.git" ../other; (cd ../other; echo theirs>f; git commit -qam theirs; git push -q origin main; git switch -q topic; echo tt>f; git commit -qam tt; git push -q origin topic); echo mine>f; git commit -qam mine; git switch -q topic; echo tm>f; git commit -qam tm; git switch -q main; git fetch -q
$G push -q origin main +topic

=== check lease-stale state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; echo mine>f; git commit -qam mine; git switch -q topic; echo tm>f; git commit -qam tm; git switch -q main; git clone -q "host:$(dirname "$PWD")/far.git" ../other; (cd ../other; echo theirs>f; git commit -qam theirs; git push -q origin main; git switch -q topic; echo tt>f; git commit -qam tt; git push -q origin topic); $G push -q --force-with-lease origin main; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"

=== check lease-fresh state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git clone -q "host:$(dirname "$PWD")/far.git" ../other; (cd ../other; echo theirs>f; git commit -qam theirs; git push -q origin main; git switch -q topic; echo tt>f; git commit -qam tt; git push -q origin topic); echo mine>f; git commit -qam mine; git switch -q topic; echo tm>f; git commit -qam tm; git switch -q main; git fetch -q; $G push -q --force-with-lease origin main topic; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"

=== check lease-force state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; echo mine>f; git commit -qam mine; git switch -q topic; echo tm>f; git commit -qam tm; git switch -q main; git clone -q "host:$(dirname "$PWD")/far.git" ../other; (cd ../other; echo theirs>f; git commit -qam theirs; git push -q origin main; git switch -q topic; echo tt>f; git commit -qam tt; git push -q origin topic)
$G push -q --force-with-lease -f origin main

=== check lease-gone state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git --git-dir=../far.git branch -q -D topic; $G push -q --force-with-lease origin topic; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"

=== check lease-untracked state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; echo mine>f; git commit -qam mine; git switch -q topic; echo tm>f; git commit -qam tm; git switch -q main; git clone -q "host:$(dirname "$PWD")/far.git" ../other; (cd ../other; echo theirs>f; git commit -qam theirs; git push -q origin main; git switch -q topic; echo tt>f; git commit -qam tt; git push -q origin topic); git update-ref -d refs/remotes/origin/main; $G push -q --force-with-lease origin main; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"

=== check lease-delete-stale state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; echo mine>f; git commit -qam mine; git switch -q topic; echo tm>f; git commit -qam tm; git switch -q main; git clone -q "host:$(dirname "$PWD")/far.git" ../other; (cd ../other; echo theirs>f; git commit -qam theirs; git push -q origin main; git switch -q topic; echo tt>f; git commit -qam tt; git push -q origin topic); $G push -q --force-with-lease -d origin topic; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"

=== check lease-delete-ok state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; $G push -q --force-with-lease -d origin topic; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"

=== check lease-tag state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git tag v; git push -q origin v; echo n>f; git commit -qam n; git tag -f v >/dev/null; $G push -q --force-with-lease origin v; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"

=== check delete state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; $G push -q origin :topic; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"; git branch -r

=== check delete-d state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; $G push -q -d origin topic; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"

=== check delete-nothing state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; echo n>f; git commit -qam n; $G push -q -d origin; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"

=== check delete-tags state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git tag v; $G push -q --tags -d origin topic; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"

=== check delete-head state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; $G push -q origin :main; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"

=== check tag-move state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git tag v; git push -q origin v; echo n>f; git commit -qam n; git tag -f v >/dev/null; $G push -q origin v; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"

=== check tag-move-tags state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git tag v; git push -q origin v; echo n>f; git commit -qam n; git tag -f v >/dev/null; $G push -q --tags origin; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"

=== check tag-move-plus state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git tag v; git push -q origin v; echo n>f; git commit -qam n; git tag -f v >/dev/null; $G push -q origin +v; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"

=== check tag-annotated state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git tag -a -m a a1; $G push -q origin a1 --tags; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"

=== check move-between state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; echo mine>f; git commit -qam mine; git switch -q topic; echo tm>f; git commit -qam tm; git switch -q main; git clone -q "host:$(dirname "$PWD")/far.git" ../other; hook pre-push "cd ../other; unset GIT_DIR; echo late>g; git add g; git commit -qm late; git push -q origin main"; $G push -q origin +main; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"

=== check move-between-lease state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; echo mine>f; git commit -qam mine; git switch -q topic; echo tm>f; git commit -qam tm; git switch -q main; git clone -q "host:$(dirname "$PWD")/far.git" ../other; hook pre-push "cd ../other; unset GIT_DIR; echo late>g; git add g; git commit -qm late; git push -q origin main"; $G push -q --force-with-lease origin main; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"

=== check prepush-env state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; echo n>f; git commit -qam n; git tag v; hook pre-push "echo \$1; sort; echo GIT_DIR=\$GIT_DIR"; $G push -q origin main v :topic; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check prepush-uptodate state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; hook pre-push "echo called; cat"; $G push -q origin main; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check pushurl state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git init -q --bare ../mirror.git; git config remote.origin.pushurl "host:$(dirname "$PWD")/mirror.git"; echo n>f; git commit -qam n; $G push -q origin main; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"; git --git-dir=../mirror.git for-each-ref

=== check pushremote state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git init -q --bare ../mine.git; git remote add mine "host:$(dirname "$PWD")/mine.git"; git config branch.main.pushRemote mine; echo n>f; git commit -qam n; $G push -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"; git --git-dir=../mine.git for-each-ref

=== check pushdefaultremote state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git init -q --bare ../mine.git; git remote add mine "host:$(dirname "$PWD")/mine.git"; git config remote.pushDefault mine; echo n>f; git commit -qam n; $G push -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"; git --git-dir=../mine.git for-each-ref

=== check pushInsteadOf state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git init -q --bare ../mirror.git; git config url."host:$(dirname "$PWD")/mirror.git".pushInsteadOf "host:$(dirname "$PWD")/far.git"; echo n>f; git commit -qam n; $G push -q origin main; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"; git --git-dir=../mirror.git for-each-ref

=== check insteadOf state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git init -q --bare ../mirror.git; git config url."host:$(dirname "$PWD")/mirror.git".insteadOf "host:$(dirname "$PWD")/far.git"; echo n>f; git commit -qam n; $G push -q origin main; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"; git --git-dir=../mirror.git for-each-ref

=== check push-nothing state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git config push.default nothing; echo n>f; git commit -qam n; $G push -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"

=== check push-matching state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git config push.default matching; echo n>f; git commit -qam n
$G push -q

=== check push-noupstream state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git switch -qc new; echo n>f; git commit -qam n; $G push -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"

=== check push-noupstream-o state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git switch -qc new; echo n>f; git commit -qam n; $G push -q origin; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"

=== check push-current state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git config push.default current; git switch -qc new; echo n>f; git commit -qam n; $G push -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"

=== check push-head state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git switch -qc new; echo n>f; git commit -qam n; $G push -q origin HEAD; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"

=== check push-u state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git switch -qc new; echo n>f; git commit -qam n; $G push -u origin new >/dev/null 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"

=== check push-mirrorcfg state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git config remote.origin.mirror true; git branch extra
$G push -q

=== check push-remotepush state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git config remote.origin.push refs/heads/main:refs/heads/review; echo n>f; git commit -qam n
$G push -q origin

=== check push-detached state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git switch -q --detach; echo n>f; git commit -qam n; $G push -q origin HEAD:side; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"

=== check push-dry state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; echo n>f; git commit -qam n; $G push -q -n origin main; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"; git branch -rv

=== check push-reject-one state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git clone -q "host:$(dirname "$PWD")/far.git" ../other; (cd ../other; echo theirs>f; git commit -qam theirs; git push -q origin main; git switch -q topic; echo tt>f; git commit -qam tt; git push -q origin topic); echo mine>f; git commit -qam mine; git switch -q topic; echo tm>f; git commit -qam tm; git switch -q main; git branch third
$G push -q origin main third

=== check name-of-remote-tag state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git tag v; git push -q origin v; echo n>f; git commit -qam n; $G push -q origin +main:v; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"

=== refuse ambiguous-source
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git branch dup; git tag dup
--- then
$G push -q origin dup

=== refuse same-ref-twice
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; echo n>f; git commit -qam n
--- then
$G push -q origin main main

=== refuse two-sources-one-name
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; echo n>f; git commit -qam n
--- then
$G push -q origin main topic:main

=== check push-upstream-mode state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git config push.default upstream; echo n>f; git commit -qam n; $G push -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"

=== check push-auto-setup state 
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git config push.autoSetupRemote true; git switch -qc new; echo n>f; git commit -qam n; $G push -q >/dev/null 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"; git config branch.new.merge

=== check push-follow-tags state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git config push.followTags true; echo n>f; git commit -qam n; git tag -a -m t follow; git tag light; $G push -q origin main >/dev/null 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref --format="%(refname) %(objectname:short)"

=== check push-into-linked-worktree-hook state
seed; git config receive.denyCurrentBranch updateInstead; git worktree add -q -b feat ../linked 2>/dev/null; hook push-to-checkout 'git read-tree -u -m HEAD "$1"'
git clone -q . ../client; cd ../client; for b in feat main; do git switch -q $b; echo $b > only-$b; echo $b >> f; git add .; git commit -qm $b; git push -q --receive-pack="$G receive-pack" origin $b; echo $?; done
cd ../linked; git status --porcelain; ls; cd - >/dev/null; git -C "$(git config remote.origin.url)" status --porcelain

=== check many-names state
seed; bare; git -C ../far.git config core.logallrefupdates true; many b; git branch b111/deep; git push -q ../far.git main
git push -q --receive-pack="$G receive-pack" ../far.git --all; echo $?; there

=== check many-names-beside-another-writer state
seed; bare; git -C ../far.git config core.packedRefsTimeout 9000; git push -q ../far.git main; many b; git branch df; : > ../far.git/packed-refs.lock
git push -q --receive-pack="$G receive-pack" ../far.git --all & p=$!; sleep 2; git -C ../far.git update-ref refs/heads/df/child main 2>/dev/null; echo $?; rm ../far.git/packed-refs.lock; wait $p; echo $?; there
git -C ../far.git update-ref refs/heads/df main; echo $?; git -C ../far.git fetch -q ../here main; echo $?

=== check many-names-over-a-name state
seed; bare; many b; git branch df; git push -q ../far.git main:df/child; git push -q --receive-pack="$G receive-pack" ../far.git --all 2>/dev/null; echo $?; there
git -C ../far.git pack-refs --all; git push -q --receive-pack="$G receive-pack" ../far.git --all 2>/dev/null; echo $?; there

=== check many-names-atomic-first state
seed; bare; git -C ../far.git config core.logallrefupdates true; git push -q ../far.git main main:a-sub/x; rm -rf ../far.git/logs/refs/heads/a-sub; echo in the way > ../far.git/logs/refs/heads/a-sub; many br-; echo n > f; git commit -qam n; git branch a-sub/x
git push -q --atomic --receive-pack="$G receive-pack" ../far.git --all 2>/dev/null; echo $?; there; git -C ../far.git update-ref refs/heads/br-001/child refs/heads/a-sub/x; echo $?

=== check many-names-atomic-last state
seed; bare; git -C ../far.git config core.logallrefupdates true; git push -q ../far.git main main:z-sub/x; rm -rf ../far.git/logs/refs/heads/z-sub; echo in the way > ../far.git/logs/refs/heads/z-sub; many br-; echo n > f; git commit -qam n; git branch z-sub/x
git push -q --atomic --receive-pack="$G receive-pack" ../far.git --all 2>/dev/null; echo $?; there; git -C ../far.git update-ref refs/heads/br-001/child refs/heads/z-sub/x; echo $?

=== check many-names-deleted-before-the-flush state linux cc
seed; bare; git -C ../far.git config core.logallrefupdates true; git push -q ../far.git main; for i in $(seq -w 20); do git branch a-new$i; done; git branch deep/one; git branch deep/two; git branch zz-last
cc -shared -fPIC -o ../after.so "$PROOF/after.c" -ldl; echo 'set -e; exec >&2; git update-ref -d refs/heads/a-new01; git update-ref -d refs/heads/a-new02; git update-ref refs/heads/a-new02/sub main; git update-ref -d refs/heads/deep/one; git update-ref -d refs/heads/deep/two; : > ../held' > ../meanwhile
LD_PRELOAD="$(cd ..; pwd)/after.so" AFTER=/refs/heads/zz-last RUN="GIT_DIR='$(cd ../far.git; pwd)' bash '$(cd ..; pwd)/meanwhile'" git push -q --receive-pack="$G receive-pack" ../far.git --all; echo $?; ls ../held; there
git -C ../far.git update-ref refs/heads/a-new01/sub main; echo $?; git -C ../far.git update-ref refs/heads/deep main; echo $?; there

=== check many-names-fetched state
seed; bare; many b; git push -q ../far.git --all; git init -q ../new; cd ../new; git remote add o ../far.git; git fetch -q o main; $G fetch -q o; echo $?; git for-each-ref; find .git/logs -type f | sort | xargs cat | cut -d' ' -f1-3,7-; find .git -name '*.lock'

=== refuse push-two-addresses
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git config --add remote.origin.url "host:/elsewhere.git"
--- then
$G push -q origin main

=== check push-annotated-backwards state
seed; git init -q -b main ../src; (cd ../src; echo 1 > g; git add g; git commit -qm one; git branch c1; git tag -am t1 t1; echo 2 > g; git commit -qam two; git branch c2; git tag -am t2 t2; git tag -am tt2 tt2 t2 2>/dev/null; git switch -qc cs c1; echo s > g; git commit -qam side; git tag -am ts ts; git tag -am tb tb HEAD:g; git tag tl HEAD:g; git tag -am te te HEAD^{tree}); git fetch -q ../src 'refs/heads/*:refs/had/*' 'refs/tags/*:refs/had/*'; git init -q --bare ../dst; git push -q ../dst 'refs/had/*:refs/had/*'; git remote add d ../dst; for to in refs/foo/x refs/notes/x; do for a in c1 c2 t1 t2 tt2 ts tb te; do for b in c1 c2 t1 t2 tt2 ts tb te; do git -C ../dst update-ref $to refs/had/$a; echo "$to $a $b"; $G push -q ../dst refs/had/$b:$to >/dev/null 2>&1 && echo went; git -C ../dst rev-parse $to; done; done; done

=== check remote-show-annotated
seed; git init -q -b main ../src; (cd ../src; echo 1 > g; git add g; git commit -qm one; git branch c1; git tag -am t1 t1; echo 2 > g; git commit -qam two; git branch c2; git tag -am t2 t2; git tag -am tt2 tt2 t2 2>/dev/null; git switch -qc cs c1; echo s > g; git commit -qam side; git tag -am ts ts; git tag -am tb tb HEAD:g; git tag tl HEAD:g; git tag -am te te HEAD^{tree}); git fetch -q ../src 'refs/heads/*:refs/had/*' 'refs/tags/*:refs/had/*'; git init -q --bare ../dst; git push -q ../dst 'refs/had/*:refs/had/*'; git remote add d ../dst; for a in c1 t1 t2 tt2 ts tb; do for b in c2 t1 t2 ts tb; do git -C ../dst update-ref refs/foo/x refs/had/$a; git config remote.d.push refs/had/$b:refs/foo/x; $G remote show d 2>&1 | tail -1; done; done

=== check push-into-a-branch-at-work seconds=400
for st in rebase apply bisect attached; do for at in main linked; do for op in main :main main:x; do for deny in none refuse warn ignore updateInstead; do rm -rf ../r ../c ../w; git init -q -b main ../r; (cd ../r; echo a > f; git add f; git commit -qm a; echo 1 > q; git add q; git commit -qm q; git switch -qc side HEAD~1; echo c > f; git commit -qam side; git switch -qc x main; echo b > f; git commit -qam x; git switch -q main; git merge -q --ff-only x; echo top > top; git add top; git commit -qm top); git clone -q ../r ../c; (cd ../c; echo n > n; git add n; git commit -qm more); W=../r; [ $at = main ] || { git -C ../r checkout -q --detach side; git -C ../r worktree add -q ../w main; W=../w; }; [ $deny = none ] || { git -C ../r config receive.denyCurrentBranch $deny; git -C ../r config receive.denyDeleteCurrent $(echo $deny | sed s/updateInstead/refuse/); }; (cd $W; case $st in rebase) git rebase side;; apply) git rebase --apply side;; bisect) git bisect start main main~3;; esac) >/dev/null 2>&1; echo "$st $at $op $deny"; for to in ../r $W; do git -C ../c push --receive-pack="$G receive-pack" ../$(basename $to) $op 2>&1; echo rc=$?; done; git -C ../r for-each-ref; git -C $W status -s; done; done; done; done
