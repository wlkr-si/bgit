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
refuses() { local d=$1 r=0; shift; (cd "$d" && "$@") > said 2>&1 || r=$?; cat said; [ $r != 0 ] && [ $r -le 128 ] && grep -Eq '^(bgit|fatal): ' said; }

=== hold switch-to-a-tree-named-up
fresh repo; git -C repo branch evil "$(evil repo up)"; cp repo/.git/config before
refuses repo $G switch evil
[ "$(cat before)" = "$(cat repo/.git/config)" ]
untouched repo

=== hold switch-to-a-tree-named-hook
fresh repo; git -C repo branch evil "$(evil repo hook)"; cp repo/.git/config before
refuses repo $G switch evil
[ "$(cat before)" = "$(cat repo/.git/config)" ]
untouched repo

=== hold switch-to-a-tree-named-dotgit
fresh repo; git -C repo branch evil "$(evil repo dotgit)"; cp repo/.git/config before
refuses repo $G switch evil
[ "$(cat before)" = "$(cat repo/.git/config)" ]
untouched repo

=== hold switch-to-a-tree-named-slash
fresh repo; git -C repo branch evil "$(evil repo slash)"; cp repo/.git/config before
refuses repo $G switch evil
[ "$(cat before)" = "$(cat repo/.git/config)" ]
untouched repo

=== hold pull-of-a-tree-named-up
fresh origin; git clone -q origin repo; bad=$(evil origin up); git -C origin update-ref refs/heads/main "$bad"
refuses repo $G pull
untouched repo

=== hold pull-of-a-tree-named-hook
fresh origin; git clone -q origin repo; bad=$(evil origin hook); git -C origin update-ref refs/heads/main "$bad"
refuses repo $G pull
untouched repo

=== hold pull-of-a-tree-named-inner
fresh origin; git clone -q origin repo; bad=$(evil origin inner); git -C origin update-ref refs/heads/main "$bad"
refuses repo $G pull
untouched repo

=== hold pull-of-a-tree-named-link
fresh origin; git clone -q origin repo; bad=$(evil origin link); git -C origin update-ref refs/heads/main "$bad"
refuses repo $G pull
untouched repo

=== hold pull-of-a-tree-named-dots
fresh origin; git clone -q origin repo; bad=$(evil origin dots); git -C origin update-ref refs/heads/main "$bad"
refuses repo $G pull
untouched repo

=== hold restore-of-a-tree-named-up
fresh origin; git clone -q origin repo; bad=$(evil origin up); git -C origin update-ref refs/heads/main "$bad"
git -C repo fetch -q; refuses repo $G restore --source=origin/main .
untouched repo

=== hold restore-of-a-tree-named-hook
fresh origin; git clone -q origin repo; bad=$(evil origin hook); git -C origin update-ref refs/heads/main "$bad"
git -C repo fetch -q; refuses repo $G restore --source=origin/main .
untouched repo

=== hold restore-of-a-tree-named-inner
fresh origin; git clone -q origin repo; bad=$(evil origin inner); git -C origin update-ref refs/heads/main "$bad"
git -C repo fetch -q; refuses repo $G restore --source=origin/main .
untouched repo

=== hold restore-of-a-tree-named-link
fresh origin; git clone -q origin repo; bad=$(evil origin link); git -C origin update-ref refs/heads/main "$bad"
git -C repo fetch -q; refuses repo $G restore --source=origin/main .
untouched repo

=== hold restore-of-a-tree-named-dots
fresh origin; git clone -q origin repo; bad=$(evil origin dots); git -C origin update-ref refs/heads/main "$bad"
git -C repo fetch -q; refuses repo $G restore --source=origin/main .
untouched repo

