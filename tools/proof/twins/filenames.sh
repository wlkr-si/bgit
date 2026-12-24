=== setup
export LC_ALL=C TZ=UTC GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid
unset GIT_EDITOR GIT_CONFIG_COUNT XDG_CONFIG_HOME
seed() { git init -q -b main .; echo base > f; git add f; git commit -qm base; }
rc() { local x=$?; [ $x = 0 ] && echo rc=0 || echo rc=bad; }
c_nfc=$(printf 'caf\303\251'); c_nfd=$(printf 'cafe\314\201'); low=$(printf '\303\251'); up=$(printf '\303\211')
n=$(printf 'a\351')
mk() { local b=$(echo y | git hash-object -w --stdin); GIT_INDEX_FILE=../ix git read-tree HEAD; GIT_INDEX_FILE=../ix git update-index --force-remove "$1"; GIT_INDEX_FILE=../ix git update-index --add --cacheinfo 100644,$b,"$2"; git branch o $(git commit-tree $(GIT_INDEX_FILE=../ix git write-tree) -p HEAD -m u); }

=== refuse add-tracked linux
seed; echo v > "$n"; git add .; git commit -qm n 
--- then
 "$G" add -A

=== refuse commit-a-tracked linux
seed; echo v > "$n"; git add .; git commit -qm n; echo z > f 
--- then
 "$G" commit -qam x

=== refuse add-untracked linux
seed; echo v > "$n" 
--- then
 "$G" add -A

=== refuse add-untracked-deep linux
seed; mkdir d; echo v > "d/$n"; echo ok > d/ok 
--- then
 "$G" add -A

=== refuse status-untracked linux
seed; echo v > "$n" 
--- then
 "$G" status --porcelain

=== refuse switch-to linux
seed; git switch -qc o; echo v > "$n"; git add .; git commit -qm n; git switch -q main 
--- then
 "$G" switch o

=== refuse switch-from linux
seed; git branch o; echo v > "$n"; git add .; git commit -qm n 
--- then
 "$G" switch o

=== refuse restore-from linux
seed; echo v > "$n"; git add .; git commit -qm n; echo draft > f 
--- then
 "$G" restore --source=HEAD~ -- .

=== check ignored-odd state linux
seed; echo "a*" > .gitignore; git add .gitignore; git commit -qm i; echo v > "$n"; echo w > w; "$G" add -A >/dev/null 2>&1; rc
=== refuse nfd-new-add mac
seed; git config core.precomposeunicode true; echo x > café 
--- then
 "$G" add -A

=== refuse nfd-new-add-named mac
seed; git config core.precomposeunicode true; echo x > café 
--- then
 "$G" add $c_nfc

=== refuse nfd-new-add-force mac
seed; git config core.precomposeunicode true; echo x > café 
--- then
 "$G" add -f .

=== refuse nfd-new-status mac
seed; git config core.precomposeunicode true; echo x > café 
--- then
 "$G" status --porcelain

=== refuse nfd-new-dir mac
seed; git config core.precomposeunicode true; mkdir café; echo x > café/x 
--- then
 "$G" add -A

=== check nfd-elsewhere state mac
seed; git config core.precomposeunicode true; echo x > café; echo y > f; "$G" add f >/dev/null 2>&1; rc; "$G" add -u >/dev/null 2>&1; rc

=== check nfd-ignored state mac
seed; git config core.precomposeunicode true; echo 'caf*' > .gitignore; echo x > café; "$G" add -A >/dev/null 2>&1; rc; "$G" status --porcelain

=== check nfd-tracked state mac
seed; git config core.precomposeunicode true; echo x > café; git add .; git commit -qm n; mv café café; echo y > café; "$G" status --porcelain; "$G" add -A >/dev/null 2>&1; rc

=== check nfd-switch state mac
seed; git config core.precomposeunicode true; git switch -qc o; echo x > café; git add .; git commit -qm n; git switch -q main; "$G" switch o >/dev/null 2>&1; rc; "$G" status --porcelain

=== refuse nfd-untracked-in-the-way mac
seed; git config core.precomposeunicode true; git switch -qc o; echo x > café; git add .; git commit -qm n; git switch -q main; echo mine > café 
--- then
 "$G" switch o

=== refuse uni-case-rename-add mac
seed; echo x > é; git add .; git commit -qm n; mv é É 
--- then
 "$G" add -A

=== refuse uni-case-rename-status mac
seed; echo x > é; git add .; git commit -qm n; mv é É 
--- then
 "$G" status --porcelain

=== check uni-case-elsewhere state mac
seed; echo x > é; git add .; git commit -qm n; echo z > f; "$G" add f >/dev/null 2>&1; rc; "$G" status --porcelain

=== refuse uni-case-untracked-switch mac
seed; git switch -qc o; echo x > É; git add .; git commit -qm n; git switch -q main; echo mine > é 
--- then
 "$G" switch o

=== check uni-case-rename-switch state mac
seed; echo x > é; git add .; git commit -qm n; mk é É; "$G" switch o >/dev/null 2>&1; rc

=== refuse uni-case-edited-switch mac
seed; echo x > é; git add .; git commit -qm n; mk é É; echo draft > é 
--- then
 "$G" switch o

=== check case-rename-add state mac
seed; mv f F; "$G" add -A >/dev/null 2>&1; rc; git ls-files; "$G" status --porcelain

=== refuse case-edited-switch mac
seed; git switch -qc o; git mv f F; echo y > F; git commit -qam F; git switch -q main; echo draft > f 
--- then
 "$G" switch o

=== check case-rename-switch state mac
seed; git switch -qc o; git mv f F; git commit -qm F; git switch -q main; "$G" switch o >/dev/null 2>&1; rc; ls; "$G" switch main >/dev/null 2>&1; rc; ls

=== check case-dir-switch state mac
seed; mkdir d; echo 1 > d/a; git add .; git commit -qm d; git switch -qc o; git mv d x; git mv x D; git commit -qm D; git switch -q main; "$G" switch o >/dev/null 2>&1; rc; ls; "$G" switch main >/dev/null 2>&1; rc; ls

=== refuse case-dir-untracked-switch mac
seed; mkdir d; echo 1 > d/a; git add .; git commit -qm d; git switch -qc o; git mv d x; git mv x D; echo 2 > D/a; git commit -qam D; git switch -q main; echo mine > d/mine; echo draft > d/a 
--- then
 "$G" switch o

=== refuse case-dir-rename-status mac
seed; mkdir d; echo 1 > d/a; git add .; git commit -qm d; mv d D 
--- then
 "$G" status --porcelain

=== refuse case-add-force mac
seed; mv f F 
--- then
 "$G" add -f F

=== check case-add-force-dot state mac
seed; mv f F; "$G" add -f . >/dev/null 2>&1; rc

=== refuse case-add-force-dir mac
seed; mkdir d; echo 1 > d/a; git add d; git commit -qm d; mv d D; echo 2 > D/b 
--- then
 "$G" add -f D/b

=== refuse two-names-one-link mac
seed; git switch -qc o; mkdir ../ext; a=$(printf %s ../ext | git hash-object -w --stdin); b=$(echo out | git hash-object -w --stdin); git update-index --add --cacheinfo 120000,$a,É --cacheinfo 100644,$b,é/x; git commit -qm two; git switch -q main 2>/dev/null; git reset -q --hard main; git clean -qfd 
--- then
 "$G" switch -f o; r=$?; [ -e ../ext/x ] && r=0; ( exit $r )
