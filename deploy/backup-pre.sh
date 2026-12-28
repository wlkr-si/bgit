#!/bin/sh
cd / || exit 1
copies=/srv/bgit/backup
note=$copies/needs-a-person
said=$(mktemp -d) || exit 1
trap 'rm -rf "$said"' EXIT
runuser -u @USER@ -- /srv/bgit/bgit snapshot --root /srv/bgit/data --to "$copies" >"$said/out" 2>"$said/err"
code=$?
cat "$said/out"
cat "$said/err" >&2
if ! grep -q '^Copied ' "$said/out"; then
  [ "$code" -ne 0 ] || code=1
  exit "$code"
fi
runuser -u @USER@ -- /bin/sh -c 'cd "$1" && newest=$(ls -d 20*Z | sort | tail -1) && tar -cf latest.tar.new "$newest" && mv -f latest.tar.new latest.tar' sh "$copies" || exit 1
grep -E '^(LOST|DAMAGED): ' "$said/err" >"$said/note"
runuser -u @USER@ -- /bin/sh -c 'cat >"$1.new" && mv -f "$1.new" "$1"' sh "$note" <"$said/note" || exit 1
systemctl start --no-block bgit-backup.service 2>/dev/null
exit 0
