=== setup
export LC_ALL=C TZ=UTC GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid
unset GIT_EDITOR GIT_CONFIG_COUNT XDG_CONFIG_HOME
export Z=$(dirname "$PWD") GIT_SSH_COMMAND="$GIT_SSH"
printf '#!/bin/sh\ntouch "$UP"; sleep ${NAP:-2}; echo words > "$1"\n' > "$Z/ed"; chmod +x "$Z/ed"; export ED=$Z/ed
cat > "$Z/slowssh" <<'S'
#!/bin/sh
touch "$UP"; sleep 3
while [ $# -gt 1 ]; do shift; done
exec sh -c "$1"
S
chmod +x "$Z/slowssh"
seed() { git init -q -b main .; echo base > f; git add f; git commit -qm base; }
hook() { mkdir -p .git/hooks; printf '#!/bin/sh\n%s\n' "$2" > .git/hooks/$1; chmod +x .git/hooks/$1; }
export -f seed hook
state () 
{ 
    plain_state;
    echo "--dir";
    ls .git | grep -Ev '^(index|ORIG_HEAD|COMMIT_EDITMSG)$'
}
export -f state
export count="GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=url.host:\$(dirname \"\$PWD\")/other.git.insteadOf GIT_CONFIG_VALUE_0=host:\$(dirname \"\$PWD\")/far.git"
export params="GIT_CONFIG_PARAMETERS=\"'url.host:x.insteadOf'='host:'\""
export there="git --git-dir=../far.git for-each-ref; echo ---; git --git-dir=../other.git for-each-ref"
stops () 
{ 
    check "$1" "$2; modes=\$(find . -perm 000); [ -z \"\$modes\" ] || chmod u+rwX \$modes; unchanged > ../before; [ -z \"\$modes\" ] || chmod 000 \$modes; ! $B $3 > ../said 2>../err && grep -q '^bgit: ' ../err && { [ -z \"\$modes\" ] || chmod u+rwX \$modes; } && unchanged > ../after && cmp ../before ../after || { cat ../err; diff ../before ../after | head -5; false; }"
}
export -f stops
unchanged () 
{ 
    rm -rf ../copy;
    cp -a . ../copy 2> /dev/null || { 
        chmod -R u+rwX .;
        cp -a . ../copy
    };
    chmod -R u+rwX ../copy;
    ( cd ../copy && find . -type f -exec sha1sum {} + | sort -k2 )
}
export -f unchanged
stop () 
{ 
    export UP=$PWD/../up;
    rm -f "$UP";
    GIT_SSH_COMMAND=$Z/slowssh python3 -c '
import os,signal,subprocess,sys,time
def pre():
    os.setpgid(0,0)
    for s in (signal.SIGINT,signal.SIGTERM,signal.SIGHUP,signal.SIGQUIT): signal.signal(s,signal.SIG_DFL)
p=subprocess.Popen(sys.argv[3:],preexec_fn=pre)
while not os.path.exists(os.environ["UP"]): time.sleep(0.02)
sig=getattr(signal,sys.argv[1])
(os.killpg if sys.argv[2]=="group" else os.kill)(p.pid,sig)
r=p.wait(); print("ended",signal.Signals(-r).name if r<0 else r)
' "$@"
}
export -f stop
export tool="mkdir -p tools; printf \"#!/bin/sh\\necho ran \$0 >> ../ran\\nexit 1\\n\" > tools/check; chmod +x tools/check"

=== check merge-editor state
seed; git switch -qc side; echo side > f; git commit -qam side; git switch -q main; echo main > f; git commit -qam m; git merge side >/dev/null 2>&1; echo done > f; git add f; GIT_EDITOR=true $G commit -q

=== check merge-no-edit state
seed; git switch -qc side; echo side > f; git commit -qam side; git switch -q main; echo main > f; git commit -qam m; git merge side >/dev/null 2>&1; echo done > f; git add f; $G commit -q --no-edit

=== check merge-given state
seed; git switch -qc side; echo side > f; git commit -qam side; git switch -q main; echo main > f; git commit -qam m; git merge side >/dev/null 2>&1; echo done > f; git add f; $G commit -qm mine

=== check squash-editor state
seed; git switch -qc side; echo s > g; git add g; git commit -qm "side work" -m "why it was done"; git switch -q main; git merge -q --squash side >/dev/null; GIT_EDITOR=true $G commit -q

=== check squash-no-edit state
seed; git switch -qc side; echo s > g; git add g; git commit -qm "side work" -m "why it was done"; git switch -q main; git merge -q --squash side >/dev/null; $G commit -q --no-edit

=== check squash-given state
seed; git switch -qc side; echo s > g; git add g; git commit -qm "side work" -m "why it was done"; git switch -q main; git merge -q --squash side >/dev/null; $G commit -qm mine

=== check squash-conflict state
seed; git switch -qc side; echo side > f; git commit -qam side; git switch -q main; echo main > f; git commit -qam m; git merge -q --squash side >/dev/null 2>&1; echo done > f; git add f; GIT_EDITOR=true $G commit -q

=== check pick-no-commit state
seed; git switch -qc side; echo s > g; git add g; git commit -qm "side work" -m "why it was done"; git switch -q main; git cherry-pick -n side; GIT_EDITOR=true $G commit -q

=== check revert-no-commit state
seed; echo a > f; git commit -qam a; echo g > g; git add g; git commit -qm g; echo b > f; git commit -qam b; git revert -n HEAD >/dev/null; GIT_EDITOR=true $G commit -q

=== check revert-conflict state
seed; echo a > f; git commit -qam a; echo g > g; git add g; git commit -qm g; echo b > f; git commit -qam b; git revert --no-edit HEAD~2 >/dev/null 2>&1; echo r > f; git add f; $G commit -qm done

=== check revert-conflict-editor state
seed; echo a > f; git commit -qam a; echo g > g; git add g; git commit -qm g; echo b > f; git commit -qam b; git revert --no-edit HEAD~2 >/dev/null 2>&1; echo r > f; git add f; GIT_EDITOR=true $G commit -q

=== step revert-several
seed; echo a > f; git commit -qam a; echo g > g; git add g; git commit -qm g; echo b > f; git commit -qam b; git revert --no-edit HEAD~1 HEAD~2 >/dev/null 2>&1; echo r > f; git add f
--- then
$G commit -qm done

=== step revert-several-first
seed; echo a > f; git commit -qam a; echo g > g; git add g; git commit -qm g; echo b > f; git commit -qam b; git revert --no-edit HEAD~2 HEAD~1 >/dev/null 2>&1; echo r > f; git add f
--- then
$G commit -qm done

=== check cherry-pick-conflict state
{ seed; git switch -qc side; echo side > f; git commit -qam side; git switch -q main; echo main > f; git commit -qam m; git cherry-pick side >/dev/null 2>&1; echo done > f; git add f; } >/dev/null 2>&1
$G commit -qm done 2>&1; echo rc=$?

=== step rerere
git init -q -b main . ; git config rerere.enabled true; seed; git switch -qc side; echo side > f; git commit -qam side; git switch -q main; echo main > f; git commit -qam m; git merge side >/dev/null 2>&1; echo done > f; git add f
--- then
$G commit -qm merged

=== check rerere-on-nothing-waiting state
seed; git config rerere.enabled true; echo n > f; $G commit -qam n; rm -f .git/MERGE_RR; rmdir .git/rr-cache 2>/dev/null; true

=== step autostash
seed; git switch -qc side; echo s > g; git add g; git commit -qm side; git switch -q main; echo more > h; git add h; git commit -qm h; echo mine >> f; git merge --autostash --no-commit side >/dev/null 2>&1
--- then
$G commit -qm merged

=== check rebase-edit-amend state
seed; echo a > f; git commit -qam a; echo g > g; git add g; git commit -qm g; echo b > f; git commit -qam b; GIT_SEQUENCE_EDITOR='sed -i.x 1s/pick/edit/' git rebase -q -i HEAD~2 >/dev/null 2>&1; echo more > h; git add h; $G commit -q --amend --no-edit; git rebase --continue >/dev/null 2>&1

=== check am-stopped state
seed; echo a > f; git commit -qam a; echo g > g; git add g; git commit -qm g; echo b > f; git commit -qam b; git format-patch -q -1 --stdout > ../p; git reset -q --hard HEAD~1; echo z > f; git commit -qam z; git am ../p >/dev/null 2>&1; echo y > f; git add f; $G commit -qm by-hand

=== check bisect state
seed; echo a > f; git commit -qam a; echo g > g; git add g; git commit -qm g; echo b > f; git commit -qam b; git bisect start >/dev/null 2>&1; git bisect bad >/dev/null 2>&1; git bisect good HEAD~2 >/dev/null 2>&1; echo n > n; git add n; $G commit -qm n

=== check notes-and-fetch state
seed; git notes add -m note; git rev-parse HEAD > .git/FETCH_HEAD; git rev-parse HEAD > .git/BISECT_HEAD; echo n > f; $G commit -qam n

=== check auto-merge-left state
seed; git rev-parse 'HEAD^{tree}' > .git/AUTO_MERGE; echo n > f; $G commit -qam n

=== check push-count state
seed; git init -q --bare -b main ../far.git; git init -q --bare -b main ../other.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; git push -q "host:$(dirname "$PWD")/other.git" main; echo n>f; git commit -qam n; eval "export $count"; $G push -q origin main; [ $? = 0 ] && echo rc=0 || echo rc=bad; eval "$there"

=== check fetch-count state
seed; git init -q --bare -b main ../far.git; git init -q --bare -b main ../other.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; git push -q "host:$(dirname "$PWD")/other.git" main; git -C ../other.git symbolic-ref HEAD >/dev/null; git push -q "host:$(dirname "$PWD")/other.git" main:only-there; eval "export $count"; $G fetch -q; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check clone-count state
seed; git init -q --bare -b main ../far.git; git init -q --bare -b main ../other.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; git push -q "host:$(dirname "$PWD")/other.git" main; git push -q "host:$(dirname "$PWD")/other.git" main:only-there; cd ..; far=$(pwd)/far.git; GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=url.host:$(pwd)/other.git.insteadOf GIT_CONFIG_VALUE_0=host:$far $G clone -q host:$far got 2>/dev/null; [ $? = 0 ] && echo rc=0 || echo rc=bad; git -C got for-each-ref; git -C got config remote.origin.url; git -C got reflog --format=%gs; cd in

=== check clone-global state
seed; git init -q --bare -b main ../far.git; git init -q --bare -b main ../other.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; git push -q "host:$(dirname "$PWD")/other.git" main; git push -q "host:$(dirname "$PWD")/other.git" main:only-there; cd ..; printf "[url \"host:$(pwd)/other.git\"]\n\tinsteadOf = short:\n" > cfg; GIT_CONFIG_GLOBAL=$(pwd)/cfg $G clone -q short: got 2>/dev/null; [ $? = 0 ] && echo rc=0 || echo rc=bad; git -C got for-each-ref; git -C got config remote.origin.url; git -C got reflog --format=%gs; rm ../cfg 2>/dev/null; rm cfg; cd in

=== check parameters-commit state
seed; git init -q --bare -b main ../far.git; git init -q --bare -b main ../other.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; git push -q "host:$(dirname "$PWD")/other.git" main; echo n>f; eval "export $params"; $G commit -qm x --allow-empty

=== check parameters-add state
seed; git init -q --bare -b main ../far.git; git init -q --bare -b main ../other.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; git push -q "host:$(dirname "$PWD")/other.git" main; echo n>f; eval "export $params"; $G add f

=== check parameters-diff state
seed; git init -q --bare -b main ../far.git; git init -q --bare -b main ../other.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; git push -q "host:$(dirname "$PWD")/other.git" main; echo n>f; eval "export $params"; $G diff

=== check global-sshcommand-fetch state
seed; git init -q --bare -b main ../far.git; git init -q --bare -b main ../other.git; git remote add origin "host:$(dirname "$PWD")/far.git"; git push -q origin main; git push -q "host:$(dirname "$PWD")/other.git" main; printf "[core]\n\tsshCommand = %s\n" "$GIT_SSH_COMMAND" > ../cfg; unset GIT_SSH_COMMAND; export GIT_CONFIG_GLOBAL=$(dirname "$PWD")/cfg; $G fetch -q; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== hold packed-latin1-branch linux
seed; git branch loose; echo n > n; git add n; git update-ref refs/heads/$(printf "a\351b") HEAD; git pack-refs --all; modes=$(find . -perm 000); [ -z "$modes" ] || chmod u+rwX $modes; unchanged > ../before; [ -z "$modes" ] || chmod 000 $modes; ! $B branch > ../said 2>../err && grep -q '^bgit: ' ../err && { [ -z "$modes" ] || chmod u+rwX $modes; } && unchanged > ../after && cmp ../before ../after || { cat ../err; diff ../before ../after | head -5; false; }

=== hold loose-latin1-branch linux
seed; git branch loose; echo n > n; git add n; git update-ref refs/heads/$(printf "a\351b") HEAD; modes=$(find . -perm 000); [ -z "$modes" ] || chmod u+rwX $modes; unchanged > ../before; [ -z "$modes" ] || chmod 000 $modes; ! $B branch > ../said 2>../err && grep -q '^bgit: ' ../err && { [ -z "$modes" ] || chmod u+rwX $modes; } && unchanged > ../after && cmp ../before ../after || { cat ../err; diff ../before ../after | head -5; false; }

=== hold loose-latin1-commit linux
seed; git branch loose; echo n > n; git add n; git update-ref refs/heads/$(printf "a\351b") HEAD; modes=$(find . -perm 000); [ -z "$modes" ] || chmod u+rwX $modes; unchanged > ../before; [ -z "$modes" ] || chmod 000 $modes; ! $B commit -qm n > ../said 2>../err && grep -q '^bgit: ' ../err && { [ -z "$modes" ] || chmod u+rwX $modes; } && unchanged > ../after && cmp ../before ../after || { cat ../err; diff ../before ../after | head -5; false; }

=== hold packed-unreadable
seed; git branch loose; echo n > n; git add n; git pack-refs --all; chmod 000 .git/packed-refs; modes=$(find . -perm 000); [ -z "$modes" ] || chmod u+rwX $modes; unchanged > ../before; [ -z "$modes" ] || chmod 000 $modes; ! $B commit -qm n > ../said 2>../err && grep -q '^bgit: ' ../err && { [ -z "$modes" ] || chmod u+rwX $modes; } && unchanged > ../after && cmp ../before ../after || { cat ../err; diff ../before ../after | head -5; false; }

=== hold packed-garbage
seed; git branch loose; echo n > n; git add n; git pack-refs --all; echo nonsense >> .git/packed-refs; modes=$(find . -perm 000); [ -z "$modes" ] || chmod u+rwX $modes; unchanged > ../before; [ -z "$modes" ] || chmod 000 $modes; ! $B commit -qm n > ../said 2>../err && grep -q '^bgit: ' ../err && { [ -z "$modes" ] || chmod u+rwX $modes; } && unchanged > ../after && cmp ../before ../after || { cat ../err; diff ../before ../after | head -5; false; }

=== hold shallow-unreadable
seed; git branch loose; echo n > n; git add n; git rev-parse HEAD > .git/shallow; chmod 000 .git/shallow; modes=$(find . -perm 000); [ -z "$modes" ] || chmod u+rwX $modes; unchanged > ../before; [ -z "$modes" ] || chmod 000 $modes; ! $B log > ../said 2>../err && grep -q '^bgit: ' ../err && { [ -z "$modes" ] || chmod u+rwX $modes; } && unchanged > ../after && cmp ../before ../after || { cat ../err; diff ../before ../after | head -5; false; }

=== hold worktrees-unreadable
set +e
seed; git branch loose; echo n > n; git add n; git worktree add -q ../w loose; chmod 000 .git/worktrees; modes=$(find . -perm 000); [ -z "$modes" ] || chmod u+rwX $modes; unchanged > ../before; [ -z "$modes" ] || chmod 000 $modes; ! $B branch -d loose > ../said 2>../err && grep -q '^bgit: ' ../err && { [ -z "$modes" ] || chmod u+rwX $modes; } && unchanged > ../after && cmp ../before ../after || { cat ../err; diff ../before ../after | head -5; false; }

=== hold worktree-head-latin1
seed; git branch loose; echo n > n; git add n; git worktree add -q ../w loose; printf 'ref: refs/heads/\351\n' > .git/worktrees/w/HEAD; modes=$(find . -perm 000); [ -z "$modes" ] || chmod u+rwX $modes; unchanged > ../before; [ -z "$modes" ] || chmod 000 $modes; ! $B branch -d loose > ../said 2>../err && grep -q '^bgit: ' ../err && { [ -z "$modes" ] || chmod u+rwX $modes; } && unchanged > ../after && cmp ../before ../after || { cat ../err; diff ../before ../after | head -5; false; }

=== hold head-unreadable
seed; git branch loose; echo n > n; git add n; chmod 000 .git/HEAD; modes=$(find . -perm 000); [ -z "$modes" ] || chmod u+rwX $modes; unchanged > ../before; [ -z "$modes" ] || chmod 000 $modes; ! $B commit -qm n > ../said 2>../err && grep -q '^bgit: ' ../err && { [ -z "$modes" ] || chmod u+rwX $modes; } && unchanged > ../after && cmp ../before ../after || { cat ../err; diff ../before ../after | head -5; false; }

=== hold merge-message-latin1
seed; git branch loose; echo n > n; git add n; printf 'caf\351\n' > .git/MERGE_MSG; modes=$(find . -perm 000); [ -z "$modes" ] || chmod u+rwX $modes; unchanged > ../before; [ -z "$modes" ] || chmod 000 $modes; ! $B commit -q --no-edit > ../said 2>../err && grep -q '^bgit: ' ../err && { [ -z "$modes" ] || chmod u+rwX $modes; } && unchanged > ../after && cmp ../before ../after || { cat ../err; diff ../before ../after | head -5; false; }

=== hold alternates-unreadable
seed; git branch loose; echo n > n; git add n; mkdir -p .git/objects/info; echo /nowhere > .git/objects/info/alternates; chmod 000 .git/objects/info/alternates; modes=$(find . -perm 000); [ -z "$modes" ] || chmod u+rwX $modes; unchanged > ../before; [ -z "$modes" ] || chmod 000 $modes; ! $B log > ../said 2>../err && grep -q '^bgit: ' ../err && { [ -z "$modes" ] || chmod u+rwX $modes; } && unchanged > ../after && cmp ../before ../after || { cat ../err; diff ../before ../after | head -5; false; }

=== hold pack-folder-unreadable
set +e
seed; git branch loose; echo n > n; git add n; git repack -qad; chmod 000 .git/objects/pack; modes=$(find . -perm 000); [ -z "$modes" ] || chmod u+rwX $modes; unchanged > ../before; [ -z "$modes" ] || chmod 000 $modes; ! $B log > ../said 2>../err && grep -q '^bgit: ' ../err && { [ -z "$modes" ] || chmod u+rwX $modes; } && unchanged > ../after && cmp ../before ../after || { cat ../err; diff ../before ../after | head -5; false; }

=== hold fetch-head-is-a-name
seed; git init -q --bare ../far; git push -q ../far main; git fetch -q ../far main; [ "$($B log -1 --format=%s FETCH_HEAD)" = base ]

=== hold clone-SIGINT-group-makes-nothing
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); stop SIGINT group $B clone -q "ssh://x$(cd ../far; pwd)" ../w > ../out; grep -q 'ended SIGINT' ../out && [ ! -e ../w ]

