#!/bin/sh
set -eu
STAGE=/tmp/codex-persist-stage
FILES=/tmp/codex-persistence-files
test ! -e "$STAGE"
test -d /tmp/root/upper
test -r "$FILES/runtime.tar.xz"
mkdir -p "$STAGE/upper" "$STAGE/work" "$STAGE/uci-state"
cp -a /tmp/root/upper/. "$STAGE/upper/"
mkdir -p "$STAGE/upper/etc/codex-luci" "$STAGE/upper/etc/dropbear" \
 "$STAGE/upper/etc/init.d" "$STAGE/upper/etc/rc.d" "$STAGE/upper/etc/config"
cp "$FILES/runtime.tar.xz" "$FILES/runtime.sha256" "$STAGE/upper/etc/codex-luci/"
cp "$FILES/boot.sh" "$STAGE/upper/etc/codex-luci/boot.sh"
cp "$FILES/init.sh" "$STAGE/upper/etc/init.d/codex-luci"
cp -p /etc/dropbear/authorized_keys /etc/dropbear/dropbear_rsa_host_key "$STAGE/upper/etc/dropbear/"
chmod 700 "$STAGE/upper/etc/dropbear"
chmod 600 "$STAGE/upper/etc/dropbear/authorized_keys" "$STAGE/upper/etc/dropbear/dropbear_rsa_host_key"
chmod 755 "$STAGE/upper/etc/init.d/codex-luci" "$STAGE/upper/etc/codex-luci/boot.sh"
chmod 644 "$STAGE/upper/etc/codex-luci/runtime.tar.xz" "$STAGE/upper/etc/codex-luci/runtime.sha256"
ln -s ../init.d/codex-luci "$STAGE/upper/etc/rc.d/S99codex-luci"
# The vendor's uci commit leaves these alternate-directory changes in its
# delta file. Write the requested small config directly, then parse it with
# a fresh, empty delta directory to verify the file itself.
cat >"$STAGE/upper/etc/config/dropbear" <<'EOF'
config dropbear
 option enable '1'
 option Interface 'lan'
 option Port '2222'
 option PasswordAuth '0'
 option RootPasswordAuth '0'
 option mdns '0'
EOF
for setting in 'enable=1' 'Interface=lan' 'Port=2222' 'PasswordAuth=0' 'RootPasswordAuth=0'; do
 test "$(uci -c "$STAGE/upper/etc/config" -P "$STAGE/uci-state" get "dropbear.@dropbear[0].${setting%%=*}")" = "${setting#*=}"
done
# Ensure normal factory configuration backups include the boot service.
[ ! -f /etc/sysupgrade.conf ] || cp /etc/sysupgrade.conf "$STAGE/upper/etc/sysupgrade.conf"
cat >>"$STAGE/upper/etc/sysupgrade.conf" <<'EOF'

# Local SSH and RAM LuCI boot service
/etc/codex-luci/
/etc/init.d/codex-luci
/etc/rc.d/S99codex-luci
EOF
cd "$STAGE/upper/etc/codex-luci"
sha256sum -c runtime.sha256
sh -n boot.sh
sh -n "$STAGE/upper/etc/init.d/codex-luci"
for name in network wireless firewall system; do
 cmp "/etc/config/$name" "$STAGE/upper/etc/config/$name"
done
echo 'Prepared persistent overlay in RAM; flash has not been written'
cat "$STAGE/upper/etc/config/dropbear"
du -sk "$STAGE/upper"
