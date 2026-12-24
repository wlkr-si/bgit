=== setup
refused() { "$@" >/dev/null 2>&1 && echo "went through" || echo refused; }

=== step init
git init -q -b main

=== step base
mkdir -p d/e; for i in 1 2 3; do echo "line $i" > f$i; echo "deep $i" > d/e/g$i; done; ln -s f1 l; echo x>run; chmod +x run; git add -A; git commit -qm base

=== step newbranch
$G switch -c feature; git branch

=== step work
echo more>>f1; rm d/e/g2; echo n>d/new; git add -A; git commit -qm feature; git tag v1

=== step back
$G switch main; ls -R; cat f1; git status

=== step forth
$G switch feature; ls -R; git status

=== step dash
$G switch -; git branch --show-current

=== step carry
echo local>>f3; $G switch feature 2>&1; cat f3; git status -s; $G switch main; git checkout -q f3

=== step clash
echo local>>f1; refused $G switch feature; cat f1; git status -s; git checkout -q f1

=== step loose
echo mine>d/new; refused $G switch feature; cat d/new; rm d/new

=== step stagedcarry
echo st>newfile; git add newfile; $G switch feature 2>&1; git status -s; $G switch main; git rm -q --cached newfile; rm newfile

=== step detach
$G switch --detach v1 2>&1; git status | head -1; $G switch main 2>&1 | tail -1

=== step cotag
$G checkout -q v1; git status | head -1; $G checkout -q main

=== step cobranch
$G checkout -b other feature; git log --oneline -2; $G checkout main

=== step cofile
echo bad>f2; $G checkout -- f2; cat f2; git status -s

=== step corev
$G checkout feature -- f1 d; git status -s; git reset -q --hard

=== step restore
echo bad>f2; echo bad>f3; $G restore f2; git status -s; $G restore .; git status -s

=== step unstage
echo bad>f2; echo z>z; git add f2 z; $G restore --staged f2; git status -s; $G restore --staged .; git status -s; rm z; $G restore f2

=== step source
$G restore --source=feature f1; git status -s; $G restore -s feature -SW d; git status -s; git reset -q --hard

=== step deleted
rm -r d; $G restore d; git status -s; ls d/e

=== step newbr
$G branch topic; $G branch t2 feature; $G branch; $G branch -v; $G branch --show-current

=== step delbr
$G branch -d topic; $G branch -D t2; git branch

=== step movebr
$G branch -m other another; git branch; $G switch another; $G branch -m again; git branch; $G switch main

=== step modes
git switch -q feature; chmod -x run; git rm -q l; mkdir l; echo in>l/in; git add -A; git commit -qm modes; $G switch main; ls -l | cut -c1-10; $G switch feature; ls -R; $G switch main

=== step many
git switch -q -c wide; for i in $(seq 400); do mkdir -p w/$((i%20)); echo $i > w/$((i%20))/$i; done; git add -A; git commit -qm wide; $G switch main; ls; $G switch wide; ls w | wc -l; git status -s; $G switch main

=== step force
echo junk>>f1; rm f2; $G switch -f feature; git status -s; $G switch main

=== step conflict
git switch -q -c c1; echo c1>f1; git commit -qam c1; git switch -q main; echo m>f1; git commit -qam m; git merge c1 >/dev/null 2>&1; refused $G switch feature; git status -s; git merge --abort

=== step orphan
$G switch -c "bad name" >/dev/null 2>&1; $G switch nothere >/dev/null 2>&1; $G branch "x..y" >/dev/null 2>&1; git branch

=== step below
cd d; echo q>>e/g1; $G restore e/g1; $G restore --staged .; echo k>k; $G switch feature; cd ..; git status -s; rm -f d/k; $G switch main
