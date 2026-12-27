=== setup
export LC_ALL=C TZ=UTC GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid
unset GIT_EDITOR GIT_CONFIG_COUNT XDG_CONFIG_HOME
seed() { git init -q -b main .; echo base > f; git add f; git commit -qm base; }
hook() { mkdir -p .git/hooks; printf '#!/bin/sh\n%s\n' "$2" > .git/hooks/$1; chmod +x .git/hooks/$1; }
export -f seed hook
printf '#!/bin/sh\nprintf "subj\\n\\n#gone\\nkeep ; this\\n" > "$1"\n' > ../ed; chmod +x ../ed; export ED=$PWD/../ed

=== check unborn state 
git init -q -b main .; echo n>f; git add f; $G commit -qm first

=== check detached state 
seed; git switch -q --detach; echo n>f; $G commit -qam n

=== check editor state 
seed; echo n>f; git add f; GIT_EDITOR=$ED $G commit -q; git log -1 --format=%B

=== check editor-commentchar state
{ seed; git config core.commentChar ";"; echo n>f; git add f; } >/dev/null 2>&1
GIT_EDITOR=$ED $G commit -q 2>&1; echo rc=$?

=== check cleanup-verbatim state
{ seed; git config commit.cleanup verbatim; echo n>f; git add f; } >/dev/null 2>&1
$G commit -qm "  a  " 2>&1; echo rc=$?

=== refuse commit-encoding
seed; git config i18n.commitEncoding ISO-8859-1; echo n>f; git add f
--- then
$G commit -qm n

=== refuse latin1-argument
seed; echo n>f; git add f
--- then
$G commit -qm "$(printf "caf\351")"

=== refuse latin1-file
seed; echo n>f; git add f; printf "caf\351\n" > ../m
--- then
$G commit -qF ../m

=== refuse gpg-true
seed; git config commit.gpgsign TRUE; echo n>f; git add f
--- then
$G commit -qm n

=== refuse gpg-on
seed; git config commit.gpgsign on; echo n>f; git add f
--- then
$G commit -qm n

=== refuse gpg-number
seed; git config commit.gpgsign 2; echo n>f; git add f
--- then
$G commit -qm n

=== refuse gpg-included
seed; printf "[commit]\n\tgpgsign = true\n" > .git/signing; git config include.path signing; echo n>f; git add f
--- then
$G commit -qm n

=== refuse gpg-env-count
seed; echo n>f; git add f
--- then
GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=commit.gpgsign GIT_CONFIG_VALUE_0=true $G commit -qm n

=== refuse gpg-env-parameters
seed; echo n>f; git add f
--- then
GIT_CONFIG_PARAMETERS="'commit.gpgsign'='true'" $G commit -qm n

=== check gpg-off-here state 
seed; printf "[commit]\n\tgpgsign = true\n" > ../global; export GIT_CONFIG_GLOBAL=$(dirname "$PWD")/global; git config commit.gpgsign false; echo n>f; git add f; $G commit -qm n

=== check included-identity state 
seed; printf "[user]\n\tname = Incl\n\temail = i@example.invalid\n" > .git/who; git config include.path who; unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL; echo n>f; git add f; $G commit -qm n

=== check author-name-setting state 
seed; git config user.name U; git config user.email u@u; git config author.name Other; git config committer.email c@c; unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL; echo n>f; git add f; $G commit -qm n

=== check identity-from-env-count state 
seed; unset GIT_AUTHOR_NAME GIT_COMMITTER_NAME; echo n>f; git add f; GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=user.name GIT_CONFIG_VALUE_0="From Env" $G commit -qm n

=== check no-reflog-setting state 
seed; git config core.logAllRefUpdates false; rm -rf .git/logs; $G branch o; echo n>f; git add f; $G commit -qm n; ls .git/logs 2>/dev/null

=== check crlf state 
seed; echo n>f; git add f; $G commit -qm "$(printf "a\r\nb\r\n")"

=== check signoff-one-line state 
seed; echo n>f; git add f; $G commit -qsm "subj"

=== check signoff-subject-like-trailer state 
seed; echo n>f; git add f; $G commit -qsm "fix: thing"

=== check signoff-no-blank state 
seed; echo n>f; git add f; $G commit -qs -m "subj
Acked-by: x <y>"

