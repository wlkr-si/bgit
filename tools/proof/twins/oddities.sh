=== setup
export LC_ALL=C TZ=UTC GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid
unset GIT_EDITOR GIT_CONFIG_COUNT XDG_CONFIG_HOME
export R=$(dirname "$PWD")
c() { "$G" "$@"; echo "rc $?"; }
after() {
  echo "== after"; git status --porcelain -uall --ignored; git ls-files -s; git symbolic-ref -q HEAD || git rev-parse HEAD
  find . -path ./.git -prune -o -print | sort | while read -r p; do if [ -L "$p" ]; then echo "$p -> $(readlink "$p")"; elif [ -f "$p" ]; then echo "$p: $(head -c 60 "$p" | od -An -c | tr -s ' ' | head -2 | tr -d '\n')"; else echo "$p/"; fi; done
  ls .git | grep -E "lock$|bgit"
}
export N="\\\\"

=== check conflict-dangling-add
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; git switch -qc o; ln -sfn nowhere1 f; git commit -qam o; git switch -q main; echo b > f; git commit -qam m; git merge o; rm -f f; ln -s nowhere f
} >/dev/null 2>&1
git ls-files -s; c add f
after

=== check conflict-dangling-addall
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; git switch -qc o; echo o > f; git commit -qam o; git switch -q main; echo b > f; git commit -qam m; git merge o; rm -f f; ln -s nowhere f
} >/dev/null 2>&1
c add -A
after

=== check conflict-dangling-commit
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; git switch -qc o; echo o > f; git commit -qam o; git switch -q main; echo b > f; git commit -qam m; git merge o; rm -f f; ln -s nowhere f
} >/dev/null 2>&1
c commit -qam done; git ls-tree HEAD
after

=== check conflict-dir-now
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; git switch -qc o; echo o > f; git commit -qam o; git switch -q main; echo b > f; git commit -qam m; git merge o; rm -f f; mkdir f; echo in > f/in
} >/dev/null 2>&1
c add -A
after

=== check conflict-dir-now-u
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; git switch -qc o; echo o > f; git commit -qam o; git switch -q main; echo b > f; git commit -qam m; git merge o; rm -f f; mkdir f; echo in > f/in
} >/dev/null 2>&1
c add -u
after

=== check conflict-dir-now-commit
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; git switch -qc o; echo o > f; git commit -qam o; git switch -q main; echo b > f; git commit -qam m; git merge o; rm -f f; mkdir f; echo in > f/in
} >/dev/null 2>&1
c commit -qam settled; git ls-tree HEAD
after

=== check conflict-gone-commit
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; git switch -qc o; echo o > f; git commit -qam o; git switch -q main; echo b > f; git commit -qam m; git merge o; rm -f f
} >/dev/null 2>&1
c commit -qam settled; git ls-tree HEAD
after

=== check deep-stand
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; mkdir -p d/e; echo y > d/e/y; git add .; git commit -qm y; git switch -qc o; git rm -qr d; echo file > d; git add d; git commit -qm o; git switch -q main
} >/dev/null 2>&1
cd d/e; c switch o; ls "$PWD" >/dev/null
after

=== check deep-stand-f
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; mkdir -p d/e; echo y > d/e/y; git add .; git commit -qm y; git switch -qc o; git rm -qr d; echo file > d; git add d; git commit -qm o; git switch -q main
} >/dev/null 2>&1
cd d/e; c checkout -f o; ls "$PWD" >/dev/null
after

=== refuse deep-stand-restore
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; mkdir -p d/e; echo y > d/e/y; git add .; git commit -qm y; git switch -qc o; git rm -qr d; echo file > d; git add d; git commit -qm o; git switch -q main
} >/dev/null 2>&1
cd d/e
--- then
"$G" restore --source=o --staged --worktree :/

=== refuse stand-link
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; mkdir l; echo 1 > l/1; git add .; git commit -qm l; git switch -qc o; git rm -qr l; ln -s d l; git add l; git commit -qm o; git switch -q main
} >/dev/null 2>&1
cd l
--- then
"$G" switch o

=== check link-dir-back
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; ln -s d l; git add l; git commit -qm l; git switch -qc o; rm l; mkdir l; echo 1 > l/1; git add -A; git commit -qm o; git switch -q main
} >/dev/null 2>&1
c switch o; c switch main; c switch o
after

