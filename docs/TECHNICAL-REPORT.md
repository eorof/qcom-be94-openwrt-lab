# Qualcomm BE94 OpenWrt investigation and implementation report

Snapshot date: **2026-12-17**.

## Outcome and scope

The unit is **labelled ELECOM WRC-BE94XS-B**, according to the owner's exterior-label identification, while the installed firmware reports **I-O DATA WN-7T94XR 1.1.1**. The software identity was observed directly. Cross-flash history and physical hardware equivalence were not established in this session. References below to the original or factory configuration mean the pre-change state of this installed WN-7T94XR firmware, not an acquired pristine ELECOM firmware image.

The unit retains that vendor firmware, Linux **5.4.213**, and the vendor QSDK wireless stack. Persistent LAN-only SSH and automatic RAM LuCI startup were verified after reboot. The factory interface remains available. Standard LuCI's overview now reports live information for the three physical radios. The project scope leaves room for future native OpenWrt work; this snapshot does not implement a native port.

The work changed configuration storage and its UBI volume name. It did not replace the kernel, root filesystem image, wireless firmware images, or bootloader. It did not change the sizes of UBI volumes or consume the alternate firmware slot. Proposed storage expansion remains **unimplemented at the user's request**.

Findings apply to this unit and firmware build. No enclosure was opened, UART console attached, or bootloader recovery method validated. The platform identification below is reported by the running firmware, not independently verified silicon identification.

## 1. Observed platform

| Item | Observation |
| --- | --- |
| Exterior hardware label | ELECOM WRC-BE94XS-B; owner-provided identification |
| Reported firmware product/hostname | I-O DATA WN-7T94XR |
| Vendor firmware | 1.1.1 |
| Reported board | `qcom,ipq5332-ap-mi01.6` |
| Reported model | Qualcomm IPQ5332/AP-MI01.6 |
| CPU/userspace | Four reported ARMv7 CPUs; 32-bit ARM userspace |
| Package architecture | `arm_cortex-a7_neon-vfpv4` |
| Distribution/target | OpenWrt 19.07-SNAPSHOT, `ipq53xx/ipq53xx_32` |
| Vendor revision | `r0-3eda9920d` |
| Kernel | 5.4.213 |
| Usable RAM | About 1.84 GiB |
| Original factory LuCI | Vendor-customized material theme, `git-24.137.31720-3eda992` |
| Added standard LuCI | openwrt-19.07 branch, `git-22.115.68448-712bc8e` |

At initial inspection, LAN was up and WAN had no connection. The device clock was not correct; dates in this report use the session/client date rather than the router's timestamps.

## 2. Native OpenWrt and Breed investigation

Official vendor stock-firmware/support links and a scoped ELECOM/I-O DATA comparison are maintained in [FIRMWARE-COMPARISON.md](FIRMWARE-COMPARISON.md). They are references, not images tested or installed during this work.

No native OpenWrt image or installation procedure was validated on this WRC-BE94XS-B-labelled unit during this investigation. Platform work for IPQ53xx and firmware for other IPQ5332-family devices do not establish board compatibility. No image for another router was flashed or booted in this session.

No compatible WN-7T94XR/IPQ5332 Breed binary was established from the official Breed downloads. Breed was not installed. A/B-style partition names alone were not treated as proof of working automatic rollback.

Running standard LuCI over the vendor OS was selected instead of developing a native port. That preserves the vendor kernel, board support, and QSDK drivers. A real native port would still need board-specific device-tree, Ethernet/PHY, wireless calibration, image-format, and recovery work.

## 3. Original access and backup inspection

The factory HTTP interface redirects to `/cgi-bin/luci/`. The functioning JSON-RPC route was `/cgi-bin/luci/admin/ubus`; the advertised standalone `/ubus/` route on the factory server returned Not Found.

The supplied factory administrator credentials were used for authenticated access. They are not recorded in this repository. The original configuration export was retained privately before changes.

The backup on firmware 1.1.1 was an OpenSSL `Salted__` AES-128-CBC file. The UI's own downloaded JavaScript supplied the backup-format parameters. SHA-256-based legacy key derivation successfully decrypted and validated the gzip/tar payload; the MD5 variant failed. This differs from the gzip-plus-checksum format described in the referenced experiment on firmware 2.3.1. The vendor JavaScript, its embedded backup key, and decrypted configuration are excluded from Git.

