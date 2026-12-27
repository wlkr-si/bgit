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

=== check alias-of-asking-elsewhere state
story; mkdir s; git config alias.in 'rev-parse --git-dir --show-prefix --is-inside-work-tree'; git config alias.two in; git config alias.st 'status -s'; git config alias.lt 'ls-tree --name-only HEAD'
git clone -q --bare . ../bare.git; git -C ../bare.git config alias.lt 'ls-tree HEAD'; echo z >> README; git config alias.lg 'log --oneline -1'; top=$(basename "$PWD"); cd ..
all "--git-dir=$top/.git two" "--git-dir=$top/.git --work-tree=$top two" "-C $top/s two" "-C $top --git-dir=.git two" "--git-dir=$top/.git --work-tree=$top st" "--git-dir=$top/.git lg" '--git-dir=bare.git lt' "--git-dir=bare.git --work-tree=$top lt" "-c alias.d=diff --git-dir=$top/.git --work-tree=$top d -- README" "-c 'alias.rp=rev-parse --git-dir' --git-dir=$top/.git rp"
export GIT_DIR=$top/.git; all two '-c alias.q=two q'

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
for f in --format= --format=format: --format=tformat:; do
all "log $f -3" "log $f -p -3" "log $f --stat" "log $f --name-only" "log $f --name-status" "log $f -p --stat -2" "log $f -z --name-only -3" "log $f --reverse --name-only" "log $f --cc -p" "log $f --name-only -- README" "show $f" "show $f --stat HEAD~1" "show $f v1" "rev-list $f -3 HEAD"
done

=== check versions-ranges
story
for r in HEAD~2..HEAD ..HEAD~2 HEAD~3.. v1..main v1...side 'HEAD^!' 'HEAD~2^!' 'v1^!' '^HEAD~2 HEAD' 'HEAD ^HEAD~2'; do
all "show $r" "show --oneline $r" "show --stat $r" "show -s $r" "log --oneline $r" "show --oneline $r -- docs" "show --stat $r docs/f1"
done

=== check versions-counted
story
all 'show -1' 'show -3' 'show -n2 --oneline' 'show --max-count=2 --stat' 'show -3 -s v1' 'show -1 HEAD~1 HEAD~2'

=== check versions-then-files
story
for f in docs/f1 README docs; do all "show HEAD $f" "show --stat v1 $f" "log --oneline side $f" "diff HEAD~2 $f"; done
all 'show HEAD README docs' 'show HEAD README nothere' 'show HEAD nothere' 'log README nothere' 'log --oneline -2 README -p' 'diff README nothere' "show HEAD 'docs/*'" "log --oneline 'docs/*'"
cd docs; all 'show HEAD f1' 'log --oneline -2 f1' 'diff HEAD~2 f1'

=== check versions-diff
story; echo seven >> README
for r in '^HEAD~2 HEAD' 'HEAD ^HEAD~2' '^HEAD~2' '^HEAD' 'HEAD^!' 'HEAD~2^!' 'v1^!' 'side^!' '^v1 ^side' 'HEAD~4^!'; do
all "diff $r" "diff --stat $r" "diff --name-status $r -- docs" "diff --cached $r"
done

=== check versions-at-a-date state
story
for d in yesterday '2020-09-15' '2020-09-16' '2020-09-17' '2020-09-18' '2 weeks ago' now '2030-01-01' '2019-01-01'; do
for n in '' main HEAD side; do all "log -1 --oneline '$n@{$d}'"; done
all "show -s --oneline '@{$d}'" "log --oneline '@{$d}..'" "diff --stat '@{$d}'" "show 'main@{$d}:docs/f1'"
done

=== check dates
dated() { git init -q -b main .; i=0; for d in '1000000 +0000' '951782399 -0800' '1193500000 +0100' '1301187600 +0545' '1414285200 -0500' '1672531200 +1400' '2524608000 -1200'; do i=$((i+1)); echo $i > f; git add f; GIT_AUTHOR_DATE="@$d" GIT_COMMITTER_DATE="@$d" git commit -qm c$i; done; git tag -a -m t t1 HEAD~2; }
dated
for z in UTC0 America/Chicago Europe/Paris Australia/Lord_Howe; do export TZ=$z
for d in local default-local iso-local iso-strict-local rfc-local short-local raw-local human human-local 'format:%Y-%m-%d %H:%M:%S %z' 'format:%a %b %e %l:%M %p %j %V %G' 'format-local:%F %T %z' 'format:%c|%x|%X|%s|%%' 'format:%-d/%-m/%y %A %B' 'format:%-y|%-e|%-S|%-j'; do
all "log --date='$d' --format='%h %ad|%cd'" "log -2 --date='$d'"
done
all "log --format='%h %ah %ch'" "-c log.date=local log -2" "-c 'log.date=format:%Y' log -2" "show --date=local t1"
done

=== refuse another-commands-options
story; echo x >> README; git add README
--- then
$G log --cached && exit; $G show --staged && exit; $G diff --all && exit; $G diff --cached -1 && exit; $G diff --no-decorate && exit; $G rev-list --quiet --count HEAD && exit; $G log --quiet --exit-code && exit; $G diff --cc HEAD && exit; $G log --count && exit; $G log -m && exit; exit 2

