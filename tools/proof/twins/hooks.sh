=== setup
refused() { "$@" >/dev/null 2>&1 && echo "went through" || echo refused; }

=== step init
git init -q -b main; for i in 1 2; do echo $i >> a; git add a; git commit -qm "base $i"; done

=== step hooks
mkdir -p .git/hooks; for h in pre-commit prepare-commit-msg commit-msg post-commit; do printf "#!/bin/sh\necho $h \$# >> ../hook-log\n" > .git/hooks/$h; chmod +x .git/hooks/$h; done; echo a>a; $G add a; $G commit -qm one; cat ../hook-log; rm ../hook-log

=== step refuse
printf "#!/bin/sh\nexit 1\n" > .git/hooks/pre-commit; echo b>>a; $G commit -qam two; echo $?; git log --oneline; $G commit -qam two --no-verify; echo $?

=== step message
rm .git/hooks/pre-commit; printf "#!/bin/sh\necho added >> \"\$1\"\n" > .git/hooks/commit-msg; echo c>>a; $G commit -qam three; git log -1 --format=%B; rm ../hook-log

=== step path
mkdir ../hp 2>/dev/null; printf "#!/bin/sh\necho elsewhere >> ../hook-log\n" > ../hp/pre-commit; chmod +x ../hp/pre-commit; git config core.hooksPath ../hp; echo d>>a; $G commit -qam four; cat ../hook-log; rm ../hook-log; git config --unset core.hooksPath

=== step post
printf "#!/bin/sh\necho post \$# \$3 >> ../hook-log\n" > .git/hooks/post-checkout; chmod +x .git/hooks/post-checkout; rm -f .git/hooks/commit-msg; $G switch -q -c x; cat ../hook-log; rm ../hook-log

=== step tick
rm -f .git/hooks/post-checkout; printf "#!/bin/sh\necho \$1; wc -l\n" > .git/hooks/post-rewrite; chmod +x .git/hooks/post-rewrite; echo e>>a; $G commit -qa --amend -m amended; rm -f ../hook-log

=== step files
printf "#!/bin/sh\necho files \$3 >> ../hook-log\n" > .git/hooks/post-checkout; chmod +x .git/hooks/post-checkout; echo x>>a; $G checkout -- a; cat ../hook-log; rm ../hook-log; $G switch -q main; cat ../hook-log; rm ../hook-log

=== step lines
rm -f .git/hooks/*; echo g>>a; $G commit -qam "first line
second line"; echo h>>a; $G commit -qa -m "subject" -m "body"

=== step push-hook
git init -q --bare -b main ../far; git remote add origin "far@x:$PWD/../far"; printf '#!/bin/sh\necho "$1"; cat; exit ${NO:-0}\n' > .git/hooks/pre-push; chmod +x .git/hooks/pre-push; $G push -q origin main

=== step push-hook-refuses
echo two >> a; git commit -qam two; git tag t9; NO=1 refused $G push -q origin main; git -C ../far log --oneline | wc -l

=== step push-hook-tag
$G push -q origin main t9; $G push -q -d origin t9

=== step push-no-verify
echo three >> a; git commit -qam three; NO=1 $G push -q --no-verify origin main; echo "rc $?"; git -C ../far log --oneline | wc -l

=== check hooks-that-cannot-run state
git init -q -b main; echo base > f; git add f; git commit -qm base; mkdir -p .git/hooks; for h in pre-commit commit-msg prepare-commit-msg post-commit post-checkout post-rewrite; do echo exit 0 > .git/hooks/$h; chmod -x .git/hooks/$h; done; echo x >> f; "$G" add f 2>&1; "$G" commit -m x 2>&1; "$G" commit --amend -m y 2>&1; "$G" switch -c n 2>&1; "$G" checkout main 2>&1; echo q > f; "$G" restore f 2>&1; "$G" -c advice.ignoredHook=false commit --allow-empty -m z 2>&1; "$G" commit --allow-empty -n -m z 2>&1

=== check index-hook-that-cannot-run state
git init -q -b main; echo base > f; git add f; git commit -qm base; mkdir -p .git/hooks; echo exit 0 > .git/hooks/post-index-change; chmod -x .git/hooks/post-index-change; echo x >> f; "$G" add f 2>&1; echo n > n; "$G" add -A 2>&1; "$G" restore --staged n 2>&1
