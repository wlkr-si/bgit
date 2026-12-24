=== setup
export LC_ALL=C TZ=UTC GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid
unset GIT_EDITOR GIT_CONFIG_COUNT XDG_CONFIG_HOME
seed() { git init -q -b main .; echo base > f; git add f; git commit -qm base; }
rc() { local x=$?; [ $x = 0 ] && echo rc=0 || echo rc=bad; }


=== refuse magic-status
seed; mkdir -p d/e; echo 1 > d/a.c; echo 2 > d/e/b.c; echo 3 > d/h.h; echo 4 > x.c; git add .; git commit -qm b; for f in f d/a.c d/e/b.c d/h.h x.c; do echo edit >> $f; done; echo n > d/new.c; echo n > new.c 
--- then
 "$G" status --porcelain -- ":!f"

=== refuse magic-add
seed; mkdir -p d/e; echo 1 > d/a.c; echo 2 > d/e/b.c; echo 3 > d/h.h; echo 4 > x.c; git add .; git commit -qm b; for f in f d/a.c d/e/b.c d/h.h x.c; do echo edit >> $f; done; echo n > d/new.c; echo n > new.c 
--- then
 "$G" add -- . ":!f"

=== refuse magic-restore
seed; mkdir -p d/e; echo 1 > d/a.c; echo 2 > d/e/b.c; echo 3 > d/h.h; echo 4 > x.c; git add .; git commit -qm b; for f in f d/a.c d/e/b.c d/h.h x.c; do echo edit >> $f; done; echo n > d/new.c; echo n > new.c 
--- then
 "$G" restore ":/"

=== refuse magic-checkout
seed; mkdir -p d/e; echo 1 > d/a.c; echo 2 > d/e/b.c; echo 3 > d/h.h; echo 4 > x.c; git add .; git commit -qm b; for f in f d/a.c d/e/b.c d/h.h x.c; do echo edit >> $f; done; echo n > d/new.c; echo n > new.c 
--- then
 "$G" checkout -- ":(exclude)f" .

=== refuse add-outside
seed; mkdir -p d/e; echo 1 > d/a.c; echo 2 > d/e/b.c; echo 3 > d/h.h; echo 4 > x.c; git add .; git commit -qm b; for f in f d/a.c d/e/b.c d/h.h x.c; do echo edit >> $f; done; echo n > d/new.c; echo n > new.c 
--- then
 "$G" add ../x

=== refuse restore-outside
seed; mkdir -p d/e; echo 1 > d/a.c; echo 2 > d/e/b.c; echo 3 > d/h.h; echo 4 > x.c; git add .; git commit -qm b; for f in f d/a.c d/e/b.c d/h.h x.c; do echo edit >> $f; done; echo n > d/new.c; echo n > new.c 
--- then
 "$G" restore ../x

=== refuse restore-absolute-outside
seed; mkdir -p d/e; echo 1 > d/a.c; echo 2 > d/e/b.c; echo 3 > d/h.h; echo 4 > x.c; git add .; git commit -qm b; for f in f d/a.c d/e/b.c d/h.h x.c; do echo edit >> $f; done; echo n > d/new.c; echo n > new.c 
--- then
 "$G" restore /etc

=== check status-glob state 
seed; mkdir -p d/e; echo 1 > d/a.c; echo 2 > d/e/b.c; echo 3 > d/h.h; echo 4 > x.c; git add .; git commit -qm b; for f in f d/a.c d/e/b.c d/h.h x.c; do echo edit >> $f; done; echo n > d/new.c; echo n > new.c; "$G" status --porcelain -- "*.c"; rc

=== check status-dir-slash state 
seed; mkdir -p d/e; echo 1 > d/a.c; echo 2 > d/e/b.c; echo 3 > d/h.h; echo 4 > x.c; git add .; git commit -qm b; for f in f d/a.c d/e/b.c d/h.h x.c; do echo edit >> $f; done; echo n > d/new.c; echo n > new.c; "$G" status --porcelain -- d/; rc

=== check status-from-sub state 
seed; mkdir -p d/e; echo 1 > d/a.c; echo 2 > d/e/b.c; echo 3 > d/h.h; echo 4 > x.c; git add .; git commit -qm b; for f in f d/a.c d/e/b.c d/h.h x.c; do echo edit >> $f; done; echo n > d/new.c; echo n > new.c; cd d; "$G" status --porcelain -- ..; "$G" status --porcelain -- .; "$G" status --short -- "*.c"; "$G" status; cd ..

=== refuse status-file-slash
seed; mkdir -p d/e; echo 1 > d/a.c; echo 2 > d/e/b.c; echo 3 > d/h.h; echo 4 > x.c; git add .; git commit -qm b; for f in f d/a.c d/e/b.c d/h.h x.c; do echo edit >> $f; done; echo n > d/new.c; echo n > new.c 
--- then
 "$G" status --porcelain -- f/

