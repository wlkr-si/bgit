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

=== hold killed-in-hook
set +e
seed; echo staged>f; git add f; echo working>f; hook pre-commit "kill -9 \$PPID; sleep 1"; $G commit -qam x; rm .git/hooks/pre-commit; [ "$(git show :f)" = staged ] && $G branch after && [ ! -e .git/index.lock ] && [ "$(git show :f)" = staged ] && [ "$(cat f)" = working ] && git commit -qm after && git fsck --full

=== hold killed-in-hook-plain
set +e
seed; echo staged>f; git add f; hook commit-msg "kill -9 \$PPID; sleep 1"; $G commit -qm x; rm .git/hooks/commit-msg; [ "$(git show :f)" = staged ] && $G commit -qm again && [ "$(git log -1 --format=%s)" = again ] && [ -z "$(find .git -name "*.lock" ! -name bgit.lock)" ] && git fsck --full

=== hold hook-moves-head-to-a-new-branch
seed; echo n>f; git add f; hook prepare-commit-msg "git checkout -q -b other"; ! $G commit -qm n && [ "$(git log -1 --format=%s main)" = base ] && [ "$(git log -1 --format=%s other)" = base ] && [ "$(git show :f)" = n ]

=== hold hook-moves-the-branch
seed; echo n>f; git add f; hook commit-msg "git update-ref refs/heads/main \$(git commit-tree -m theirs -p HEAD HEAD^{tree})"; ! $G commit -qm n && [ "$(git log -1 --format=%s)" = theirs ] && [ "$(git show :f)" = n ]

=== hold hook-adds-during-message
seed; echo n>f; git add f; hook commit-msg "echo other>g; git add g"; $G commit -qm n && [ "$(git ls-files)" = "$(printf "f\ng")" ] && [ "$(git log -1 --format=%s)" = n ]

=== hold fetch-setting-from-environment
seed; git init -q --bare ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; git branch saved; ! GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=remote.origin.fetch GIT_CONFIG_VALUE_0=+refs/heads/main:refs/heads/saved $G fetch -q && [ "$(git log -1 --format=%s saved)" = base ]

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
