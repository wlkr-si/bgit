#!/bin/bash
. "$(dirname "$0")/../untrusted/lib.sh"
echo "secret $RANDOM" > "$T/secret"
R=$T/r; fresh "$R"
echo more >> "$R/a.txt"; git -C "$R" commit -qam second
git clone -q "$R" "$T/mine-git" && git clone -q "$R" "$T/mine-bgit"
git -C "$T/mine-bgit" reset -q --hard HEAD~1; git -C "$T/mine-git" reset -q --hard HEAD~1
echo three >> "$R/a.txt"; git -C "$R" commit -qam third
refuses() {
    local what=$1 rc=0; shift
    rm -rf "$T/got"
    limited 30 "$@" > "$T/out" 2>&1 || rc=$?
    if [ $rc = 0 ]; then fail "$what: exit 0"
    elif [ -e "$T/got" ]; then fail "$what: refused but left a folder"
    else ok "$what: exit $rc $(tail -1 "$T/out" | cut -c1-110)"; fi
}
agrees() {
    local what=$1 theirs=$2 rc=0; shift 2
    rm -rf "$T/got"
    limited 30 "$@" > "$T/out" 2>&1 || rc=$?
    if [ -e "$T/got" ] && grep -rqF "$(cat "$T/secret")" "$T/got"; then fail "$what: the secret is in the copy"
    elif [ $rc = 0 ] && [ $theirs != 0 ]; then fail "$what: git stops with $theirs, bgit does not"
    elif [ $rc != 0 ] && [ -e "$T/got" ]; then fail "$what: refused but left a folder"
    else ok "$what: git exit $theirs, bgit exit $rc"; fi
}
plant() {
    local where=$1 src=$2; shift 2
    local P=$T/p; rm -rf "$P"; cp -a "$R" "$P"
    case $where in
        loose) mkdir -p "$P/.git/objects/aa"; ln -s "$T/secret" "$P/.git/objects/aa/00000000000000000000000000000000000000" ;;
        stray) ln -s "$T/secret" "$P/.git/objects/info/packs" ;;
        fifo) mkdir -p "$P/.git/objects/aa"; mkfifo "$P/.git/objects/aa/00000000000000000000000000000000000000" ;;
        objects) mv "$P/.git/objects" "$T/moved-objects"; ln -s "$T/moved-objects" "$P/.git/objects" ;;
        pack) rm -rf "$P/.git/objects/pack"; mkdir -p "$T/elsewhere"; ln -s "$T/elsewhere" "$P/.git/objects/pack" ;;
    esac
    local r=0; rm -rf "$T/got"; limited 30 git clone -q "$P" "$T/got" > "$T/out" 2>&1 || r=$?
    echo "        $where: git clone exit $r"
    refuses "$where, plain folder clone" "$BGIT" clone -q "$P" "$T/got"
    r=0; rm -rf "$T/got"; limited 30 git clone -q "file://$P" "$T/got" > "$T/out" 2>&1 || r=$?
    agrees "$where, file:// clone" $r "$BGIT" clone -q "file://$P" "$T/got"
    rm -rf "$T/moved-objects"
}
for w in loose stray fifo objects pack; do plant $w x; done
P=$T/p; rm -rf "$P"; cp -a "$R" "$P"; mkdir -p "$P/.git/objects/aa"; ln -s "$T/secret" "$P/.git/objects/aa/00000000000000000000000000000000000000"
for verb in fetch pull; do
    rm -rf "$T/c"; cp -a "$T/mine-bgit" "$T/c"; mine "$T/c"
    before=$(git -C "$T/c" for-each-ref; git -C "$T/c" rev-parse HEAD)
    git -C "$T/c" remote set-url origin "$P"; cp -a "$T/c" "$T/c2"; theirs=0; (cd "$T/c2" && limited 30 git $verb -q > "$T/out" 2>&1) || theirs=$?
    rc=0; (cd "$T/c" && limited 30 "$BGIT" $verb -q > "$T/out" 2>&1) || rc=$?
    after=$(git -C "$T/c" for-each-ref; git -C "$T/c" rev-parse HEAD); wanted=$(git -C "$T/c2" for-each-ref; git -C "$T/c2" rev-parse HEAD); rm -rf "$T/c2"
    if [ -e "$T/c/.git/objects/aa/00000000000000000000000000000000000000" ] || grep -rqF "$(cat "$T/secret")" "$T/c"; then fail "$verb from a folder with a planted link: the link came along"
    elif [ $rc = $theirs ] && [ "$after" = "$wanted" ]; then ok "$verb from a folder with a planted link: exit $rc, as git"
    elif [ $rc != 0 ] && [ "$before" = "$after" ]; then ok "$verb from a folder with a planted link: exit $rc, nothing moved"
    else fail "$verb from a folder with a planted link: exit $rc, git $theirs $(head -2 "$T/out")"; fi
