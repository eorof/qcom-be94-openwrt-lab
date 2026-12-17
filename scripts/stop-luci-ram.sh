#!/bin/sh
set -eu
BASE=/tmp/codex-luci
test -f "$BASE/uhttpd.pid" || exit 0
pid=$(cat "$BASE/uhttpd.pid")
case "$pid" in ''|*[!0-9]*) echo 'Invalid PID file'; exit 1;; esac
if kill -0 "$pid" 2>/dev/null; then
 test "$(readlink "/proc/$pid/exe")" = "$BASE/root/usr/sbin/uhttpd" || {
  echo 'PID no longer belongs to RAM LuCI; refusing to stop it'
  exit 1
 }
 kill "$pid"
fi
rm -f "$BASE/uhttpd.pid"
echo 'RAM LuCI stopped; factory UI and SSH left running'
