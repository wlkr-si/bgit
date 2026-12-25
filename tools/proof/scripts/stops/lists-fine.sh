#!/bin/bash
set -uo pipefail
B=$(realpath "$1"); T=$(mktemp -d "${BASE:-${TMPDIR:-/tmp}}/bgit-lf.XXXXXX"); T=$(realpath "$T"); trap 'chmod -R u+rwx "$T"; rm -rf "$T"' EXIT
export GIT_CONFIG_NOSYSTEM=1 GIT_CEILING_DIRECTORIES=$T GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid LC_ALL=C; unset GIT_CONFIG_GLOBAL XDG_CONFIG_HOME
for key in excludesFile attributesFile; do for how in none /dev/null empty nowhere dangling link-chain dotfiles xdg-empty home-unset folder fifo loop shut-link shut-folder; do for verb in "add -A" "commit -qam x" "switch -q other" "restore ." "save -m x"; do
  chmod -R u+rwx "$T/h" 2>/dev/null; rm -rf "$T/h"; mkdir -p "$T/h/.config/git" "$T/h/dots" "$T/h/r"; export HOME=$T/h; cd "$T/h/r"; git init -q -b main; echo a >a.txt; echo b >b.txt; git add .; git commit -qm one; git switch -qc other; echo o >a.txt; git commit -qam two; git switch -q main; case $verb in switch*) ;; *) echo edit >b.txt; echo new >new.txt;; esac
  name=ignore; [ $key = excludesFile ] || name=attributes; rule='secret'; [ $key = excludesFile ] || rule='*.txt text eol=lf'; def=$HOME/.config/git/$name; echo "$rule" >$HOME/dots/$name; pre=""
  case $how in /dev/null) git config core.$key /dev/null;; empty) git config core.$key "";; nowhere) git config core.$key /nowhere/x;; dangling) ln -s /nowhere/x $def;; link-chain) ln -s $HOME/dots/$name $HOME/dots/two; ln -s $HOME/dots/two $def;; dotfiles) ln -s ../../dots/$name $def;; xdg-empty) export XDG_CONFIG_HOME=;; home-unset) pre="env -u HOME";;
    folder) mkdir $def;; fifo) mkfifo $def;; loop) ln -s $name $def;; shut-link) ln -s $HOME/dots/$name $def; chmod 0 $HOME/dots/$name;; shut-folder) ln -s $HOME/dots/$name $def; chmod 0 $HOME/dots;; esac
  timeout 10 $pre "$B" $verb >"$T/said" 2>&1; rc=$?; unset XDG_CONFIG_HOME; case $how in folder|fifo|loop|shut*) want=refused;; *) want=fine;; esac
  case $verb in add*|save*) ;; *) [ $key = attributesFile ] || want=fine;; esac
  got=fine; [ $rc = 0 ] || got=refused; [ $got = $want ] && ok=$((${ok:-0} + 1)) || echo "FAIL $key $how / $verb: rc $rc, expected $want: $(head -1 "$T/said" | sed "s|$T||g" | cut -c1-150)"
done; done; done; echo "as expected: $ok"
