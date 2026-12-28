#!/bin/bash
. "$(dirname "$0")/lib.sh"
S=$T/keep; mkdir -p "$S/srv" "$S/etc" "$S/bin"
sed "s#/srv/bgit#$S/srv#g; s#/etc/systemd#$S/etc#g" "$(dirname "$0")/../../../../deploy/keep-out" > "$S/keep-out"
printf '#!/bin/sh\n[ ! -e "%s/shut" ] || exit 1\nexec "$@"\n' "$S" > "$S/bin/sudo"; printf '#!/bin/sh\n[ ! -e "%s/down" ] || exit 1\n[ "$1" != restart ] || cp "%s/srv/keep-out.conf" "%s/runs"\n' "$S" "$S" "$S" > "$S/bin/systemctl"; chmod +x "$S"/bin/*
k() { PATH=$S/bin:$PATH bash "$S/keep-out" "$@" > "$S/said" 2>&1; }
shut() { python3 -I - "$S/srv/keep-out.conf" "$@" <<'EOF'
import ipaddress, sys
nets = [ipaddress.ip_network(w) for l in open(sys.argv[1]) for w in l.partition('=')[2].split() if w != 'localhost']
sys.exit(any(ipaddress.ip_address(a) in n for a in sys.argv[2:] for n in nets))
EOF
}
is() { if "${@:2}"; then ok "$1"; else fail "$1"; fi; }
isnt() { if "${@:2}"; then fail "$1"; else ok "$1"; fi; }
k 100.70.1.1; k 100.70.1.2
is "an address stays out when another is added" shut 100.70.1.1 100.70.1.2
is "the whole list is printed" grep -q '100.70.1.1 100.70.1.2$' "$S/said"
isnt "the address beside it is let in" shut 100.70.1.3
cp "$S/srv/keep-out.conf" "$S/before"
for a in 1.2.3.4 nonsense fd7a::1 '' --none "--let-in 100.70.1.3" --let-in; do isnt "'$a' is refused" k $([ -n "$a" ] && echo $a || echo "''"); done
isnt "one bad address among good ones is refused" k 100.70.1.9 1.2.3.4
is "a refusal changes nothing" cmp -s "$S/before" "$S/srv/keep-out.conf"
k; is "printing changes nothing" cmp -s "$S/before" "$S/srv/keep-out.conf"
k --let-in 100.70.1.1
isnt "an address is taken back by its own word" shut 100.70.1.1
is "and the other stays out" shut 100.70.1.2
for i in 1 2 3 4 5 6 7 8; do k 100.90.0.$i & done; wait
is "runs at the same time all count" shut 100.70.1.2 100.90.0.{1..8}
: > "$S/down"; isnt "a server that does not start again is told" k 100.91.0.1; isnt "and told again until it did" k; rm "$S/down"
is "the next run finishes what was left" k; is "and then the server runs with the whole list" cmp -s "$S/runs" "$S/srv/keep-out.conf"; is "the new address is on it" shut 100.91.0.1
cp "$S/srv/keep-out.conf" "$S/before"; : > "$S/shut"; isnt "without sudo a call fails" k --let-in 100.91.0.1; isnt "also one that adds" k 100.92.0.1; rm "$S/shut"
is "and leaves the list as it was" cmp -s "$S/before" "$S/srv/keep-out.conf"; is "which is the one in force" cmp -s "$S/runs" "$S/srv/keep-out.conf"
sed -i 's/^IPAddressAllow=$/IPAddressAllow = /' "$S/srv/keep-out.conf"; isnt "a list somebody else wrote is left alone" k 100.70.1.1; cp "$S/before" "$S/srv/keep-out.conf"
printf '[Service]\n' > "$S/srv/keep-out.conf"; isnt "a list that cannot be read is left alone" k 100.70.1.1
is "and is still there" test "$(cat "$S/srv/keep-out.conf")" = '[Service]'
done_
