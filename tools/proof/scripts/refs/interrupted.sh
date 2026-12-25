#!/bin/bash
. "$(dirname "$0")/lib.sh"
for sig in INT TERM HUP; do
  for hook in pre-commit prepare-commit-msg commit-msg; do
    for flags in -qam -qm; do
      rm -rf "$Z/r"; mkdir -p "$Z/r"; cd "$Z/r"; seed; echo two > f; [ $flags = -qm ] && git add f
      hook $hook "touch $Z/in-hook; sleep 5"; rm -f "$Z/in-hook"
      setsid env --default-signal=INT,QUIT,HUP $B commit $flags two >"$Z/out" 2>&1 </dev/null & pid=$!
      for i in $(seq 100); do [ -e "$Z/in-hook" ] && break; sleep 0.05; done
      kill -$sig -- -$pid 2>/dev/null; wait $pid 2>/dev/null; rc=$?
      why=
      [ $rc != 0 ] || why="$why said-done"
      [ -z "$(find .git -name '*.lock' ! -name bgit.lock)" ] || why="$why lock-left"
      [ "$(git log -1 --format=%s)" = base ] || why="$why committed"
      rm .git/hooks/$hook; git commit -qam next >/dev/null 2>&1 || why="$why git-blocked"
      if [ -z "$why" ]; then echo "ok    $sig during $hook, commit $flags (rc $rc)"; else echo "FAIL  $sig during $hook, commit $flags:$why rc $rc $(head -2 "$Z/out")"; FAILED=1; fi
      cd "$Z"
    done
  done
done
rm -rf "$Z/r"; mkdir -p "$Z/r"; cd "$Z/r"; seed; echo two > f
printf '#!/bin/sh\ntrap "" INT\ntouch %s\nsleep 2\necho typed > "$1"\n' "$Z/in-editor" > "$Z/ed"; chmod +x "$Z/ed"; rm -f "$Z/in-editor"
GIT_EDITOR=$Z/ed setsid env --default-signal=INT,QUIT $B commit -qa >"$Z/out" 2>&1 </dev/null & pid=$!
for i in $(seq 100); do [ -e "$Z/in-editor" ] && break; sleep 0.05; done
kill -INT -- -$pid; wait $pid; rc=$?
if [ $rc = 0 ] && [ "$(git log -1 --format=%s)" = typed ]; then echo "ok    Ctrl-C that the editor keeps for itself does not lose the commit"; else echo "FAIL  Ctrl-C inside the editor: rc $rc $(head -2 "$Z/out")"; FAILED=1; fi
cd "$Z"