An authenticated `iwinfo.uci_set_commit` management method accepted a command that returned `uid=0(root) gid=0(root)`. This avoided restoring a modified configuration archive. This was an **administrator-authenticated** root-command route, not an unauthenticated access claim. Whether newer firmware restricts it was not tested.

Longer command strings caused management timeouts and session loss. The exact cause was not established. The helper now rejects strings longer than 120 characters as a conservative local guard; this is not a proven protocol limit. SSH was used for subsequent substantial work.

Dropbear 2019.78 was already installed, but its configuration disabled the service. Temporary SSH was started on the LAN address and port 2222, with password login and forwarding disabled. A locally generated key was authorized, and the server host key was obtained through the authenticated management interface before making a strictly checked SSH connection.

## 4. Standard LuCI in RAM

### Package selection

Official OpenWrt **19.07.10** packages matching the existing 32-bit architecture were used. The package manifest records 23 selected packages and their indexed SHA-256 checksums. An additional diagnostic `strace` package was used transiently during investigation; it is not part of the runtime manifest or stored runtime bundle.

This choice provides a compatible standard interface; it is not a modern firmware upgrade. Package downloads were checked against the official package indexes. The indexes were fetched over HTTPS; a separate signed-index verification step was not recorded.

Downloaded binaries and package indexes are cached locally under ignored `research/`. The scripts do not execute package post-install scripts against the live root filesystem or install these packages into the global opkg database.

### Runtime architecture

```text
configuration flash
  /etc/codex-luci/runtime.tar.xz
  /etc/codex-luci/runtime.sha256
  /etc/codex-luci/boot.sh
  /etc/init.d/codex-luci
       |
       | checksum verification and extraction at boot
       v
RAM: /tmp/codex-luci/
  root/         extracted packages and patched LuCI files
  cache/        separate dispatcher cache
  sessions/     separate presentation session directory
  start.sh      namespace/server launcher
  stop.sh       PID-checked server stop helper
       |
       v
uhttpd on LAN:8080 in a private mount namespace
       |
       v
existing vendor ubus/rpcd and live router configuration
```

The kernel supports mount namespaces. The downloaded `unshare` utility launches a private mount namespace, where the RAM LuCI directories cover `/usr/lib/lua/luci` and `/usr/share/luci` for the second server only. The factory server continues seeing its own original paths.

The CGI wrapper selects RAM library paths, a local presentation configuration, Bootstrap theme, English language, a private cache, and the `sysauth_codex` cookie name. The cookie differs from the factory server's cookie even though both interfaces share a host address.

Standard status discovery originally asked the shared backend to list `/www/...`, which returned the vendor's include files. The RAM JS now uses its actual `L.env.documentroot`, preventing it from attempting to load vendor-only status includes.

The separate server binds the LAN address passed by the boot helper, with port 8080. The factory server on port 80 is not restarted or replaced by this launcher.

This is presentation/process isolation, **not an isolation boundary for administrative actions**: both interfaces share the actual backend and UCI data. Standard configuration forms can affect the real router. Wi-Fi configuration should continue through the factory interface.

## 5. Three-radio Wi-Fi status adapter

The stock `luci-rpc.getWirelessDevices` response was empty, and standard LuCI misidentified the vendor radios as 802.11bg with missing channels. The vendor's `iw dev` output provided live per-interface PHY, channel, frequency, width, SSID, mode, and MLO information.

The adapter consists of:

- `model.lua`: parses driver output, reads interface flags, groups interfaces by PHY, identifies `wifiN` physical radios, and retains MLO links under their radios.
- `controller.lua`: exposes sanitized status under the inherited authenticated administrator route `/admin/status/qsdk_wifi`.
- `59_qsdk_wifi.js`: renders the three radio cards and active interface rows.
- `install.sh`: installs these into the RAM copy and removes only the old incorrect radio-card rendering from `60_wifi.js`, retaining the existing associated-stations view.
- `test.lua`: eight parser assertions covering enumeration order, MLO grouping, 6 GHz handling, SSID spacing, disabled interfaces, and missing driver output.

The collector uses a fixed read-only `iw dev` command. It does not return the raw `iwconfig` output, which can contain wireless key material. Interface names used for sysfs reads are restricted to a safe character set. Channel numbers come from the live driver, not a fixed 5 GHz formula or configured channel value.