=== hold clone-SIGINT-group-empties-a-folder-that-was-there
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); mkdir ../w; stop SIGINT group $B clone -q "ssh://x$(cd ../far; pwd)" ../w > ../out; [ -d ../w ] && [ -z "$(ls -A ../w)" ]

=== hold clone-SIGINT-alone-makes-nothing
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); stop SIGINT alone $B clone -q "ssh://x$(cd ../far; pwd)" ../w > ../out; grep -q 'ended SIGINT' ../out && [ ! -e ../w ]

=== hold clone-SIGINT-alone-empties-a-folder-that-was-there
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); mkdir ../w; stop SIGINT alone $B clone -q "ssh://x$(cd ../far; pwd)" ../w > ../out; [ -d ../w ] && [ -z "$(ls -A ../w)" ]

=== hold clone-SIGTERM-group-makes-nothing
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); stop SIGTERM group $B clone -q "ssh://x$(cd ../far; pwd)" ../w > ../out; grep -q 'ended SIGTERM' ../out && [ ! -e ../w ]

=== hold clone-SIGTERM-group-empties-a-folder-that-was-there
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); mkdir ../w; stop SIGTERM group $B clone -q "ssh://x$(cd ../far; pwd)" ../w > ../out; [ -d ../w ] && [ -z "$(ls -A ../w)" ]

