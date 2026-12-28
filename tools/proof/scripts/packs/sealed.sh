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
bad=0
for cmd in "status --short" "add ." "commit -am x" "save -m x" "diff --stat"; do
  new; chmod 000 d/.gitignore
  before="$(git rev-parse HEAD) $(git ls-files | tr '\n' ' ')"
  out=$("$B" $cmd 2>&1); rc=$?
  after="$(git rev-parse HEAD) $(git ls-files | tr '\n' ' ')"
  echo "bgit $cmd: rc $rc, $([ "$before" = "$after" ] && echo nothing changed || echo CHANGED), key tracked: $(git ls-files | grep -c key) | $(printf %s "$out" | head -1 | sed "s,$T/,,g" | cut -c1-140)"
  tracked=$(git ls-files | grep -c key)
  case $cmd in status*|add*|save*) [ $rc != 0 ] && [ "$before" = "$after" ] && [[ $out == bgit:* ]] ;; *) [ $rc = 0 ] && [ "$tracked" = 0 ] ;; esac || { echo "FAIL bgit $cmd"; bad=1; }
done
echo "-- a .gitignore that is a link, a folder or empty stays as it was"
plain() { local said; said=$("$B" status --short 2>/dev/null); [ "$said" = "$(printf ' M f\n?? d/key')" ] || { echo "FAIL $1: $said"; bad=1; }; }
new; rm d/.gitignore; ln -s ../f d/.gitignore; plain "a link"
new; rm d/.gitignore; mkdir d/.gitignore; plain "a folder"
new; : > d/.gitignore; plain "an empty file"
exit $bad
