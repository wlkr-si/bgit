=== setup
export LC_ALL=C TZ=UTC GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid
unset GIT_EDITOR GIT_CONFIG_COUNT XDG_CONFIG_HOME
seed() { git init -q -b main .; echo base > f; git add f; git commit -qm base; }
rc() { local x=$?; [ $x = 0 ] && echo rc=0 || echo rc=bad; }


=== check autocrlf-switch state 
seed; git branch o; printf "a\nb\n" > t; git add t; git commit -qm t; git switch -q o; git config core.autocrlf true; "$G" switch main >/dev/null 2>&1; rc

=== check autocrlf-restore state 
seed; git config core.autocrlf true; echo x > f; "$G" restore f >/dev/null 2>&1; rc

=== check autocrlf-add state 
seed; git config core.autocrlf true; printf "a\r\nb\r\n" > t; "$G" add t >/dev/null 2>&1; rc

=== check autocrlf-input-add state 
seed; git config core.autocrlf input; printf "a\r\nb\r\n" > t; "$G" add t >/dev/null 2>&1; rc

=== check eol-config state 
seed; git config core.eol crlf; echo "*.t text" > .gitattributes; git add .gitattributes; printf "a\n" > a.t; git add a.t; git commit -qm a; echo z > a.t; "$G" restore a.t >/dev/null 2>&1; rc

=== check auto-keeps-crlf state 
seed; printf "a\r\nb\r\n" > t; git add t; git commit -qm crlf; echo "* text=auto" > .gitattributes; git add .gitattributes; printf "a\r\nc\r\n" > t; "$G" add t >/dev/null 2>&1; rc

=== check auto-lone-cr state 
seed; echo "* text=auto" > .gitattributes; git add .gitattributes; printf "a\r\nb\rc\n" > t; "$G" add t >/dev/null 2>&1; rc

=== check auto-mixed-out state 
seed; printf "a\r\nb\n" > t; git -c core.autocrlf=false add t; git commit -qm m; echo "t text=auto eol=crlf" > .gitattributes; git add .gitattributes; echo z > t; "$G" restore t >/dev/null 2>&1; rc

=== refuse filter-smudge
seed; git config filter.up.smudge "tr a-z A-Z"; git config filter.up.clean "tr A-Z a-z"; echo "x filter=up" > .gitattributes; echo abc > x; git add .; git commit -qm x; echo z > x 
--- then
 "$G" restore x

=== refuse filter-smudge-switch
seed; git branch o; git config filter.up.smudge "tr a-z A-Z"; git config filter.up.clean "tr A-Z a-z"; echo "x filter=up" > .gitattributes; echo abc > x; git add .; git commit -qm x; git switch -q o 
--- then
 "$G" switch main

=== refuse encoding
seed; echo "x working-tree-encoding=UTF-16LE-BOM eol=lf" > .gitattributes; printf "\377\376a\0\n\0" > x; git add .; git commit -qm x; echo z > x 
--- then
 "$G" restore x

=== refuse attr-macro
seed; git config filter.up.smudge "tr a-z A-Z"; git config filter.up.clean "tr A-Z a-z"; printf "[attr]up filter=up\nx up\n" > .gitattributes; echo abc > x; git add .; git commit -qm x; echo z > x 
--- then
 "$G" restore x

=== check attr-global state 
seed; echo "*.t eol=crlf" > ../ga; git config core.attributesfile "$PWD/../ga"; echo a > a.t; git add .; git commit -qm x; echo z > a.t; "$G" restore a.t >/dev/null 2>&1; rc

=== check attr-worktree state 
seed; echo "*.t eol=crlf" > .git/info/attributes; echo a > a.t; git add .; git commit -qm x; git worktree add -qb w ../w >/dev/null 2>&1; cd ../w; echo z > a.t; "$G" restore a.t >/dev/null 2>&1; rc; od -c a.t

=== check attr-case state 
seed; git config core.ignorecase true; echo "*.t eol=crlf" > .gitattributes; echo a > A.T; git add .; git commit -qm x; echo z > A.T; "$G" restore A.T >/dev/null 2>&1; rc

=== check autocrlf-true-status state 
seed; git config core.autocrlf true; printf "a\nb\n" > t; "$G" add t >/dev/null 2>&1; rc; rm t; "$G" restore t; rc; "$G" status --porcelain

=== check autocrlf-true-switch state 
seed; git config core.autocrlf true; git switch -qc o; printf "a\nb\n" > t; git add t 2>/dev/null; git commit -qm t; git switch -q main; "$G" switch o >/dev/null 2>&1; rc; "$G" status --porcelain

=== check autocrlf-mixed state 
seed; printf "a\r\nb\n" > m; git add m; git commit -qm m; git config core.autocrlf true; rm m; "$G" restore m; rc

=== check autocrlf-mixed-add state 
seed; printf "a\r\nb\n" > m; git add m; git commit -qm m; git config core.autocrlf true; printf "a\r\nb\r\nc\r\n" > m; "$G" add m >/dev/null 2>&1; rc

=== check autocrlf-binary state 
seed; git config core.autocrlf true; printf "a\r\n\0b\n" > z; "$G" add z >/dev/null 2>&1; rc; rm z; "$G" restore z; rc

=== refuse safecrlf
seed; git config core.autocrlf true; git config core.safecrlf true; printf "a\n" > t 
--- then
 "$G" add t

=== check eol-attr-over-autocrlf state 
seed; git config core.autocrlf true; echo "t eol=lf" > .gitattributes; printf "a\n" > t; git add . 2>/dev/null; git commit -qm a; echo z > t; "$G" restore t; rc

=== check old-crlf-attr state 
seed; echo "t crlf" > .gitattributes; git config core.eol crlf; printf "a\n" > t; git add . 2>/dev/null; git commit -qm a; echo z > t; "$G" restore t; rc

=== check attrs-arrive state 
seed; git switch -qc o; echo "*.t eol=crlf" > .gitattributes; printf "a\n" > a.t; git add . 2>/dev/null; git commit -qm a; git switch -q main; "$G" switch o >/dev/null 2>&1; rc

=== check attrs-leave state 
seed; git branch o; echo "*.t eol=crlf" > .gitattributes; git add .; git commit -qm a; git switch -q o; printf "a\n" > a.t; git add a.t; git commit -qm t; git switch -q main; git checkout -q o; git switch -q main; "$G" switch o >/dev/null 2>&1; rc

=== refuse filter-arrives
seed; git config filter.up.smudge "tr a-z A-Z"; git config filter.up.clean "tr A-Z a-z"; git switch -qc o; echo "x filter=up" > .gitattributes; echo abc > x; git add .; git commit -qm x; git switch -q main 
--- then
 "$G" switch o

=== check filter-unconfigured state 
seed; git branch o; echo "x filter=none" > .gitattributes; echo abc > x; git add .; git commit -qm x; git switch -q o; "$G" switch main >/dev/null 2>&1; rc; echo def > x; "$G" add x; rc

=== refuse filter-status
seed; git config filter.up.smudge "tr a-z A-Z"; git config filter.up.clean "tr A-Z a-z"; echo "x filter=up" > .gitattributes; echo abc > x; git add .; git commit -qm x; sleep 1.1; echo ABC > x 
--- then
 "$G" status --porcelain
