=== setup
export LC_ALL=C TZ=UTC GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid
unset GIT_EDITOR GIT_CONFIG_COUNT XDG_CONFIG_HOME
seed() { git init -q -b main .; echo base > f; git add f; git commit -qm base; }
hook() { mkdir -p .git/hooks; printf '#!/bin/sh\n%s\n' "$2" > .git/hooks/$1; chmod +x .git/hooks/$1; }
export -f seed hook
export dump='echo "$(basename "$0") index=$GIT_INDEX_FILE args=$#"; pwd'

=== check env-pre-commit
seed; hook pre-commit "$dump"; echo n>f; git add f; $G commit -qm n 2>&1

=== check env-a-pre-commit
seed; hook pre-commit "$dump"; echo n>f; $G commit -qam n 2>&1

=== check env-worktree-pre-commit
seed; git worktree add -qb t ../w; hook pre-commit "$dump"; cd ../w; echo n>f; git add f; $G commit -qm n 2>&1; cd ../in

=== check env-prepare-commit-msg
seed; hook prepare-commit-msg "$dump"; echo n>f; git add f; $G commit -qm n 2>&1

=== check env-a-prepare-commit-msg
seed; hook prepare-commit-msg "$dump"; echo n>f; $G commit -qam n 2>&1

=== check env-worktree-prepare-commit-msg
seed; git worktree add -qb t ../w; hook prepare-commit-msg "$dump"; cd ../w; echo n>f; git add f; $G commit -qm n 2>&1; cd ../in

=== check env-commit-msg
seed; hook commit-msg "$dump"; echo n>f; git add f; $G commit -qm n 2>&1

=== check env-a-commit-msg
seed; hook commit-msg "$dump"; echo n>f; $G commit -qam n 2>&1

=== check env-worktree-commit-msg
seed; git worktree add -qb t ../w; hook commit-msg "$dump"; cd ../w; echo n>f; git add f; $G commit -qm n 2>&1; cd ../in

=== check env-post-commit
seed; hook post-commit "$dump"; echo n>f; git add f; $G commit -qm n 2>&1

=== check env-a-post-commit
seed; hook post-commit "$dump"; echo n>f; $G commit -qam n 2>&1

=== check env-worktree-post-commit
seed; git worktree add -qb t ../w; hook post-commit "$dump"; cd ../w; echo n>f; git add f; $G commit -qm n 2>&1; cd ../in

=== check hook-output-goes-to-stderr
seed; hook pre-commit "echo from-hook"; hook post-commit "echo after"; echo n>f; git add f; $G commit -qm n

=== check post-checkout
seed; hook post-checkout "echo \$*"; $G switch -qc o

=== check hook-adds-a-file
seed; echo w>f; hook pre-commit "echo made>g; git add g"; $G commit -qam a; git ls-tree -r HEAD

=== check hook-stages-after
seed; echo s>f; git add f; hook prepare-commit-msg "echo p>g; git add g; echo later>g"; $G commit -qm first; git show :g; cat g

=== hold hook-commits-underneath
set +e
seed; echo first>f; git add f; hook prepare-commit-msg "echo other>f; git add f; git -c core.hooksPath=/dev/null commit -qm competing; echo outer > \"\$1\""; ! $G commit -qm outer && [ "$(git log -1 --format=%s)" = competing ] && [ "$(git show :f)" = other ] && [ "$(git status --porcelain)" = "" ] && git fsck --full

=== refuse reference-transaction-commit
seed; hook reference-transaction "exit 1"; echo n>f; git add f
--- then
$G commit -qm n

=== refuse reference-transaction-branch
seed; hook reference-transaction "exit 1"
--- then
$G branch o

=== refuse reference-transaction-switch
seed; git branch o; hook reference-transaction "exit 1"
--- then
$G switch o

=== check reference-transaction-listing
seed; hook reference-transaction "exit 1"; $G branch

=== refuse hooks-path-included
seed; mkdir h; printf "#!/bin/sh\nexit 1\n" > h/pre-commit; chmod +x h/pre-commit; printf "[core]\n\thooksPath = h\n" > .git/more; git config include.path more; echo n>f; git add f
--- then
echo "bgit: probe" >/dev/null; $G commit -qm n || { echo "bgit: the hook said no" >&2; false; }

=== check post-commit-runs-bgit
seed; export B; hook post-commit "\$B branch from-hook && echo made"; echo n>f; git add f; $G commit -qm n 2>&1

=== check post-commit-adds
seed; export B; hook post-commit "echo z>z; \$B add z && echo added"; echo n>f; git add f; $G commit -qm n 2>&1

=== check post-rewrite-while-rebasing
seed; echo 1 >g; git add g; git commit -qm 1; echo 2 >g; git commit -qam 2; hook post-rewrite "echo post-rewrite \$1; cat"; GIT_SEQUENCE_EDITOR="sed -i.bak 1s/^pick/edit/" git rebase -q -i main~2 >/dev/null 2>&1; echo x>x; git add x; $G commit -q --amend -m ed 2>&1; git rebase --continue >/dev/null 2>&1; echo rc=$?

=== check hooks-path-set-to-nothing
seed; for h in pre-commit commit-msg post-commit post-checkout pre-merge-commit; do hook $h "echo ran $h"; done; export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.hooksPath GIT_CONFIG_VALUE_0=; echo n > f; $G commit -qam n; $G switch -qc other; $G commit -q --allow-empty -m o; $G switch -q main; $G commit -q --allow-empty -m m; $G merge -q --no-edit other; mkdir d; for a in hooks hooks/x hooks/; do $G rev-parse --git-path $a; $G rev-parse --path-format=absolute --git-path $a 2>&1; (cd d; $G rev-parse --git-path $a); done; echo rc=$?
