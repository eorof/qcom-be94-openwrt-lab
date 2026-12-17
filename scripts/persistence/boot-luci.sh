#!/bin/sh
set -eu
BASE=/tmp/codex-luci
STORE=/etc/codex-luci
if [ -s "$BASE/uhttpd.pid" ] && kill -0 "$(cat "$BASE/uhttpd.pid")" 2>/dev/null; then
 echo 'RAM LuCI is already running'
 exit 0
fi
cd "$STORE"
sha256sum -c runtime.sha256 || { echo 'LuCI payload checksum failed'; exit 1; }
mkdir -p "$BASE"
# xz is used only as a decoder here. The stored archive is built on the PC.
xz -dc "$STORE/runtime.tar.xz" | tar xf - -C "$BASE"
test -x "$BASE/root/usr/bin/unshare"
test -r "$BASE/start.sh"
# Vendor network helpers expect optional cache variables to be unset.
set +u
. /lib/functions/network.sh
CODEX_LAN_ADDRESS=
for attempt in $(seq 1 120); do
 network_flush_cache
 if network_get_ipaddr CODEX_LAN_ADDRESS lan; then break; fi
 sleep 1
done
set -u
test -n "$CODEX_LAN_ADDRESS" || { echo 'LAN has no IPv4 address; LuCI not started'; exit 1; }
export CODEX_LAN_ADDRESS
sh "$BASE/start.sh"