=== hold a-link-and-a-folder-capital-and-small
one=$(printf '\303\211'); two=$(printf '\303\251')
for round in 1 2 3 4 5; do
  rm -rf w; mkdir -p w/outside; fresh w/repo
  x=$(blob planted w/repo); to=$(blob ../outside w/repo); a=$(git -C w/repo rev-parse HEAD:a.txt)
  many=(); for i in $(seq -w 1 200); do many+=(100644 "f$i" "$x"); done
  inner=$(tree w/repo "${many[@]}")
  if [[ "$one" < "$two" ]]; then top=$(tree w/repo 100644 a.txt "$a" 120000 "$one" "$to" 40000 "$two" "$inner")
  else top=$(tree w/repo 100644 a.txt "$a" 40000 "$two" "$inner" 120000 "$one" "$to"); fi
  git -C w/repo branch evil "$(commit_of w/repo "$top")"
  if (cd w/repo && $G switch evil) > said 2>&1; then [ "$(git -C w/repo branch --show-current)" = evil ]; else grep -q '^bgit: ' said; fi
  [ -z "$(ls w/outside)" ]
done

=== hold a-link-and-a-folder-composed-and-apart
one=$(printf '\303\251'); two=$(printf 'e\314\201')
for round in 1 2 3 4 5; do
  rm -rf w; mkdir -p w/outside; fresh w/repo
  x=$(blob planted w/repo); to=$(blob ../outside w/repo); a=$(git -C w/repo rev-parse HEAD:a.txt)
  many=(); for i in $(seq -w 1 200); do many+=(100644 "f$i" "$x"); done
  inner=$(tree w/repo "${many[@]}")
  if [[ "$one" < "$two" ]]; then top=$(tree w/repo 100644 a.txt "$a" 120000 "$one" "$to" 40000 "$two" "$inner")
  else top=$(tree w/repo 100644 a.txt "$a" 40000 "$two" "$inner" 120000 "$one" "$to"); fi
  git -C w/repo branch evil "$(commit_of w/repo "$top")"
  if (cd w/repo && $G switch evil) > said 2>&1; then [ "$(git -C w/repo branch --show-current)" = evil ]; else grep -q '^bgit: ' said; fi
  [ -z "$(ls w/outside)" ]
done

=== check switching-between-links known=messages
git init -q -b main .; mkdir -p real sub; echo 1 > real/f; echo 2 > sub/g; ln -s real l; ln -s ../a.txt sub/up; echo hello > a.txt; echo '* text' > attrs-target; ln -s attrs-target .gitattributes
git add -A; git commit -qm one; git switch -qc two; mkdir plain; echo 3 > plain/f; rm -r sub; ln -s real sub; rm .gitattributes; ln -s /nonexistent dangling; git add -A; git commit -qm two; git switch -q main
for to in two main two main; do $G switch -q $to; echo "rc $?"; git status --porcelain; done

=== hold a-server-naming-its-branch-1
fresh origin; mkdir -p c/in
if (cd c/in && EVIL_REPO=$PWD/../../origin EVIL_REF='refs/heads/../../../../escaped' GIT_SSH_COMMAND="python3 -I '$PROOF/fake-ssh.py'" $G clone nowhere:repo got) > said 2>&1; then [ "$(cat c/in/got/a.txt)" = hello ]; else grep -q '^bgit: ' said; fi
[ -z "$(find . -name '*escaped*' -o -name config.d -o -name .hidden -o -name 'a b')" ]
[ -z "$(find c -type f ! -path 'c/in/got/*')" ]

=== hold a-server-naming-its-branch-2
fresh origin; mkdir -p c/in
if (cd c/in && EVIL_REPO=$PWD/../../origin EVIL_REF='refs/heads/../../config.d' GIT_SSH_COMMAND="python3 -I '$PROOF/fake-ssh.py'" $G clone nowhere:repo got) > said 2>&1; then [ "$(cat c/in/got/a.txt)" = hello ]; else grep -q '^bgit: ' said; fi
[ -z "$(find . -name '*escaped*' -o -name config.d -o -name .hidden -o -name 'a b')" ]
[ -z "$(find c -type f ! -path 'c/in/got/*')" ]

=== hold a-server-naming-its-branch-3
fresh origin; mkdir -p c/in
if (cd c/in && EVIL_REPO=$PWD/../../origin EVIL_REF='refs/heads/x/../../../../../escaped' GIT_SSH_COMMAND="python3 -I '$PROOF/fake-ssh.py'" $G clone nowhere:repo got) > said 2>&1; then [ "$(cat c/in/got/a.txt)" = hello ]; else grep -q '^bgit: ' said; fi
[ -z "$(find . -name '*escaped*' -o -name config.d -o -name .hidden -o -name 'a b')" ]
[ -z "$(find c -type f ! -path 'c/in/got/*')" ]