=== check link-dir-through
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; ln -s d l; git add l; git commit -qm l; git switch -qc o; rm l; mkdir l; echo new > l/x; git add -A; git commit -qm o; git switch -q main; echo mine > d/x
} >/dev/null 2>&1
c switch o; cat d/x; git commit -qam w; c switch o; cat d/x
after

=== refuse link-dir-retarget
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; mkdir e; echo ex > e/x; ln -s d l; git add .; git commit -qm l; git switch -qc o; rm l; mkdir l; echo new > l/x; git add -A; git commit -qm o; git switch -q main; ln -sfn e l
} >/dev/null 2>&1
--- then
"$G" switch o

=== check link-dir-outside
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; mkdir ../out; echo precious > ../out/x; ln -s ../out l; git add .; git commit -qm l; git switch -qc o; rm l; mkdir l; echo new > l/x; git add -A; git commit -qm o; git switch -q main
} >/dev/null 2>&1
c switch o; cat ../out/x; c switch main; cat ../out/x; c checkout -f o; cat ../out/x; c checkout -f main; cat ../out/x
after

=== refuse link-replaced-by-own-dir
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; ln -s d l; git add l; git commit -qm l; git switch -qc o; rm l; mkdir l; echo 1 > l/1; git add -A; git commit -qm o; git switch -q main; rm l; mkdir l; echo MINE > l/1
} >/dev/null 2>&1
--- then
"$G" switch o

=== refuse link-replaced-by-own-dir2
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; ln -s d l; git add l; git commit -qm l; git switch -qc o; rm l; mkdir l; echo 1 > l/1; git add -A; git commit -qm o; git switch -q main; rm l; mkdir l; echo MINE > l/2
} >/dev/null 2>&1
--- then
"$G" switch o

=== refuse link-checkout-path
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; ln -s d l; git add l; git commit -qm l; git switch -qc o; rm l; mkdir l; echo 1 > l/1; echo 9 > l/x; git add -A; git commit -qm o; git switch -q main
} >/dev/null 2>&1
--- then
"$G" checkout o -- l

=== check link-restore-source
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; ln -s d l; git add l; git commit -qm l; git switch -qc o; rm l; mkdir l; echo 1 > l/1; echo 9 > l/x; git add -A; git commit -qm o; git switch -q main
} >/dev/null 2>&1
c restore --source=o -SW .; cat d/x
after

=== refuse link-user-made
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; mkdir ../out; echo precious > ../out/x; git switch -qc o; echo xx > d/x; git commit -qam o; git switch -q main; rm -r d; ln -s ../out d
} >/dev/null 2>&1
--- then
"$G" switch o

=== refuse link-user-made-restore
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; mkdir ../out; echo precious > ../out/x; rm -r d; ln -s ../out d
} >/dev/null 2>&1
--- then
"$G" restore .

=== check link-user-made-add
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; mkdir ../out; echo precious > ../out/x; rm -r d; ln -s ../out d
} >/dev/null 2>&1
c status --porcelain; c add -A
after

=== check f-untracked-in-way
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; git switch -qc o; echo n > n; mkdir e; echo e > e/e; git add .; git commit -qm o; git switch -q main; echo MINE > n; echo MINE > e
} >/dev/null 2>&1
"$G" checkout -f o 2>&1; echo rc=$?

=== check f-untracked-dir-in-way
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; git switch -qc o; echo n > n; git add .; git commit -qm o; git switch -q main; mkdir n; echo MINE > n/mine
} >/dev/null 2>&1
"$G" checkout -f o 2>&1; echo rc=$?

=== check f-parent-is-file
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; rm -r d; echo MINE > d
} >/dev/null 2>&1
"$G" checkout -f 2>&1; echo rc=$?

=== refuse f-parent-is-file-restore
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; rm -r d; echo MINE > d
} >/dev/null 2>&1
--- then
"$G" restore .

=== check f-staged
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; echo s > f; git add f; echo w > f; echo new > new; git add new; rm k
} >/dev/null 2>&1
c checkout -f; git fsck --lost-found | wc -l
after