=== check quiet-and-last-of-two
story; echo x >> README; git add README
--- then
$G rev-list --quiet HEAD; echo $?; $G show -q; $G show --quiet; $G log -q -2; $G log --pretty= --name-only; $G show --pretty= --name-only; $G log --oneline --decorate --no-decorate -1; $G log --oneline --no-decorate --decorate=full -1; $G log --color=always --no-color -1; $G diff --cached --no-color --color; $G log --oneline --abbrev=10 --abbrev=12 -1; $G show :README; $G show :0:README

=== refuse empty-values
story
--- then
$G status --porcelain= && exit; $G status --untracked-files= && exit; $G log --author= && exit; $G log -S '' && exit; $G diff --stat= && exit; $G blame -L '' README && exit; $G log -n -- README && exit; $G log --skip && exit; exit 2

=== check blame-names
story; git checkout -q main; echo 1 > main; echo 2 > other; echo 3 > ./-s; git add -A; git commit -qm names; git branch other
all 'blame -- main other' 'blame -- other main' 'blame main other' 'blame HEAD -- -s' 'blame -s -- main' 'blame -- -s' 'blame main -- other' 'blame other --' 'blame -- a b c'

=== check follows-with-an-exclusion
story; git config remote.origin.url x; git config remote.origin.fetch '+refs/heads/*:refs/remotes/origin/*'; git config --add remote.origin.fetch '^refs/remotes/origin/*'; b=$(git branch --show-current); git update-ref refs/remotes/origin/$b HEAD~1; git config branch.$b.remote origin; git config branch.$b.merge refs/heads/$b
all 'status -sb' status 'branch -vv' 'status --porcelain=v2 -b' 'rev-list --count @{u}..HEAD'; git config branch.$b.remote .; git config branch.$b.merge refs/remotes/origin/$b; all 'status -sb' 'branch -vv'

=== refuse date-unknown
story
--- then
$G log --date=format:%Q

=== check colours-chosen state
story; git update-ref refs/remotes/origin/main HEAD~1; git update-ref refs/stash HEAD; printf 'seven  \n\n' >> README; echo u > new
printf '[color "diff"]\n meta = 11\n frag = magenta bold\n func = 146 bold\n commit = yellow bold\n old = red bold\n new = green bold\n context = blue\n whitespace = red reverse\n[color "diff-highlight"]\n oldNormal = red\n[color "decorate"]\n branch = cyan\n remoteBranch = blue reverse\n tag = black yellow\n stash = dim\n HEAD = white blue bold\n[color "grep"]\n match = black green\n[color "status"]\n added = blue\n changed = magenta\n untracked = cyan\n[color "branch"]\n current = yellow\n' >> .git/config
all 'log --color=always -p --stat -4' 'log --color=always --oneline --decorate' 'log --color=always --grep=e -3' "log --color=always --format='%C(auto)%h%d %s'" 'show --color=always v1' 'diff --color=always' 'diff --color=always HEAD~3 --stat' '-c color.ui=always status' '-c color.ui=always status -sb' '-c color.ui=always branch -v'
printf '[color "diff"]\n new = ""\n old = normal\n whitespace = ""\n meta = ""\n' >> .git/config
all 'log --color=always -p -3' 'diff --color=always'

=== refuse colour-unreadable
story; git config color.diff.old nosuchcolour
--- then
$G log --color=always -p

=== check format-named
story
P="-c 'pretty.lg=format:%h %s (%an)' -c pretty.a1=lg -c pretty.a2=a1 -c pretty.ref=reference -c pretty.short=%h -c 'pretty.on=oneline'"
for f in lg a2 ref on short o one me fu ra ONELINE; do all "$P log -3 --pretty=$f" "$P -c format.pretty=$f show"; done
git notes add -m noted HEAD; all 'log -2 --pretty' '-c format.pretty=oneline log -2 --pretty=medium' 'show --pretty'
all "$P -c format.pretty=nosuch diff HEAD~2" "-c log.date=relative log -2 --pretty=reference" "-c log.date=local log -2 --pretty=reference" "-c log.date=iso show -s --pretty=ref"

=== check settings-that-do-not-matter
story
for s in grep.patternType=perl diff.algorithm=histogram diff.wsErrorHighlight=all; do
all "-c $s log -3" "-c $s log --oneline -3" "-c $s log --name-status -3" "-c $s show -s" "-c $s show --name-only" "-c $s diff --name-only HEAD~2" "-c $s rev-list -3 HEAD"
done
all '-c grep.patternType=perl diff HEAD~2' '-c grep.patternType=perl log -p -2' '-c grep.patternType=perl log --grep=first -E' '-c log.showSignature=false show' '-c diff.algorithm=histogram log -S five --oneline'

=== check algorithm-patch
story
all '-c diff.algorithm=histogram log -p' '-c diff.algorithm=patience log -p' '-c diff.algorithm=histogram diff HEAD~2' '-c diff.algorithm=minimal show'

