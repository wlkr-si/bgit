#!/bin/bash
. "$(dirname "$0")/lib.sh"
echo "secret $RANDOM" > "$T/secret"
R=$T/theirs; fresh "$R"
mkdir -p "$R/.git/objects/aa"; ln -s "$T/secret" "$R/.git/objects/aa/00000000000000000000000000000000000000"
for c in git "$BGIT"; do
    n=$(basename "$c"); rc=0; limited 30 "$c" clone -q "$R" "$T/$n-got" > "$T/out" 2>&1 || rc=$?
    f=$T/$n-got/.git/objects/aa/00000000000000000000000000000000000000
    if [ -e "$f" ] || [ -L "$f" ]; then fail "$n copied a link planted in the other repository (exit $rc): $(ls -l "$f" | cut -c1-10) reads '$(cat "$f")'"; elif [ $rc != 0 ] && [ ! -s "$T/out" ]; then fail "$n: exit $rc without a word"; else ok "$n: exit $rc $(head -1 "$T/out")"; fi
    rm -rf "$T/$n-good"; fresh "$T/$n-src"; limited 30 "$c" clone -q "$T/$n-src" "$T/$n-good" && [ "$(cat "$T/$n-good/a.txt")" = hello ] || fail "$n: a clone of an ordinary folder"
done
done_
