# Xiaomi Redmi Note 8 (`xiaomi-ginkgo`)

Snapdragon 665 (SM6125), 3 or 4 GB RAM, Adreno 610, 1080×2340 IPS LCD,
eMMC + microSD, single boot partition (no A/B slots). 64-bit (aarch64).
Mainline Linux 7.2.3 (stable) with the SM6125 ginkgo DTS, plus the display
patches in [`kernel/`](kernel). The stock bootloader starts the boot image
directly: no lk2nd.

Status: `port`. The kernel, device package, boot image and rootfs build with
the workflow below; hardware bring-up on a phone is still to be verified.

## Install

Cheip OS replaces Android: everything on the phone is erased. Back up first.
Never write to the `modem`, `persist` or bootloader partitions. The installer
steps are in [`install.json`](install.json). By hand:

1. Unlock the bootloader (Xiaomi Mi Unlock).
2. Start fastboot: with the phone off, hold Volume Down + Power.
3. Flash the boot image and the system image:

   ```
   fastboot flash boot boot.img
   fastboot flash userdata xiaomi-ginkgo.img
   fastboot reboot
   ```

Back to Android: flash a stock MIUI fastboot ROM.

No login and a black screen? Hold a volume key while the phone starts: that
gives the postmarketOS debug shell over USB (`telnet 172.16.42.1`). The UART is
`ttyMSM0` at 115200 baud (1.8 V).

## What's here

- [`device.json`](device.json): status and what works.
- [`install.json`](install.json): install steps for the web installer.
- [`device-xiaomi-ginkgo/`](device-xiaomi-ginkgo): the postmarketOS device
  package (`deviceinfo` with the ginkgo boot offsets, page size 4096, DTB
  `qcom/sm6125-xiaomi-ginkgo`; kernel command line). It pulls
  `firmware-qcom-adreno-a610`, `linux-firmware-ath10k` and
  `msm-firmware-loader` (loads the phone's own firmware from its Android
  partitions, read-only, at boot).
- [`pmaports/linux-xiaomi-ginkgo/`](pmaports/linux-xiaomi-ginkgo): kernel
  package `linux-xiaomi-ginkgo`, mainline Linux 7.2.3 built with the config
  fragment merged on top of `arm64` defconfig.
- [`kernel/config-xiaomi-ginkgo.fragment`](kernel/config-xiaomi-ginkgo.fragment):
  kernel options, including Waydroid support:
  `CONFIG_ANDROID=y`, `CONFIG_ANDROID_BINDER_IPC=y`,
  `CONFIG_ANDROID_BINDERFS=y`,
  `CONFIG_ANDROID_BINDER_DEVICES="binder,hwbinder,vndbinder"`,
  `CONFIG_MEMFD_CREATE=y`, `CONFIG_ZRAM=y`, plus DRM/MSM and the panel
  drivers.
- [`kernel/*.patch`](kernel): numbered patches:
  - `0001`: Tianma NT36672A 1080×2340 panel (`tianma,ginkgo-fhd-video`) in
    `panel-novatek-nt36672a.c`.
  - `0002`: Huaxing (CSOT) FT8719 panel driver (`huaxing,ginkgo-ft8719`).
  - `0003`: enables MDSS/DSI on the ginkgo DTS with the Tianma panel, and adds
    the `sm6125-xiaomi-ginkgo-huaxing.dtb` variant for Huaxing units.
- [`pkg/`](pkg): `cheip-device-xiaomi-ginkgo`, installed next to
  `postmarketos-ui-cheip`. It depends on `waydroid`, `zram-init` and `openssh`
  (`cheip-web` ships inside `cheip-shell`), sets the plain `linuxkms-*`
  backends, scale factor 3, and lets the shell user write `bl_power`.
- [`build.sh`](build.sh): puts the device package, kernel package and Cheip
  device package into pmaports, makes the checksums and builds them.

## Panels

The Redmi Note 8 ships with one of two 1080×2340 DSI panels:

- Tianma NT36672A: the default `sm6125-xiaomi-ginkgo.dtb`.
- Huaxing (CSOT) FT8719: `sm6125-xiaomi-ginkgo-huaxing.dtb`. To use it, point
  `deviceinfo_dtb` at `qcom/sm6125-xiaomi-ginkgo-huaxing` (or replace the DTB
  in the boot image) and rebuild the boot image.

The panel reset line is TLMM GPIO 90 (active low); panel bias is on the PMI632
LCDB rail. The DTS patch uses always-on fixed regulators as placeholders until
the LCDB regulator is wired to the board DTS.

## Waydroid

The kernel has Binder (with binderfs), memfd and zram built in, and
`CONFIG_RT_GROUP_SCHED` is off as Waydroid requires. The device package
installs `waydroid`, `zram-init` and `openssh` and enables their services at
boot (`waydroid-container`, `zram-init`, `sshd`). After the first boot,
initialise Waydroid on the phone (needs network):

```
waydroid init
```

## Halium

Halium (libhybris plus Android vendor HALs) runs on the Android 4.14 vendor
kernel with a Halium/Ubuntu Touch rootfs. postmarketOS dropped libhybris, and
Cheip OS needs mainline DRM/KMS and Mesa for the shell, so a Halium kernel
cannot boot this image. This port gets vendor compatibility from the mainline
drivers, `msm-firmware-loader` (the phone's own firmware, read-only) and
Waydroid on the mainline kernel.

## Building

The `Build ginkgo` workflow (`.github/workflows/build-ginkgo.yml`) runs on
pushes to `port/xiaomi-ginkgo` and by hand (`workflow_dispatch`). It builds
only the Xiaomi Redmi Note 8 image: the Cheip OS packages, the kernel and
device package through `build.sh`, then a pmbootstrap image. It uploads
`boot.img` and the rootfs image (`xiaomi-ginkgo.img`) as GitHub Actions
artifacts.