=== hold clone-SIGTERM-alone-makes-nothing
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); stop SIGTERM alone $B clone -q "ssh://x$(cd ../far; pwd)" ../w > ../out; grep -q 'ended SIGTERM' ../out && [ ! -e ../w ]

=== hold clone-SIGTERM-alone-empties-a-folder-that-was-there
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); mkdir ../w; stop SIGTERM alone $B clone -q "ssh://x$(cd ../far; pwd)" ../w > ../out; [ -d ../w ] && [ -z "$(ls -A ../w)" ]

=== hold clone-SIGHUP-group-makes-nothing
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); stop SIGHUP group $B clone -q "ssh://x$(cd ../far; pwd)" ../w > ../out; grep -q 'ended SIGHUP' ../out && [ ! -e ../w ]

=== hold clone-SIGHUP-group-empties-a-folder-that-was-there
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); mkdir ../w; stop SIGHUP group $B clone -q "ssh://x$(cd ../far; pwd)" ../w > ../out; [ -d ../w ] && [ -z "$(ls -A ../w)" ]

=== hold clone-SIGHUP-alone-makes-nothing
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); stop SIGHUP alone $B clone -q "ssh://x$(cd ../far; pwd)" ../w > ../out; grep -q 'ended SIGHUP' ../out && [ ! -e ../w ]

