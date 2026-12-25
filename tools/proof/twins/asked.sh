=== setup
export LC_ALL=C TZ=UTC GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid
unset GIT_EDITOR GIT_CONFIG_COUNT XDG_CONFIG_HOME
export HOME=$(dirname "$PWD")/home; mkdir -p "$HOME"
on() { d=$((1600000000 + $1 * 90000)); export GIT_AUTHOR_DATE="$d +0200" GIT_COMMITTER_DATE="$d -0500"; shift; git commit -q "$@"; }
story() { git init -q -b main .; mkdir docs src; printf 'one\ntwo\nthree\n' > docs/f1; echo hi > README; echo 'int main(){}' > src/m.c; git add -A; on 1 -m first; echo four >> docs/f1; on 2 -am second; git tag -a v1 -m 'version one'; git switch -q -c side; echo s > src/side; git add -A; on 3 -m side; git switch -q main; echo five >> docs/f1; on 4 -am third; GIT_AUTHOR_DATE='1600500000 +0000' GIT_COMMITTER_DATE='1600500000 +0000' git merge -q --no-ff side -m merged; echo six >> README; on 6 -am fourth; git tag light; }
all() { for a in "$@"; do echo "== $a"; eval "\"\$G\" $a"; [ $? = 0 ] && echo rc=0 || echo rc=bad; done 2>/dev/null; }
export -f on story all

=== check aliases state
story
git config alias.l 'log --oneline'; git config alias.two 'l -2'; git config alias.lg "log --pretty=format:'%h %s (%an)'"
git config alias.dq 'log "--format=%h  [%s]" -3'; git config alias.bs 'log --format=%h\ %s -3'; git config alias.st 'status -sb'
git config alias.d1 'diff --stat HEAD~2'; git config alias.log status; git config alias.Mixed.command 'log --oneline -2'
git config --add alias.twice 'log -1 --oneline'; git config --add alias.twice 'log -2 --oneline'
printf '[alias]\n\tglobal = log --oneline -1\n\tl = log -1\n' > "$HOME/.gitconfig"
all l 'l -1' two L 'LG -3' dq bs st d1 'log -1 --oneline' Mixed mixed twice global 'l --format=%s -2 -- docs' '-C docs l -2 -- f1' 'two -- README'
cd docs; all 'l -2 -- f1' d1

=== check alias-given state
story
all '-c alias.x="log --oneline -1" x' '-c alias.x=log -c alias.y="x -2" y --oneline' '-c alias.a.command="log --oneline -1" a'
GIT_CONFIG_PARAMETERS="'alias.p=log --oneline -2'" "$G" p

=== refuse alias-shell
story; git config alias.sh '!echo ran > ran'
--- then
$G sh

=== refuse alias-loop
story; git config alias.a b; git config alias.b a
--- then
$G a

=== refuse alias-unclosed
story; git config alias.a 'log "'
--- then
$G a

=== check settings-given state
story
all '-c core.abbrev=12 log --oneline -2' '-c log.date=short log -2' '-c color.ui=always log --oneline -2' '-c core.quotePath=false status -sb' \
  '-c log.showSignature=false log -1' '-c diff.noprefix=true diff HEAD~1' '-c log.decorate=full log -3 --oneline' '-c format.pretty=oneline log -2' \
  '-c user.name="it'\''s ! odd" -c log.abbrevCommit=true log -1' '--no-optional-locks status -sb' '--no-pager -c core.quotePath=false log -1' '-c a.b= log -1 --oneline'

=== check named-folders state
story; echo x >> README; top=$(basename "$PWD")
all '--git-dir=.git log -1 --oneline' '--git-dir .git --work-tree . status -sb' '--git-dir=.git --work-tree=. diff --stat HEAD~2' '--work-tree=. log -1 --oneline'
cd docs; all '--git-dir=../.git --work-tree=.. log --oneline -2 -- f1' '--git-dir=../.git --work-tree=.. diff --stat HEAD~2'
cd ../..; here=$top; all "--git-dir=$here/.git --work-tree=$here log --oneline -2" "--git-dir=$here/.git --work-tree=$here status -sb" "--git-dir $here/.git --work-tree $here diff --stat HEAD~2" "--git-dir=$here/.git --work-tree=$here log --oneline -2 -- README" "--git-dir=$here/.git --work-tree=$here show --stat HEAD" "-C $here --git-dir=.git --work-tree=. log -1 --oneline"

=== check commit-given state
story; echo x >> README
"$G" -c user.name=Given -c user.email=g@x commit -qam given; echo rc=$?; git log -1 --format='%an <%ae> %s'

=== check hook-sees-given state
story; printf '#!/bin/sh\necho "[$GIT_CONFIG_PARAMETERS]" >&2\ngit config user.name >&2\n' > .git/hooks/pre-commit; chmod +x .git/hooks/pre-commit; echo x >> README
"$G" -c user.name=Given commit -qam given 2>&1; echo rc=$?

=== check format-empty
story
for f in --format= --pretty= --format=format: --format=tformat:; do
all "log $f -3" "log $f -p -3" "log $f --stat" "log $f --name-only" "log $f --name-status" "log $f -p --stat -2" "log $f -z --name-only -3" "log $f --reverse --name-only" "log $f --cc -p" "log $f --name-only -- README" "show $f" "show $f --stat HEAD~1" "show $f v1" "rev-list $f -3 HEAD"
done
