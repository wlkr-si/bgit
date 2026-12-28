#!/bin/bash
. "$(dirname "$0")/lib.sh"
for c in git "$BGIT"; do
    n=$(basename "$c"); R=$T/$n; fresh "$R"; mkdir "$R/tools"
    printf '#!/bin/sh\ntouch "%s/ran-%s"\nexit 1\n' "$T" "$n" > "$R/tools/check"; chmod +x "$R/tools/check"
    ln -s ../../tools/check "$R/.git/hooks/pre-commit"
    mine "$R"
    rc=0; (cd "$R" && limited 30 "$c" commit -q --allow-empty -m x) > "$T/out" 2>&1 || rc=$?
    [ $rc = 0 ] || [ ! -e "$T/ran-$n" ] && fail "$n: a pre-commit hook that is a link was skipped" || ok "$n: the linked hook ran and stopped the commit (exit $rc)"
done
done_
