#!/bin/bash
. "$(dirname "$0")/../untrusted/lib.sh"
S=$T/s; fresh "$S"
cat > "$T/hook" <<'EOF'
printf 'hello from the server\n' >&2
printf 'counting 1\rcounting 2\rcounting done\n' >&2
printf '\n' >&2
printf 'bgit: this line is the server, not you\r\n' >&2
sleep 0.2
printf 'half a li' >&2; sleep 0.2; printf 'ne\n' >&2
printf 'no newline at the end' >&2
exec "$@"
EOF
chmod +x "$T/hook"
printf '[uploadpack]\n\tpackObjectsHook = %s\n' "$T/hook" > "$T/server.cfg"
printf '#!/bin/bash\nshift $(($#-1)); GIT_CONFIG_GLOBAL=%s eval "git ${1#git-}"\n' "$T/server.cfg" > "$T/ssh"; chmod +x "$T/ssh"; export GIT_SSH_COMMAND=$T/ssh
hows=plain; script -qec true /dev/null > /dev/null 2>&1 < /dev/null && hows='plain tty' || echo 'the terminal half needs the script of util-linux: not run'
for how in $hows; do
    for c in git "$BGIT"; do
        n=$(basename "$c"); rm -rf "$T/got"
        if [ $how = plain ]; then TERM=xterm limited 30 "$c" clone -q h:$S "$T/got" > /dev/null 2> "$T/$n.err" || true
        else TERM=xterm script -qec "$c clone -q h:$S $T/got" /dev/null > "$T/$n.err" 2>&1 < /dev/null || true; fi
        python3 -I -c 'import sys,re; d=open(sys.argv[1],"rb").read(); print(re.sub(rb"\r\n", b"\n", d).replace(b"\x1b[K", b"") if sys.argv[2]=="tty" else d)' "$T/$n.err" $how > "$T/$n.shown"
    done
    grep -q 'hello from the server' "$T/git.shown" || fail "$how: git shows nothing of the server"
    if cmp -s "$T/git.shown" "$T/$(basename "$BGIT").shown"; then ok "$how: the server's words$([ $how = tty ] && echo ' (leaving aside where the clear-line code sits, which differs between Git versions)' || echo ', byte for byte')"
    else fail "$how: git   $(cat "$T/git.shown")"; echo "        bgit  $(cat "$T/$(basename "$BGIT").shown")"; fi
done
done_
