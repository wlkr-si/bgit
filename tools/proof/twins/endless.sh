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
ends() { local r=0; "$@" > ../said 2>&1 || r=$?; cat ../said; [ $r -lt 128 ] && [ -s ../said ]; }
long=$(printf 'a%.0s' $(seq 200)); stars=$(printf '*a%.0s' $(seq 12))

=== hold a-config-that-includes-itself seconds=30
fresh r; for i in $(seq 40); do printf '[include]\n\tpath = config.extra\n'; done > r/.git/config.extra; printf '[include]\n\tpath = config.extra\n' >> r/.git/config; cd r; ends $G status

=== hold attributes-linked-to-dev-zero seconds=30
fresh r; ln -s /dev/zero r/.gitattributes; git -C r add .gitattributes; git -C r commit -qm link; echo more >> r/a.txt; cd r; ends $G status; ends $G diff

=== hold ignore-file-linked-to-dev-zero seconds=30
fresh r; ln -s /dev/zero r/.gitignore; git -C r add .gitignore; git -C r commit -qm link; touch r/new; cd r; ends $G status

=== hold cloning-attributes-linked-to-dev-zero seconds=30
fresh origin; ln -s /dev/zero origin/.gitattributes; git -C origin add .gitattributes; git -C origin commit -qm link; ends $G clone origin got

=== hold an-ignore-pattern-with-many-stars seconds=30
fresh r; printf '%sb\n' "$stars" > r/.gitignore; touch "r/$long"; cd r; ends $G status

=== hold an-attribute-pattern-with-many-stars seconds=30
fresh r; printf '%sb -diff\n' "$stars" > r/.gitattributes; echo 1 > "r/$long"; git -C r add -A; git -C r commit -qm s; echo 2 >> "r/$long"; cd r; ends $G diff

=== hold an-include-pattern-with-many-stars seconds=30
fresh r; printf '[includeIf "gitdir:%sb"]\n\tpath = none\n' "$stars" >> r/.git/config; cd r; ends $G status
