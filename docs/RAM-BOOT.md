# BE94 RAM boot checkpoint

Recorded **2026-12-17**. The ELECOM WRC-BE94XS-B-labelled testbed is running I-O DATA WN-7T94XR **1.1.1**. The next milestone is a one-time boot of a minimal initramfs over TFTP using stock U-Boot. UBI reallocation remains pending. No attempt to transfer or boot the image on the router has been made. The PC reported zero serial ports during preparation.

## Evidence from this unit

- Read-only SSH reads of `/dev/mtd14ro` and `/dev/mtd15ro` captured `0:APPSBL` and `0:APPSBL_1`. The primary partition contains **U-Boot 2016.01**, built **2025-03-06 08:00:39 UTC**. Its strings include `tftpboot`, `bootm`, `printenv`, `bdinfo`, and an autoboot interrupt prompt. The compiled default boot command runs `aq_load_fw 0x0 && bootipq`. The captured alternate partition was all `0xff`. The live prompt, environment, and image acceptance still need verification.
- The stock 5.4.213 kernel has `CONFIG_BLK_DEV_INITRD=y`, `CONFIG_RD_GZIP=y`, and `CONFIG_KEXEC` disabled. The saved stock FIT matches the running kernel and provides an explicit `config@mi01.6`. Its default configuration points to `mi01.9`, so the probe uses the `mi01.6` kernel and board-tree pairing explicitly.
- The prepared probe is a 4,106,566-byte FIT. It uses the stock 1.1.1 ARM kernel at `0x40008000` and a minimal stock OpenWrt BusyBox userspace. Its test device tree disables `/soc/nand@79b0000` and `/soc/spi@78b5000`. The init script opens a serial shell only after `/proc/mtd` shows no MTD devices. Success prints `BE94 RAM INITRAMFS READY`.
- The probe SHA-256 is `522779d13bfdc097c864013bd1046ec082e2a6f155ebca6f81944be6b9627e96`. The FIT and initramfs were checked offline. Bootloader parsing, TFTP, the Linux handoff, and return to stock still need hardware tests.

## UART pinout

The reference is a photographed **I-O DATA WN-7T94XR** PCB. On the component side, orient the board as shown in the photo with the edge nearest you, heatsink behind the pads, the large electrolytic capacitor on the left, and the pad with the hatched corner in the silkscreen on the right. The four through-holes are in a row between those landmarks. The lab's ELECOM-labelled PCB has yet to be opened and verified. [Teardown and wiring notes](https://qiita.com/earth55/items/deeff0d9b2e1efe38f85#32-シリアルポートのはんだ付け) · [Wired PCB photo](https://qiita-image-store.s3.ap-northeast-1.amazonaws.com/0/233927/643a3cc6-857b-4fe9-b478-fa965ef35f03.jpeg)

| Position left to right in the photo | Router signal | USB-UART connection |
| --- | --- | --- |
| 1, nearest the capacitor | GND | GND. Verify continuity to a known ground with the router unpowered. |
| 2, blue wire | RX | Adapter TX, after confirming receive-only output first. |
| 3, yellow wire | TX | Adapter RX. |
| 4, hatched corner | Unidentified in the teardown | Leave disconnected. |

Use **3.3 V TTL**, **115200 baud**, **8 data bits**, **no parity**, **1 stop bit**, and no flow control. Power the router from its own supply and leave the adapter's power pin disconnected. Start with common ground and board TX to adapter RX, then add the adapter TX line once the pinout and readable output are confirmed. [Published serial settings](https://qiita.com/earth55/items/deeff0d9b2e1efe38f85#41-シリアル通信と障害の原因分析)

## Resume when an adapter is available

1. Capture a normal cold boot over UART. Verify the physical pinout, U-Boot banner, and autoboot interrupt behavior. At the prompt, record `version`, `help tftpboot`, `help bootm`, `bdinfo`, and relevant values such as `bootargs`, `loadaddr`, `ipaddr`, and `serverip`.
2. Connect the testbed and PC by Ethernet and serve only the probe FIT from a local TFTP directory. Select a staging address from the live U-Boot RAM layout, away from `0x40008000`, the decompressed kernel, and reserved or relocated memory. Use temporary environment values and a console-only kernel command line with `rdinit=/init`, without the stock UBI or rootfs arguments.
3. Load the FIT into RAM with `tftpboot`, record the byte count, and pass that staged FIT to `bootm` using its `config@1` configuration. Keep environment changes in memory and stop if U-Boot rejects the FIT. Capture the complete console output through the success marker or first error. [U-Boot FIT boot syntax](https://docs.u-boot.org/en/stable/usage/cmd/bootm.html)
4. Power-cycle into stock 1.1.1 and check the existing SSH and LuCI access. Repeat the firmware volume hashes against the recorded baseline. A successful test establishes a boot route for a later native-kernel initramfs. It leaves flash installation and UBI reallocation pending.

## Local artifacts and rebuild

The generated `be94-stock-kernel-ram-probe.itb`, its compressed cpio, `probe-manifest.json`, and both raw APPSBL reads are in the Git-ignored `research/ram-boot/` directory. The build script uses Python 3 and 7-Zip and reads `rootfs-ubi.before-rename--kernel.volume` and `rootfs-ubi.before-rename--ubi_rootfs.squashfs` from `research/factory-firmware/components/`. Those are derived locally from the saved 1.1.1 UBI backup. The existing local `research/factory-firmware/inspect_images.py` can recreate the inputs by consuming `private/rootfs-ubi.before-rename.bin`. [Probe builder](../scripts/ram-boot/build_probe.py) · [Backup inventory](ARTIFACTS.md)