=== check f-conflict
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; git switch -qc o; echo o > f; git commit -qam o; git switch -q main; echo b > f; git commit -qam m; git merge o
} >/dev/null 2>&1
"$G" checkout -f o 2>&1; echo rc=$?

=== refuse f-ita
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; echo MINE > n; git add -N n
} >/dev/null 2>&1
--- then
"$G" checkout -f

=== check f-mode
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; chmod +x f; rm d/x; mkdir d/x
} >/dev/null 2>&1
c checkout -f; ls -l f | cut -c1-10
after

=== check f-folder-of-ignored
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; echo '*.o' > .gitignore; git add .; git commit -qm i; rm f; mkdir f; echo obj > f/a.o
} >/dev/null 2>&1
"$G" checkout -f 2>&1; echo rc=$?

=== check ignored-dir-in-way
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; git switch -qc o; echo n > build; git add .; git commit -qm o; git switch -q main; echo build > .gitignore; mkdir build; echo obj > build/x
} >/dev/null 2>&1
"$G" switch o 2>&1; echo rc=$?

=== check ignored-dir-same
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; git switch -qc o; mkdir build; echo n > build/x; git add .; git commit -qm o; git switch -q main; echo build > .gitignore; mkdir build; echo MINE > build/y
} >/dev/null 2>&1
c switch o; cat build/y; c switch main; cat build/y
after

=== check gone-with-ignored
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; echo '*.o' > .gitignore; git add .; git commit -qm i; git switch -qc o; git rm -qr d; git commit -qm o; git switch -q main; echo obj > d/a.o
} >/dev/null 2>&1
c switch o; cat d/a.o
after

=== check odd-add-backslashes
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one
} >/dev/null 2>&1
echo 1 > "./$N"; c add -- "$N"; c status --porcelain; c restore --staged -- "$N"; c add -- "./$N"; git commit -qm odd; echo 2 > "./$N"; c restore -- "./$N"; cat "./$N"; c switch --detach HEAD~1; c switch main
after

=== check odd-add-line-break
N="a
b"
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one
} >/dev/null 2>&1
echo 1 > "./$N"; c add -- "$N"; c status --porcelain; c restore --staged -- "$N"; c add -- "./$N"; git commit -qm odd; echo 2 > "./$N"; c restore -- "./$N"; cat "./$N"; c switch --detach HEAD~1; c switch main
after

=== check odd-dir
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one
} >/dev/null 2>&1
mkdir -p "x y/-z"; echo 1 > "x y/-z/[q]"; c add -- "x y/-z"; c status --porcelain; cd "x y"; c restore --staged -- .; c add -- -z; cd ..; git commit -qm z; c switch --detach HEAD~1; c switch main
after

=== refuse add-gitdir
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one
} >/dev/null 2>&1
c add .git
--- then
"$G" add .git/config

=== check add-up
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one
} >/dev/null 2>&1
cd d; c add ..; c add ../f; echo n > ../n; c add ../n
after

=== check add-star
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; echo 1 > a.c; echo 2 > d/b.c; echo 3 > .c
} >/dev/null 2>&1
c add '*.c'
after

=== check add-empty-folder
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; mkdir void
} >/dev/null 2>&1
c add void
echo new > n; c add n
after

=== check add-fifo known=output,messages
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; mkfifo p
} >/dev/null 2>&1
echo new > n; "$G" add n; timeout 5 "$G" add p; echo rc $?; timeout 5 "$G" add -A; echo rc $?
after

=== refuse add-unreadable notroot
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; echo 1 > n; chmod 000 n; echo 2 > m
} >/dev/null 2>&1
--- then
"$G" add -A

=== check add-unreadable-dir known=messages notroot
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; mkdir u; echo 1 > u/n; chmod 000 u; echo 2 > m
} >/dev/null 2>&1
c add -A; c status --porcelain; chmod 755 u
after

=== refuse tracked-in-unreadable notroot
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; chmod 000 d
} >/dev/null 2>&1
--- then
"$G" status --porcelain

=== check old-dates
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; touch -d 1960-01-01 f; touch -d 2200-01-01 k
} >/dev/null 2>&1
c status --porcelain; c add -A; echo zz > f; touch -d 1960-01-01 f; c status --porcelain; c restore f; cat f
after

