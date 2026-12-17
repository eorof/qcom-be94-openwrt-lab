# Vendor firmware comparison

Checked **2026-12-17** on the unit labelled ELECOM WRC-BE94XS-B and running I-O DATA WN-7T94XR 1.1.1. The vendor release images were inspected offline. The router was queried over its existing SSH connection to confirm the baseline. UBI volume reallocation remains pending.

## Two 2.5.1 images

The ELECOM `.bin` and I-O DATA `.img` are both **47,219,120 bytes**. Of the 64 bytes at the beginning, 16 differ and encode the vendor and model identifiers (`ELECOM` / `WRC-BE94XS` and `I-ODATA` / `WN-7T94XR`). Everything from offset 64 onward matches byte for byte. That includes the full **47,219,024-byte FIT** and the identical 32-byte ASCII MD5 trailer computed over the FIT. The FIT SHA-256 is `43a0f47db37a22769b663d45894ff4a81fe375b55f3f24d7c0cb699afab25923`.

The shared FIT contains the same U-Boot, flash script, partition table image, UBI image, kernel and device trees, OpenWrt root filesystem, and radio firmware. This is a comparison of distributed bytes. Firmware acceptance and cross-flash behavior were outside the test.

## OpenWrt and kernel across releases

Every directly inspected build reports **OpenWrt 19.07-SNAPSHOT**, **Linux 5.4.213**, target **`ipq53xx/ipq53xx_32`**, and architecture **`arm_cortex-a7_neon-vfpv4`**. The vendor rebuilt the kernel and userspace on that base, as shown by different binary hashes and build revisions. The kernel build dates below come from the embedded Linux banner.

| Model and version | Published | Kernel built | OpenWrt revision | Stock packages | Rootfs SquashFS bytes |
| --- | --- | --- | --- | ---: | ---: |
| I-O DATA 1.2.5 | 2024-10-01 | 2024-09-21 | `r0-8fbf403f9` | 513 | 23,609,792 |
| I-O DATA 1.1.1 (this router) | — | 2025-03-06 | `r0-3eda9920d` | 501 | 23,744,190 |
| I-O DATA 2.1.3 | 2025-05-12 | 2025-04-21 | `r0-90f3dc838` | 489 | 28,756,890 |
| I-O DATA 2.2.5 | 2026-01-13 | 2025-12-11 | `r0-beccd64b8` | 492 | 28,994,840 |
| I-O DATA 2.5.1 | 2026-10-02 | 2026-10-01 | `r0-dab166cb4` | 492 | 28,934,454 |
| ELECOM 2.5.1 | 2026-10-19 | 2026-10-01 | `r0-dab166cb4` | 492 | 28,934,454 |

