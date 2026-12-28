#!/bin/bash
set -uo pipefail
B=$(realpath "$1"); T=$(mktemp -d "${BASE:-${TMPDIR:-/tmp}}/bgit-sk.XXXXXX"); T=$(realpath "$T"); trap 'chmod -R u+rwx "$T"; rm -rf "$T"' EXIT
export GIT_CONFIG_NOSYSTEM=1 GIT_CEILING_DIRECTORIES=$T GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid LC_ALL=C; unset GIT_CONFIG_GLOBAL XDG_CONFIG_HOME
for list in "plain file" "link, readable" "link, not readable" "link in .git/info, not readable" "link into a shut folder"; do for c in git "$B" save; do
  chmod -R u+rwx "$T/h" 2>/dev/null; rm -rf "$T/h"; mkdir -p "$T/h/.config/git" "$T/h/dots" "$T/h/r"; export HOME=$T/h; cd "$T/h/r"; git init -q -b main; echo a >a; git add a; git commit -qm one; echo pw >secret; echo two >two; echo secret >$HOME/dots/ignore
  case $list in "plain file") echo secret >$HOME/.config/git/ignore; chmod 0 $HOME/.config/git/ignore;; "link in"*) ln -sf $HOME/dots/ignore .git/info/exclude;; *) ln -s $HOME/dots/ignore $HOME/.config/git/ignore;; esac
  case $list in *", not readable") chmod 0 $HOME/dots/ignore;; *shut*) chmod 0 $HOME/dots;; esac
  if [ "$c" = save ]; then "$B" save -m x; else "$c" add -A; fi >"$T/said" 2>&1; rc=$?; chmod -R u+rwx "$T/h"
  case $list in "link, readable") [ $rc = 0 ] && [ "$({ git ls-files; git ls-tree --name-only HEAD; } | grep -c '^two$')" -ge 1 ];; *) [ "$c" = git ] || { [ $rc != 0 ] && grep -q '^bgit: ' "$T/said"; };; esac || echo "FAIL $list | $(basename "$c"): rc $rc, $(head -1 "$T/said")"
  held=$( { git ls-files; } | grep -q '^secret$' && echo TAKEN || echo left out); [ "$c" = git ] || [ "$held" != TAKEN ] || printf 'FAIL '; echo "$list | $(basename "$c"): rc $rc, secret $held, said: $(head -1 "$T/said" | sed "s|$T||g" | cut -c1-120)"
done; done