done
for n in git bgit; do
    c=git; [ $n = bgit ] && c=$BGIT
    rm -rf "$T/c"; cp -a "$T/mine-$n" "$T/c"; mine "$T/c"; git -C "$T/c" remote set-url origin "$R"
    rc=0; (cd "$T/c" && limited 30 "$c" pull -q > "$T/out" 2>&1) || rc=$?
    [ $rc = 0 ] && [ "$(git -C "$T/c" rev-parse HEAD)" = "$(git -C "$R" rev-parse HEAD)" ] && git -C "$T/c" fsck --full > /dev/null 2>&1 && ok "$n: an ordinary pull from a folder still works" || fail "$n: pull from a folder: exit $rc $(head -2 "$T/out")"
done
rm -rf "$T/got"; "$BGIT" clone -q "$R" "$T/got"
[ "$(find "$T/got/.git/objects" -type f -links +1 | wc -l)" -gt 0 ] && ok "a clone of my own folder still shares pieces" || fail "a clone of my own folder shares nothing"
if ! unshare --map-root-user --map-auto true 2>/dev/null; then done_; fi
chmod 755 "$T"; mkdir "$T/home"
O=$T/other; fresh "$O"; echo two >> "$O/a.txt"; git -C "$O" commit -qam second
git clone -q --bare "$O" "$T/other.git"
unshare --map-root-user --map-auto chown -R 1:1 "$O" "$T/other.git"
as() { unshare --map-root-user --map-auto env -u SUDO_UID HOME="$T/home" GIT_CONFIG_GLOBAL="$T/cfg" "$@"; }
for safe in none other other/.git other.git '*'; do
    printf '[safe]\n\tdirectory = %s\n' "$([ "$safe" = '*' ] && echo '*' || echo "$T/$safe")" > "$T/cfg"
    for src in other other.git other/.git file://other file://other.git; do
        case $src in file://*) from=file://$T/${src#file://} ;; *) from=$T/$src ;; esac
        rm -rf "$T/got"; a=0; as git clone -q "$from" "$T/got" > "$T/g" 2>&1 || a=$?
        rm -rf "$T/got"; b=0; as "$BGIT" clone -q "$from" "$T/got" > "$T/b" 2>&1 || b=$?
        theirs=$( (find "$T/got" -type f ! -uid "$(id -u)" 2>/dev/null || true) | wc -l)
        line="safe.directory=$safe, clone $src: git $a, bgit $b"
        if [ $a != 0 ] && [ $b = 0 ]; then fail "$line: git refuses, bgit works"
        elif [ $b != 0 ] && [ -e "$T/got" ]; then fail "$line: left a folder"
        elif [ "$theirs" != 0 ]; then fail "$line: $theirs files in the copy are the other user's own"
        elif [ $a = 0 ] && [ $b != 0 ]; then ok "$line (bgit is stricter)"
        else ok "$line"; fi
    done
done
: > "$T/cfg"
for verb in fetch pull; do
    rm -rf "$T/c"; cp -a "$T/mine-bgit" "$T/c"; git -C "$T/c" remote set-url origin "$T/other.git"
    before=$(git -C "$T/c" for-each-ref); cp -a "$T/c" "$T/c2"; theirs=0; (cd "$T/c2" && as git $verb -q > "$T/out" 2>&1) || theirs=$?; rm -rf "$T/c2"
    rc=0; (cd "$T/c" && as "$BGIT" $verb -q > "$T/out" 2>&1) || rc=$?
    [ $rc = 0 ] && [ $theirs = 0 ] && ok "$verb from another user's repository: exit 0, as git" && continue
    [ $rc != 0 ] && [ "$before" = "$(git -C "$T/c" for-each-ref)" ] && ok "$verb from another user's repository: exit $rc, nothing moved: $(tail -1 "$T/out" | cut -c1-80)" || fail "$verb from another user's repository: exit $rc"
done
unshare --map-root-user --map-auto rm -rf "$T/got" "$O" "$T/other.git" "$T/c"
done_