At the final reboot check, the bands reported channels **11 / 52 / 93**, with widths **40 / 160 / 320 MHz**. Earlier readings were **1 / 52 / 89**. The configuration hashes did not change; channel selection changed across reboots, and the adapter followed the live values.

The JSON endpoint returned HTTP 403 without login and HTTP 200 after login. Browser validation checked that exactly three radio cards matched the live endpoint, the old radio cards were absent, and at least two automatic polling responses succeeded. No browser JavaScript errors were recorded in the final check.

Wi-Fi editing, client disconnection behavior, and associated-station/MLO client accuracy were not newly validated by this adapter.

## 6. Configuration persistence and boot diagnosis

### Original state

The original root consisted of read-only SquashFS at `/rom` and an overlay whose upper directory was `/tmp/root/upper`. Changes to that upper directory were in RAM.

The existing configuration volume was 8 logical eraseblocks of 126,976 bytes each: **1,015,808 bytes / 992 KiB**. A raw backup showed every byte erased (`0xff`). A read-only JFFS2 mount succeeded without changing the volume's digest.

A compressed runtime, SSH configuration, keys, boot service, and the current upper layer were prepared in RAM and backed up locally before being copied to this existing configuration filesystem. Its `.fs_state` link was set to `2` (ready), matching the inspected fstools behavior. No firmware partition was erased or rewritten.

### Why the first boot did not use it

The first persistence reboot retained the stored files but still booted with a RAM overlay. Temporary SSH was re-established through the factory interface to investigate. The SSH host key regenerated during that fresh RAM boot; it was re-verified through the authenticated interface rather than accepted blindly.

Tracing the stock `mount_root` showed that the UBI driver selected `/dev/ubi0_3` and attempted **UBIFS**, despite the stored configuration filesystem being JFFS2.

To test a workaround without changing real metadata, a private mount namespace supplied mock `/proc/mtd` and UBI name files. `strace` was configured to force every traced mount syscall to fail with EPERM. The simulated name `jffs2_rootfs_data` caused the stock utility to select `/dev/mtdblock27` with **JFFS2** instead.

The reason is specific to the inspected fstools implementation: its UBI finder requires the exact name `rootfs_data`, while its MTD finder accepts that suffix. The actual change renamed only UBI volume 3 to `jffs2_rootfs_data`. Volume ID, size, data, and the other volumes were retained. A full active UBI-container backup was copied to the PC and checksum-verified before that rename.

This is a firmware-build-specific workaround, not a general OpenWrt installation rule. The tested binaries had these SHA-256 hashes:

| Binary | SHA-256 |
| --- | --- |
| `/sbin/mount_root` | `f10d54101c35c4aa4e19ce3ea8c638ef0b02d65751be3c242af5301f97d661cd` |
| `/lib/libfstools.so` | `f4fe52b919e2fa76d21fa6e7b8d25942d8fc6239a5e214e92d6d155df4f910fc` |

### Persistent services

The next reboot mounted `/dev/mtdblock27` at `/overlay`, and the root upper/work directories moved to `/overlay/upper` and `/overlay/work`.

The stock procd-managed Dropbear service now has `enable=1`, `Interface=lan`, `Port=2222`, `PasswordAuth=0`, and `RootPasswordAuth=0`. The previously verified RSA host key and the authorized public key were preserved.

The `S99codex-luci` service checks the stored archive's SHA-256, extracts it into `/tmp`, obtains the LAN IPv4 address, and invokes the RAM launcher. It has no Internet-download dependency.

An initial boot-script failure came from `set -u`: vendor network helpers referenced optional unset cache variables. The script now disables unset-variable checking while using those helpers and reenables it afterward. A third validation reboot confirmed SSH and LuCI startup without a manual bootstrap or launch.

The stored runtime archive is **312,096 bytes**, SHA-256:

```text
d314bb555b200df5038e649a3b330eaa4cfbda2438972799a3b03d4bded7ee82
```

## 7. Verification and preserved behavior