=== hold clone-SIGHUP-alone-empties-a-folder-that-was-there
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); mkdir ../w; stop SIGHUP alone $B clone -q "ssh://x$(cd ../far; pwd)" ../w > ../out; [ -d ../w ] && [ -z "$(ls -A ../w)" ]

=== hold clone-after-a-stop
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); stop SIGINT group $B clone -q "ssh://x$(cd ../far; pwd)" ../w > ../out; $B clone -q "ssh://x$(cd ../far; pwd)" ../w && [ "$(git -C ../w log --format=%s)" = one ]

=== hold clone-refused-leaves-a-full-folder
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); mkdir ../w; echo keep > ../w/keep; ! $B clone -q ../far ../w 2>/dev/null && [ "$(cat ../w/keep)" = keep ]

=== hold clone-failing-leaves-nothing
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f; git add f; git commit -qm one; git push -q ../far main); ! $B clone -q "ssh://x/nowhere-at-all" ../w 2>/dev/null && [ ! -e ../w ]

=== hold clone-stopped-while-writing-files
set +e
git init -q -b main ../s; (cd ../s; for i in $(seq 3000); do echo "blob $i" > a$i; done; git add .; git commit -qm many); git clone -q --bare ../s ../far 2>/dev/null; bad=0; for t in 0.05 0.1 0.2 0.3 0.45 0.6; do rm -rf ../w; timeout -s INT $t $B clone -q "ssh://x$(cd ../far; pwd)" ../w 2>/dev/null; r=$?; if [ $r != 0 ] && [ -e ../w ]; then git -C ../w rev-parse -q --verify HEAD >/dev/null && [ -z "$(find ../w/.git -name '*.lock')" ] && git -C ../w restore --source=HEAD --staged --worktree :/ && [ -z "$(git -C ../w status --porcelain)" ] || { echo broken at $t rc $r; bad=1; }; fi; done; [ $bad = 0 ]

