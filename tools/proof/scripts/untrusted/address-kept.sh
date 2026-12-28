#!/bin/bash
. "$(dirname "$0")/lib.sh"
mkdir "$T/w"
for name in 'a#b' 'a;b' 'a b' ' lead' 'trail ' 'q"x' 'a\b'; do
    fresh "$T/w/$name"
    for c in git "$BGIT"; do
        n=$(basename "$c"); rm -rf "$T/got"
        rc=0; limited 30 "$c" clone -q "$T/w/$name" "$T/got" > "$T/out" 2>&1 || rc=$?
        got=$(git -C "$T/got" config remote.origin.url 2>/dev/null || true)
        if [ $rc != 0 ] && [ ! -s "$T/out" ] || [ $rc != 0 ] && [ "$name" = 'a b' ]; then fail "$n '$name': exit $rc $(head -1 "$T/out")"
        elif [ $rc != 0 ]; then echo "refused: $n '$name' (exit $rc) $(head -1 "$T/out")"
        elif [ "$got" = "$T/w/$name" ]; then ok "$n '$name' kept"
        else fail "$n '$name' was written down as '${got#$T/w/}'"; fi
    done
done
done_
