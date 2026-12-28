=== setup
export LC_ALL=C TZ=UTC GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid
unset GIT_EDITOR GIT_CONFIG_COUNT XDG_CONFIG_HOME
seed() { git init -q -b main .; mkdir -p d/e; seq 1 20 > f; echo g > d/g; echo h > d/e/h; git add .; git commit -qm base; seq 2 22 > f; echo two > n; git add .; git commit -qm 'second: a change'; }
show() { git for-each-ref; git status -s; git ls-files -s; cat .git/config; }
export -f seed show

=== check tag-make state
seed; $G tag light; $G tag -a -m 'one line' heavy; $G tag -F - told < f; $G tag -f light HEAD~1; $G tag heavy; echo $?; $G tag -d told nosuch; echo $?; $G tag 'bad name'; echo $?; $G tag -l -n1; show

=== check tag-reflog state
seed; $G tag --create-reflog -m x v1; $G tag -f -m y v1; git reflog show refs/tags/v1; $G tag -d v1; ls .git/logs/refs

=== check rm state
seed; echo more >> n; $G rm n; echo $?; $G rm --cached n; $G rm -r d; $G rm nosuch; echo $?; $G rm f; ls; show

=== refuse rm-through-link
seed; mkdir ../out; echo mine > ../out/g; rm -r d; ln -s ../out d
--- then
$G rm -f d/g

=== check mv state
seed; $G mv n d; $G mv d z; $G mv f z/e/h; echo $?; $G mv -f f z/e/h; $G mv -k nosuch z; $G mv z z/e; echo $?; ls -R; show

=== check config state
seed; printf '# mine\n[a]\n\tk = 1 ; note\n\n[b "X"]\n\tj = 2\n' >> .git/config; $G config a.k 2; $G config set b.X.j 'three  '; $G config --add a.k 4; $G config a.k 5; echo $?; $G config unset --all a.k; $G config rename-section b.X c; $G config set --comment why new.key true; $G config --unset nosuch.key; echo $?; show

=== check remote state
seed; git clone -q . ../far; $G remote add far ../far; $G remote add far x; echo $?; $G remote update; $G remote rename far near; $G remote set-head near -a; $G remote -v; $G remote set-url --push near ../else; $G remote show -n near; $G remote set-branches --add near main; git branch --track mine near/main; $G remote remove near; echo $?; show

=== check reflog state
seed; git commit -q --amend -m again; git branch side; $G reflog expire --expire=now --all; git reflog; git commit -q --allow-empty -m x; $G reflog delete HEAD@{0}; git reflog; $G reflog exists refs/heads/side; echo $?; cat .git/logs/HEAD

=== check clean state
seed; echo '*.o' > .gitignore; touch a.o b d/x.o d/y; mkdir -p loose/deep nest; touch loose/deep/q; git init -q nest; $G clean; echo $?; $G clean -n -d; $G clean -f; $G clean -fd -e b; $G clean -fX; $G clean -fdx; ls -aR . | grep -v '^\./\.git'; $G clean -ffd; ls

=== check worktree state
seed; $G worktree add ../one; $G worktree add -b two ../two HEAD~1; $G worktree add --detach ../three; $G worktree add ../four main; echo $?; $G worktree lock --reason why ../two; $G worktree list --porcelain; echo x > ../one/x; $G worktree remove ../one; echo $?; $G worktree remove --force ../one; $G worktree move ../three ../moved; $G worktree remove ../two; echo $?; $G worktree unlock ../two; rm -r ../two; $G worktree prune -v; $G worktree list; ls -a .git/worktrees; show

=== check notes state
seed; $G notes add -m one; $G notes add -m two; echo $?; $G notes append -m more; $G notes add -m old HEAD~1; $G notes copy -f HEAD~1 HEAD; $G notes show; $G notes list; $G notes --ref=side add -m three; $G notes merge -s union side; $G notes remove HEAD~1; $G notes prune -v; git log --format=%s%n%N; git ls-tree -r refs/notes/commits; show

=== check apply state
seed; git diff HEAD~1 HEAD > ../p; git checkout -q HEAD~1; $G apply --check -v ../p; $G apply --stat --summary ../p; $G apply --index ../p; show; git reset -q --hard; $G apply ../p; $G apply ../p; echo $?; $G apply -R ../p; sed -i.bak 's/^4$/four/' f; rm f.bak; $G apply --reject ../p; echo $?; cat f.rej; git reset -q --hard; $G apply --3way ../p; show

