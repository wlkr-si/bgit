=== setup
refused() { "$@" >/dev/null 2>&1 && echo "went through" || echo refused; }

=== step init
git init -q -b main

=== step first
echo a>a; mkdir -p d/e; echo b>d/b; echo c>d/e/c; $G add a d; $G commit -m "first one"

=== step nothing
$G commit -m "nothing"

=== step edit
echo aa>>a; $G add -u; $G commit -m "edit a" -m "second paragraph"

=== step all
echo x>d/x; echo bb>>d/b; rm d/e/c; $G add -A; $G commit -m "all kinds"

=== step am
echo z>>a; echo new>untracked; $G commit -am "with am"

=== step mode
chmod +x a; $G add a; $G commit -qm mode; ln -s a link; $G add link; $G commit -m link

=== step amend
echo y>>a; $G commit -a --amend -m "amended"

=== step amendkeep
echo yy>>a; $G commit -a --amend --no-edit

=== step rename
git mv d/b d/renamed; $G commit -m rename

=== step many
mkdir m; for i in $(seq 300); do echo "file $i" > m/f$i; done; $G add .; $G commit -m many | head -3

=== step manyedit
for i in $(seq 1 7 300); do echo "more $i" >> m/f$i; done; $G add m; $G commit -qm "many edits"

=== step subdir
cd m; echo q>q; $G add q; $G commit -m "from below"; cd ..; $G status

=== step glob
echo 1 >one.txt; echo 2 >two.txt; echo 3 >three.md; $G add "*.txt"; $G status -s

=== step dry
$G add -n .

=== step ignored
echo "*.log" > .gitignore; echo l>x.log; $G add .; $G status -s; $G commit -qm ignore

=== step forced
$G add -f x.log; $G commit -qm forced

=== step dirfile
rm -r d; echo file>d; $G add -A; $G commit -m "folder becomes file"

=== step filedir
rm d; mkdir d; echo in>d/in; $G add -A; $G commit -m "file becomes folder"

=== step delete
rm -r m; $G add m; $G commit -m "gone" | tail -1

=== step empty
$G commit --allow-empty -m "empty"

=== step signoff
echo s>>a; $G commit -a -s -m "signed off"

=== step author
echo t>>a; $G commit -a --author="Some One <so@example.invalid>" --date="2020-01-02T03:04:05" -m "by someone"

=== step file
printf "from a file\n\n\n\nbody  \n# kept\n" > ../msg; echo u>>a; $G commit -a -F ../msg

=== step conflict
git checkout -q -b side HEAD~3; echo side>a; $G commit -qam side; git checkout -q main; echo main>a; $G commit -qam main; git merge side >/dev/null 2>&1; $G status; refused $G commit -m no; echo both>a; $G add a; $G status; $G commit -m merged

=== step detached
git checkout -q --detach; echo v>>a; $G commit -am "detached one"; $G status | head -3; git checkout -q main

=== step spaces
echo 1 >"a b"; echo 2 >"$(printf "t\tab")"; echo 3 >ünï; $G add -A; $G status; $G commit -m "odd names"

=== step root
git checkout -q --orphan fresh; git rm -rqf .; $G status; echo n>n; $G add n; $G status; $G commit -m "new root"
