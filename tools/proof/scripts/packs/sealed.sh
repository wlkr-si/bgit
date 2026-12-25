#!/bin/bash
set -uo pipefail
B=$(readlink -f "$1")
T=$(mktemp -d "${PROOF_DIR:-/tmp}/sealed.XXXXXX")
trap 'chmod -R u+rw "$T"; rm -rf "$T"' EXIT
export GIT_CEILING_DIRECTORIES=$T GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 HOME=$T
export GIT_AUTHOR_NAME=a GIT_AUTHOR_EMAIL=a@b GIT_COMMITTER_NAME=a GIT_COMMITTER_EMAIL=a@b
new() {
  rm -rf "$T/r"
  git init -q -b main "$T/r" && cd "$T/r" || exit 1
  test "$(git rev-parse --show-toplevel)" = "$T/r" || exit 1
  mkdir d; echo one > f; echo two > d/g; echo key > d/.gitignore; git add . && git commit -qm one
  git update-index --assume-unchanged d/.gitignore
  echo secret > d/key; echo more >> f
}
for cmd in "status --short" "add ." "commit -am x" "save -m x" "diff --stat"; do
  new; chmod 000 d/.gitignore
  before="$(git rev-parse HEAD) $(git ls-files | tr '\n' ' ')"
  out=$("$B" $cmd 2>&1); rc=$?
  after="$(git rev-parse HEAD) $(git ls-files | tr '\n' ' ')"
  echo "bgit $cmd: rc $rc, $([ "$before" = "$after" ] && echo nothing changed || echo CHANGED), key tracked: $(git ls-files | grep -c key) | $(printf %s "$out" | head -1 | sed "s,$T/,,g" | cut -c1-140)"
done
echo "-- a .gitignore that is a link, a folder or empty stays as it was"
new; rm d/.gitignore; ln -s ../f d/.gitignore; "$B" status --short | tr '\n' ' '; echo " rc $?"
new; rm d/.gitignore; mkdir d/.gitignore; "$B" status --short | tr '\n' ' '; echo " rc $?"
new; : > d/.gitignore; "$B" status --short | tr '\n' ' '; echo " rc $?"
