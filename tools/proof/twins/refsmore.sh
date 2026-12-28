=== setup
export LC_ALL=C TZ=UTC GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid
unset GIT_EDITOR GIT_CONFIG_COUNT XDG_CONFIG_HOME
export GIT_SSH_COMMAND="$GIT_SSH"
seed() { git init -q -b main .; echo base > f; git add f; git commit -qm base; }
hook() { mkdir -p .git/hooks; printf '#!/bin/sh\n%s\n' "$2" > .git/hooks/$1; chmod +x .git/hooks/$1; }
export -f seed hook
export ED="\$Z/ed"
export dump="echo \"\$(basename \"\$0\") index=\$GIT_INDEX_FILE args=\$#\"; pwd"

=== check signoff-only state
seed; echo n>f; git add f; $G commit -q -m "Signed-off-by: T <t@example.invalid>" 2>/dev/null; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check nothing-on-a-new-repository state
git init -q -b main .; $G commit -qm first; echo rc=$?; $G status

=== check push-follow-tags state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q -u origin main; git branch topic; git push -q origin topic; git config push.followTags true; echo n>f; git commit -qam n
$G push -q origin main

=== check head-created state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; git push -q origin main:other; $G fetch -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; git symbolic-ref refs/remotes/origin/HEAD

=== check head-created-args state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; git push -q origin main:other; $G fetch -q -p origin; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check head-never state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; git push -q origin main:other; git config remote.origin.followRemoteHEAD never; $G fetch -q; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check head-kept state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; git push -q origin main:other; git fetch -q; git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/other; $G fetch -q; [ $? = 0 ] && echo rc=0 || echo rc=bad; git symbolic-ref refs/remotes/origin/HEAD

=== check head-always state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; git push -q origin main:other; git fetch -q; git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/other; git config remote.origin.followRemoteHEAD always; $G fetch -q 2>/dev/null; [ $? = 0 ] && echo rc=0 || echo rc=bad; git symbolic-ref refs/remotes/origin/HEAD

=== check head-branch-list state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; git push -q origin main:other; $G fetch -q; $G branch -a

=== hold hook-commits-underneath
seed; echo first>f; git add f; hook prepare-commit-msg "echo other>f; git add f; git -c core.hooksPath=/dev/null commit -qm competing; echo outer > \"\$1\""; ! $G commit -qm outer && [ "$(git log -1 --format=%s)" = competing ] && [ "$(git show :f)" = other ] && [ "$(git status --porcelain)" = "" ] && git fsck --full

=== check post-commit-runs-bgit state
seed; export B; hook post-commit "\$B branch from-hook && echo made"; echo n>f; git add f; timeout 20 $G commit -qm n 2>&1

=== check post-commit-adds state
seed; export B; hook post-commit "echo z>z; \$B add z && echo added"; echo n>f; git add f; timeout 20 $G commit -qm n 2>&1

=== check names-in-a-file-wrongly-called-sorted
seed; id=$(git rev-parse HEAD); { echo "# pack-refs with: peeled fully-peeled sorted "; echo "$id refs/tags/v1"; echo "$id refs/heads/middle"; echo "$id refs/heads/other"; } > .git/packed-refs
for n in refs/heads/middle refs/heads/other refs/tags/v1 refs/heads/none; do $G rev-parse -q --verify $n; echo $?; $G show-ref --verify -q $n; echo $?; done; $G cat-file -t refs/heads/middle

=== hold replaced-in-a-file-wrongly-called-sorted
seed; id=$(git rev-parse HEAD); { echo "# pack-refs with: peeled fully-peeled sorted "; echo "$id refs/tags/v1"; echo "$id refs/replace/$id"; echo "$id refs/heads/other"; } > .git/packed-refs
for c in "log --oneline" "cat-file -t HEAD" "show HEAD" "rev-list HEAD" "status"; do ! $B $c > ../said 2> ../why || { echo "$c went ahead"; cat ../said; exit 1; }; grep -q '^bgit: ' ../why; [ ! -s ../said ]; done