=== check signoff-trailers state 
seed; echo n>f; git add f; $G commit -qs -m subj -m "Acked-by: x <y>"

=== check signoff-mixed state 
seed; echo n>f; git add f; $G commit -qs -m subj -m "some words
Acked-by: x <y>"

=== check signoff-there-not-last state 
seed; echo n>f; git add f; $G commit -qs -m s -m "Signed-off-by: T <t@example.invalid>
Acked-by: z <z>"

=== check signoff-there-last state 
seed; echo n>f; git add f; $G commit -qs -m s -m "Signed-off-by: T <t@example.invalid>"

=== check signoff-empty state 
seed; echo n>f; git add f; $G commit -qsm "" 2>/dev/null; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check nothing state 
seed; $G commit -qm x >/dev/null; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check empty-message state 
seed; echo n>f; git add f; $G commit -q -m "" 2>/dev/null; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check amend-root state 
seed; $G commit -q --amend -m r2

=== refuse amend-to-empty
seed; echo n>f; git commit -qam n; echo base>f; git add f
--- then
$G commit -q --amend --no-edit

=== check amend-to-empty-allowed state 
seed; echo n>f; git commit -qam n; echo base>f; git add f; $G commit -q --amend --no-edit --allow-empty; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check merge-resolved state 
seed; git switch -qc o; echo o>f; git commit -qam o; git switch -q main; echo m>f; git commit -qam m; git merge o >/dev/null 2>&1; echo r>f; git add f; GIT_EDITOR=true $G commit -q; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== refuse merge-unresolved
seed; git switch -qc o; echo o>f; git commit -qam o; git switch -q main; echo m>f; git commit -qam m; git merge o
--- then
$G commit -qm x

=== check merge-nocommit state 
seed; git switch -qc o; echo n>n; git add n; git commit -qm o; git switch -q main; echo m>m; git add m; git commit -qm m; git merge -q --no-commit o >/dev/null 2>&1; $G commit -qm merged

=== check squash-then-commit state 
seed; git switch -qc o; echo n>n; git add n; git commit -qm o; git switch -q main; git merge -q --squash o >/dev/null 2>&1; $G commit -qm s; ls .git/SQUASH_MSG 2>/dev/null

=== check cherry-pick state
{ seed; git switch -qc o; echo o>f; GIT_AUTHOR_NAME=Other git commit -qam theirs; git switch -q main; echo m>f; git commit -qam m; git cherry-pick o; echo r>f; git add f; } >/dev/null 2>&1
$G commit -qm picked 2>&1; echo rc=$?

=== refuse cherry-pick-amend
seed; git switch -qc o; echo o>f; git commit -qam theirs; git switch -q main; echo m>f; git commit -qam m; git cherry-pick o; echo r>f; git add f
--- then
$G commit -q --amend -m am

=== check revert-conflict state 
seed; echo 2>f; git commit -qam 2; echo 3>f; git commit -qam 3; git revert HEAD~ >/dev/null 2>&1; echo r>f; git add f; $G commit -qm reverted

=== check rebase-conflict state 
seed; git switch -qc o; echo o>f; GIT_AUTHOR_NAME=Other git commit -qam theirs; git switch -q main; echo m>f; git commit -qam m; git switch -q o; git rebase main >/dev/null 2>&1; echo r>f; git add f; $G commit -qm resolved; git rebase --continue >/dev/null 2>&1; git log --format="%an %s"

=== refuse switch-while-merging
seed; git branch x; git switch -qc o; echo n>n; git add n; git commit -qm o; git switch -q main; echo m>m; git add m; git commit -qm m; git merge -q --no-commit o
--- then
$G switch x

=== check checkout-while-merging state
{ seed; git branch x; git switch -qc o; echo n>n; git add n; git commit -qm o; git switch -q main; echo m>m; git add m; git commit -qm m; git merge -q --no-commit o; } >/dev/null 2>&1
$G checkout x 2>&1; echo rc=$?

=== refuse switch-while-rebasing
seed; git branch x; git switch -qc o; echo o>f; git commit -qam o; git switch -q main; echo m>f; git commit -qam m; git switch -q o; git rebase main
--- then
$G switch -f x