=== check apply-outside state
seed; mkdir ../out; ln -s ../out link; printf 'diff --git a/link/x b/link/x\nnew file mode 100644\n--- /dev/null\n+++ b/link/x\n@@ -0,0 +1 @@\n+x\n' > ../p; $G apply ../p; echo $?; sed 's,link/x,../y,g' ../p > ../q; $G apply ../q; echo $?; ls ../out ..; show

=== check format-patch state
seed; echo dot >> f; GIT_AUTHOR_NAME='Jörg "J." Müller' git commit -qam 'Größe, and a subject that goes on for so long that it has to be broken into more than one line of the header
and on

A body
--
Reviewed-by: R <r@example.invalid>'; git config format.signature end; $G format-patch -o out HEAD~2; $G format-patch -1 -s --stdout; $G format-patch --cover-letter --stdout -v2 --to=a@example.invalid --from='Me <me@example.invalid>' HEAD~2; $G format-patch --attach=xx --stdout -1; $G format-patch --base=HEAD~2 --stdout -1; cat out/*

=== refuse format-patch-binary
seed; printf 'a\0b' > bin; git add bin; git commit -qm bin
--- then
$G format-patch -1

=== check notes-kept-when-not-stored state
seed; printf '#!/bin/sh\necho "typed by hand" > "$1"\n' > ../ed; chmod +x ../ed; export GIT_EDITOR=$PWD/../ed; mkdir -p .git/refs/notes; for c in edit add append "add -f"; do touch .git/refs/notes/commits.lock; $G notes $c >/dev/null 2>&1 && echo went; cat .git/NOTES_EDITMSG; rm .git/refs/notes/commits.lock; $G notes $c 2>/dev/null; ls .git | grep NOTES; git notes show; done

=== check submodule-names-that-climb state
git init -q -b main ../s; (cd ../s; echo x > x; git add x; git commit -qm s); n=0; for name in ../../../evil .. a/../b x/.. '' good; do for how in own kept; do for c in "rm sub" "rm -f sub" "rm --cached sub" "mv sub sub2" "mv sub d/" "rm -r ."; do n=$((n+1)); git init -q -b main ../r$n/r; cd ../r$n/r; mkdir d; echo q > d/q; git clone -q ../../s sub; printf '[submodule "%s"]\n\tpath = sub\n\turl = ../s\n' "$name" > .gitmodules; git add . 2>/dev/null; git commit -qm sub; [ $how = own ] || { mkdir -p .git/modules; mv sub/.git .git/modules/kk; echo 'gitdir: ../.git/modules/kk' > sub/.git; git -C .git/modules/kk config core.worktree ../../../sub; }; echo "$name $how $c"; $G $c 2>&1; echo rc=$?; git status -s 2>/dev/null; cat .gitmodules; ls ..; ls . .git/modules; cd ../../in; done; done; done

=== check tag-trust-levels state
seed; ssh-keygen -q -t ed25519 -N '' -f ../k; echo "t@example.invalid $(cat ../k.pub)" > ../ok; git config gpg.format ssh; git config user.signingkey "$PWD/../k.pub"; git config gpg.ssh.allowedSignersFile "$PWD/../ok"; git tag -s -m v v1 2>/dev/null || echo unsigned; git cat-file tag v1 | grep -c 'BEGIN SSH'; for l in Ultimate ULTIMATE ultimate Fully fully Marginal NEVER undefined; do for c in "tag -v" verify-tag; do $G -c gpg.minTrustLevel=$l $c v1 >/dev/null 2>&1; echo "$l $c $?"; done; done; rm ../k ../k.pub ../ok; git tag -d v1 > /dev/null; git config unset user.signingkey; git config unset gpg.ssh.allowedSignersFile

=== check config-with-an-empty-file state
seed; printf '[x]\n\ty = repo\n' >> .git/config; mkdir ../home; export HOME=$PWD/../home; printf '[x]\n\ty = home\n' > ../home/.gitconfig; unset GIT_CONFIG_GLOBAL; for how in "--file=" "--global" "--system"; do for op in "a.b c" "--add a.b c" "--replace-all a.b c" "--unset x.y" "--unset-all x.y" "--rename-section x z" "--remove-section x" "x.y" "--get x.y" "--get-all x.y" "--get-regexp x" "--list" "-e"; do echo "$how $op"; case $how in --global) export GIT_CONFIG_GLOBAL=;; --system) export GIT_CONFIG_SYSTEM=; unset GIT_CONFIG_NOSYSTEM;; esac; GIT_EDITOR='echo edited >>' $G config $how $op 2>/dev/null; echo rc=$?; unset GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM; export GIT_CONFIG_NOSYSTEM=1; done; done; $G config set --file "" a.b c 2>/dev/null; echo rc=$?; $G config get --file "" x.y; echo rc=$?; cat ../home/.gitconfig .git/config