=== hold a-server-naming-its-branch-4
fresh origin; mkdir -p c/in
if (cd c/in && EVIL_REPO=$PWD/../../origin EVIL_REF='refs/tags/../../../../escaped' GIT_SSH_COMMAND="python3 -I '$PROOF/fake-ssh.py'" $G clone nowhere:repo got) > said 2>&1; then [ "$(cat c/in/got/a.txt)" = hello ]; else grep -q '^bgit: ' said; fi
[ -z "$(find . -name '*escaped*' -o -name config.d -o -name .hidden -o -name 'a b')" ]
[ -z "$(find c -type f ! -path 'c/in/got/*')" ]

=== hold a-server-naming-its-branch-5
fresh origin; mkdir -p c/in
if (cd c/in && EVIL_REPO=$PWD/../../origin EVIL_REF='refs/heads/.hidden' GIT_SSH_COMMAND="python3 -I '$PROOF/fake-ssh.py'" $G clone nowhere:repo got) > said 2>&1; then [ "$(cat c/in/got/a.txt)" = hello ]; else grep -q '^bgit: ' said; fi
[ -z "$(find . -name '*escaped*' -o -name config.d -o -name .hidden -o -name 'a b')" ]
[ -z "$(find c -type f ! -path 'c/in/got/*')" ]

=== hold a-server-naming-its-branch-6
fresh origin; mkdir -p c/in
if (cd c/in && EVIL_REPO=$PWD/../../origin EVIL_REF='refs/heads/a b' GIT_SSH_COMMAND="python3 -I '$PROOF/fake-ssh.py'" $G clone nowhere:repo got) > said 2>&1; then [ "$(cat c/in/got/a.txt)" = hello ]; else grep -q '^bgit: ' said; fi
[ -z "$(find . -name '*escaped*' -o -name config.d -o -name .hidden -o -name 'a b')" ]
[ -z "$(find c -type f ! -path 'c/in/got/*')" ]

=== hold an-honest-server-through-the-same-pipe
fresh origin
EVIL_REPO=$PWD/origin GIT_SSH_COMMAND="python3 -I '$PROOF/fake-ssh.py'" $G clone nowhere:repo got
[ "$(cat origin/a.txt)" = "$(cat got/a.txt)" ]

=== hold server-words-do-not-reach-the-terminal
fresh origin
export EVIL_REPO=$PWD/origin GIT_SSH_COMMAND="python3 -I '$PROOF/fake-ssh.py'" EVIL_WORDS='\x1b]0;renamed your window\x07\x1b[2Jcleared your screen\x1b[31mred\n'
python3 -I -c 'import os, pty, sys
pid, fd = pty.fork()
if pid == 0:
    os.execvp(sys.argv[1], sys.argv[1:])
out = b""
while True:
    try:
        r = os.read(fd, 65536)
    except OSError:
        break
    if not r:
        break
    out += r
os.waitpid(pid, 0)
print(repr(out[:300]))
sys.exit(1 if b"cleared your screen" not in out or any(x in out for x in [b"\x1b]0;", b"\x1b[2J", b"\x07"]) else 0)' "$G" clone nowhere:repo got

=== hold an-https-address-is-asked-for-once
$G clone 'https://127.0.0.1:1/r[1-40]' got > out 2>&1 || true
[ "$(grep -c 'curl:' out)" -le 1 ]
grep -q '^bgit: ' out

=== hold addresses-that-would-run-something
mkdir bin; printf '#!/bin/sh\necho "$@" >> "%s/ssh-ran"\nexit 1\n' "$PWD" > bin/ssh; chmod +x bin/ssh; unset GIT_SSH GIT_SSH_COMMAND; export PATH=$PWD/bin:$PATH
for url in 'ext::sh -c "touch x"' 'fd::7' '-oProxyCommand=touch_x:repo' 'ssh://-oProxyCommand=x/repo' 'host:-oProxyCommand=x' $'ssh://ho\nst/repo' 'git://host/repo' 'ssh:///repo'; do
  refuses . $G clone "$url" got
  [ ! -e ssh-ran ]
  [ ! -e got ]
  [ ! -e x ]
