#!/bin/bash
. "$(dirname "$0")/lib.sh"; cd $Z; git init -q --bare -b main far; git init -q -b main s; cd s; for i in $(seq 3000); do echo $i > f$i; done; git add .; git commit -qm one; git push -q ../far main; cd ..
printf '#!/bin/sh\nsleep 1.5\nwhile [ $# -gt 1 ]; do shift; done\nexec sh -c "$1"\n' > slow; chmod +x slow
for c in git $B; do n=$(basename $c); echo "== $n"
  GIT_SSH_COMMAND=$Z/slow $c clone -q ssh://x$Z/far k$n & p=$!; sleep 0.5; kill -9 $p; wait $p 2>/dev/null; echo "just after kill -9: $(ls k$n 2>/dev/null | wc -l) files"; sleep 4; echo "4 s later: $(ls k$n 2>/dev/null | wc -l) files, $(git -C k$n log --oneline 2>/dev/null | wc -l) commits; still running: $(pgrep -f "clone.*k$n" | wc -l)"
  mkdir e$n; echo mine > e$n/note; $c clone -q ssh://x$Z/far e$n 2>/dev/null; echo "into a folder with a file: rc $(( !!$? )), $(ls e$n)"
  mkdir h$n; (cd h$n; GIT_SSH_COMMAND=$Z/slow env --default-signal timeout -s INT 0.7 $c clone -q ssh://x$Z/far . ); echo "into . and stopped: rc $?, left: $(ls -A h$n)"
  mkdir p$n; (cd p$n; git init -q .; GIT_SSH_COMMAND=$Z/slow env --default-signal timeout -s TERM 0.7 $c clone -q ssh://x$Z/far in/side ); echo "nested and stopped: left: $(ls -A p$n | tr '\n' ' ')"
done
