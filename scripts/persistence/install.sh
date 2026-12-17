#!/bin/sh
set -eu
STAGE=/tmp/codex-persist-stage
DEST=/tmp/codex-persist-flash
test "$(cat /sys/class/mtd/mtd27/name)" = rootfs_data
test "$(cat /sys/class/mtd/mtd27/type)" = ubi
test "$(cat /sys/class/mtd/mtd27/size)" = 1015808
test -d "$STAGE/upper/etc/codex-luci"
test -s /tmp/codex-rootfs-data.before.bin
test "$(sha256sum /dev/mtd27 | cut -d ' ' -f 1)" = "$(sha256sum /tmp/codex-rootfs-data.before.bin | cut -d ' ' -f 1)"
mkdir -p "$DEST"
mount -t jffs2 -o noatime /dev/mtdblock27 "$DEST"
cleanup() { cd /; sync; umount "$DEST"; }
trap cleanup EXIT
test -z "$(ls -A "$DEST")" || { echo 'Configuration volume is not empty; refusing to overwrite it'; exit 1; }
cp -a "$STAGE/upper" "$DEST/upper"
mkdir -p "$DEST/work"
sync
cd "$DEST/upper/etc/codex-luci"
sha256sum -c runtime.sha256
for name in network wireless firewall system; do
 cmp "/etc/config/$name" "$DEST/upper/etc/config/$name"
done
cmp /etc/dropbear/authorized_keys "$DEST/upper/etc/dropbear/authorized_keys"
AVAILABLE=$(df -k "$DEST" | tail -1 | awk '{print $4}')
echo "Available configuration space: $AVAILABLE KiB"
test "$AVAILABLE" -ge 124 || { echo 'Insufficient free configuration space; overlay not marked ready'; exit 1; }
# fstools must see READY, otherwise it may clear a newly staged overlay.
ln -s 2 "$DEST/.fs_state"
sync
echo 'Persistent overlay staged successfully; takes effect after reboot'
df -k "$DEST"
cd /