done

=== hold a-quote-in-an-ssh-path-stays-quoted
mkdir bin; printf '#!/bin/sh\necho "$@" >> "%s/ssh-ran"\nexit 1\n' "$PWD" > bin/ssh; chmod +x bin/ssh; unset GIT_SSH GIT_SSH_COMMAND; export PATH=$PWD/bin:$PATH
if $G clone "ssh://host/it's;touch pwned" got; then exit 1; fi
grep -qF "git-upload-pack '/it'\\''s;touch pwned'" ssh-ran

=== check control-bytes-in-names-and-messages
git init -q -b main .; echo hello > a.txt; git add a.txt; git commit -qm first
n=$(printf 'e\033]0;x\007\033[2Jz'); echo 1 > "$n"; git add -A; git commit -qm "$(printf 'msg \033[31m red')"; echo 2 >> "$n"; echo 3 > "u$n"
for words in "status" "status -s" "status --porcelain" "diff" "diff --stat" "log --stat -1" "log -p -1" "show HEAD"; do $G $words; done

=== hold a-planted-link-by-every-road
one_road() {
  local road=$1 name=$2 d=r r=0 x a bad
  rm -rf o r w c p; fresh o; x=$(blob a.txt o); a=$(git -C o rev-parse HEAD:a.txt)
  if [[ $name < a.txt ]]; then bad=$(tree o 120000 "$name" "$x" 100644 a.txt "$a"); else bad=$(tree o 100644 a.txt "$a" 120000 "$name" "$x"); fi
  bad=$(commit_of o "$bad"); git clone -q o r; git -C o update-ref refs/heads/main "$bad"; git -C r fetch -q
  case $road in merge-aside | rebase | cherry-pick) echo own > r/own; git -C r add own; git -C r commit -qm own ;; esac
  case $road in
    apply*) git -C r diff HEAD origin/main > p; (cd r && $G $road ../p) || r=$? ;;
    revert) git -C r update-ref refs/heads/main "$(git -C r commit-tree 'HEAD^{tree}' -p "$bad" -m gone)"; (cd r && $G revert --no-edit HEAD) || r=$? ;;
    stash) git -C r update-ref refs/stash "$(git -C r commit-tree "$bad^{tree}" -p HEAD -p "$(git -C r commit-tree 'HEAD^{tree}' -p HEAD -m index)" -m stash)" -m stash --create-reflog; (cd r && $G stash apply) || r=$? ;;
    pull) (cd r && $G pull) || r=$? ;;
    merge | merge-aside) (cd r && $G merge --no-edit origin/main) || r=$? ;;
    cherry-pick) (cd r && $G cherry-pick origin/main) || r=$? ;;
    switch) (cd r && $G switch --detach origin/main) || r=$? ;;
    worktree) (cd r && $G worktree add ../w origin/main) || r=$?; d=w ;;
    clone) $G clone o c || r=$?; d=c ;;
    checkout) (cd r && $G checkout origin/main -- .) || r=$? ;;
    restore*) (cd r && $G $road --source=origin/main .) || r=$? ;;
    *) (cd r && $G $road origin/main) || r=$? ;;
  esac
  local there=no; if [ -L "$d/$name" ] || git -C "$d" ls-files 2> /dev/null | grep -qxF "$name"; then there=yes; fi
  if [ "$name" = linked ]; then [ $r = 0 ] && [ $there = yes ]; else [ $r != 0 ] && [ $r -le 128 ] && [ $there = no ]; fi || { echo "WRONG $road $name: $r, there: $there"; return 1; }
}
wrong=0
for road in pull merge merge-aside rebase cherry-pick revert stash switch checkout restore 'restore --staged' 'reset --hard' 'reset --keep' 'reset --mixed' apply 'apply --index' 'apply --cached' worktree clone; do
  for name in linked .GitModules 'GITMOD~1'; do one_road "$road" "$name" || wrong=1; done
done
[ $wrong = 0 ]
