#!/bin/bash
. "$(dirname "$0")/lib.sh"
echo "A file is given contents that were saved 3 weeks ago and that nothing points to now. git's own tidying is running."
for where in loose pack; do for tidy in "git gc -q" "git repack -d -l --cruft --cruft-expiration=2.weeks.ago -q" "git prune --expire=2.weeks.ago"; do for tool in git bgit; do
  P=$B; [ $tool = git ] && P=git
  new a; echo "an old idea" > idea; h=$(git hash-object -w idea); rm idea
  if [ $where = pack ]; then echo $h | git pack-objects -q .git/objects/pack/pack >/dev/null; git prune-packed; fi
  find .git/objects -type f -exec touch -d '21 days ago' {} +
  broken=0; first=
  rm -f ../log; cp -a . ../c0; echo "an old idea" > idea; echo 9 > g9; FAULT_AT=0 FAULT_READS= FAULT_ARG=add FAULT_LOG=$W/log PROG=$tool F $P add idea g9; n=$(tail -1 ../log | cut -d' ' -f1)
  for k in $(seq 1 $n); do
    rm -rf ../a; cp -a ../c0 ../a; cd ../a; echo "an old idea" > idea; echo 9 > g9
    FAULT_AT=$k FAULT_ARG=add FAULT_HOW=run FAULT_CMD="cd $W/a; $tidy" PROG=$tool F $P add idea g9 >/dev/null 2>&1; rc=$?
    if [ $rc = 0 ] && ! git cat-file -e :idea 2>/dev/null; then broken=$((broken+1)); first=${first:-$(grep "^$k " ../log | sed "s,$W/,,g" | cut -c1-70)}; fi
  done
  [ "${n:-0}" -gt 0 ] && { [ $tool = git ] && theirs=$broken || [ $broken -le $theirs ]; } || echo "FAIL $where, $tidy, $tool add: staged file gone at $broken of ${n:-0} steps"
  echo "  $where, $tidy, $tool add: staged file gone and rc 0 at $broken of $n steps  $first"
  rm -rf ../c0
done; done; done

echo "## the other way round: git gc is already running (as it does in the background after a commit) and the add and commit happen inside it"
for where in loose pack; do for tool in git bgit; do
  P=$B; [ $tool = git ] && P=git
  new a; echo "an old idea" > idea; h=$(git hash-object -w idea); rm idea
  if [ $where = pack ]; then echo $h | git pack-objects -q .git/objects/pack/pack >/dev/null; git prune-packed; fi
  find .git/objects -type f -exec touch -d '21 days ago' {} +; cp -a . ../c0
  for prog in "git repack" "git prune" "git gc"; do
    word=$(echo $prog | cut -d' ' -f2); rm -f ../log; rm -rf ../a; cp -a ../c0 ../a; cd ../a
    FAULT_AT=0 FAULT_ARG=$word FAULT_READS=1 FAULT_LOG=$W/log PROG=git F git gc -q --force; n=$(awk '{print $1}' ../log 2>/dev/null | sort -n | tail -1); lost=0; ex=
    for k in $(seq 1 ${n:-0}); do
      rm -rf ../a; cp -a ../c0 ../a; cd ../a; echo "an old idea" > idea; echo 9 > g9
      FAULT_AT=$k FAULT_ARG=$word FAULT_READS=1 FAULT_HOW=run FAULT_CMD="cd $W/a; [ -e ../once$k ] || { touch ../once$k; $P add idea g9 && $P commit -qm nine && touch ../said$k; }" PROG=git F git gc -q --force >/dev/null 2>&1
      if [ -e ../said$k ] && ! git show HEAD:idea >/dev/null 2>&1; then lost=$((lost+1)); ex=${ex:-$k}; fi; rm -f ../once$k ../said$k
    done
    [ "${n:-0}" -gt 0 ] && { [ $tool = git ] && theirs[${#word}]=$lost || [ $lost -le ${theirs[${#word}]} ]; } || echo "FAIL $where, $tool inside $prog: HEAD:idea gone at $lost of ${n:-0} steps, with git at ${theirs[${#word}]}"
    echo "  $where, $tool add and commit inside $prog of git gc: rc 0 and HEAD:idea is gone at $lost of ${n:-0} steps ${ex:+(step $ex)}"
  done; rm -rf ../c0
done; done
