#!/bin/bash
. "$(dirname "$0")/lib.sh"
for case in oneline latin1 continued; do
    for c in git "$BGIT"; do
        n=$(basename "$c"); R=$T/$case-$n; fresh "$R"
        printf '#!/bin/sh\ntouch "%s/hook-%s-%s"\n' "$T" "$case" "$n" > "$R/.git/hooks/pre-commit"; chmod +x "$R/.git/hooks/pre-commit"
        mkdir "$R/.git/none"; before=$(git -C "$R" rev-parse HEAD)
        case $case in
        oneline)   printf '[core] hooksPath = .git/none\n' >> "$R/.git/config" ;;
        latin1)    printf '[core]\n\thooksPath = .git/none\n[user]\n\tname = Jos\351\n' >> "$R/.git/config" ;;
        continued) printf '[core]\n\thooksPath = .git/\\\nnone\n' >> "$R/.git/config" ;;
        esac
        mine "$R"
        rc=0; (cd "$R" && limited 30 "$c" commit -q --allow-empty -m x) > "$T/out" 2>&1 || rc=$?
        [ -e "$T/hook-$case-$n" ] && fail "$n: $case: ran a hook the settings turn off (exit $rc)" || { [ $rc != 0 ] || [ "$(git -C "$R" rev-parse HEAD~)" = "$before" ]; } && { [ $rc = 0 ] || [ -s "$T/out" ]; } &&  ok "$n: $case: exit $rc $(head -1 "$T/out")" || fail "$n: $case: neither a commit nor a word (exit $rc)"
    done
done
done_
