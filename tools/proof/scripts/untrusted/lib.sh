set -euo pipefail
BGIT=${BGIT:-bgit}
command -v "$BGIT" >/dev/null || { echo "set BGIT to the bgit binary" >&2; exit 2; }
BGIT=$(cd "$(dirname "$(command -v "$BGIT")")" && pwd)/$(basename "$BGIT")
T=$(cd "$(mktemp -d "${TMPDIR:-/tmp}/bgit-hostile.XXXXXX")" && pwd -P)
trap 'chmod -R u+w "$T" 2>/dev/null; rm -rf "$T"' EXIT
if (cd "$T" && env -u GIT_CEILING_DIRECTORIES -u GIT_DIR -u GIT_WORK_TREE git rev-parse --git-dir >/dev/null 2>&1); then
    echo "there is a repository above $T, so nothing was run" >&2
    exit 2
fi
export GIT_CEILING_DIRECTORIES=$T GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=a GIT_AUTHOR_EMAIL=a@example.com GIT_COMMITTER_NAME=a GIT_COMMITTER_EMAIL=a@example.com
export GIT_AUTHOR_DATE="1700000000 +0000" GIT_COMMITTER_DATE="1700000000 +0000"
bad=0
fail() { echo "UNSAFE: $*"; bad=1; }
ok() { echo "safe:   $*"; }
done_() { exit $bad; }

fresh() {
    git init -q -b main "$1"
    echo hello > "$1/a.txt"
    git -C "$1" add a.txt
    git -C "$1" commit -q -m first
}

limited() {
    local secs=$1; shift
    python3 -I -c '
import os, signal, subprocess, sys, time
p = subprocess.Popen(sys.argv[2:], start_new_session=True)
end = time.time() + float(sys.argv[1])
while p.poll() is None:
    time.sleep(0.05)
    rss = 0
    for line in subprocess.run(["ps", "-A", "-o", "pgid=,rss="], capture_output=True, text=True).stdout.split("\n"):
        f = line.split()
        if len(f) == 2 and int(f[0]) == p.pid:
            rss += int(f[1])
    if rss > 2_000_000 or time.time() > end:
        os.killpg(p.pid, signal.SIGKILL)
        p.wait()
        sys.exit(125 if rss > 2_000_000 else 124)
r = p.returncode
sys.exit(128 - r if r < 0 else r)
' "$secs" "$@"
}

up=$T
while :; do
    if [ -e "$up/.git" ] || { [ -e "$up/HEAD" ] && [ -d "$up/objects" ]; }; then echo "stopped: $up is a repository above the test folder" >&2; exit 2; fi
    [ "$up" = / ] && break
    up=$(dirname "$up")
done
mine() {
    local found
    found=$(git -C "$1" rev-parse --absolute-git-dir 2>/dev/null) || { echo "stopped: no repository in $1" >&2; exit 2; }
    case $found in "$T"/*) ;; *) echo "stopped: $1 leads to $found, which this script did not make" >&2; exit 2 ;; esac
}
