=== setup
export LC_ALL=C TZ=UTC GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid
unset GIT_EDITOR GIT_CONFIG_COUNT XDG_CONFIG_HOME
seed() { git init -q -b main .; echo base > f; git add f; git commit -qm base; }
rc() { local x=$?; [ $x = 0 ] && echo rc=0 || echo rc=bad; }
export HOME=$(dirname "$PWD")/home; mkdir -p "$HOME"

=== check ignore-xdg
seed; mkdir -p ../x/git; echo "secret" > ../x/git/ignore; export XDG_CONFIG_HOME="$PWD/../x"; echo pw > secret; echo plain > plain; "$G" add -A >/dev/null 2>&1; rc; "$G" status --porcelain

=== check ignore-case-file
seed; git config core.ignorecase true; echo "*.log" > .gitignore; echo pw > a.LOG; echo plain > plain; "$G" add -A >/dev/null 2>&1; rc; "$G" status --porcelain

=== check ignore-case-dir
seed; git config core.ignorecase true; printf "Secrets/\n!Keep.txt\n*.txt\n" > .gitignore; mkdir secrets; echo pw > secrets/k; echo 1 > keep.TXT; echo 2 > other.TXT; echo plain > plain; "$G" add -A >/dev/null 2>&1; rc; "$G" status --porcelain

=== check ignore-case-off
seed; git config core.ignorecase false; echo "*.log" > .gitignore; echo pw > a.LOG; echo plain > plain; "$G" add -A >/dev/null 2>&1; rc

=== check ignore-excludesfile-tilde
seed; echo "secret" > "$HOME/ex-case"; git config core.excludesfile "~/ex-case"; echo pw > secret; echo plain > plain; "$G" add -A >/dev/null 2>&1; rc; rm "$HOME/ex-case"

=== check ignore-excludesfile-relative
seed; echo "secret" > ex; git config core.excludesfile ex; echo pw > secret; echo plain > plain; "$G" add -A >/dev/null 2>&1; rc

=== check ignore-excludesfile-relative-sub
seed; echo "secret" > ex; git config core.excludesfile ex; mkdir d; echo pw > d/secret; cd d; echo plain > plain; "$G" add -A >/dev/null 2>&1; rc

=== check ignore-worktree
seed; echo secret > .git/info/exclude; git worktree add -qb w ../w >/dev/null 2>&1; cd ../w; echo pw > secret; echo plain > plain; "$G" add -A >/dev/null 2>&1; rc; git ls-files

=== check forced-outside-a-sparse-checkout
git init -q -b main; echo '*.o' > .gitignore; mkdir d; echo x > d/x; echo a > a; git add -A; git commit -qm x; git sparse-checkout set --no-cone '/*' '!/d'; mkdir -p d; echo o > d/i.o; echo n > d/n; echo o > i.o; "$G" add -f d 2>&1; echo $?; "$G" add -f i.o 2>&1; echo $?; "$G" add -f . 2>&1; echo $?; "$G" add -f --sparse d 2>&1; echo $?; git ls-files -s
