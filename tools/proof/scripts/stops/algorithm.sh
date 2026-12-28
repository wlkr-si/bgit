#!/bin/bash
set -uo pipefail
B=$(realpath "$1"); T=$(mktemp -d "${BASE:-${TMPDIR:-/tmp}}/bgit-al.XXXXXX"); T=$(realpath "$T"); trap 'rm -rf "$T"' EXIT
export HOME=$T GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_CEILING_DIRECTORIES=$T GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid GIT_EDITOR=true
printf '#!/bin/sh\nshift; while [ $# -gt 1 ]; do shift; done; exec sh -c "$1"\n' >"$T/ssh"; chmod +x "$T/ssh"; export GIT_SSH_COMMAND="$T/ssh -"
mkdir "$T/w"; cd "$T/w"; git init -q -b main r; cd r; echo a >a; git add .; git commit -qm one; git clone -q --bare . ../far.git; git clone -q ../far.git ../t; (cd ../t; echo far >far; git add .; git commit -qm far; git push -q); git remote add origin "ssh://x/$T/w/far.git"; git update-ref refs/remotes/origin/main HEAD; git config branch.main.remote origin; git config branch.main.merge refs/heads/main; echo b >>a; cd "$T"; mv w first
fresh() { cd "$T"; rm -rf w; cp -a first w; cd w/r; git update-index -q --refresh; }
all() { find . -type f -exec sha1sum {} + -o -print | sort; }
ok=0; bad=0
for word in "" typo patienc "histogram " MYERS Patience minimal default histogram patience; do for v in "commit -am x" "commit -a --amend -m y" "commit --allow-empty -m e" "commit -q -am x" "pull" "pull -q" "save -m x" "add -A" "switch -c n" "push origin main" "restore a"; do
  case "$v" in *-am*|*-a*--amend*) ;; esac; fresh; [ "$v" != "pull" ] && [ "$v" != "pull -q" ] || git checkout -q a; git config diff.algorithm "$word"; b4=$(all); "$B" $v >"$T/said" 2>&1; rc=$?; now=$(all); same=no; [ "$b4" != "$now" ] || same=yes
  fresh; [ "$v" != "pull" ] && [ "$v" != "pull -q" ] || git checkout -q a; git config diff.algorithm "$word"; g=0; case "$v" in save*) git add -A 2>/dev/null && git commit -qm x >/dev/null 2>&1 || g=$?;; *) git $v >/dev/null 2>&1 || g=$?;; esac
  case "$word" in minimal|default|histogram|patience) [ $rc = 0 ] || [ $g != 0 ] || { bad=$((bad + 1)); echo "FAIL only bgit stops: '$word' $v"; };; esac
  if [ $rc != 0 ]; then [ $same = yes ] && ok=$((ok + 1)) || { bad=$((bad + 1)); echo "FAIL '$word' $v: refused rc $rc and changed something: $(head -1 "$T/said"): $(diff <(echo "$b4") <(echo "$now") | grep '^[<>]' | cut -c1-70 | head -4 | tr '\n' ' ')"; }; [ $g != 0 ] || echo "only bgit stops: '$word' $v: $(head -1 "$T/said" | cut -c1-110)"
  elif [ $g != 0 ]; then echo "FAIL git stops ($g), bgit goes on: '$word' $v"; else ok=$((ok + 1)); fi
done; done; echo "right $ok, bad $bad"
[ "${bad:-0}" = 0 ]