=== check reset-branch-being-rebased state
{ seed; git switch -qc topic; echo t>f; git commit -qam t; git switch -q main; echo m>f; git commit -qam m; git switch -q topic; git rebase main; echo r>f; git add f; } >/dev/null 2>&1
$G checkout -B topic main 2>&1; echo rc=$?

=== check a-partial state 
seed; echo s>f; git add f; echo w>f; echo u>untracked; $G commit -qam n; git show HEAD:f

=== check a-deleted state 
seed; rm f; $G commit -qam n

=== check a-empty-message state 
seed; echo s>f; git add f; echo w>f; $G commit -qam "" 2>/dev/null; [ $? = 0 ] && echo rc=0 || echo rc=bad; git show :f

=== check a-msghook-fail state 
seed; echo s>f; git add f; echo w>f; hook commit-msg "exit 1"; $G commit -qam x 2>/dev/null; [ $? = 0 ] && echo rc=0 || echo rc=bad; git show :f

=== check submodule state 
seed; git init -q sub; (cd sub; echo s>s; git add s; git commit -qm s); git add sub 2>/dev/null; $G commit -qm sub; git ls-tree HEAD; echo t>>sub/s; (cd sub; git commit -qam t); $G commit -qam bump; git ls-tree HEAD

=== check intent-to-add state 
seed; echo i>i; git add -N i; echo n>f; git add f; $G commit -qm n

=== check skip-worktree state 
seed; git update-index --skip-worktree f; rm f; echo n>n; git add n; $G commit -qam n; git ls-tree HEAD

=== check paths-given state
{ seed; echo n>f; } >/dev/null 2>&1
$G commit -qm x f 2>&1; echo rc=$?

=== check dash-dash state
{ seed; echo n>f; } >/dev/null 2>&1
$G commit -qm x -- f 2>&1; echo rc=$?

=== check file-becomes-folder state 
seed; rm f; mkdir f; echo draft>f/new; git add -A; $G commit -qm r; git ls-tree -r HEAD

=== check folder-becomes-file state 
seed; mkdir d; echo 1>d/a; git add d; git commit -qm d; rm -r d; echo now>d; git add -A; $G commit -qm r; git ls-tree -r HEAD

=== check refused-switch-leaves-no-history state 
seed; echo 2>f; git commit -qam 2; echo draft>f; $G switch -q -c n HEAD~ 2>/dev/null; ls .git/logs/refs/heads; cat f
=== refuse lock-branch
seed; git branch side; echo n>f; git add f; touch .git/refs/heads/main.lock
--- then
$G commit -qm n

=== refuse lock-head-amend
seed; git branch side; echo n>f; git add f; touch .git/HEAD.lock
--- then
$G commit -q --amend -m n

=== refuse lock-head-detached
seed; git branch side; echo n>f; git add f; git switch -q --detach; touch .git/HEAD.lock
--- then
$G commit -qm n

=== refuse lock-index-all
seed; git branch side; echo n>f; git add f; echo w>f; touch .git/index.lock
--- then
$G commit -qam n

=== refuse lock-head-worktree
seed; git worktree add -qb t ../w; echo n>../w/f; touch .git/worktrees/w/HEAD.lock
--- then
(cd ../w && $G commit -qam n)

=== refuse lock-head-rename
seed; touch .git/HEAD.lock
--- then
$G branch -m trunk

=== refuse lock-ref-delete
seed; git branch side; touch .git/refs/heads/side.lock
--- then
$G branch -D side

=== refuse lock-ref-force
seed; git branch side; echo n>f; git commit -qam n; touch .git/refs/heads/side.lock
--- then
$G branch -f side main

=== refuse log-head notroot
seed; echo n>f; git add f; rm .git/logs/HEAD; mkdir -p .git/logs/HEAD/x; echo keep>.git/logs/HEAD/x/y
--- then
$G commit -qm n

=== refuse log-new-branch notroot
seed; rm -rf .git/logs/refs/heads; echo file > .git/logs/refs/heads
--- then
$G branch other

=== refuse delete-head-nowhere
seed; git switch -qc x; echo n>f; git commit -qam n; git switch -q main; git symbolic-ref HEAD refs/heads/none
--- then
$G branch -d x

=== refuse delete-detached-behind
seed; git switch -qc x; echo n>f; git commit -qam n; git switch -q --detach main
--- then
$G branch -d x

