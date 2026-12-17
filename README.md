# Qualcomm BE94 OpenWrt Lab

OpenWrt-related investigation on a unit **labelled ELECOM WRC-BE94XS-B**, currently running firmware that identifies itself as **I-O DATA WN-7T94XR 1.1.1**. The exterior label was supplied by the owner; software-reported identity was read from the device. This session did not perform or validate the cross-flash that produced that combination, and does not establish that all units of the two models are interchangeable.

The project covers vendor-firmware customization and potential future native OpenWrt work. The current implementation provides persistent, key-only SSH and a standard LuCI interface alongside the factory UI. Its compressed LuCI bundle lives in configuration flash and extracts into RAM at boot. The kernel, root filesystem image, wireless firmware images, and bootloader were not replaced.

This is a record of experiments on one unit, not a native OpenWrt port or a universal installer. The persistence scripts contain assumptions about this unit's original storage layout. Do not rerun the initial installation script on the already configured router.

## Vendor stock firmware and comparison

Official sources, checked **2026-12-17**:

| Model | Vendor firmware/support | Manuals and observed coverage |
| --- | --- | --- |
| ELECOM WRC-BE94XS-B | [Official firmware download page](https://www.elecom.co.jp/support/download/network/wireless_lan/wrc-be94xs/) lists **2.5.1**, dated 2026-10-19, as a ZIP containing a `.bin` image | [Vendor manual](https://www.elecom.co.jp/support/manual/network/wireless-lan/router/wrc-be/usersmanual/). The model matches the exterior label. The official 2.5.1 image was inspected offline. |
| I-O DATA WN-7T94XR | [Official firmware page](https://www.iodata.jp/lib/software/w/2387.htm) lists **2.5.1**, dated 2026-10-02, and older releases. The vendor ZIPs contain `.img` images. | [Current manual](https://www.iodata.jp/lib/manual/wn-7t94xr/index.html) and [1.x manual](https://www.iodata.jp/lib/manual/wn-7t94xr_fwv1/index.html). Official 1.2.5, 2.1.3, 2.2.5 and 2.5.1 were compared with the running **1.1.1** baseline. |

The two **2.5.1** images share a byte-identical FIT payload, with 16 differing bytes in the vendor/model header. Every inspected release uses OpenWrt **19.07-SNAPSHOT** and Linux **5.4.213**, with different build revisions across versions. Vendor downloads are linked in the [firmware comparison](docs/FIRMWARE-COMPARISON.md), alongside archive hashes and the evidence for the running 1.1.1 baseline.

## Working state

| Component | Verified behavior |
| --- | --- |
| Factory interface | Available on HTTP port 80 |
| SSH | Root on LAN port **2222**, public-key authentication; password login disabled |
| Standard LuCI | Available on HTTP port **8080**, using the existing factory administrator account |
| Startup | SSH and RAM LuCI returned automatically after the final validation reboot |
| Wi-Fi overview | Live status for all three radios, including channels, frequencies, widths, SSIDs, and MLO links |
| Persistent filesystem | JFFS2 at `/overlay`, backed by configuration volume `jffs2_rootfs_data` |
| Configuration capacity | **992 KiB total; 80 KiB free** at this snapshot |
| Storage expansion | Investigated only; **no volumes were resized** |

The standard interface uses **LuCI's openwrt-19.07 branch**, assembled from official OpenWrt 19.07.10 packages for `arm_cortex-a7_neon-vfpv4`. This does not upgrade the vendor kernel or QSDK drivers.

The [RAM boot checkpoint](docs/RAM-BOOT.md) records the stock U-Boot inspection, the prepared initramfs FIT, and the UART pinout and test steps. The next on-device check requires a USB-UART adapter.

The RAM interface has separate files, theme, cookies, and caches, but **shares the vendor ubus/rpcd services and live configuration**. Its Wi-Fi status adapter is read-only; the whole interface is not read-only. Continue using the factory interface for Wi-Fi configuration. Standard Wi-Fi editing and associated-station accuracy were not fixed or comprehensively validated.

## Access and operation

For the configured unit:

- Factory UI: <http://192.168.0.1/>
- Standard LuCI: <http://192.168.0.1:8080/cgi-bin/luci/>

From PowerShell in this repository:

```powershell
.\scripts\router-ssh.ps1
.\scripts\router-ssh.ps1 'df -h /overlay'
```

The helpers expect a local private key at `private/router_rsa` and a verified host-key file at `private/known_hosts`. These are deliberately excluded from Git. The helpers do not disable SSH host-key checking.

On the router, the boot service can be inspected or controlled with:

```sh
cat /tmp/codex-luci-boot.log
/etc/init.d/codex-luci start
/etc/init.d/codex-luci stop
```

Stopping the current LuCI instance does not disable its next-boot startup or stop the factory interface and SSH.

## What changed

1. Exported and inspected the original configuration; obtained root commands through an authenticated vendor management method.
2. Started temporary LAN-bound, key-only SSH using the installed Dropbear binary.
3. Built a separate standard LuCI runtime in `/tmp/codex-luci`, with a private mount namespace and its own web server.
4. Added a read-only QSDK adapter using live `iw dev` data to correct the three-radio overview and group MLO interfaces correctly.
5. Saved a compressed runtime and boot service to the existing configuration volume, and enabled the stock SSH service persistently.
6. Worked around the vendor's incorrect UBIFS selection by renaming only the configuration volume from `rootfs_data` to `jffs2_rootfs_data`. Its ID and size were retained.
7. Verified startup after reboot, both web interfaces, Wi-Fi polling, unchanged network settings, and unchanged firmware image bytes.

See [the technical report and session log](docs/TECHNICAL-REPORT.md) for the storage details, failed attempts, validation, and recovery considerations.

## Snapshot

- Recorded: **2026-12-17**, using the session/client date.
- Local Git snapshot tag: **`snapshot-2026-12-17-persistent-ssh-ram-luci`**.
- Earlier source/public-export tag: **`snapshot-2026-12-17-qcom-firmware-reference`** (before local history consolidation).
- Sanitized machine-readable state: [snapshot-state.json](docs/snapshot-state.json).
- Package versions, official download URLs, and checksums: [package-manifest.json](docs/package-manifest.json).
- Fresh logical configuration/overlay backups, runtime archive, SSH access material, and device-state capture are stored locally under the ignored directory `private/snapshots/2026-12-17-persistent-ssh-ram-luci/`.

The original ZIP contained the current configuration/overlay and runtime, but only referenced the pre-change backups stored elsewhere. The revised local private snapshot `private/snapshots/2026-12-17-be94-complete-v2/` includes both the **original pre-change 1.1.1 configuration export** and the **working SSH/LuCI state**, plus the separately labelled baseline dumps. No untouched manufacturer firmware 1.1.1 installation image was acquired; the pre-rename UBI dump was taken after persistence files had been staged and is not a pristine factory dump.

Private snapshots contain device secrets and must not be uploaded publicly. They are **not complete NAND or bootloader recovery images**.

The separate public export contains reviewed source, documentation, package provenance, and generic configuration templates. It excludes device backups, private/public SSH keys, host-key records, password hashes, certificates, calibration, and raw firmware/runtime images. It is a **source/rebuild kit, not a flashable or directly restorable backup**. See [artifact contents and privacy](docs/ARTIFACTS.md).

Build the public source folder from the committed revision with:

```powershell
node scripts/build-public-export.mjs
```

The output is `dist/qcom-be94-openwrt-lab-public/`, with a separate manifest and per-file SHA-256 list in `dist/`. The builder refuses to overwrite an existing folder; move the earlier export aside before rebuilding. Historical ZIP snapshots remain unchanged. Private device backups remain in their existing ignored folders.

## Source map

| Path | Purpose |
| --- | --- |
| `scripts/router-ssh.ps1`, `router-copy.ps1` | Verified-key SSH and legacy-SCP helpers for this unit |
| `scripts/router-rpc.ps1` | Historical authenticated management/bootstrap helper; conservative command-length guard |
| `scripts/inspect-backup.mjs` | Inspect/decrypt an original backup using locally cached vendor UI code |
| `scripts/fetch-luci.mjs` | Download and checksum-check packages using locally cached official package indexes |
| `scripts/start-luci-ram.sh`, `stop-luci-ram.sh` | Separate RAM LuCI server and namespace lifecycle |
| `scripts/wifi-status/` | Read-only radio adapter, overview view, installer, and parser fixtures |
| `scripts/persistence/boot-luci.sh`, `init-luci.sh` | Deployed persistent boot service |
| `scripts/persistence/prepare.sh`, `install.sh` | Historical staging/install steps for the original empty configuration volume |
| `scripts/check-luci-browser.mjs` | Headless Edge checks for both interfaces; `--wifi-check` verifies polling and radio cards |
| `scripts/verify-configs.mjs` | Compare current settings with the private original backup; `--persistent-ssh` accepts the intended SSH change |
| `scripts/persistence/verify-firmware.mjs` | Compare firmware image bytes against the private pre-rename UBI backup |
| `scripts/build-public-export.mjs` | Build and audit a source-only public folder from committed allowlisted paths |
| `templates/` | Generic examples, with SSH disabled until an owner installs their own key |

The recorded workstation used PowerShell 7, Node.js 24, Windows OpenSSH, `curl.exe`, `tar.exe`, and Edge for browser checks. Download caches and device-specific files are intentionally not included; a fresh clone alone is not a ready-to-run installer.
