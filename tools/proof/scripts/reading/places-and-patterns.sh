#!/bin/bash
set -uo pipefail
[ $# -ge 1 ] || { echo "usage: places-and-patterns.sh BGIT FOLDER, FOLDER may hold public clones named express php-src perl5 jq redis" >&2; exit 2; }
b=$1; real=${2:-/nonexistent}; here=$(cd "$(dirname "$0")" && pwd); g=${GIT_BIN:-git}
. "$here/lib.sh"


echo "# a folder that is not there, after -C"
new here; at "1700000000 +0000"; echo a > a; save one; echo b >> a; echo n > n
two -C nope status --short; two -C nope log --oneline
"$g" -C nope add -A 2> /dev/null; echo "    git -C nope add -A: exit $?, staged: $("$g" diff --cached --name-only | tr '\n' ' ')"
"$b" -C nope add -A; y=$?; [ $y != 0 ] && [ -z "$("$g" diff --cached --name-only)" ] || echo "FAIL bgit -C nope add -A: exit $y, staged: $("$g" diff --cached --name-only | tr '\n' ' ')"
"$b" -C nope commit -q -m oops > /dev/null; y=$?; [ $y != 0 ] && [ "$("$g" rev-list --count HEAD)" = 1 ] || echo "FAIL bgit -C nope commit: exit $y, commits here now: $("$g" rev-list --count HEAD)"
two -C a log --oneline
echo "# two patterns"
new pat; for i in $(seq 1 400); do at "$((1700000000 + i * 60)) +0000"; mkdir -p d$((i % 7)); echo $i > d$((i % 7))/f$((i % 5)).$([ $((i % 3)) = 0 ] && echo js || { [ $((i % 3)) = 1 ] && echo md || echo txt; }); "$g" add -A; "$g" commit -q -m "c$i"; done
two log --oneline -- 'd1/*.js' '*.md'
echo "# patterns of text"
new text; n=0; for m in 'version 12' 'add dd' 'tab	here' 'fix' 'name néw' 'plain
' 'two

lines' 'dot. n t'; do n=$((n + 1)); at "$((1700000000 + n * 60)) +0000"; printf 'line %s\n' "$n" >> f; [ $n = 4 ] && printf '\n' >> f; [ $n = 6 ] && printf 'end \n' >> f; "$g" add -A; "$g" commit -q -m "$m"; done
for p in '\d' '\d\d' '^$' '\t' '\n' '[\d]' '(?i)FIX'; do two log --oneline "--grep=$p"; done
two log --oneline -E '--grep=(?i)FIX'; two log --oneline -E '--grep=[0-9]{2}'; two log --oneline -i --grep=NÉW; two log --oneline '-G^$'; two log --oneline '-G[ \t]+$'; two log --oneline '-G\d'
echo "# -G and files marked as not text"
new mark; printf '*.gen -diff\n*.bin binary\n' > .gitattributes; echo 'int a' > a.gen; echo 'int a' > a.bin; save one; echo 'int b' >> a.gen; save two; echo 'int b' >> a.bin; save three; two log --oneline -Gint; two diff --name-only -Gint HEAD~2
echo "# blame of a merge whose first parent has the same bytes with another mode"
new mode; at "1700000000 +0000"; seq 1 5 > f; save one; "$g" switch -q -c o; at "1700000100 +0000"; echo x >> f; save theirs; "$g" switch -q main; at "1700000200 +0000"; echo x >> f; chmod +x f; save ours; at "1700000300 +0000"; "$g" merge -q -s ours -m merge o; chmod -x f; "$g" add f; "$g" commit -q --amend -m merge; two blame -s f
echo "# settings"
cd "$t/text"; printf '[color]\n ui = always\n[color "grep"]\n selected = blue\n' > "$t/sel"; GIT_CONFIG_GLOBAL=$t/sel two log --grep=fix; printf '[diff]\n renames = copies\n' > "$t/cop"; GIT_CONFIG_GLOBAL=$t/cop two diff HEAD~1; GIT_CONFIG_GLOBAL=$t/cop two show
printf 'Neat Name <neat@example.com> <A@example.com >\n' > .mailmap; "$g" cat-file commit HEAD | sed 's/a@example.com/a@example.com /' > "$t/raw"; two log -1 --format=%aN%n%aE "$("$g" hash-object -t commit -w "$t/raw" --literally)"
two diff --stat 4b825dc642cb6eb9a060e54bf8d69288fbee4904 HEAD
echo "# pull with pull.rebase, nothing to bring, own commits"
new up; at "1700000000 +0000"; echo a > a; save one; "$g" clone -q "$t/up" "$t/p1"; cd "$t/p1"; "$g" config pull.rebase true; echo b > b; save two; cp -R "$t/p1" "$t/p2"; "$g" pull > "$t/g" 2>&1; x=$?; cd "$t/p2"; "$b" pull > "$t/b" 2> "$t/be"; y=$?; label="pull"; judge
many() { local w i x bad=0; w=$("$g" rev-list --count HEAD -- "$@"); for i in $(seq 1 25); do x=$("$b" rev-list --count HEAD -- "$@"); [ "$x" = "$w" ] || { bad=$((bad+1)); last=$x; }; done; label="rev-list --count HEAD -- $*, 25 times: git $w, bgit wrong $bad times${last:+, for example $last}"; last=; if [ $bad = 0 ]; then same=$((same+1)); echo "same     $label"; else wrong=$((wrong+1)); echo "DIFFERS  $label"; fi; }
echo "# the public repositories"
[ -d "$real/express" ] && cd "$real/express" && { many '*.ejs' '*.md'; many '*.js' '*.json'; many '*.js'; }
[ -d "$real/redis" ] && cd "$real/redis" && { many '*.c' '*.h'; two log --oneline -E '--grep=#\d{4}'; two log --oneline -100 '-G^\s*$'; }
[ -d "$real/jq" ] && cd "$real/jq" && { two log --oneline '--grep=^$'; two log --oneline -i --author=JOSÉ; }
[ -d "$real/php-src" ] && cd "$real/php-src" && { two blame Zend/zend_build.h; two blame ext/standard/tests/serialize/bug31442.phpt; }
[ -d "$real/perl5" ] && cd "$real/perl5" && two log --format=%aN --author=Dintelmann
echo "$same same, $refused refused, $wrong differ"
[ -d "$real" ] || [ $refused -le 9 ] || echo "FAIL $refused refused where 9 are known"