=== check linked-hook state
seed; eval "$tool"; ln -s ../../tools/check .git/hooks/pre-commit; echo n>f; git add f; $G commit -qm n >/dev/null 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad; cat ../ran | sed "s|.*/in/|in/|"

=== check link-to-a-link state
seed; eval "$tool"; ln -s check tools/again; ln -s "$PWD/tools/again" .git/hooks/commit-msg; echo n>f; git add f; $G commit -qm n >/dev/null 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== check broken-link state
seed; ln -s ../../tools/nothing .git/hooks/pre-commit; echo n>f; git add f; $G commit -qm n; echo rc=$?

=== check link-to-itself state
seed; ln -s pre-commit .git/hooks/pre-commit; echo n>f; git add f; $G commit -qm n 2>/dev/null; echo rc=$?

=== check link-to-a-file-that-cannot-run state
seed; mkdir tools; printf "#!/bin/sh\nexit 1\n" > tools/check; ln -s ../../tools/check .git/hooks/pre-commit; echo n>f; git add f; $G commit -qm n 2>/dev/null; echo rc=$?

=== check linked-pre-push state
seed; git init -q --bare -b main ../far.git; git remote add origin "host:$(dirname "$PWD")/far.git"; eval "$tool"; ln -s ../../tools/check .git/hooks/pre-push; $G push -q origin main >/dev/null 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad; git --git-dir=../far.git for-each-ref

=== check linked-hooks-folder state
seed; eval "$tool"; mkdir kept; cp tools/check kept/pre-commit; rm -rf .git/hooks; ln -s ../kept .git/hooks; echo n>f; git add f; $G commit -qm n >/dev/null 2>&1; [ $? = 0 ] && echo rc=0 || echo rc=bad

