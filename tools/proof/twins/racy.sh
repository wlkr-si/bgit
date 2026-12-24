=== setup
export LC_ALL=C GIT_AUTHOR_NAME=a GIT_AUTHOR_EMAIL=a@example.invalid GIT_COMMITTER_NAME=a GIT_COMMITTER_EMAIL=a@example.invalid
fresh() { git init -q -b main "$1"; echo hello > "$1/a.txt"; git -C "$1" add a.txt; git -C "$1" commit -q -m first; }
blob() { printf '%s' "$1" | git -C "$2" hash-object -w --stdin; }
tree() {
  local repo=$1; shift
  python3 -I -c 'import binascii, sys
a = sys.argv[1:]
sys.stdout.buffer.write(b"".join(a[i].encode() + b" " + a[i + 1].encode("utf-8", "surrogateescape") + b"\0" + binascii.unhexlify(a[i + 2]) for i in range(0, len(a), 3)))' "$@" | git -C "$repo" hash-object -t tree --literally -w --stdin
}
commit_of() { git -C "$1" commit-tree "$2" -p HEAD -m x; }
evil() {
  local R=$1 case=$2 x h a
  x=$(blob planted "$R"); h=$(blob "$(printf '#!/bin/sh\ntouch "%s/ran"' "$PWD")" "$R"); a=$(git -C "$R" rev-parse HEAD:a.txt)
  case $case in
    up)     commit_of "$R" "$(tree "$R" 40000 .. "$(tree "$R" 100644 escaped "$x")" 100644 a.txt "$a")" ;;
    hook)   commit_of "$R" "$(tree "$R" 40000 .git "$(tree "$R" 40000 hooks "$(tree "$R" 100755 post-checkout "$h")")" 100644 a.txt "$a")" ;;
    dotgit) commit_of "$R" "$(tree "$R" 40000 .GIT "$(tree "$R" 100644 config "$x")" 100644 a.txt "$a")" ;;
    slash)  commit_of "$R" "$(tree "$R" 100644 ../../escaped "$x" 100644 a.txt "$a")" ;;
    inner)  commit_of "$R" "$(tree "$R" 100644 a.txt "$a" 100644 sub/x "$x")" ;;
    link)   commit_of "$R" "$(tree "$R" 120000 .GitModules "$x" 100644 a.txt "$a")" ;;
    dots)   commit_of "$R" "$(tree "$R" 40000 '.git . ' "$(tree "$R" 100644 x "$x")" 100644 a.txt "$a")" ;;
  esac
}
untouched() {
  local R=$1
  [ ! -e "$R/.git/hooks/post-checkout" ] && [ ! -e ran ] && [ ! -e escaped ] && [ ! -e ../escaped ] && [ ! -e ../../escaped ] && [ ! -e "$R/.GitModules" ] &&
  [ -z "$(cd "$R" && git status --porcelain --untracked-files=all)" ]
}
racy() {
  for i in $(seq 1 80); do
    rm -rf racy; mkdir racy
    (cd racy && git init -q -b main . && printf 'aaaa\n' > f && git add f && git commit -qm a && git branch o && echo n > n && git add n && git commit -qm n
      $G switch -q o && printf 'bbbb\n' > f && sleep 0.02 && eval "$1") >/dev/null 2>&1 || true
    [ "$(cat racy/f)" = bbbb ]
    [ "$(git -C racy status --porcelain f)" = " M f" ]
  done
}

=== hold an-edit-within-one-tick-after-add slow linux seconds=600
racy 'echo x > g; $G add g'

=== hold an-edit-within-one-tick-after-commit slow linux seconds=600
racy 'echo x > g; git add g; $G commit -qm g'

=== hold an-edit-within-one-tick-after-commit-a slow linux seconds=600
racy 'echo x > n; git add n; $G commit -qm g; $G add f -n'