=== check add-glob state 
seed; mkdir -p d/e; echo 1 > d/a.c; echo 2 > d/e/b.c; echo 3 > d/h.h; echo 4 > x.c; git add .; git commit -qm b; for f in f d/a.c d/e/b.c d/h.h x.c; do echo edit >> $f; done; echo n > d/new.c; echo n > new.c; "$G" add "*.c" >/dev/null 2>&1; rc

=== check add-glob-sub state 
seed; mkdir -p d/e; echo 1 > d/a.c; echo 2 > d/e/b.c; echo 3 > d/h.h; echo 4 > x.c; git add .; git commit -qm b; for f in f d/a.c d/e/b.c d/h.h x.c; do echo edit >> $f; done; echo n > d/new.c; echo n > new.c; cd d; "$G" add "*.c" >/dev/null 2>&1; rc; cd ..

=== check add-question state 
seed; mkdir -p d/e; echo 1 > d/a.c; echo 2 > d/e/b.c; echo 3 > d/h.h; echo 4 > x.c; git add .; git commit -qm b; for f in f d/a.c d/e/b.c d/h.h x.c; do echo edit >> $f; done; echo n > d/new.c; echo n > new.c; "$G" add "d/?.c" >/dev/null 2>&1; rc

=== check add-class state 
seed; mkdir -p d/e; echo 1 > d/a.c; echo 2 > d/e/b.c; echo 3 > d/h.h; echo 4 > x.c; git add .; git commit -qm b; for f in f d/a.c d/e/b.c d/h.h x.c; do echo edit >> $f; done; echo n > d/new.c; echo n > new.c; "$G" add "d/[ae]*" >/dev/null 2>&1; rc

=== check add-none state 
seed; mkdir -p d/e; echo 1 > d/a.c; echo 2 > d/e/b.c; echo 3 > d/h.h; echo 4 > x.c; git add .; git commit -qm b; for f in f d/a.c d/e/b.c d/h.h x.c; do echo edit >> $f; done; echo n > d/new.c; echo n > new.c; "$G" add d "no*match" >/dev/null 2>&1; rc

=== check add-up state 
seed; mkdir -p d/e; echo 1 > d/a.c; echo 2 > d/e/b.c; echo 3 > d/h.h; echo 4 > x.c; git add .; git commit -qm b; for f in f d/a.c d/e/b.c d/h.h x.c; do echo edit >> $f; done; echo n > d/new.c; echo n > new.c; cd d/e; "$G" add .. >/dev/null 2>&1; rc; cd ../..

=== check add-dot-sub state 
seed; mkdir -p d/e; echo 1 > d/a.c; echo 2 > d/e/b.c; echo 3 > d/h.h; echo 4 > x.c; git add .; git commit -qm b; for f in f d/a.c d/e/b.c d/h.h x.c; do echo edit >> $f; done; echo n > d/new.c; echo n > new.c; cd d; "$G" add . >/dev/null 2>&1; rc; cd ..

=== check add-all-sub state 
seed; mkdir -p d/e; echo 1 > d/a.c; echo 2 > d/e/b.c; echo 3 > d/h.h; echo 4 > x.c; git add .; git commit -qm b; for f in f d/a.c d/e/b.c d/h.h x.c; do echo edit >> $f; done; echo n > d/new.c; echo n > new.c; cd d; "$G" add -A >/dev/null 2>&1; rc; cd ..

=== check add-update-sub state 
seed; mkdir -p d/e; echo 1 > d/a.c; echo 2 > d/e/b.c; echo 3 > d/h.h; echo 4 > x.c; git add .; git commit -qm b; for f in f d/a.c d/e/b.c d/h.h x.c; do echo edit >> $f; done; echo n > d/new.c; echo n > new.c; cd d; "$G" add -u >/dev/null 2>&1; rc; cd ..

=== check restore-glob state 
seed; mkdir -p d/e; echo 1 > d/a.c; echo 2 > d/e/b.c; echo 3 > d/h.h; echo 4 > x.c; git add .; git commit -qm b; for f in f d/a.c d/e/b.c d/h.h x.c; do echo edit >> $f; done; echo n > d/new.c; echo n > new.c; "$G" restore "*.c" >/dev/null 2>&1; rc

=== check restore-glob-sub state 
seed; mkdir -p d/e; echo 1 > d/a.c; echo 2 > d/e/b.c; echo 3 > d/h.h; echo 4 > x.c; git add .; git commit -qm b; for f in f d/a.c d/e/b.c d/h.h x.c; do echo edit >> $f; done; echo n > d/new.c; echo n > new.c; cd d; "$G" restore "*.c" >/dev/null 2>&1; rc; cd ..