| Check | Result |
| --- | --- |
| Root SSH after final reboot | Passed without factory-API bootstrap |
| RAM LuCI after final reboot | Boot log reported checksum OK and automatic start |
| Standard LuCI authenticated overview | Passed |
| Factory UI authenticated overview | Passed; firmware remained 1.1.1 |
| Wi-Fi status and automatic refresh | Three cards matched live driver status |
| Parser fixture assertions | 8 passed |
| Unauthenticated radio endpoint | Access denied |
| Network, wireless, firewall, system configuration | SHA-256 matched original backup |
| Dropbear configuration | Matched the intentionally requested persistent settings |
| Kernel, root filesystem, wireless firmware | Image bytes matched pre-rename UBI backup |
| Bootloader | No write operation performed |
| UBI volume sizes | Unchanged |

The firmware checker reconstructs logical image contents from the pre-rename UBI backup and compares those bytes with the current MTD views. It excludes the allocation/name metadata that was intentionally changed. This is stronger evidence than comparing whole-container hashes, which necessarily differ after metadata changes.

## 8. Space constraints and expansion options: not implemented

At the snapshot, `df` reported **992 KiB total, 912 KiB used, 80 KiB available**. The approximately 305 KiB compressed LuCI archive shares that filesystem with configuration, generated calibration/INI copies, filesystem metadata, and JFFS2 working reserves. `du` and `df` are not interchangeable because compression and filesystem reserves affect accounting.

The UBI device reported zero unallocated logical eraseblocks, but static image volumes reserved more than their current data required:

| Volume | Reserved LEBs | Allocation | Image bytes | Minimum LEBs for image |
| --- | ---: | ---: | ---: | ---: |
| `wifi_fw` | 87 | 11,046,912 bytes | 8,550,400 | 68 |
| `kernel` | 50 | 6,348,800 bytes | 4,236,708 | 34 |
| `ubi_rootfs` | 188 | 23,871,488 bytes | Not proposed for shrinking | — |
| `jffs2_rootfs_data` | 8 | 1,015,808 bytes | Writable filesystem | — |

Two estimates were explained:

1. Reduce kernel reservation to 36 LEBs, leaving two spare LEBs above its current image requirement. Grow configuration to 22 LEBs: **about 2.7 MiB total**.
2. Reduce kernel to 35 and Wi-Fi firmware to 69 LEBs, leaving one spare LEB above each image requirement. Grow configuration to 41 LEBs: **about 5 MiB total**.

These would reclaim reservation without replacing image bytes, subject to actual maintenance validation. Linux UBI supports shrinking static allocations only while keeping enough blocks for their data, and its resize path requires exclusive volume access. A maintenance plan would therefore be needed for the active configuration and mounted Wi-Fi firmware volumes.

The alternate `rootfs_1` partition and reserved bad-block pool were not proposed as ordinary free storage. Reclaiming either would have different recovery/reliability implications.

**The user requested explanation only and explicitly said not to resize yet. No resize, shrink, growth, reserve reduction, or alternate-slot change was performed.**

## 9. Session log and implementation corrections

| Step | Finding or action | Result |
| --- | --- | --- |
| Initial inspection | Read factory LuCI pages and system RPC data | Identified vendor OS, RAM overlay, and disabled SSH |
| Backup | Exported original configuration | Original retained privately; locally decoded and validated |
| Access | Tested authenticated vendor command method | Root identity confirmed |
| Bootstrap correction | Long commands timed out; temporary upload path was ACL-denied | Used short commands to install only the public key, then switched to SSH |
| RAM UI | Extracted checksum-checked standard packages | Separate server created without global opkg installation |
| Runtime correction | `nohup` absent; native UCI Lua binding absent | Used inherited HUP-ignore handling and added `libuci-lua` |
| Presentation correction | Broad cookie rename initially affected a template name | Narrowed replacement to cookie references |
| Backend-path correction | Vendor include names leaked into standard status discovery | Used the actual RAM document root |
| Wi-Fi correction | Standard backend gave missing/incorrect radio information | Added live `iw dev` adapter; corrected new asset's read permissions |
| Persistence staging | Vendor UCI alternate-directory commit left deltas unapplied | Wrote the small staged SSH config directly and validated the actual file |
| Filesystem correction | Kernel rejected `compr=zlib` | Confirmed RTIME support and used default JFFS2 mount options |
| First persistence reboot | Files survived; configuration filesystem was ignored | Diagnosed UBIFS selection through blocked-syscall tracing |
| Driver selection | Simulated suffix-name workaround privately | Renamed configuration volume after backup and validation |
| Second persistence reboot | Persistent SSH worked; LuCI helper failed strict variable checking | Adjusted boot script around vendor helper |
| Final persistence reboot | SSH, RAM UI, factory UI, and Wi-Fi polling passed | Working state retained |
| Expansion review | Calculated reclaimable static-volume padding | Explanation only; no allocation changes |
| Snapshot | Captured fresh logical backups and sanitized documentation/source | No router settings or allocations changed for the snapshot |

