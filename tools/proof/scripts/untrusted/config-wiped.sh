#!/bin/bash
. "$(dirname "$0")/lib.sh"
setup() {
    fresh "$1"
    git clone -q --bare "$1" "$1.git"
    git -C "$1" remote add origin "$1.git"
    git -C "$1" fetch -q
    git -C "$1" branch topic
    git -C "$1" config core.sshCommand "$T/ssh"
    printf '[user]\n\tname = Jos\351\n[alias]\n\tco = checkout\n[credential]\n\thelper = mine\n' >> "$1/.git/config"
}
printf '#!/bin/bash\nshift $(($#-1)); eval "git ${1#git-}"\n' > "$T/ssh"; chmod +x "$T/ssh"
for how in track branch init push; do
    for c in git "$BGIT"; do
        n=$(basename "$c")
        R=$T/$how-$n
        setup "$R"
        mine "$R"
        before=$(wc -c < "$R/.git/config")
        rc=0
        case $how in
        track)  (cd "$R" && git update-ref refs/remotes/origin/new HEAD && limited 30 "$c" switch new) > "$T/out" 2>&1 || rc=$? ;;
        branch) (cd "$R" && limited 30 "$c" branch new origin/main) > "$T/out" 2>&1 || rc=$? ;;
        init)   [ "$n" = git ] && continue; (cd "$R" && limited 30 "$c" init --server http://127.0.0.1:9/x) > "$T/out" 2>&1 || rc=$? ;;
        push)   git -C "$R" config remote.origin.url "ssh://h$R.git"; (cd "$R" && GIT_SSH_COMMAND="$T/ssh" limited 30 "$c" push -u origin topic) > "$T/out" 2>&1 || rc=$? ;;
        esac
        after=$(wc -c < "$R/.git/config")
        if [ $rc = 0 ] && [ "$after" -le "$before" ] || [ $rc != 0 ] && [ ! -s "$T/out" ]; then fail "$n $how wrote nothing and said nothing (exit $rc)"
        elif LC_ALL=C grep -aq 'helper = mine' "$R/.git/config"; then ok "$n $how kept the settings ($before -> $after bytes, exit $rc) $(head -1 "$T/out")"
        else fail "$n $how erased the settings ($before -> $after bytes, exit $rc); left: $(tr '\n\t' '  ' < "$R/.git/config" | cut -c1-120)"; fi
    done
done
done_
