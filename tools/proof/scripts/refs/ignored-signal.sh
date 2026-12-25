#!/bin/bash
. "$(dirname "$0")/lib.sh"
for sig in HUP INT TERM; do
  for how in ignored plain; do
    rm -rf "$Z/r"; mkdir -p "$Z/r"; cd "$Z/r"; seed; git branch o; hook post-checkout "touch $Z/in-hook; sleep 2"; rm -f "$Z/in-hook"
    python3 - "$B" "$sig" "$how" "$Z/in-hook" <<'PY'
import os, signal, subprocess, sys, time
b, name, how, mark = sys.argv[1:]
number = getattr(signal, 'SIG' + name)
def prepare():
    signal.signal(number, signal.SIG_IGN if how == 'ignored' else signal.SIG_DFL)
p = subprocess.Popen([b, 'switch', '-q', 'o'], start_new_session=True, preexec_fn=prepare, stdin=subprocess.DEVNULL)
for _ in range(200):
    if os.path.exists(mark): break
    time.sleep(0.02)
os.killpg(p.pid, number)
rc = p.wait(timeout=20)
ok = rc == 0 if how == 'ignored' else rc == -number
print(rc)
sys.exit(0 if ok else 1)
PY
    ok=$?
    [ $ok = 0 ] && [ -z "$(find .git -name '*.lock' ! -name bgit.lock)" ] && [ "$(git branch --show-current)" = o ] && echo "ok    $sig $how" || { echo "FAIL  $sig $how: $(git branch --show-current) $(find .git -name '*.lock')"; FAILED=1; }
    cd "$Z"
  done
done