=== hold fetch-and-branch-while-editing
seed; echo x > f; export UP=$PWD/../up GIT_EDITOR=$ED; git init -q --bare ../far; git remote add origin "ssh://x$(pwd)/../far"; git push -q origin main; NAP=3 $B commit -qa & for _ in $(seq 200); do [ -e "$UP" ] && break; sleep 0.05; done; $B fetch -q && $B branch other && wait && [ "$(git log -1 --format=%s)" = words ] && git fsck --full

=== check lock-taken-away-while-editing state
seed; echo x > f; export UP=$PWD/../up GIT_EDITOR=$ED; { NAP=3 $G commit -qa 2>&1; echo rc=$?; } & p=$!; for _ in $(seq 200); do [ -e "$UP" ] && break; sleep 0.05; done; rm .git/index.lock; wait $p; ls .git; cat f

=== hold branch-moved-while-editing
seed; echo x > f; export UP=$PWD/../up GIT_EDITOR=$ED; git commit -q --allow-empty -m second; NAP=3 $B commit -qa 2>../err & p=$!; for _ in $(seq 200); do [ -e "$UP" ] && break; sleep 0.05; done; git update-ref refs/heads/main HEAD~1; ! wait $p && grep -q 'changed since' ../err && [ ! -e .git/index.lock ] && [ "$(git log -1 --format=%s)" = base ]

=== hold term-while-editing
set +e
seed; echo x > f; export UP=$PWD/../up GIT_EDITOR=$ED; NAP=2 $B commit -qa & p=$!; for _ in $(seq 200); do [ -e "$UP" ] && break; sleep 0.05; done; kill -TERM $p; wait $p; [ $? = 143 ] && [ "$(git log -1 --format=%s)" = base ] && [ -z "$(find .git -name '*.lock')" ]

=== hold int-while-editing
seed; echo x > f; export UP=$PWD/../up GIT_EDITOR=$ED; NAP=2 $B commit -qa & p=$!; for _ in $(seq 200); do [ -e "$UP" ] && break; sleep 0.05; done; kill -INT $p; wait $p && [ "$(git log -1 --format=%s)" = words ]

=== hold ignored-hup-while-editing
seed; echo x > f; export UP=$PWD/../up GIT_EDITOR=$ED; trap '' HUP; NAP=2 $B commit -qa & p=$!; for _ in $(seq 200); do [ -e "$UP" ] && break; sleep 0.05; done; kill -HUP $p; wait $p && [ "$(git log -1 --format=%s)" = words ]

=== hold failed-editor
seed; echo x > f; ! GIT_EDITOR=false $B commit -qa 2>../err && [ -z "$(find .git -name '*.lock')" ] && [ "$(git status --porcelain)" = ' M f' ]

=== hold hook-adds-then-says-no
seed; echo x > f; hook pre-commit 'echo g > g; git add g; exit 1'; ! $B commit -qam n && [ -z "$(find .git -name '*.lock')" ] && git commit -qam after -n

=== hold hook-adds
seed; echo x > f; hook pre-commit 'echo g > g; git add g'; $B commit -qam n && [ "$(git ls-files)" = "$(printf 'f\ng')" ] && [ -z "$(git status --porcelain)" ]

=== check autocrlf-touched state
seed; printf "a\nb\nc\n" > t; git add t; git commit -qm t; git config core.autocrlf true; rm t; git checkout -q t; touch t; $G diff; echo rc=$?; $G diff --stat; $G diff --numstat; $G diff --name-only; $G diff --name-status; $G diff --raw; $G diff HEAD; $G diff HEAD~ --stat; $G blame t | sed "s/Yet [0-9-]* [0-9:]*/Yet/; s/^\([0-9a-f]\{7\}\)[0-9a-f]* /\1 /"

=== check autocrlf-edited state
seed; printf "a\nb\nc\n" > t; git add t; git commit -qm t; git config core.autocrlf true; rm t; git checkout -q t; printf "a\r\nB\r\nc\r\n" > t; $G diff; echo rc=$?; $G diff --stat; $G diff --numstat; $G diff --name-only; $G diff --name-status; $G diff --raw; $G diff HEAD; $G diff HEAD~ --stat; $G blame t | sed "s/Yet [0-9-]* [0-9:]*/Yet/; s/^\([0-9a-f]\{7\}\)[0-9a-f]* /\1 /"

=== check autocrlf-on-later state
seed; printf "a\nb\nc\n" > t; git add t; git commit -qm t; git config core.autocrlf true; printf "a\r\nb\r\nc\r\n" > t; $G diff; echo rc=$?; $G diff --stat; $G diff --numstat; $G diff --name-only; $G diff --name-status; $G diff --raw; $G diff HEAD; $G diff HEAD~ --stat; $G blame t | sed "s/Yet [0-9-]* [0-9:]*/Yet/; s/^\([0-9a-f]\{7\}\)[0-9a-f]* /\1 /"

=== check autocrlf-same-size state
seed; printf "a\nb\nc\n" > t; git add t; git commit -qm t; git config core.autocrlf input; printf "a\r\nb\nc" > t; $G diff; echo rc=$?; $G diff --stat; $G diff --numstat; $G diff --name-only; $G diff --name-status; $G diff --raw; $G diff HEAD; $G diff HEAD~ --stat; $G blame t | sed "s/Yet [0-9-]* [0-9:]*/Yet/; s/^\([0-9a-f]\{7\}\)[0-9a-f]* /\1 /"

