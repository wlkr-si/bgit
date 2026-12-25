=== setup
export LC_ALL=C TZ=UTC GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid
export GIT_AUTHOR_DATE='1700000000 +0000' GIT_COMMITTER_DATE='1700000000 +0000'
unset GIT_EDITOR GIT_CONFIG_COUNT XDG_CONFIG_HOME
seed() { git init -q -b main .; echo a > f; git add f; git commit -qm one; }
odd() { git init -q -b main .; printf 'x\n' > f; printf 'x\n' > "$(printf 'od\nd\tname')"; git add .; git commit -qm one; git branch side; printf 'y\n' > f; printf 'y\n' > "$(printf 'od\nd\tname')"; git commit -qam two; }
said() { code=0; "$@" > ../said 2>&1 || code=$?; }
export -f seed odd said

=== hold lists-keep-their-lines-and-names-written-out
odd; echo mine > f; echo mine > "$(printf 'od\nd\tname')"; said $G switch side; [ $code = 6 ] && [ "$(wc -l < ../said)" -eq 3 ] && grep -qxF "$(printf '\tf')" ../said && grep -qxF "$(printf '\t')od\\nd\\tname (conflict)" ../said

=== hold lists-of-files-in-the-way
odd; git switch -q side; git rm -q f; git commit -qm gone; echo mine > f; said $G switch main; [ $code = 6 ] && grep -qxF "$(printf '\tf') (conflict)" ../said

=== hold a-name-cannot-start-a-line-of-its-own
git init -q -b main .; n="$(printf 'z\nremote: said')"; echo 1 > "$n"; git add .; git commit -qm one; git branch side; echo 2 > "$n"; git commit -qam two; echo mine > "$n"; said $G switch side; [ $code = 6 ] && [ "$(wc -l < ../said)" -eq 2 ] && grep -qF 'z\nremote: said' ../said

=== hold commands-lists-what-bgit-does
seed; $G commands > ../said && grep -q '^commands: This list' ../said && ! grep -q '^describe:' ../said && $G commands --json | grep -q '"command":"commands"'

=== hold describe-is-not-a-command
seed; said $G describe; [ $code = 2 ] && grep -qF "bgit has no 'describe'" ../said

=== refuse commit-with-unknown-diff-algorithm
seed; echo b > f; git add f; git config diff.algorithm fastest
--- then
$G commit -qm two

=== refuse commit-all-with-unknown-diff-algorithm
seed; echo b > f; git config diff.algorithm fastest
--- then
$G commit -qam two

=== refuse pull-with-unknown-diff-algorithm
seed; git init -q --bare -b main ../far.git; git push -q ../far.git main; git clone -q ../far.git in; cd in; (git clone -q ../../far.git ../other; cd ../other; echo b > f; git commit -qam two; git push -q origin main); git config diff.algorithm fastest
--- then
$G pull

=== hold a-message-search-is-named
seed; for c in show log diff rev-list; do said $G $c :/one; [ $code = 3 ] && grep -qF 'look a commit up by its message' ../said || exit 1; done

=== hold a-full-path-is-not-called-outside
seed; for c in add status; do said $G $c "$PWD/f"; [ $code = 3 ] && grep -qF 'from the root of the disk' ../said && ! grep -qF 'outside' ../said || exit 1; done

=== hold git-dir-elsewhere-says-why
git init -q -b main in; (cd in; seed); said $G --git-dir="$PWD/in/.git" status; [ $code = 2 ] && grep -qF 'add --work-tree with its folder' ../said && $G --git-dir="$PWD/in/.git" --work-tree="$PWD/in" status --porcelain