- **1.2.5 and the lab's 1.1.1.** The downloaded 1.2.5 is a bare FIT. The lab's numerically older 1.1.1 has a later embedded kernel build date. Its baseline is the saved active UBI image, corroborated during this check by matching live SHA-256 hashes for `wifi_fw`, `kernel`, and `ubi_rootfs`. The pre-change configuration export contains settings. No pristine manufacturer 1.1.1 installer has been acquired. [Backup inventory](ARTIFACTS.md).
- **2.1.3.** I-O DATA lists EasyMesh support, a redesigned setup UI, and MLO changes. The image adds a 64-byte vendor header and 32-byte trailer around the FIT and has a substantially larger root filesystem. The rootfs reservation in the vendor image grew from 188 LEBs in 1.2.5 to 228. It is 230 LEBs in 2.2.5 and 2.5.1. This describes the downloaded images. [I-O DATA release history](https://www.iodata.jp/lib/software/w/2387.htm).
- **2.2.5 to 2.5.1.** The FIT's U-Boot and UBI payloads changed. Inside UBI, the kernel and root filesystem changed. The Wi-Fi firmware volume and the `mi01.6` device tree matched byte for byte. Both images contain the same 492 package names. Of the 97 version-string differences, 96 reflect the vendor revision carried in the package version and one is the kernel package ABI identifier. The version strings alone do not establish how many packages had functional changes. I-O DATA lists fixes for reboot loops after updating and intermittent PPPoE disconnections, plus improved connection stability. ELECOM lists a communications-stability fix. [I-O DATA release history](https://www.iodata.jp/lib/software/w/2387.htm) · [ELECOM release history](https://www.elecom.co.jp/support/download/network/wireless_lan/wrc-be94xs/).
- **Across all samples.** BusyBox, procd, ubus, UCI, and netifd retain the same declared package versions. All five downloaded images carry the same Wi-Fi firmware volume, which differs from the live 1.1.1 volume. The stock package database lists Dropbear on the lab 1.1.1 and official 1.2.5 and omits it from the examined 2.x images. These are stock filesystem observations. The lab's additional RAM LuCI packages are outside this comparison.

A third-party WN-7T94XR **2.3.1** runtime report gives **`r0-1a9844982`**, OpenWrt **19.07-SNAPSHOT**, Linux **5.4.213**, and the same architecture and target. It describes a configuration export. No downloadable firmware dump was located for a byte comparison. [Third-party runtime observations](https://www.katori.dev/posts/01a0b995-3660-7279-85b9-192946188c44/#:~:text=DISTRIB_REVISION).

## Downloads and hashes

All five vendor ZIPs passed archive integrity checks. I-O DATA supplies both Windows self-extracting packages and ordinary ZIPs for the requested releases. The ordinary ZIPs were used and extracted as data. Archives, extracted images, and per-component and package reports are stored in the Git-ignored `research/factory-firmware/` directory.

| Source | Extracted image | ZIP SHA-256 | Image SHA-256 |
| --- | --- | --- | --- |
| [I-O DATA 1.2.5 ZIP](https://lib.iodata.jp/lib/soft/w/wn-7t94xr_f1_2_5.zip) | `wn-7t94xr_v1.2.5.img` | `35ae6b5db84b1f12c9f6879a28b87efd8f52da63d95ef95943df4463c987d474` | `6ea7f9ea4dfec6269db15e83b9ed69b18789d56a4f90b6b1c891a4109647b72a` |
| [I-O DATA 2.1.3 ZIP](https://lib.iodata.jp/lib/soft/w/wn-7t94xr_f2_1_3.zip) | `wn-7t94xr_v2.1.3.img` | `e3ed938544ef6fc7ef38f5267f550fbc970577104ffe44aa46aa12402ee8e41f` | `110a2d4b18ed7b9400c4d697842bddc4c5b65f5c7c06e12f67f1d8ce26b0fa82` |
| [I-O DATA 2.2.5 ZIP](https://lib.iodata.jp/lib/soft/w/wn-7t94xr_f2_2_5.zip) | `wn-7t94xr_v2.2.5.img` | `43eb548d37160e60c306c3406e12b0fbbd3016eb3591e0fba45cb187f1429c7f` | `ccff771e42093d21e625cfa7d365330fc0da9f50c068bb95613d649d0cbd8a00` |
| [I-O DATA 2.5.1 ZIP](https://lib.iodata.jp/lib/soft/w/wn-7t94xr_f2_5_1.zip) | `wn-7t94xr_v2.5.1.img` | `91d21b7c671e393ab21a7e0e4965e54f234aabc50f87e33e03884acb1816d4d6` | `d41d8afe257e6a76232959a82a6b6004660e428bfdabe6c805ecac4c7a18244d` |
| [ELECOM 2.5.1 release page](https://www.elecom.co.jp/support/download/network/wireless_lan/wrc-be94xs/) | `wrc-be94xs_v2.5.1.bin` | `a58c3b25113d5d70428d7c35a2bfda1517b7cb6b09f122e9aa086a63d5a4220f` | `da074a7e4529a613404a129501e95b62b72d9b91727862fe536d9f69fe0507ab` |