=== check killed-in-hook state
seed; echo staged>f; git add f; echo working>f; hook pre-commit "kill -9 \$PPID; sleep 1"; { $G commit -qam x; echo rc=$?; } 2>/dev/null; rm .git/hooks/pre-commit; find .git -name '*.lock' | sort; git show :f; cat f; $G commit -qm y 2>/dev/null || echo stopped; rm -f .git/index.lock; $G commit -qm z; echo rc=$?

=== hold killed-in-hook-plain
set +e
seed; echo staged>f; git add f; hook commit-msg "kill -9 \$PPID; sleep 1"; $G commit -qm x; rm .git/hooks/commit-msg; [ "$(git show :f)" = staged ] && $G commit -qm again && [ "$(git log -1 --format=%s)" = again ] && [ -z "$(find .git -name "*.lock")" ] && git fsck --full

=== check hook-moves-head-to-a-new-branch state
seed; echo n>f; git add f; hook prepare-commit-msg "git checkout -q -b other"; $G commit -qm n 2>&1; echo rc=$?

=== hold hook-moves-the-branch
set +e
seed; echo n>f; git add f; hook commit-msg "git update-ref refs/heads/main \$(git commit-tree -m theirs -p HEAD HEAD^{tree})"; ! $G commit -qm n && [ "$(git log -1 --format=%s)" = theirs ] && [ "$(git show :f)" = n ]

=== hold hook-adds-during-message
set +e
seed; echo n>f; git add f; hook commit-msg "echo other>g; git add g"; $G commit -qm n && [ "$(git ls-files)" = "$(printf "f\ng")" ] && [ "$(git log -1 --format=%s)" = n ]

=== hold fetch-setting-from-environment
set +e
seed; git init -q --bare ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; git branch saved; ! GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=remote.origin.fetch GIT_CONFIG_VALUE_0=+refs/heads/main:refs/heads/saved $G fetch -q && [ "$(git log -1 --format=%s saved)" = base ]

=== check verbose-editor state
{ seed; echo a>a; git add a; echo n>f; } >/dev/null 2>&1; export GIT_EDITOR=cat
$G commit -v 2>&1; $G commit -av 2>&1; $G commit -av --cleanup=scissors 2>&1; $G commit -a --amend -v 2>&1; echo z>f; $G commit -av --dry-run; $G -c commit.verbose=true commit -a 2>&1; $G commit -av --no-status 2>&1; echo rc=$?

=== check trailers state
seed; for t in "A: b" "A=b" "Nokey" " Sp : x = y " "Co-authored-by: X <x@y>" "a b: c" ": v"; do $G commit -q --allow-empty -m m --trailer "$t" 2>&1; echo rc=$?; done; $G commit -q --allow-empty -m m -m "R: 1" --trailer A:b --trailer A:b --trailer C:d -s; $G commit -q --amend --no-edit --trailer C:d --allow-empty; GIT_EDITOR=cat $G commit --allow-empty --trailer Q:r 2>&1; git log --format=%B

=== check signed-with-ssh
seed; ssh-keygen -q -t ed25519 -N '' -f ../key -C t; echo "t@example.invalid $(cat ../key.pub)" > ../allowed; git config gpg.format ssh; git config gpg.ssh.allowedSignersFile ../allowed; git config user.signingkey ../key.pub; echo 2 > f; $G commit -qam s -S; echo rc=$?; git config commit.gpgsign true; echo 3 > f; $G commit -qam t; $G commit -q --amend -m u --no-gpg-sign; $G commit -q --allow-empty -m v -S../key.pub; git config user.signingkey nosuch; $G commit --amend -m w 2>&1; echo rc=$?; git config --unset user.signingkey; $G commit --amend -m w 2>&1; echo rc=$?; git log --format='%s %G?'; ls .git; git fsck

=== refuse signed-without-a-key
seed; git config commit.gpgsign true; git config gpg.program /nowhere/gpg; echo n>f; git add f
--- then
$G commit -qm n