=== check crlf-in-index state
seed; printf "a\r\nb\r\n" > t; git add t; git commit -qm t; git config core.autocrlf true; printf "a\r\nX\r\n" > t; $G diff; $G diff --stat; $G blame t | sed "s/Yet [0-9-]* [0-9:]*/Yet/; s/^\([0-9a-f]\{7\}\)[0-9a-f]* /\1 /"

=== check eol-attr state
seed; printf "a\nb\nc\n" > t; git add t; git commit -qm t; echo "t text eol=crlf" > .gitattributes; printf "a\r\nZ\r\nc\r\n" > t; $G diff; $G blame t | sed "s/Yet [0-9-]* [0-9:]*/Yet/; s/^\([0-9a-f]\{7\}\)[0-9a-f]* /\1 /"

=== check global-attr state
seed; printf "a\nb\nc\n" > t; git add t; git commit -qm t; echo "t text eol=crlf" > ../ga; git config core.attributesfile "$(dirname "$PWD")/ga"; printf "a\r\nZ\r\nc\r\n" > t; $G diff; $G blame t | sed "s/Yet [0-9-]* [0-9:]*/Yet/; s/^\([0-9a-f]\{7\}\)[0-9a-f]* /\1 /"

=== check global-binary state
seed; printf "a\nb\nc\n" > t; git add t; git commit -qm t; echo "t binary" > ../ga; git config core.attributesfile "$(dirname "$PWD")/ga"; echo z>>t; $G diff; git commit -qam z; $G log -p -1; $G show

=== check text-auto-deep state
seed; mkdir d; echo "* text=auto" > d/.gitattributes; printf "a\n" > d/t; git add .; git commit -qm d; printf "a\r\n" > d/t; $G diff; $G blame d/t | sed "s/Yet [0-9-]* [0-9:]*/Yet/; s/^\([0-9a-f]\{7\}\)[0-9a-f]* /\1 /"

=== check ident state
seed; echo "t ident" > .gitattributes; echo "\$Id\$" > t; git add .; git commit -qm x; rm t; git checkout -q t; touch t; $G diff; $G blame t | sed "s/Yet [0-9-]* [0-9:]*/Yet/; s/^\([0-9a-f]\{7\}\)[0-9a-f]* /\1 /"

=== check unmerged state
seed; echo g>g; git add g; git commit -qm g; git switch -qc o; echo o>f; git rm -q g; git commit -qam o; git switch -q main; echo m>f; echo h>g; git commit -qam m; git merge o; for one in "" --stat --raw --name-status --check --color -w -U1 --ours --theirs --base -0 --cc -c --cached HEAD "--cached --raw" "HEAD --stat"; do $G diff $one; echo $?; done; rm f; $G diff; $G diff-files; $G diff-files -p; $G diff-index HEAD; $G diff-index --cached -p HEAD

=== check staged-crlf state
seed; printf "a\nb\nc\n" > t; git add t; git commit -qm t; git config core.autocrlf true; rm t; git checkout -q t; printf "a\r\nQ\r\n" > t; git add t; $G diff; $G diff --cached; $G diff HEAD

=== check switch-carried state
seed; printf "a\nb\nc\n" > t; git add t; git commit -qm t; git config core.autocrlf true; rm t; git checkout -q t; git branch o; printf "a\r\nK\r\n" > f; touch t; $G switch o 2>/dev/null

=== refuse filter-diff
seed; git config filter.up.smudge "tr a-z A-Z"; git config filter.up.clean "tr A-Z a-z"; echo "x filter=up" > .gitattributes; echo abc > x; git add .; git commit -qm x; git checkout -q x; echo def > x
--- then
$G diff

=== check filter-diff-refreshed state
seed; git config filter.up.smudge "tr a-z A-Z"; git config filter.up.clean "tr A-Z a-z"; echo "x filter=up" > .gitattributes; echo abc > x; git add .; git commit -qm x; git checkout -q x; sleep 1.1; echo ABC > x; git status >/dev/null; $G diff

=== refuse filter-diff-stat
seed; git config filter.up.smudge "tr a-z A-Z"; git config filter.up.clean "tr A-Z a-z"; echo "x filter=up" > .gitattributes; echo abc > x; git add .; git commit -qm x; git checkout -q x; echo defgh > x
--- then
$G diff --stat

=== refuse filter-blame
seed; git config filter.up.smudge "tr a-z A-Z"; git config filter.up.clean "tr A-Z a-z"; echo "x filter=up" > .gitattributes; echo abc > x; git add .; git commit -qm x; git checkout -q x; echo def > x
--- then
$G blame x

=== refuse encoding-diff
seed; echo "x working-tree-encoding=UTF-16LE-BOM eol=lf" > .gitattributes; printf "\377\376a\0\n\0" > x; git add .; git commit -qm x; printf "\377\376b\0\n\0" > x
--- then
$G diff

=== check filter-other-path state
seed; git config filter.up.smudge "tr a-z A-Z"; git config filter.up.clean "tr A-Z a-z"; echo "x filter=up" > .gitattributes; echo abc > x; git add .; git commit -qm x; git checkout -q x; echo def > x; echo more >> f; $G diff -- f

