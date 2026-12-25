#!/bin/bash
. "$(dirname "$0")/../untrusted/lib.sh"
fake=$(cd "$(dirname "$0")/../untrusted" && pwd)/fake-server.py
S=$T/server; fresh "$S"
mkdir -p "$S/deep/er"; echo one > "$S/deep/er/old.txt"; git -C "$S" add .; git -C "$S" commit -qm second
echo two > "$S/deep/er/old.txt"; git -C "$S" commit -qam third
git -C "$S" tag -a -m t note HEAD~1
git -C "$S" branch side HEAD~1
export GIT_SSH_COMMAND="python3 -I $fake" FAKE_REPO=$S
try() {
    local what=$1 id=$2; shift 2
    export FAKE_LEAVE_OUT=$id
    for c in git "$BGIT"; do
        n=$(basename "$c"); rm -rf "$T/got"; rc=0
        limited 60 "$c" clone -q "$@" h:x "$T/got" > "$T/out" 2>&1 || rc=$?
        if [ $rc = 0 ]; then fail "$n clone ${*:-} took a history with $what missing"
        elif [ -e "$T/got" ]; then fail "$n clone ${*:-} refused $what but left a folder"
        else ok "$n clone ${*:-} without $what: exit $rc, no folder: $(tail -1 "$T/out" | cut -c1-90)"; fi
    done
}
try "an old file version" "$(git -C "$S" rev-parse HEAD~1:deep/er/old.txt)"
try "the first file version" "$(git -C "$S" rev-parse HEAD~2:a.txt)" --bare
try "an old folder" "$(git -C "$S" rev-parse HEAD~1:deep/er)"
try "an old top folder" "$(git -C "$S" rev-parse 'HEAD~1^{tree}')"
try "a middle commit" "$(git -C "$S" rev-parse HEAD~1)" --bare
try "the first commit" "$(git -C "$S" rev-parse HEAD~2)"
try "the newest commit" "$(git -C "$S" rev-parse HEAD)"
try "an old file version" "$(git -C "$S" rev-parse HEAD~1:deep/er/old.txt)" --single-branch
try "an old file version" "$(git -C "$S" rev-parse HEAD~1:deep/er/old.txt)" -n
unset FAKE_LEAVE_OUT
for flags in "" --bare --single-branch -n; do
    rm -rf "$T/got"; rc=0; limited 60 "$BGIT" clone -q $flags h:x "$T/got" > "$T/out" 2>&1 || rc=$?
    [ $rc = 0 ] && git -C "$T/got" fsck --full > "$T/out" 2>&1 && ok "a whole history still clones ${flags:-(plain)}" || fail "a whole history did not clone ${flags:-(plain)}: $(head -2 "$T/out")"
done
rm -rf "$T/got"; git clone -q --depth 1 "file://$S" "$T/part"
export FAKE_REPO=$T/part
for c in git "$BGIT"; do
    n=$(basename "$c"); rm -rf "$T/got"; rc=0
    limited 60 env GIT_SSH_COMMAND='sh -c "git upload-pack '"$T/part"'"' "$c" clone -q h:x "$T/got" > "$T/out" 2>&1 || rc=$?
    echo "        from a shallow repository, $n: exit $rc $([ -e "$T/got" ] && echo "folder, shallow: $(wc -l < "$T/got/.git/shallow")" || echo "no folder"): $(tail -1 "$T/out" | cut -c1-120)"
    if [ $rc = 0 ]; then git -C "$T/got" fsck --full > "$T/out" 2>&1 || fail "$n: git fsck: $(head -2 "$T/out")"; fi
done
done_
