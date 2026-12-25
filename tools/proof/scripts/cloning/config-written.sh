#!/bin/bash
. "$(dirname "$0")/../untrusted/lib.sh"
mkdir "$T/w"
same() {
    local what=$1; shift
    local a=0 b=0
    rm -rf "$T/got"; limited 30 git clone -q "$@" "$T/got" > "$T/out" 2>&1 || a=$?
    [ $a = 0 ] && sed -n '/^\[remote/,$p' "$T/got/.git/config" > "$T/git.cfg"
    rm -rf "$T/got"; limited 30 "$BGIT" clone -q "$@" "$T/got" > "$T/out" 2>&1 || b=$?
    [ $b = 0 ] && sed -n '/^\[remote/,$p' "$T/got/.git/config" > "$T/bgit.cfg"
    if [ $a != 0 ] || [ $b != 0 ]; then echo "        $what: git $a, bgit $b $(head -1 "$T/out")"
    elif cmp -s "$T/git.cfg" "$T/bgit.cfg"; then ok "$what: the same settings"
    else fail "$what: $(diff "$T/git.cfg" "$T/bgit.cfg" | tr '\n' '|')"; fi
}
for name in 'a#b' 'a;b' 'a b' ' lead' 'trail ' 'q"x' 'a\b' 'plain'; do
    fresh "$T/w/$name"
    same "folder '$name'" "$T/w/$name"
done
R=$T/w/plain
for branch in 'x;y' 'x#y' 'deep/er'; do
    git -C "$R" branch "$branch"
    same "-b '$branch'" -b "$branch" "$R"
    same "--single-branch -b '$branch'" --single-branch -b "$branch" "$R"
    rm -rf "$T/got"; limited 30 "$BGIT" clone -q -b "$branch" "$R" "$T/got" > "$T/out" 2>&1 || true
    git -C "$R" commit -q --allow-empty -m more; git -C "$R" branch -f "$branch" HEAD
    (cd "$T/got" && limited 30 "$BGIT" pull -q > "$T/out" 2>&1) || true
    [ "$(git -C "$T/got" rev-parse HEAD)" = "$(git -C "$R" rev-parse HEAD)" ] && ok "bgit pull on '$branch' goes where the settings say" || fail "bgit pull on '$branch': $(head -2 "$T/out")"
done
for name in 'a#b' 'a;b' 'trail ' 'q"x'; do
    rm -rf "$T/got"; limited 30 "$BGIT" clone -q "$T/w/$name" "$T/got" > "$T/out" 2>&1 || true
    echo more >> "$T/w/$name/a.txt"; git -C "$T/w/$name" commit -qam more
    rc=0; (cd "$T/got" && limited 30 "$BGIT" pull -q > "$T/out" 2>&1) || rc=$?
    [ "$(git -C "$T/got" rev-parse HEAD)" = "$(git -C "$T/w/$name" rev-parse HEAD)" ] && ok "bgit pull from '$name' reaches that folder" || fail "bgit pull from '$name': exit $rc $(head -2 "$T/out")"
done
done_
