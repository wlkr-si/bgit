#!/bin/bash
. "$(dirname "$0")/lib.sh"
here=$(cd "$(dirname "$0")" && pwd)
S=$T/server; fresh "$S"
export GIT_SSH_COMMAND="python3 -I $here/fake-server.py" FAKE_REPO=$S
for c in git "$BGIT"; do git clone -q "$S" "$T/$(basename "$c")"; git -C "$T/$(basename "$c")" remote set-url origin h:x; done
mkdir "$S/deep"; echo one > "$S/deep/old.txt"; git -C "$S" add .; git -C "$S" commit -qm second
gone=$(git -C "$S" rev-parse HEAD:deep/old.txt)
echo two > "$S/deep/old.txt"; git -C "$S" commit -qam third
export FAKE_LEAVE_OUT=$gone
for c in git "$BGIT"; do
    n=$(basename "$c"); rc=0; mine "$T/$n"
    (cd "$T/$n" && limited 60 "$c" fetch) > "$T/out" 2>&1 || rc=$?
    at=$(git -C "$T/$n" rev-parse origin/main); want=$(git -C "$S" rev-parse HEAD)
    if [ "$at" = "$want" ]; then fail "$n fetch took a history with a piece missing (exit $rc); git fsck: $(git -C "$T/$n" fsck --full 2>&1 | grep missing | head -1)"
        rc=0; (unset FAKE_LEAVE_OUT; cd "$T/$n" && limited 60 "$c" fetch) > "$T/out" 2>&1 || rc=$?
        git -C "$T/$n" cat-file -e "$gone" 2>/dev/null && ok "$n: the next fetch from a sound server mended it" || fail "$n: the next fetch, from a sound server, did not mend it (exit $rc)"
        mine "$T/$n"
        rc=0; (cd "$T/$n" && limited 60 "$c" gc) > "$T/out" 2>&1 || rc=$?; echo "        then $n gc: exit $rc $(tail -1 "$T/out")"
    else ok "$n fetch refused (exit $rc): $(tail -1 "$T/out")"; fi
    rc=0; limited 60 "$c" clone -q h:x "$T/$n-clone" > "$T/out" 2>&1 || rc=$?
    [ -s "$T/out" ] || fail "$n clone said nothing"
    (unset FAKE_LEAVE_OUT; limited 60 "$c" clone -q h:x "$T/$n-sound") && [ "$(git -C "$T/$n-sound" rev-parse HEAD)" = "$want" ] || fail "$n: a clone from a sound server"
    [ $rc = 0 ] && fail "$n clone took a history with a piece missing" || ok "$n clone refused (exit $rc): $(tail -1 "$T/out")"
done
done_
