=== setup
export LC_ALL=C TZ=UTC GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid
export GIT_AUTHOR_DATE='1600000000 +0000' GIT_COMMITTER_DATE='1600000000 +0000'
unset GIT_EDITOR GIT_CONFIG_COUNT XDG_CONFIG_HOME
export HOME=$(dirname "$PWD")/home; mkdir -p "$HOME"
story() { git init -q -b main .; mkdir -p sub/deep; echo a > a; echo s > sub/s; echo d > sub/deep/d; echo file > sub/file; git add -A; git commit -qm one; echo b >> a; git commit -qam two; git branch other HEAD~1; echo dirty >> a; echo dirty >> sub/s; echo new > sub/new; ln -s deep sub/link; cd sub; }
all() { for a in "$@"; do echo "== $a"; eval "\"\$G\" $a"; [ $? = 0 ] && echo rc=0 || echo rc=bad; done 2>/dev/null; }
every() { all "$1 commit -am x" "$1 add -A" "$1 status --short" "$1 log --oneline" "$1 diff --stat" "$1 branch made" "$1 switch -c made2" "$1 checkout other" "$1 restore a" "$1 -c alias.z=log z --oneline"; }
export -f story all every

=== check places-C-nowhere state
story
for p in typo typo/.. 'typo -C ..' 'deep -C typo' file file/.. file/ "$(printf '%0300d' 0)"; do every "-C $p"; all "-C $p gc -q" "-C $p init -q" "-C $p version" "-C $p clone -q .. made" "-C $p init -q made"; done

=== check places-C-there state
story
every '-C ""'; every '-C deep'; every '-C link'; every '-C deep -C ..'

=== check places-C-closed state
story
mkdir ../closed; chmod 600 ../closed
every '-C ../closed'; every '-C ../closed/..'
chmod 700 ../closed

=== refuse places-git-dir-empty-init
story
--- then
GIT_DIR= $G init -q made

=== check places-gc-named state
story
all 'gc typo' 'gc file' 'gc typo/..'

=== check places-named state
story
of() { all "$1 commit -am x" "$1 add -A" "$1 status --short"; }
for p in typo typo/../../.git '' file file/../../.git; do
of "--git-dir='$p'"
GIT_DIR=$p; export GIT_DIR; of ''; unset GIT_DIR
done
for p in typo typo/../.. ''; do
of "--work-tree='$p'"
GIT_WORK_TREE=$p; export GIT_WORK_TREE; of ''; unset GIT_WORK_TREE
done

=== refuse places-work-tree-nowhere
story
--- then
$G --work-tree=typo log

=== check places-git-dir-from-below state
story
all '--git-dir=../.git blame -s a' '--git-dir=../.git blame -s s' '--git-dir=../.git log --oneline' '--git-dir=../.git blame -s HEAD~1 -- ../a'

=== check places-git-dir-at-top state
story; cd ..
all '--git-dir=.git blame -s a' '--git-dir=.git diff' '--git-dir=.git diff --stat HEAD' '--git-dir=.git status --short' '--git-dir=.git commit -am x' 'log --oneline'

=== check places-roofs state
story; cd deep
for p in "$(cd ../..; pwd)" "$(cd ../..; pwd)/" "$(cd ..; pwd)" "$PWD" "$(cd ../..; pwd)/typo" "$(cd ../..; pwd)/typo:$(cd ../..; pwd)" ":$(cd ../..; pwd)" ''; do
GIT_CEILING_DIRECTORIES=$p; export GIT_CEILING_DIRECTORIES
echo "== roof ${p##*/}"
every ''
done

=== check places-gone state
story; top=$(cd ..; pwd)
for a in 'commit -am x' 'add -A' 'gc' 'log --oneline' "--git-dir=$top/.git log --oneline" '-C typo log' "-C $top/sub log --oneline" "-C $top/sub add -A"; do
mkdir gone; ( cd gone; rmdir "$top/sub/gone"; all "$a" )
done

=== refuse places-save-nowhere
story
--- then
$G -C typo save -m x

=== refuse places-save-folder-nowhere
story
--- then
$G save -C typo -m x

=== refuse places-save-folder-under-nowhere
story
--- then
$G -C typo save -C .. -m x

=== refuse places-gc-nowhere
story
--- then
$G gc typo

=== hold places-save-under-C
git init -q -b main outer; cd outer; echo a > a; git add a; git commit -qm one; echo b >> a
git init -q -b main ../away; echo o > ../away/o
$G -C ../away save -m away >/dev/null
test "$(git -C ../away log --format=%s)" = away && test "$(git log --format=%s)" = one
