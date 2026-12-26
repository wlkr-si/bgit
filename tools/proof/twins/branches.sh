=== setup
export LC_ALL=C TZ=UTC GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid
unset GIT_EDITOR GIT_CONFIG_COUNT XDG_CONFIG_HOME
seed() { git init -q -b main .; echo base > f; git add f; git commit -qm base; }
hook() { mkdir -p .git/hooks; printf '#!/bin/sh\n%s\n' "$2" > .git/hooks/$1; chmod +x .git/hooks/$1; }
export -f seed hook


=== check symref-commit state
{ seed; git symbolic-ref refs/heads/alias refs/heads/main; git symbolic-ref HEAD refs/heads/alias; echo n>f; git add f; } >/dev/null 2>&1
$G commit -qm n 2>&1; echo rc=$?

=== check symref-branch-f state
{ seed; git branch o; git symbolic-ref refs/heads/alias refs/heads/o; echo n>f; git commit -qam n; } >/dev/null 2>&1
$G branch -f alias main 2>&1; echo rc=$?

=== check symref-delete state 
seed; git symbolic-ref refs/heads/alias refs/heads/main; $G branch -d alias

=== refuse head-empty
seed; echo n>f; git add f; : > .git/HEAD
--- then
$G commit -qm n

=== refuse branch-empty
seed; echo n>f; git add f; : > .git/refs/heads/main
--- then
$G commit -qm n

=== refuse branch-garbage
seed; echo n>f; git add f; echo junk > .git/refs/heads/main
--- then
$G commit -qm n

=== check ab-delete-then-a state 
seed; git branch a/b; $G branch -d a/b; $G branch a; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check a-delete-then-ab state 
seed; git branch a; $G branch -d a; $G branch a/b; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check ab-bgit-then-a state 
seed; $G branch a/b; $G branch -d a/b; $G branch a; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check ab-switch state 
seed; $G switch -qc a/b; $G switch -q main; $G branch -D a/b >/dev/null; $G switch -qc a; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== refuse a-then-ab
seed; git branch a
--- then
$G branch a/b

=== check rename-a-into-itself state
{ seed; git branch a; } >/dev/null 2>&1
$G branch -m a a/b 2>&1; echo rc=$?

=== check rename-self-forced state 
seed; git switch -qc x; echo n>f; git commit -qam only-on-x; git switch -q main; $G branch -f -m x x; [ $? = 0 ] && echo rc=0 || echo rc=bad; git log -1 --format=%s x

=== check rename-self state 
seed; git branch x; $G branch -m x x; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check rename-self-current state 
seed; $G branch -m main main; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check rename state 
seed; git branch x; git config branch.x.remote origin; $G branch -m x y; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check rename-current state 
seed; git config branch.main.remote origin; $G branch -m trunk; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check rename-onto-forced state 
seed; git branch x; git branch y; $G branch -f -m x y; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check new-case state 
seed; $G branch Main 2>/dev/null; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== refuse rename-case mac
seed; git switch -qc foo; echo n>f; git commit -qam only-on-foo; git switch -q main
--- then
$G branch -f -m foo Foo

=== refuse rename-case-current mac
seed; git switch -qc foo; echo n>f; git commit -qam n
--- then
$G branch -f -m foo Foo

=== refuse rename-case-packed mac
seed; git branch foo; git pack-refs --all
--- then
$G branch -f -m foo Foo

=== refuse rename-case-folder mac
seed; git branch a/b
--- then
$G branch -f -m a/b A/b

=== refuse delete-case-current mac
seed; git switch -qc topic; echo n>f; git commit -qam n
--- then
$G branch -D TOPIC

=== refuse delete-case-other mac
seed; git branch other
--- then
$G branch -D OTHER

=== refuse force-case-current mac
seed; git switch -qc topic; echo n>f; git commit -qam n
--- then
$G branch -f TOPIC main

=== refuse switch-case-commit mac
seed; git switch -q MAIN 2>/dev/null; echo n>f; git add f
--- then
$G commit -qm n

=== refuse case-folder-new mac
seed; git branch a/b
--- then
$G branch A/c

=== refuse bad-name-x_lock
seed
--- then
$G branch -- 'x.lock'

=== refuse bad-switch-x_lock
seed
--- then
$G switch -c 'x.lock'

=== refuse bad-name-a_lock_b
seed
--- then
$G branch -- 'a.lock/b'

=== refuse bad-switch-a_lock_b
seed
--- then
$G switch -c 'a.lock/b'

=== refuse bad-name-a__1_
seed
--- then
$G branch -- 'a@{1}'

=== refuse bad-switch-a__1_
seed
--- then
$G switch -c 'a@{1}'

=== refuse bad-name-a__b
seed
--- then
$G branch -- 'a..b'

=== refuse bad-switch-a__b
seed
--- then
$G switch -c 'a..b'

=== refuse bad-name-a_
seed
--- then
$G branch -- 'a.'

=== refuse bad-switch-a_
seed
--- then
$G switch -c 'a.'

=== refuse bad-name-HEAD
seed
--- then
$G branch -- 'HEAD'

=== refuse bad-switch-HEAD
seed
--- then
$G switch -c 'HEAD'

=== refuse bad-name--x
seed
--- then
$G branch -- '-x'

=== refuse bad-switch--x
seed
--- then
$G switch -c '-x'

=== check delete-config state 
seed; git branch a; git config branch.a.remote origin; git config branch.a.merge refs/heads/a; git config branch.main.remote origin; $G branch -D a >/dev/null; $G branch a; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check delete-multi state 
seed; git branch a; git branch b; $G branch -d a nothere b; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== refuse delete-held-by-update-refs
seed; echo 1>g; git add g; git commit -qm 1; git branch mid; echo 2>g; git commit -qam 2; GIT_SEQUENCE_EDITOR="sed -i.bak 1s/^pick/edit/" git rebase -q -i --update-refs main~2
--- then
$G branch -D mid

=== check delete-removes-history state 
seed; git branch a; $G branch -d a; git reflog exists refs/heads/a; echo $?

=== check sorted-and-in-columns
seed; i=0; for b in c a b dd eee; do i=$((i+1)); git switch -q main; git switch -qc $b; GIT_COMMITTER_DATE="170000010$i +0000" GIT_AUTHOR_DATE="17000009$((9-i))0 +0000" git commit -q --allow-empty -m $b; git branch $b-2; git update-ref refs/remotes/origin/$b HEAD~1; done
for s in committerdate -committerdate authordate -authordate creatordate -creatordate -refname; do $G branch -a --sort=$s; done; git switch -q --detach; git config branch.sort -committerdate; $G branch -a
for w in 13 14 15 21 22 28 29 40 80; do echo "== $w"; COLUMNS=$w $G -c column.ui=always branch -a | sed 's/$/|/'; done; $G branch --column; $G -c column.ui=always -c column.branch=plain branch; $G -c column.ui=auto branch; $G branch --column=never

=== check edit-description state
seed; git branch q; export GIT_EDITOR='sh -c "cat \$1; echo hello > \$1; echo two >> \$1" x'
$G branch --edit-description; $G branch --edit-description; $G branch --edit-description q; GIT_EDITOR='sh -c ": > \$1" x' $G branch --edit-description; $G branch --edit-description nope 2>&1; echo rc=$?; git switch -q --detach; $G branch --edit-description 2>&1; echo rc=$?; cat .git/config
