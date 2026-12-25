=== setup
export LC_ALL=C TZ=UTC GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid
export GIT_AUTHOR_DATE='1600000000 +0000' GIT_COMMITTER_DATE='1600000000 +0000'
unset GIT_EDITOR GIT_CONFIG_COUNT XDG_CONFIG_HOME
export HOME=$(dirname "$PWD")/home; mkdir -p "$HOME"
block() { local i; for i in 1 2 3 4; do echo "$1 line number $i of a block long enough to count"; done; }
ctx() { local i; for i in $(seq "$1" "$2"); do echo "context line $i stays where it is"; done; }
same() { local i; for i in $(seq 1 "$1"); do echo "$2"; done; }
story() {
git init -q -b main .
{ block alpha; ctx 1 8; block bravo; ctx 9 16; block charlie; printf 'q1\nq2\n'; ctx 17 24; same 30 '}'; echo; echo; } > f
{ ctx 30 36; block delta; ctx 37 40; printf 'tail without a newline, long enough'; } > g
{ printf 'if (x) {\n\tfirst_statement_in_block();\n\tsecond_statement_in_block();\n\n\tthird_statement_in_block();\n}\n'; ctx 50 60; } > h
{ block echo | sed 's/$/\r/'; ctx 61 68 | sed 's/$/\r/'; } > crlf
git add -A; git commit -qm first
{ ctx 1 8; block charlie; block bravo; ctx 9 16; ctx 17 24; block alpha; printf 'q1\nq2\n'; same 3 '}'; } > f
{ block delta; printf 'tail without a newline, long enough\n'; ctx 30 36; same 30 '}'; echo; block alpha; ctx 37 40; } > g
{ ctx 50 60; printf 'while (y) {\n    if (x) {\n    \tfirst_statement_in_block();\n    \tsecond_statement_in_block();\n\n    \tthird_statement_in_block();\n    }\n}\n'; } > h
{ ctx 61 68; block echo; } > crlf
git add -A; git commit -qm second
{ ctx 1 8; block bravo | sed 's/ /  /g'; block charlie | sed 's/$/  /'; ctx 9 24; block alpha | sed 's/^/\t/'; } > f
git mv g g2; { block charlie; cat g2; block bravo | tr -d ' '; } > i; cat i > g2; rm i
git add -A; git commit -qm third
{ ctx 1 8; block alpha; ctx 9 24; } > f
}
all() { for a in "$@"; do echo "== $a"; eval "\"\$G\" $a"; [ $? = 0 ] && echo rc=0 || echo rc=bad; done 2>/dev/null; }
export -f block ctx same story all

=== check moved-modes
story
for m in plain blocks zebra default dimmed-zebra dimmed_zebra no; do all "log -p --color=always --color-moved=$m" "diff --color=always --color-moved=$m HEAD~2 HEAD" "show --color=always --color-moved=$m HEAD~1" "diff --color=always --color-moved=$m"; done

=== check moved-spaces
story
for w in no ignore-space-at-eol ignore-space-change ignore-all-space allow-indentation-change 'ignore-space-change,ignore-space-at-eol' 'ignore-all-space,no' 'allow-indentation-change,no'; do
all "log -p --color=always --color-moved=zebra --color-moved-ws=$w" "diff --color=always --color-moved=dimmed-zebra --color-moved-ws=$w HEAD~3" "diff --color=always --color-moved=plain --color-moved-ws $w HEAD~2 HEAD~1"
done

=== check moved-settings
story
for v in true yes 1 zebra plain blocks dimmed-zebra false no 0 '' ; do all "-c diff.colorMoved=$v diff --color=always HEAD~2 HEAD"; done
all '-c diff.colorMoved diff --color=always HEAD~2' '-c diff.colorMoved=plain diff --color=always --color-moved HEAD~2' '-c diff.colorMoved=blocks diff --color=always --color-moved=plain --color-moved HEAD~2' '-c diff.colorMoved=no diff --color=always --color-moved HEAD~2' 'diff --color=always --color-moved=dimmed-zebra --color-moved HEAD~2' 'diff --color=always --color-moved=no --color-moved HEAD~2' '-c diff.colorMoved=zebra diff --color=always --no-color-moved HEAD~2' '-c diff.colorMoved=zebra -c diff.colorMovedWS=allow-indentation-change log -p --color=always' '-c diff.colorMovedWS=ignore-all-space diff --color=always --color-moved --no-color-moved-ws HEAD~2' '-c diff.colorMoved=zebra diff --color=never HEAD~2' '-c diff.colorMoved=zebra log -p --color=always --stat' '-c diff.colorMoved=zebra log --color=always --name-status' '-c diff.colorMoved=zebra status -s' '-c diff.colorMoved=zebra diff HEAD~2'

=== check moved-colours
story
printf '[color "diff"]\n oldMoved = red reverse\n newMoved = green ul\n oldMovedAlternative = #102030\n newMovedAlternative = 208\n oldMovedDimmed = blue\n newMovedDimmed = ""\n oldMovedAlternativeDimmed = normal\n newMovedAlternativeDimmed = magenta bold\n new = cyan\n whitespace = yellow reverse\n' >> .git/config
for m in plain zebra dimmed-zebra; do all "log -p --color=always --color-moved=$m" "diff --color=always --color-moved=$m HEAD~2"; done

=== check moved-rules
story
printf 'h whitespace=tabwidth=4\nf -whitespace\ng2 whitespace\n' > .git/info/attributes
for t in tabwidth=2 cr-at-eol,tabwidth=4 tab-in-indent; do all "-c core.whitespace=$t log -p --color=always --color-moved=zebra --color-moved-ws=allow-indentation-change" "-c core.whitespace=$t -c diff.suppressBlankEmpty=true diff --color=always --color-moved=dimmed-zebra HEAD~3"; done
all 'log -p -U0 --color=always --color-moved=zebra' 'log -p -U1 --color=always --color-moved=blocks' 'diff --color=always --color-moved=zebra HEAD~3 -- f g2 g'

=== check moved-merge
story
git checkout -qf main; git switch -qc side HEAD~1; { block foxtrot; cat f; } > f.new; mv f.new f; git commit -qam side; git switch -q main; git merge -q --no-commit side >/dev/null 2>&1; { cat f | grep -v '^[<=>]'; block foxtrot; } > f.new; mv f.new f; git commit -qam merged
all 'show --color=always --color-moved' 'show --color=always --color-moved --first-parent' 'log -p --cc --color=always --color-moved -3' 'log -p -m --first-parent --color=always --color-moved -3'

=== check blank-at-end-with-return
git init -q -b main .; printf 'a\n' > f; git add f; git commit -qm a; printf 'a\n\r\n \r\n\r\r\n' > f
all 'diff --color=always' '-c core.whitespace=cr-at-eol diff --color=always' 'diff --color=always --color-moved'

=== refuse moved-bad-value
story; git config diff.colorMoved sideways
--- then
$G log -p --color=always

=== refuse moved-bad-space
story; git config diff.colorMovedWS allow-indentation-change,ignore-all-space
--- then
$G diff

=== refuse moved-bad-flag
story
--- then
$G diff --color=always --color-moved=Zebra
