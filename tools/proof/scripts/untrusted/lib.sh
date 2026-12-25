. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../hostile/lib.sh"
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
