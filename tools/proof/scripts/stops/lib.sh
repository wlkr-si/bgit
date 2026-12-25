#!/bin/bash
. "$(dirname "${BASH_SOURCE[0]}")/../refs/lib.sh"
fault() { [ -e "$Z/fault.so" ] || cc -shared -fPIC -O1 -o "$Z/fault.so" "$HERE/../broken/fault.c" -ldl; }
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd); export HERE
steps() { : > "$Z/steps"; LD_PRELOAD=$Z/fault.so FAULT_PROG=bgit FAULT_AT=0 FAULT_LOG=$Z/steps "$@"; }
die_at() { local k=$1; shift; LD_PRELOAD=$Z/fault.so FAULT_PROG=bgit FAULT_AT=$k FAULT_HOW=kill "$@"; }
export -f fault steps die_at
locks() { find "${1:-.}/.git" \( -name '*.lock' ! -name bgit.lock -o -name 'bgit-draft*' -o -name 'bgit-paused*' -o -name '.bgit-moving*' -o -name '*_bgit_*' \) | sort; }
export -f locks
