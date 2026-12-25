#!/bin/bash
export LC_ALL=C TZ=UTC
B=${B:-${1:?usage: $0 /path/to/bgit}}
B=$(cd "$(dirname "$B")" && pwd -P)/$(basename "$B")
export B
Z=$(mktemp -d "${TMPDIR:-/tmp}/bgit-refs.XXXXXX")
Z=$(cd "$Z" && pwd -P)
export Z HOME=$Z GIT_CEILING_DIRECTORIES=$Z GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
if env -u GIT_CEILING_DIRECTORIES -u GIT_DIR git -C "$Z" rev-parse -q --git-dir >/dev/null 2>&1; then echo "refusing to run: $Z is inside a Git repository; set TMPDIR to a folder that is in none" >&2; rm -rf "$Z"; exit 2; fi
export GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid
export GIT_AUTHOR_DATE="1700000000 +0000" GIT_COMMITTER_DATE="1700000000 +0000"
unset GIT_EDITOR GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_CONFIG_COUNT GIT_CONFIG_PARAMETERS
printf '#!/bin/sh\nwhile [ $# -gt 1 ]; do shift; done\nexec sh -c "$1"\n' > "$Z/ssh"
chmod +x "$Z/ssh"
export GIT_SSH_COMMAND="$Z/ssh"
FAILED=0
trap 'rc=$?; rm -rf "$Z"; [ $FAILED = 0 ] && [ $rc = 0 ] || exit 1' EXIT

seed() { git init -q -b main . && [ "$(git rev-parse --show-toplevel)" = "$(pwd -P)" ] || { echo "wrong repository at $(pwd)" >&2; exit 2; }; echo base > f; git add f; git commit -qm base; }
hook() { mkdir -p .git/hooks; printf '#!/bin/sh\n%s\n' "$2" > .git/hooks/$1; chmod +x .git/hooks/$1; }
export -f seed hook

state() {
  [ -d .git ] || return 0
  echo "--HEAD"; cat .git/HEAD 2>&1; git rev-parse -q --verify HEAD
  echo "--refs"; git for-each-ref --format='%(refname) %(objectname:short) %(symref)' 2>&1
  echo "--index"; git ls-files -s 2>&1
  echo "--status"; git status --porcelain 2>&1
  echo "--log"; git log -1 --format='%an <%ae> %ad | %cn %cd%n%B' --date=raw 2>&1
  echo "--reflog"; git reflog show --format='%h %gs' HEAD 2>&1
  for r in $(git for-each-ref --format='%(refname)' refs/heads refs/remotes 2>/dev/null); do echo "[$r]"; git reflog show --format='%h %gs' "$r" 2>&1; done
  echo "--config"; cat .git/config 2>&1
  echo "--left"; find .git -name '*.lock' -o -name '*_HEAD' -o -name 'MERGE_*' -o -name 'SQUASH_MSG' | grep -v 'FETCH_HEAD\|bgit.lock' | sort
  git fsck --full 2>&1 | grep -v '^dangling\|^notice\|^Checking\|^Verifying'
}

twin_run() {
  local name=$1 body=$2 w
  for w in g b; do
    mkdir -p "$Z/$name/$w/in"
    ( cd "$Z/$name/$w/in" || exit; if [ $w = g ]; then c=git; else c=$B; fi; export c
      eval "$body" >"$Z/$name/$w.out" 2>"$Z/$name/$w.err" </dev/null; echo $? >"$Z/$name/$w.rc"; state >"$Z/$name/$w.state" 2>&1 )
    for f in out err state; do sed -i.bak "s|$Z/$name/$w|TWIN|g" "$Z/$name/$w.$f"; done
  done
}

show() {
  local name=$1
  diff "$Z/$name/g.out" "$Z/$name/b.out" | head -${V:-10} | sed 's/^/   out /'
  diff "$Z/$name/g.state" "$Z/$name/b.state" | head -${V:-14} | sed 's/^/   st  /'
  echo "   git:  $(tail -3 "$Z/$name/g.err" | tr '\n' ' ')"
  echo "   bgit: $(tail -3 "$Z/$name/b.err" | tr '\n' ' ')"
}

same() {
  twin_run "$1" "$2"
  if cmp -s "$Z/$1/g.out" "$Z/$1/b.out" && cmp -s "$Z/$1/g.state" "$Z/$1/b.state"; then echo "ok    $1"; else echo "FAIL  $1"; FAILED=1; show "$1"; fi
}

refuses() {
  local name=$1 before=$2 cmd=$3 w=$Z/$1/b/in rc
  mkdir -p "$w"
  ( cd "$w" || exit; export c=$B; eval "$before" >/dev/null 2>&1 </dev/null; state >"$Z/$name/before" 2>&1
    eval "$cmd" >"$Z/$name/b.out" 2>"$Z/$name/b.err" </dev/null; echo $? >"$Z/$name/b.rc"; state >"$Z/$name/after" 2>&1 )
  rc=$(cat "$Z/$name/b.rc")
  if [ "$rc" != 0 ] && grep -q '^bgit: ' "$Z/$name/b.err" && cmp -s "$Z/$name/before" "$Z/$name/after"; then echo "ok    $name (refused, rc $rc: $(grep '^bgit: ' "$Z/$name/b.err" | head -1 | cut -c1-90))"
  else echo "FAIL  $name (wanted a refusal that changes nothing, rc $rc)"; FAILED=1; diff "$Z/$name/before" "$Z/$name/after" | head -${V:-10} | sed 's/^/   /'; tail -3 "$Z/$name/b.err" | sed 's/^/   /'; fi
}

check() {
  local name=$1 body=$2
  mkdir -p "$Z/$name/in"
  if ( cd "$Z/$name/in" || exit 1; export c=$B; set -o pipefail; eval "$body" ) >"$Z/$name/out" 2>&1 </dev/null; then echo "ok    $name"; else echo "FAIL  $name"; FAILED=1; tail -${V:-8} "$Z/$name/out" | sed 's/^/   /'; fi
}
