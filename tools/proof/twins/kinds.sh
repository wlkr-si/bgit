=== setup
export LC_ALL=C TZ=UTC GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid
unset GIT_EDITOR GIT_CONFIG_COUNT XDG_CONFIG_HOME
seed() { git init -q -b main .; echo base > f; git add f; git commit -qm base; }
hook() { mkdir -p .git/hooks; printf '#!/bin/sh\n%s\n' "$2" > .git/hooks/$1; chmod +x .git/hooks/$1; }
export -f seed hook


=== refuse s256-commit--m-x
git init -q -b main --object-format=sha256 .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git remote add origin "host:$(dirname "$PWD")/far.git"; git init -q --bare --object-format=sha256 -b main ../far.git; git push -q origin main; echo n>f; git add f
--- then
$G commit -m x

=== refuse s256-commit--am-x
git init -q -b main --object-format=sha256 .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git remote add origin "host:$(dirname "$PWD")/far.git"; git init -q --bare --object-format=sha256 -b main ../far.git; git push -q origin main; echo n>f; git add f
--- then
$G commit -am x

=== refuse s256-commit---amend--m-x
git init -q -b main --object-format=sha256 .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git remote add origin "host:$(dirname "$PWD")/far.git"; git init -q --bare --object-format=sha256 -b main ../far.git; git push -q origin main; echo n>f; git add f
--- then
$G commit --amend -m x

=== refuse s256-branch-x
git init -q -b main --object-format=sha256 .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git remote add origin "host:$(dirname "$PWD")/far.git"; git init -q --bare --object-format=sha256 -b main ../far.git; git push -q origin main; echo n>f; git add f
--- then
$G branch x

=== refuse s256-branch--d-side
git init -q -b main --object-format=sha256 .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git remote add origin "host:$(dirname "$PWD")/far.git"; git init -q --bare --object-format=sha256 -b main ../far.git; git push -q origin main; echo n>f; git add f
--- then
$G branch -d side

=== refuse s256-branch--m-side-z
git init -q -b main --object-format=sha256 .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git remote add origin "host:$(dirname "$PWD")/far.git"; git init -q --bare --object-format=sha256 -b main ../far.git; git push -q origin main; echo n>f; git add f
--- then
$G branch -m side z

=== refuse s256-switch-side
git init -q -b main --object-format=sha256 .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git remote add origin "host:$(dirname "$PWD")/far.git"; git init -q --bare --object-format=sha256 -b main ../far.git; git push -q origin main; echo n>f; git add f
--- then
$G switch side

=== refuse s256-switch--c-y
git init -q -b main --object-format=sha256 .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git remote add origin "host:$(dirname "$PWD")/far.git"; git init -q --bare --object-format=sha256 -b main ../far.git; git push -q origin main; echo n>f; git add f
--- then
$G switch -c y

=== refuse s256-checkout-side
git init -q -b main --object-format=sha256 .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git remote add origin "host:$(dirname "$PWD")/far.git"; git init -q --bare --object-format=sha256 -b main ../far.git; git push -q origin main; echo n>f; git add f
--- then
$G checkout side

=== refuse s256-fetch
git init -q -b main --object-format=sha256 .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git remote add origin "host:$(dirname "$PWD")/far.git"; git init -q --bare --object-format=sha256 -b main ../far.git; git push -q origin main; echo n>f; git add f
--- then
$G fetch

=== refuse s256-fetch--p
git init -q -b main --object-format=sha256 .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git remote add origin "host:$(dirname "$PWD")/far.git"; git init -q --bare --object-format=sha256 -b main ../far.git; git push -q origin main; echo n>f; git add f
--- then
$G fetch -p

=== refuse s256-pull
git init -q -b main --object-format=sha256 .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git remote add origin "host:$(dirname "$PWD")/far.git"; git init -q --bare --object-format=sha256 -b main ../far.git; git push -q origin main; echo n>f; git add f
--- then
$G pull