=== check attrs-edited
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; echo '*.t -text' > .gitattributes; printf 'a\r\nb\n' > q.t; printf 'a\nb\n' > r.t; git add .; git commit -qm t; echo '*.t text eol=crlf' > .gitattributes
} >/dev/null 2>&1
rm q.t r.t; c restore .; c checkout -- q.t; c restore --source=HEAD r.t; c checkout HEAD -- r.t
after

=== check attrs-edited-sub
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; echo '*.t -text' > .gitattributes; mkdir s; printf 'a\nb\n' > s/r.t; git add .; git commit -qm t; echo '*.t text eol=crlf' > s/.gitattributes
} >/dev/null 2>&1
rm s/r.t; c restore s; c checkout HEAD -- s
after

=== check attrs-staged-not-disk
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; printf 'a\nb\n' > r.t; git add .; git commit -qm t; echo '*.t text eol=crlf' > .gitattributes; git add .gitattributes; rm .gitattributes
} >/dev/null 2>&1
rm r.t; c restore r.t; c status --porcelain; rm r.t; c restore .
after

=== check attrs-disk-over-staged
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; printf 'a\nb\n' > r.t; git add .; git commit -qm t; echo '*.t text eol=crlf' > .gitattributes; git add .gitattributes; echo '*.t -text' > .gitattributes
} >/dev/null 2>&1
rm r.t; c restore r.t; rm r.t; c checkout -- .
after

=== check attrs-source
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; printf 'a\nb\n' > r.t; git add .; git commit -qm t; git switch -qc o; echo '*.t eol=crlf' > .gitattributes; printf 'c\nd\n' > r.t; git add .; git commit -qm o; git switch -q main
} >/dev/null 2>&1
c restore --source=o .; c status --porcelain; c restore .; c checkout o -- .; c checkout main -- .; c switch -f o; c switch main
after

=== check attrs-becomes-link known=messages
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; echo '*.t eol=crlf' > .gitattributes; printf 'a\nb\n' > r.t; git add .; git commit -qm t; git switch -qc o; ln -sfn f .gitattributes; printf 'c\nd\n' > r.t; git add -A; git commit -qm o; git switch -q main
} >/dev/null 2>&1
c switch o; c switch main
after

=== refuse attrs-crlf-edit-kept
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; echo '* text=auto' > .gitattributes; printf 'a\nb\n' > r.t; git add .; git commit -qm t; printf 'a\r\nb\r\n' > r.t
} >/dev/null 2>&1
c status --porcelain; c switch -c n; c add -A
--- then
"$G" commit -qam x

=== refuse worktree-links
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; git worktree add -q ../w2 -b w2
} >/dev/null 2>&1
cd ../w2
--- then
"$G" switch main

=== refuse locked-index
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; echo b > f; : > .git/index.lock
} >/dev/null 2>&1
--- then
"$G" add f

=== refuse locked-head
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; git switch -qc o; echo o > f; git commit -qam o; git switch -q main; : > .git/HEAD.lock
} >/dev/null 2>&1
--- then
"$G" switch o

=== check submodule-in
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; git init -q ../s; git -C ../s commit -q --allow-empty -m s; git switch -qc o; git -c protocol.file.allow=always submodule add -q ../s sm; git commit -qm sm; git switch -q main
} >/dev/null 2>&1
c switch o; c status --porcelain; echo dirt > sm/dirt
"$G" status --porcelain

=== check pull-ff
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; git clone -q . ../c; echo n > n; echo f2 > f; ln -s d l; git add .; git commit -qm two
} >/dev/null 2>&1
cd ../c; echo mine > k; c pull -q --ff-only; cat k f; echo n2 > n; git -C "$R/in" rm -q n; git -C "$R/in" commit -qm gone; c pull -q --ff-only; cat n
after

=== refuse pull-untracked
git init -q -b main .
{ echo a > f; echo k > k; mkdir d; echo x > d/x; git add .; git commit -qm one; git clone -q . ../c; echo n > n; git add .; git commit -qm two
} >/dev/null 2>&1
cd ../c; echo MINE > n; c pull -q --ff-only; cat n; echo NEW > n; git add n
--- then
"$G" pull -q --ff-only
