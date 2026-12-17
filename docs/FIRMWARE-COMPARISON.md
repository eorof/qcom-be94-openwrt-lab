# Vendor firmware sources and comparison

Checked: **2026-12-17**. Project: `qcom-be94-openwrt-lab`.

This comparison separates official release-page information from observations of the running lab unit. No vendor update image was installed, executed, downloaded, or binary-compared for this documentation update. Firmware binaries are not mirrored in the source repository/public export.

## Identity and test coverage

| Item | ELECOM WRC-BE94XS-B | I-O DATA WN-7T94XR |
| --- | --- | --- |
| Relationship to this unit | Owner reports this exterior hardware label | Running firmware reports this product/hostname |
| Stock firmware tested in this session | No ELECOM-labelled release tested | Installed build reporting 1.1.1; inspected and retained |
| Official release information verified | Download page lists 2.5.1, updated 2026-10-19 | Product support route and manuals verified; current dynamic download version not confirmed |
| Publicly described package format | `wrc-be94xs_v2.5.1.zip`, containing `wrc-be94xs_v2.5.1.bin` | Manual describes `wn7t94xr_fXXX.exe`, extracting `wn7t94xr_vXXX.img` |
| Lab kernel/userspace evidence | Not established from the official ELECOM image | Linux 5.4.213; OpenWrt 19.07-SNAPSHOT/QSDK; 32-bit `arm_cortex-a7_neon-vfpv4` |
| Image equality/cross-flash compatibility | Not established | Not established |

The outer file extension does not establish the internal image format or bootloader acceptance. Similarly, matching model families or release numbers would not demonstrate image interchangeability.

## Official download and manual links

### ELECOM

- [WRC-BE94XS-B firmware download and release history](https://www.elecom.co.jp/support/download/network/wireless_lan/wrc-be94xs/).
- [WRC-BE series manual](https://www.elecom.co.jp/support/manual/network/wireless-lan/router/wrc-be/usersmanual/).
- [Vendor firmware-update instructions](https://www.elecom.co.jp/support/manual/network/wireless-lan/router/wrc-be/usersmanual/03/section02.html).

The official page lists a 40.4 MB ZIP for release 2.5.1. Its history also lists 2.3.1, 2.2.5, 1.2.5, 1.1.04, and initial release 1.0.31. These are release-page facts, not locally validated image versions. The vendor page supplies the download and its terms.

### I-O DATA

- [Stable product support/download route](https://www.iodata.jp/p/247041), currently redirecting to [the WN-7T94XR support entry](https://www.iodata.jp/lib/product/w/7830.htm).
- [Current WN-7T94XR manual](https://www.iodata.jp/lib/manual/wn-7t94xr/index.html).
- [WN-7T94XR firmware 1.x manual](https://www.iodata.jp/lib/manual/wn-7t94xr_fwv1/index.html).
- [Vendor firmware-update guidance](https://www.iodata.jp/support/qanda/answer/s30168.htm).

The manuals direct users through the product support entry and OS selector to obtain firmware. The page's dynamic software listing could not be independently retrieved reliably in this session, so no direct binary URL, current version, image size, or hash is asserted here. Indexed release announcements were not used to claim a current downloadable version. The installed 1.1.1 version was read directly from the lab unit.

## Shared-code observations from the installed build

The inspected WN-7T94XR 1.1.1 frontend contains product-dependent ELECOM and I-O DATA branches. Examples include branding, backup handling, and firmware-update helpers. The vendor backup JavaScript selects brand-dependent parameters; the firmware frontend includes a separate ELECOM helper flow and a system/sysupgrade validation flow.

This demonstrates code reuse inside the **one installed build**. It does not establish that the two vendors' currently distributed images have the same kernel, partition geometry, signature policy, board data, or upgrade behavior. Embedded backup parameters and raw vendor JavaScript remain outside the public export.

The running software identifies the platform as `qcom,ipq5332-ap-mi01.6`. The `qcom` project prefix reflects this reported Qualcomm platform; no chip marking or PCB revision was independently examined.

## What the private backups actually represent

- The original encrypted/decoded 1.1.1 backups are **pre-change configuration exports**, not pristine firmware installation images.
- The active UBI-container backup includes kernel/rootfs/wireless firmware bytes, but was captured after persistence files were staged and before the configuration-volume rename. It is not untouched factory state.
- There is no acquired pristine ELECOM firmware image or I-O DATA 1.1.1 manufacturer installer in the local snapshots.
- None of those device-specific dumps is included in the public source ZIP. [Archive inventory](ARTIFACTS.md).

## Future binary comparison

A meaningful image comparison would first acquire each official package through its vendor page, retain its release metadata and SHA-256, and extract it without executing a self-extracting installer. It would then compare the image container, model identifiers, board/device-tree data, kernel/rootfs components, partition assumptions, validation/signature checks, and package versions.

That work has not been performed. No flashing or firmware update is implied by these references. The working SSH/RAM-LuCI setup remains on the installed 1.1.1 firmware.