=== check restore-dot-sub state 
seed; mkdir -p d/e; echo 1 > d/a.c; echo 2 > d/e/b.c; echo 3 > d/h.h; echo 4 > x.c; git add .; git commit -qm b; for f in f d/a.c d/e/b.c d/h.h x.c; do echo edit >> $f; done; echo n > d/new.c; echo n > new.c; cd d; "$G" restore . >/dev/null 2>&1; rc; cd ..

=== check restore-up state 
seed; mkdir -p d/e; echo 1 > d/a.c; echo 2 > d/e/b.c; echo 3 > d/h.h; echo 4 > x.c; git add .; git commit -qm b; for f in f d/a.c d/e/b.c d/h.h x.c; do echo edit >> $f; done; echo n > d/new.c; echo n > new.c; cd d/e; "$G" restore ../.. >/dev/null 2>&1; rc; cd ../..

=== check restore-star state 
seed; mkdir -p d/e; echo 1 > d/a.c; echo 2 > d/e/b.c; echo 3 > d/h.h; echo 4 > x.c; git add .; git commit -qm b; for f in f d/a.c d/e/b.c d/h.h x.c; do echo edit >> $f; done; echo n > d/new.c; echo n > new.c; cd d; "$G" restore "*" >/dev/null 2>&1; rc; cd ..

=== check literal-glob-name state 
seed; echo 1 > "a[1]"; echo 2 > a1; git add .; git commit -qm b; echo e >> "a[1]"; echo e >> a1; "$G" restore "a[1]" >/dev/null 2>&1; rc

=== check backslash-glob state 
seed; echo 1 > "a*b"; echo 2 > axb; git add .; git commit -qm b; echo e >> "a*b"; echo e >> axb; "$G" restore "a\*b" >/dev/null 2>&1; rc

=== check backslash-glob-add state 
seed; echo 1 > "a*b"; echo 2 > axb; "$G" add "a\*b" >/dev/null 2>&1; rc

=== refuse status-outside
seed; mkdir -p d/e; echo 1 > d/a.c; echo 2 > d/e/b.c; echo 3 > d/h.h; echo 4 > x.c; git add .; git commit -qm b; for f in f d/a.c d/e/b.c d/h.h x.c; do echo edit >> $f; done; echo n > d/new.c; echo n > new.c 
--- then
 "$G" status --porcelain -- ../x

=== refuse status-inside-untracked
seed; mkdir -p d/e; echo 1 > d/a.c; echo 2 > d/e/b.c; echo 3 > d/h.h; echo 4 > x.c; git add .; git commit -qm b; for f in f d/a.c d/e/b.c d/h.h x.c; do echo edit >> $f; done; echo n > d/new.c; echo n > new.c; mkdir un; echo 1 > un/y.c 
--- then
 "$G" status --porcelain -- un/y.c

=== refuse status-glob-untracked
seed; mkdir -p d/e; echo 1 > d/a.c; echo 2 > d/e/b.c; echo 3 > d/h.h; echo 4 > x.c; git add .; git commit -qm b; for f in f d/a.c d/e/b.c d/h.h x.c; do echo edit >> $f; done; echo n > d/new.c; echo n > new.c; mkdir un; echo 1 > un/y.c 
--- then
 "$G" status --porcelain -- "*.c"

=== check status-untracked-dir state 
seed; mkdir -p d/e; echo 1 > d/a.c; echo 2 > d/e/b.c; echo 3 > d/h.h; echo 4 > x.c; git add .; git commit -qm b; for f in f d/a.c d/e/b.c d/h.h x.c; do echo edit >> $f; done; echo n > d/new.c; echo n > new.c; mkdir un; echo 1 > un/y.c; "$G" status --porcelain -- un; rc; "$G" status --porcelain -- d

=== check status-literal-glob state 
seed; echo 1 > "a[1]"; echo 2 > a1; git add .; git commit -qm b; echo e >> "a[1]"; echo e >> a1; "$G" status --porcelain -- "a[1]"; rc

=== refuse status-rename-half
seed; mkdir -p d/e; echo 1 > d/a.c; echo 2 > d/e/b.c; echo 3 > d/h.h; echo 4 > x.c; git add .; git commit -qm b; for f in f d/a.c d/e/b.c d/h.h x.c; do echo edit >> $f; done; echo n > d/new.c; echo n > new.c; git mv x.c d/x.c 
--- then
 "$G" status --porcelain -- d

=== check coloured-show-of-a-folder
seed; mkdir d; echo 1 > d/a; git add d; git commit -qm d; $G show --color=always HEAD:d; $G show HEAD:d