=== refuse s256-push
git init -q -b main --object-format=sha256 .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git remote add origin "host:$(dirname "$PWD")/far.git"; git init -q --bare --object-format=sha256 -b main ../far.git; git push -q origin main; echo n>f; git add f
--- then
$G push

=== refuse s256-push-origin-side
git init -q -b main --object-format=sha256 .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git remote add origin "host:$(dirname "$PWD")/far.git"; git init -q --bare --object-format=sha256 -b main ../far.git; git push -q origin main; echo n>f; git add f
--- then
$G push origin side

=== refuse s256-status
git init -q -b main --object-format=sha256 .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git remote add origin "host:$(dirname "$PWD")/far.git"; git init -q --bare --object-format=sha256 -b main ../far.git; git push -q origin main; echo n>f; git add f
--- then
$G status

=== refuse s256-log
git init -q -b main --object-format=sha256 .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git remote add origin "host:$(dirname "$PWD")/far.git"; git init -q --bare --object-format=sha256 -b main ../far.git; git push -q origin main; echo n>f; git add f
--- then
$G log

=== refuse s256-add-f
git init -q -b main --object-format=sha256 .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git remote add origin "host:$(dirname "$PWD")/far.git"; git init -q --bare --object-format=sha256 -b main ../far.git; git push -q origin main; echo n>f; git add f
--- then
$G add f

=== refuse s256-gc
git init -q -b main --object-format=sha256 .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git remote add origin "host:$(dirname "$PWD")/far.git"; git init -q --bare --object-format=sha256 -b main ../far.git; git push -q origin main; echo n>f; git add f
--- then
$G gc

=== refuse s256-restore-f
git init -q -b main --object-format=sha256 .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git remote add origin "host:$(dirname "$PWD")/far.git"; git init -q --bare --object-format=sha256 -b main ../far.git; git push -q origin main; echo n>f; git add f
--- then
$G restore f

=== refuse s256-branch
git init -q -b main --object-format=sha256 .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git remote add origin "host:$(dirname "$PWD")/far.git"; git init -q --bare --object-format=sha256 -b main ../far.git; git push -q origin main; echo n>f; git add f
--- then
$G branch

=== refuse reft-commit--m-x
git init -q -b main --ref-format=reftable .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; echo n>f; git add f
--- then
$G commit -m x

=== refuse reft-commit--am-x
git init -q -b main --ref-format=reftable .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; echo n>f; git add f
--- then
$G commit -am x

=== refuse reft-commit---amend--m-x
git init -q -b main --ref-format=reftable .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; echo n>f; git add f
--- then
$G commit --amend -m x

=== refuse reft-branch-x
git init -q -b main --ref-format=reftable .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; echo n>f; git add f
--- then
$G branch x

=== refuse reft-branch--d-side
git init -q -b main --ref-format=reftable .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; echo n>f; git add f
--- then
$G branch -d side

=== refuse reft-branch--m-side-z
git init -q -b main --ref-format=reftable .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; echo n>f; git add f
--- then
$G branch -m side z

=== refuse reft-switch-side
git init -q -b main --ref-format=reftable .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; echo n>f; git add f
--- then
$G switch side

=== refuse reft-switch--c-y
git init -q -b main --ref-format=reftable .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; echo n>f; git add f
--- then
$G switch -c y

=== refuse reft-checkout-side
git init -q -b main --ref-format=reftable .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; echo n>f; git add f
--- then
$G checkout side

=== refuse reft-fetch
git init -q -b main --ref-format=reftable .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; echo n>f; git add f
--- then
$G fetch

=== refuse reft-fetch--p
git init -q -b main --ref-format=reftable .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; echo n>f; git add f
--- then
$G fetch -p

=== refuse reft-pull
git init -q -b main --ref-format=reftable .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; echo n>f; git add f
--- then
$G pull

=== refuse reft-push
git init -q -b main --ref-format=reftable .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; echo n>f; git add f
--- then
$G push