=== check another-word-in-the-reflog state
seed; export GIT_REFLOG_ACTION="why now"; "$G" commit -q --allow-empty -m "a b"; "$G" commit -q --amend --allow-empty -m c; "$G" switch -qc n; "$G" switch -q main; "$G" branch q; "$G" branch -m q r; "$G" checkout -q --orphan o; "$G" commit -qm initial; unset GIT_REFLOG_ACTION; git reflog --all --format='%gd %gs %H'

=== check editors-that-do-not-start state
seed; for e in nothere ./nothere false "sh -c 'exit 3'"; do GIT_EDITOR="$e" "$G" commit --allow-empty 2>&1; echo $?; done

=== check line-ending-warnings state
seed; for n in a b win; do printf '1\n2\n' > $n; done; printf 'x\r\n' > win; mkdir d; printf 'y\n' > d/y; git add -A; git commit -qm x; sleep 1.1; git status -s; printf '1\n2\n3\n' > a; printf 'n\n' > n; touch -t 202001010000 b win; sleep 1.1; git config core.autocrlf true; "$G" commit -m said a 2>&1; sleep 1.1; git status -s 2>/dev/null; touch -t 202001020000 b win; "$G" add -A 2>&1; sleep 1.1; git status -s 2>/dev/null; touch -t 202001030000 b win; "$G" checkout -f; git ls-files --eol

=== check template-merge state
S() { rm -rf ../r2; git init -q -b main ../r2; cd ../r2; echo a > f; git add f; git commit -qm x; git switch -q -c q1; echo 1 > f; git commit -qam 1; git switch -q -c q2 main; echo 2 > f; git commit -qam 2; git branch -q -u main; git $1 q1 >/dev/null 2>&1; echo 5 > f; }; for w in merge cherry-pick 'merge --squash'; do for c in 'commit -a' 'commit -i f' 'commit -a -s' 'commit --cleanup=scissors -a' 'commit --cleanup=verbatim -a' 'commit -a --trailer A:b' 'commit -a -v'; do S "$w"; echo "== $w $c"; GIT_EDITOR=true $G $c 2>&1; echo rc=$?; cat .git/COMMIT_EDITMSG; git log -1 --format=%B; done; done

=== check template-kept state
git init -q -b main; echo a > f; git add f; git commit -qm x; printf 'one\n# two\n' > ../m; printf 'one\n\n# two\n\n' > ../m2; for m in m m2; do for c in "-F ../$m" "-F ../$m -e" "-t ../$m -e" "-t ../$m --no-edit" "-F ../$m --cleanup=verbatim"; do for x in -q -s '--trailer A:b'; do echo z >> f; GIT_EDITOR=true $G commit -a $x $c 2>&1; echo "$c $x rc=$?"; cat .git/COMMIT_EDITMSG; git log -1 --format=%B; done; done; done

=== check flags-commit-odd state
git init -q -b main; echo a > f; git add f; git commit -qm x; git switch -q -t -c two; echo b >> f; git commit -qam y; for c in '-uno' '-uno -uall -z' '--dry-run' '--branch -m b' ; do echo n > n; $G commit $c 2>&1; echo "$c rc=$?"; done; echo c >> f; git add f; for c in '-v --short' '-v --porcelain' '--amend --dry-run' '--branch -m z'; do $G commit $c 2>&1; echo "$c rc=$?"; done; git status -sb

=== refuse flags-commit-unborn
git init -q -b main; echo a > f; git add f
--- then
$G commit -C HEAD --dry-run

=== check hints-upstream state
seed; git branch even; git branch behind; git branch ahead; git branch apart; git branch gone; git switch -q -c up; git commit -q --allow-empty -m up; for b in ahead apart; do git switch -q $b; git commit -q --allow-empty -m $b; done; git switch -q main; for b in even ahead; do git branch -q -u main $b; done; for b in behind apart; do git branch -q -u up $b; done; git config branch.gone.remote .; git config branch.gone.merge refs/heads/nope; for set in a.b=c advice.statusHints=false status.aheadBehind=false; do for b in even behind ahead apart gone; do echo "== $set $b"; $G -c $set switch $b 2>&1; echo n >> f; git add f; $G -c $set status; $G -c $set commit --dry-run; $G -c $set commit --amend --dry-run; GIT_EDITOR=true $G -c $set commit --amend 2>&1; cat .git/COMMIT_EDITMSG; $G -c $set checkout 2>&1; git reset -q --hard HEAD; done; done