## 10. Backups, recovery boundaries, and repository hygiene

The ignored `private/` directory retains the original encrypted/decrypted configuration, original empty configuration-volume dump, active UBI container before rename, working logical overlay/configuration archives, SSH keys/host-key records, browser captures, and diagnostic traces.

The original named snapshot directory contains fresh configuration and overlay archives, the runtime archive, device-state capture, local SSH access material, a checksum manifest, and the Git repository bundle. Its ZIP did not embed the earlier baseline backups; the manifest referenced their separate paths. Configuration archives contain sensitive material and are not public artifacts.

The revised private snapshot `2026-12-17-be94-complete-v2` embeds those earlier baseline artifacts as well as the working logical backups. The original encrypted and decoded configuration exports represent the installed WN-7T94XR firmware's pre-change configuration. The full active UBI dump was captured after staging persistence files but before renaming the configuration volume. It is not a pristine vendor firmware installation package or a complete chip backup. See [ARTIFACTS.md](ARTIFACTS.md) for exact archive scopes.

The public source export uses an allowlist of committed text files and generic templates. It does not derive a purportedly clean flash image by deleting a few key files from the device dump. Default configuration values can be public, while a device export can additionally contain password hashes, unique Wi-Fi credentials, host/TLS private keys, identifiers, and board-specific calibration. Calibration consists of radio tuning data; it is not normally a login secret, but it should not be generalized to other units.

This is not a complete chip backup: bootloader, factory calibration partitions, and every recovery path were not captured or tested. Existing images and backups must be matched to this device and layout before any restore. No generic raw-flash restore command is offered.

Renaming the configuration volume back to its original name is a metadata reversal, but it is **not a complete uninstall**: on this firmware, the tested original name makes startup ignore the JFFS2 overlay. Factory reset or firmware upgrades may clear or change the customization. Neither was tested.

The initial persistence installer deliberately expects the original empty, exact-size configuration volume and matching private backup. It does not perform a complete bootstrap, payload build, or the later volume-name workaround. The source is a record of the work, not a one-command recipe for a fresh device.

Only authored source, sanitized state/provenance, and documentation belong in the Git snapshot. Vendor JavaScript, reference Linux/fstools source, package binaries/indexes, firmware/runtime archives, screenshots, and device captures remain in ignored local caches. No GitHub repository was created or pushed as part of this snapshot.

## References

- [Related WN-7T94XR SSH/RAM LuCI experiment](https://www.katori.dev/posts/01a0b995-3660-7279-85b9-192946188c44/) — useful software comparison, but tested firmware 2.3.1 differs from this unit's 1.1.1, and the hardware label here is WRC-BE94XS-B.
- [Official OpenWrt 19.07.10 package archive](https://archive.openwrt.org/releases/19.07.10/packages/arm_cortex-a7_neon-vfpv4/) — runtime package source.
- [fstools mount_root at the inspected package's revision](https://raw.githubusercontent.com/openwrt/fstools/84269037/mount_root.c).
- [fstools MTD finder](https://raw.githubusercontent.com/openwrt/fstools/84269037/libfstools/mtd.c) and [UBI finder](https://raw.githubusercontent.com/openwrt/fstools/84269037/libfstools/ubi.c).
- [fstools overlay state and mount logic](https://raw.githubusercontent.com/openwrt/fstools/84269037/libfstools/overlay.c).
- [Linux 5.4 UBI volume resizing](https://raw.githubusercontent.com/torvalds/linux/v5.4/drivers/mtd/ubi/vmt.c), [ioctl access requirements](https://raw.githubusercontent.com/torvalds/linux/v5.4/drivers/mtd/ubi/cdev.c), and [gluebi MTD views](https://raw.githubusercontent.com/torvalds/linux/v5.4/drivers/mtd/ubi/gluebi.c).
- [Official Breed downloads](https://breed.hackpascal.net/) — no compatible build was established here.
- [OpenWrt IPQ53xx support discussion](https://github.com/openwrt/openwrt/pull/23161) — platform work does not establish support for this board.
