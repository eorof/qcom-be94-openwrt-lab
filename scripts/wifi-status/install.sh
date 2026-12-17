#!/bin/sh
set -eu
BASE=/tmp/codex-luci
ROOT="$BASE/root"
FILES="$BASE/wifi-status"
test -f "$ROOT/usr/lib/lua/luci/dispatcher.lua"
cp "$FILES/model.lua" "$ROOT/usr/lib/lua/luci/model/codex_wifi.lua"
cp "$FILES/controller.lua" "$ROOT/usr/lib/lua/luci/controller/codex_wifi.lua"
cp "$FILES/59_qsdk_wifi.js" "$ROOT/www/luci-static/resources/view/status/include/59_qsdk_wifi.js"
chmod 644 "$ROOT/www/luci-static/resources/view/status/include/59_qsdk_wifi.js"
# Keep the standard associated-stations view and its existing behavior,
# but remove its incorrect radio cards. Back up the unmodified RAM file.
ORIGINAL="$BASE/60_wifi.original.js"
TARGET="$ROOT/www/luci-static/resources/view/status/include/60_wifi.js"
[ -f "$ORIGINAL" ] || cp "$TARGET" "$ORIGINAL"
sed "s/title:_('Wireless')/title:''/; s/return E(\[table,E('h3'/return E([E('h3'/" "$ORIGINAL" > "$TARGET"
rm -f "$BASE/cache/index" "$BASE/cache"/index.*.json
echo 'RAM Wi-Fi status adapter installed'
