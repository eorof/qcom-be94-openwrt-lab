# Snapshot and public-export contents

## Hardware and firmware identity

The owner identifies the exterior hardware label as **ELECOM WRC-BE94XS-B**. The running software identifies itself as **I-O DATA WN-7T94XR, firmware 1.1.1**. The lab session began in that state; it did not perform or validate a cross-flash between those product models.

## What the original private ZIP contained

`2026-12-17-persistent-ssh-ram-luci.zip` contains the current logical configuration and overlay, the stored RAM LuCI archive, local SSH access material, a device-state capture, and the original source bundle.

It **does not embed the original pre-change configuration or earlier raw dumps**. Its manifest points to those separately stored files. The original ZIP is retained unchanged as a historical snapshot.

## Revised complete private ZIP

`2026-12-17-be94-complete-v2.zip` includes:

| Artifact | Meaning |
| --- | --- |
| `baseline/factory-config-original.bin` | Original encrypted configuration export from the installed WN-7T94XR 1.1.1 firmware, before this lab's changes |
| `baseline/factory-config-original.tar.gz` | Decoded form of that same original configuration export |
| `baseline/rootfs-data.before.bin` | Original erased 992 KiB configuration-volume contents |
| `baseline/rootfs-ubi.before-rename.bin` | Active UBI-container dump captured after persistence files were staged, before the configuration-volume rename |
| `current/configuration.tar.gz` | Working configuration with persistent SSH and the LuCI boot service |
| `current/overlay.tar.gz` | Working persistent upper layer, including the runtime archive |
| `current/runtime.tar.xz` | Stored runtime that extracts into RAM at boot |
| `current/device-state.txt` | State captured from the configured device |
| `ssh/` | Local SSH private/public key and verified host-key record |
| `repository.bundle` | Updated local Git source/history bundle |
| `manifest.json` | File sizes, SHA-256 checksums, provenance, and source revision |

**No pristine manufacturer firmware 1.1.1 installation image was acquired.** A pre-change configuration export is not a factory firmware image, and the pre-rename UBI dump is not an untouched factory-state dump. Neither archive is a complete NAND/bootloader recovery image. Do not apply unit-specific settings or calibration to another router.

The complete private ZIP contains secrets, including copies inside the compressed configuration and overlay archives. Removing the top-level `ssh/` directory alone would not make it public-safe.

## Public export

`dist/qcom-be94-openwrt-lab-public/` is generated from committed, allowlisted source paths by `scripts/build-public-export.mjs`. The adjacent `.manifest.json` and `.sha256` files record the source revision and individual file checksums. Existing output folders are not overwritten. Earlier ZIP exports remain historical snapshots. It includes:

- The README, technical report, sanitized state, official package manifest, and vendor firmware-reference comparison.
- The authored SSH/RPC, RAM-runtime, Wi-Fi status, persistence, and verification helper source.
- Generic configuration examples. The SSH example is disabled until an owner installs their own authorized key.

It excludes device configuration exports and overlays, SSH keys of either kind, host-key records, password databases/hashes, TLS material, SSIDs/MACs from the captured unit, calibration, raw flash images, runtime/package binaries, browser captures, and local Git history/author metadata.

This is a **public source/rebuild kit**, not a flashable image or directly restorable device backup. Owners must supply their own keys and configuration, fetch and verify the referenced packages, and validate the storage layout for their unit. The historic persistence scripts are not a complete or universal installer.

## Why not just remove private keys from a backup?

Generic defaults such as a service port or interface name are not secrets. A device's configuration backup can nevertheless contain unique Wi-Fi credentials, password hashes, SSH host keys, TLS keys, identifiers, and board-specific files, even if its owner has never changed a setting.

Radio calibration is tuning data used to compensate for hardware variation. It is not normally an authentication credential, but it can be unit-specific and is unsuitable as a generic configuration template. The public kit avoids this ambiguity by including only reviewed source and examples, rather than publishing a partially redacted raw backup.