=== refuse reft-push-origin-side
git init -q -b main --ref-format=reftable .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; echo n>f; git add f
--- then
$G push origin side

=== refuse reft-status
git init -q -b main --ref-format=reftable .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; echo n>f; git add f
--- then
$G status

=== refuse reft-log
git init -q -b main --ref-format=reftable .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; echo n>f; git add f
--- then
$G log

=== refuse reft-add-f
git init -q -b main --ref-format=reftable .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; echo n>f; git add f
--- then
$G add f

=== refuse reft-gc
git init -q -b main --ref-format=reftable .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; echo n>f; git add f
--- then
$G gc

=== refuse reft-restore-f
git init -q -b main --ref-format=reftable .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; echo n>f; git add f
--- then
$G restore f

=== refuse reft-branch
git init -q -b main --ref-format=reftable .; echo base>f; git add f; git commit -qm base; git branch side; git tag t1; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; echo n>f; git add f
--- then
$G branch

=== refuse core-worktree
seed; mkdir ../elsewhere; git config core.worktree "$(dirname "$PWD")/elsewhere"; echo x>../elsewhere/f
--- then
$G commit -qam x

=== refuse core-bare-with-files
seed; git config core.bare true; echo n>f
--- then
$G commit -qam n

=== refuse env-gitdir-other
seed; git init -q ../o
--- then
GIT_DIR=$PWD/../o/.git $G commit -qm x --allow-empty

=== refuse env-index-other
seed; echo n>f
--- then
GIT_INDEX_FILE=$PWD/../idx $G commit -qam x

=== refuse env-objects
seed; echo n>f
--- then
GIT_OBJECT_DIRECTORY=$PWD/../objs $G commit -qam x

=== refuse env-namespace
seed; echo n>f
--- then
GIT_NAMESPACE=ns $G commit -qam x

=== refuse env-common
seed; echo n>f; git init -q ../o
--- then
GIT_COMMON_DIR=$PWD/../o/.git $G commit -qam x

=== refuse env-gitdir-subdir
seed; mkdir s; echo n>s/n
--- then
(cd s && GIT_DIR=$PWD/../.git $G add .)

=== refuse env-gitdir-init
mkdir -p sub
--- then
GIT_DIR=$PWD/sub/g.git $G init -q
=== check plain state 
$G init -q -b main .; ls -a; cat .git/HEAD

=== check named state 
$G init -q -b main sub; cat sub/.git/HEAD

=== check dash-C state 
mkdir d; $G -C d init -q -b main sub; ls . d; cat d/sub/.git/HEAD

=== check again state 
seed; echo n>f; $G init -q; git status --porcelain

=== check again-branch state 
seed; $G init -q -b other; cat .git/HEAD

=== refuse bare-full
printf "[user]\n\tname = MyName\n" > config; echo notes > description
--- then
$G init --bare -q

=== check template state
{ mkdir -p ../tpl/hooks; printf "#!/bin/sh\nexit 1\n" > ../tpl/hooks/pre-commit; chmod +x ../tpl/hooks/pre-commit; } >/dev/null 2>&1
GIT_TEMPLATE_DIR=$(dirname "$PWD")/tpl $G init -q 2>&1; echo rc=$?

=== check template-config state
{ printf "[init]\n\ttemplateDir = /nowhere\n" > ../cfg; } >/dev/null 2>&1
GIT_CONFIG_GLOBAL=$(dirname "$PWD")/cfg $G init -q 2>&1; echo rc=$?

=== refuse default-hash
true
--- then
GIT_DEFAULT_HASH=sha256 $G init -q

=== refuse default-reftable
printf "[init]\n\tdefaultRefFormat = reftable\n" > ../cfg
--- then
GIT_CONFIG_GLOBAL=$(dirname "$PWD")/cfg $G init -q

=== refuse bad-branch
true
--- then
$G init -q -b x.lock

=== refuse dangling-git
ln -s ../nowhere .git
--- then
$G init -q
