=== step seed
git init -q -b main seed; cd seed; for i in $(seq 30); do echo "file $i" > f$i; done; git add .; git commit -qm one; git tag -a t1 -m t1; git branch side; cd ..; git clone -q --bare seed far

=== step clone
$G clone -q far@x:$PWD/far work

=== step uptodate
cd work; $G fetch; $G pull; $G push

=== step push
cd work; echo more>>f1; git commit -qam two; $G push

=== step pushnew
cd work; git switch -q -c topic; echo t>t; git add t; git commit -qm topic; $G push -u origin topic; git config branch.topic.merge

=== step pushtag
cd work; git tag light; git tag -a heavy -m heavy; $G push origin heavy; $G push --tags

=== step otherwork
git clone -q far other; cd other; echo o>>f2; git commit -qam other; git push -q; git switch -q side; echo s>>f3; git commit -qam sidework; git push -q; git push -q origin main:fresh; git tag fromother; git push -q origin fromother

=== step fetch
cd work; $G fetch; git switch -q main; $G branch -a

=== step behind
cd work; $G status

=== step pull
cd work; $G pull

=== step diverge
cd other; git switch -q main; echo z>>f4; git commit -qam z; git push -q; cd ../work; echo y>>f5; git commit -qam y; $G push >/dev/null 2>&1; $G pull >/dev/null 2>&1; $G status | head -3

=== step force
cd work; $G push --force-with-lease

=== step delete
cd work; $G push origin --delete topic; $G push origin :fresh

=== step prune
cd other; git push -q origin --delete side; cd ../work; $G fetch --prune

=== step forced
cd other; git reset -q --hard HEAD~2; echo r>>f6; git commit -qam rewritten; git push -qf; cd ../work; $G fetch

=== step switchto
cd other; git switch -q -c late; echo l>l; git add l; git commit -qm late; git push -q origin late; cd ../work; $G fetch -q; $G switch late; git config branch.late.merge; cat l

=== step big
cd work; git switch -q main; git reset -q --hard origin/main; for i in $(seq 500); do echo "big $i" > big$i; done; git add .; git commit -qm big; for i in $(seq 20); do echo $i>>big$i; git commit -qam "big $i"; done; $G push; cd ../other; git switch -q main; git fetch -q; git reset -q --hard origin/main; ls | wc -l

=== step earlier
cd work; cp big1 keep; echo change>big1; git commit -qam change; $G push -q; cp keep big1; rm keep; git add -A; git commit -qm "back to before"; $G push -q; cd ../other; git pull -q; git log -1 --format=%s; cat big1