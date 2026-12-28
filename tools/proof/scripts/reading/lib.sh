t=$(mktemp -d "${TMPDIR:-/tmp}"/bgit-reading.XXXXXX); trap 'rm -rf "$t"' EXIT
export GIT_CEILING_DIRECTORIES=$t:$real GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_ATTR_NOSYSTEM=1 GIT_OPTIONAL_LOCKS=0 GIT_PAGER=cat LC_ALL=C.UTF-8 TERM=xterm-256color TZ=America/Chicago
export GIT_AUTHOR_NAME=a GIT_AUTHOR_EMAIL=a@example.com GIT_COMMITTER_NAME=a GIT_COMMITTER_EMAIL=a@example.com
unset COLUMNS PAGER
same=0 wrong=0 refused=0
judge() {
  if cmp -s "$t/g" "$t/b" && { [ $x = $y ] || { [ $x != 0 ] && [ $y != 0 ]; }; }; then same=$((same+1)); echo "same     $label"; return; fi
  if [ $y != 0 ] && [ $x = 0 ] && [ ! -s "$t/b" ] && ! grep -q "blood trap" "$t/be"; then refused=$((refused+1)); echo "refused  $label: $(head -1 "$t/be" | cut -c1-120)"; return; fi
  wrong=$((wrong+1)); echo "DIFFERS  $label  (exit $x and $y, $(wc -l < "$t/g" | tr -d ' ') and $(wc -l < "$t/b" | tr -d ' ') lines)"
  diff -a "$t/g" "$t/b" | grep -a '^[<>]' | awk '/^</&&!a{print;a=1} /^>/&&!c{print;c=1}' | cut -c1-160 | cat -v | sed 's/^</    git  /; s/^>/    bgit /'
  grep -a "blood trap" "$t/be" | head -1 | cut -c1-120 | sed 's/^/    /'
}
two() { label="$*"; "$g" "$@" > "$t/g" 2> "$t/ge"; x=$?; "$b" "$@" > "$t/b" 2> "$t/be"; y=$?; judge; }
term() { local c=$1; shift; label="[terminal $c wide] $*"; python3 "$here/term.py" $c "$g" "$@" > "$t/g"; x=$?; python3 "$here/term.py" $c "$b" "$@" > "$t/b"; y=$?; : > "$t/be"; judge; }
at() { export GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1"; }
new() { mkdir -p "$t/$1"; cd "$t/$1"; "$g" init -q -b main .; }
save() { "$g" add -A; "$g" commit -q --allow-empty -m "$1"; }
now=$(date +%s)
