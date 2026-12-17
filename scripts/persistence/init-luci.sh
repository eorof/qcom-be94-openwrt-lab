#!/bin/sh /etc/rc.common
START=99
STOP=10

start() {
 (trap '' HUP; exec /bin/sh /etc/codex-luci/boot.sh) </dev/null >/tmp/codex-luci-boot.log 2>&1 &
}

stop() {
 [ ! -r /tmp/codex-luci/stop.sh ] || sh /tmp/codex-luci/stop.sh
}
