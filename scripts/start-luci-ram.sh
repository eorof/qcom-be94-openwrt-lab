#!/bin/sh
set -eu
BASE=/tmp/codex-luci
ROOT="$BASE/root"
test -x "$ROOT/usr/bin/unshare"
test -d "$ROOT/usr/lib/lua/luci"
mkdir -p "$BASE/cache" "$BASE/sessions"
chmod 700 "$BASE/cache" "$BASE/sessions"

# These changes affect the extracted RAM copy only.
cat >"$ROOT/etc/config/luci" <<'EOF'
config core 'main'
 option lang 'en'
 option mediaurlbase '/luci-static/bootstrap'
 option resourcebase '/luci-static/resources'
 option ubuspath '/ubus/'
config internal 'sauth'
 option sessionpath '/tmp/codex-luci/sessions'
 option sessiontime '3600'
config internal 'ccache'
 option enable '0'
config internal 'themes'
 option Bootstrap '/luci-static/bootstrap'
config internal 'languages'
 option en 'English'
config internal 'apply'
 option rollback '90'
 option holdoff '4'
 option timeout '5'
 option display '1.5'
EOF

cat >"$BASE/cgi.lua" <<'EOF'
-- Read only this instance's presentation config locally. Router UCI reads
-- still use its existing ubus service, as in standard LuCI.
local cursor = require('uci').cursor('/tmp/codex-luci/root/etc/config')
local config = setmetatable({}, {
 __index = function(t, key)
  local value = cursor:get_all('luci', key)
  rawset(t, key, value)
  return value
 end
})
package.loaded['luci.config'] = config
_G.luci = _G.luci or {}
luci.config = config
require 'luci.sgi.cgi'
luci.dispatcher.indexcache = '/tmp/codex-luci/cache/index'
luci.sgi.cgi.run()
EOF

cat >"$ROOT/www/cgi-bin/luci" <<'EOF'
#!/bin/sh
export LUA_PATH='/tmp/codex-luci/root/usr/lib/lua/?.lua;/tmp/codex-luci/root/usr/lib/lua/?/init.lua;;'
export LUA_CPATH='/tmp/codex-luci/root/usr/lib/lua/?.so;;'
export LD_LIBRARY_PATH='/tmp/codex-luci/root/lib:/tmp/codex-luci/root/usr/lib:/lib:/usr/lib'
exec /usr/bin/lua /tmp/codex-luci/cgi.lua
EOF
chmod 755 "$ROOT/www/cgi-bin/luci"

# Keep browser cookies independent even though both interfaces share a host.
for f in "$ROOT/usr/lib/lua/luci/dispatcher.lua" \
 "$ROOT/usr/lib/lua/luci/controller/admin/index.lua" \
 "$ROOT/usr/share/luci/menu.d/luci-base.json"; do
 sed -i 's/sysauth_codex/sysauth/g; s/cookie:sysauth"/cookie:sysauth_codex"/g; s/sysauth=%s/sysauth_codex=%s/g; s/getcookie("sysauth")/getcookie("sysauth_codex")/g' "$f"
done
rm -f "$BASE/cache/index" "$BASE/cache"/index.*.json

# The factory rpcd stays outside this namespace. Tell it the actual RAM
# document root when the stock JS discovers optional status includes.
find "$ROOT/www/luci-static/resources" -type f -name '*.js' \
 -exec sed -i "s@fs.list('/www'+@fs.list(L.env.documentroot+@g" '{}' ';'

cat >"$BASE/namespace.sh" <<'EOF'
#!/bin/sh
set -eu
ROOT=/tmp/codex-luci/root
mount --bind "$ROOT/usr/lib/lua/luci" /usr/lib/lua/luci
mount --bind "$ROOT/usr/share/luci" /usr/share/luci
exec "$ROOT/usr/sbin/uhttpd" -f -p "${CODEX_LAN_ADDRESS:-192.168.0.1}:8080" \
 -h "$ROOT/www" -x /cgi-bin -u /ubus -U /var/run/ubus.sock \
 -t 60 -T 30 -k 10 -n 4 -N 50 -R -D
EOF

if [ -f "$BASE/uhttpd.pid" ] && kill -0 "$(cat "$BASE/uhttpd.pid")" 2>/dev/null; then
 echo 'RAM LuCI is already running'
 exit 0
fi
export LD_LIBRARY_PATH="$ROOT/lib:$ROOT/usr/lib:/lib:/usr/lib"
(trap '' HUP; exec "$ROOT/usr/bin/unshare" -m --propagation private \
 /bin/sh "$BASE/namespace.sh") </dev/null >"$BASE/uhttpd.log" 2>&1 &
echo $! >"$BASE/uhttpd.pid"
sleep 1
if ! kill -0 "$(cat "$BASE/uhttpd.pid")" 2>/dev/null; then
 cat "$BASE/uhttpd.log"
 exit 1
fi
echo 'RAM LuCI started on http://192.168.0.1:8080/cgi-bin/luci/'