=== check filter-untouched state
seed; git config filter.up.smudge "tr a-z A-Z"; git config filter.up.clean "tr A-Z a-z"; echo "x filter=up" > .gitattributes; echo abc > x; git add .; git commit -qm x; git checkout -q x; echo more >> f; $G diff; $G diff --cached; $G log -p -1; $G blame f | sed "s/Yet [0-9-]* [0-9:]*/Yet/; s/^\([0-9a-f]\{7\}\)[0-9a-f]* /\1 /"

=== refuse textconv-diff
seed; git config diff.up.textconv "tr a-z A-Z <"; echo "f diff=up" > .gitattributes; git add .; git commit -qm a; echo more>>f
--- then
$G diff

=== refuse textconv-show
seed; git config diff.up.textconv "tr a-z A-Z <"; echo "f diff=up" > .gitattributes; git add .; git commit -qm a; echo more>>f; git commit -qam m
--- then
$G show

=== refuse external-diff
seed; printf "a\nb\nc\n" > t; git add t; git commit -qm t; git config diff.external false; echo z>>t
--- then
$G diff

=== refuse external-diff-env
seed; printf "a\nb\nc\n" > t; git add t; git commit -qm t; echo z>>t
--- then
GIT_EXTERNAL_DIFF=false $G diff

=== check template state
seed; printf 'TEMPLATE\n# gone\n' > t; git config commit.template t; echo n > g; git add g; printf "#!/bin/sh\necho said >> \$1\n" > ../ed; chmod +x ../ed; export GIT_EDITOR=$PWD/../ed; $G commit -q 2>&1

=== check template-untouched state
seed; echo TEMPLATE > t; git config commit.template t; echo n > g; git add g; GIT_EDITOR=true $G commit -q; echo rc=$?

=== check template-signed-only state
seed; echo TEMPLATE > t; git config commit.template t; echo n > g; git add g; GIT_EDITOR=true $G commit -qs; echo rc=$?

=== check template-all-comments state
seed; echo '# hint' > t; git config commit.template t; echo n > g; git add g; printf "#!/bin/sh\necho said >> \$1\n" > ../ed; chmod +x ../ed; export GIT_EDITOR=$PWD/../ed; $G commit -q

=== check template-with-message state
seed; echo TEMPLATE > t; git config commit.template t; echo n > g; git add g; $G commit -qm mine

=== check template-below state
seed; echo TEMPLATE > t; git config commit.template t; mkdir d; cd d; echo n > g; git add g; printf "#!/bin/sh\necho said >> \$1\n" > ../ed; chmod +x ../ed; export GIT_EDITOR=$PWD/../ed; $G commit -q

=== check rebase-autostash-unstaged state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f1; echo a > f3; git add .; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo x > f1; git commit -qam two; git push -q ../far main); git config pull.rebase true; git config rebase.autoStash true; echo mine > f3; $G pull -q; echo rc=$?; git stash list

=== check rebase-clean state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f1; echo a > f3; git add .; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo x > f1; git commit -qam two; git push -q ../far main); git config pull.rebase true; $G pull -q; echo rc=$?

=== check rebase-off-for-branch state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f1; echo a > f3; git add .; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo x > f1; git commit -qam two; git push -q ../far main); git config pull.rebase true; git config branch.main.rebase false; echo mine > f3; $G pull -q; echo rc=$?

=== check rebase-staged state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f1; echo a > f3; git add .; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo x > f1; git commit -qam two; git push -q ../far main); git config pull.rebase true; git config rebase.autoStash true; echo mine > f3; git add f3; $G pull -q; echo rc=$?; git stash list

=== refuse rebase-unstaged
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f1; echo a > f3; git add .; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo x > f1; git commit -qam two; git push -q ../far main); git config branch.main.rebase true; echo mine > f3
--- then
$G pull -q

=== check all-with-one-remote state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f1; echo a > f3; git add .; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; (cd ../s; echo x > f1; git commit -qam two; git push -q ../far main); git config fetch.all true; $G fetch -q; echo rc=$?

=== check prune-tags-without-prune state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f1; echo a > f3; git add .; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; git tag old; git config fetch.pruneTags true; $G fetch -q; git tag

=== check all-with-two state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f1; echo a > f3; git add .; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; git clone -q --bare ../far ../far2; git remote add two "ssh://x$(cd ../far2; pwd)"; git config fetch.all true
$G fetch -q

=== check prune-tags state
git init -q --bare -b main ../far; git init -q -b main ../s; (cd ../s; echo a > f1; echo a > f3; git add .; git commit -qm one; git push -q ../far main); git clone -q "ssh://x$(cd ../far; pwd)" .; git tag old; git config remote.origin.pruneTags true
$G fetch -q -p

=== refuse symbolic-rename
seed; git symbolic-ref refs/heads/master refs/heads/main
--- then
$G branch -m master old

=== hold hook-parent-is-bgit
seed; hook pre-commit 'ps -o args= -p $PPID; echo $0'; echo n > f; $B commit -qam n 2>../err; grep -q 'commit -qam' ../err && grep -qx .git/hooks/pre-commit ../err

=== hold hook-with-equals-runs
seed; mkdir '../a=b'; printf '#!/bin/sh\necho ran >&2\nexit 1\n' > '../a=b/pre-commit'; chmod +x '../a=b/pre-commit'; git config core.hooksPath "$(cd '../a=b'; pwd)"; echo n > f; ! $B commit -qam n 2>../err && grep -qx ran ../err
