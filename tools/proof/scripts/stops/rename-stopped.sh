#!/bin/bash
. "$(dirname "$0")/lib.sh"; cc -shared -fPIC -o $Z/s.so $HERE/../../faults/signal.c -ldl
mkdir $Z/base; cd $Z/base; seed; echo 2 > f; git commit -qam two; git config branch.main.remote origin; git config branch.main.merge refs/heads/main; cd ..
rm -rf r; cp -a base r; lines=$(cd r; git branch -M trunk; wc -l < .git/logs/refs/heads/trunk)
for k in $(seq 90); do rm -rf r; cp -a base r; cd r; LD_PRELOAD=$Z/s.so SIGNAL_AT=$k SIGNAL_NO=2 $B branch -M trunk; rc=$?
 look() { echo "HEAD $(git symbolic-ref --short HEAD), branches $(git branch --format='%(refname:short)' | tr '\n' ' '), log lines main $(cat .git/logs/refs/heads/main 2>/dev/null | wc -l) trunk $(cat .git/logs/refs/heads/trunk 2>/dev/null | wc -l), upstream of $(git config --get-regexp 'branch.*merge' | cut -d. -f2 | tr '\n' ' ')"; }
 a=$(look); $B branch -M trunk; again=$?; b=$(look); echo "rc $rc | $a | again rc $again: $b"; { [ $again = 0 ] && [ "$b" = "HEAD trunk, branches trunk , log lines main 0 trunk $lines, upstream of trunk " ]; } || echo "FAIL step $k"; git rev-parse -q --verify HEAD >/dev/null || echo "FAIL step $k: no HEAD"; cd ..; done 2>&1 | uniq -c
