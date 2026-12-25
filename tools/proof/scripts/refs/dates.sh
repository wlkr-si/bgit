#!/bin/bash
. "$(dirname "$0")/lib.sh"
export B
forms=("2026-07-01 12:00:00" "2026-01-01 12:00:00" "2026-07-01T12:00:00" "2026-07-01 12:00" "2026-07-01T12:00:00+0200" "2026-07-01T12:00:00+02:00" "2026-07-01T12:00:00Z"
  "2026-07-01 12:00:00 -0700" "2026-07-01T12:00:00.5+02:00" "Wed, 1 Jul 2026 12:00:00 +0200" "1 Jul 2026 12:00:00 -0430" "@1700000000 +0100" "1782900000 +0200" "2026-10-25 03:00:00" "2026-03-29 03:00:00"
  "2026-07-01" "yesterday" "2 weeks ago" "2026.07.01 12:00" "07/01/2026" "1.7.2026" "Wed Jul 1 12:00:00 2026 +0200" "2026-02-30 12:00:00" "2026-10-25 01:30:00" "2026-03-29 01:30:00" "junk" "1700000000" "2026-07-01 24:00:00")
for zone in Europe/London America/New_York Australia/Lord_Howe UTC; do
  export TZ=$zone; bad=0; took=0; refused=0
  for how in option env; do
    for d in "${forms[@]}"; do
      for w in g b; do
        rm -rf "$Z/$w"; mkdir -p "$Z/$w"; ( cd "$Z/$w"; unset GIT_AUTHOR_DATE; seed >/dev/null; echo n > f
          if [ $w = g ]; then c=git; else c=$B; fi
          if [ $how = option ]; then $c commit -qam x --date="$d" >/dev/null 2>"$Z/$w.err"; else GIT_AUTHOR_DATE="$d" $c commit -qam x >/dev/null 2>"$Z/$w.err"; fi
          echo "$?" > "$Z/$w.rc"; git log -1 --format=%ad --date=raw > "$Z/$w.out" )
      done
      if [ "$(cat "$Z/b.rc")" = 0 ]; then
        took=$((took + 1))
        cmp -s "$Z/g.out" "$Z/b.out" && [ "$(cat "$Z/g.rc")" = 0 ] || { bad=1; echo "   $zone $how '$d': git rc $(cat "$Z/g.rc") $(cat "$Z/g.out"), bgit $(cat "$Z/b.out")"; }
      else
        refused=$((refused + 1))
        grep -q '^bgit: ' "$Z/b.err" && [ "$(git -C "$Z/b" log --format=%s | grep -c .)" = 1 ] || { bad=1; echo "   $zone $how '$d': refused badly"; }
      fi
    done
  done
  if [ $bad = 0 ]; then echo "ok    $zone: $took dates the same as git, $refused refused"; else echo "FAIL  $zone"; FAILED=1; fi
done
