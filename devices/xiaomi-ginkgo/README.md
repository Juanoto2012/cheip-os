# Xiaomi Redmi Note 8 (`xiaomi-ginkgo`)

Snapdragon 665 (SM6125), 3 or 4 GB RAM, Adreno 610, 1080×2340 IPS LCD,
eMMC + microSD, single boot partition (no A/B slots). 64-bit (aarch64).
Stable mainline Linux 7.2.3 from the postmarketOS SM61x5 kernel tree
(`sm61x5-mainline/linux` v7.2.3-r2) with the Cheip OS config fragment and
the patches in [`kernel/`](kernel). The stock bootloader starts the boot image
directly: no lk2nd.

Status: `port`. The kernel package, device package, boot image and rootfs
build with the workflow below. The daily-use stack (display, touch, Wi-Fi,
battery, CPU frequency, GPU, modem) follows the verified mainline bring-up on
the same SoC (Redmi Note 8T, willow) but still has to be checked on a Redmi
Note 8. `device.json` lists what is still missing (audio, camera, calls/SMS,
mobile data, sensors UI, suspend, fingerprint).

## Install

Cheip OS replaces Android: everything on the phone is erased. Back up first.
**Do not touch the `modem`, `vendor`, `persist`, `bluetooth` or bootloader
partitions**: the port reads its Wi-Fi, modem, GPU and touch firmware from
them (read-only, at boot). The installer steps are in
[`install.json`](install.json). By hand:

1. Unlock the bootloader (Xiaomi Mi Unlock).
2. Start fastboot: with the phone off, hold Volume Down + Power.
3. Disable verified boot and Android overlays (the Xiaomi bootloader applies
   `dtbo` overlays over the mainline DTB and drops back to fastboot if they do
   not fit):

   ```
   fastboot --disable-verification flash vbmeta vbmeta.img   # stock vbmeta
   dd if=/dev/zero of=dtbo-empty.img bs=1M count=24
   fastboot flash dtbo dtbo-empty.img
   fastboot erase misc
   ```

4. Flash the boot image and the system image, then restart:

   ```
   fastboot flash boot boot.img
   fastboot flash userdata xiaomi-ginkgo.img
   fastboot reboot
   ```

5. First boot: the `ginkgo-firmware` service copies the phone's own firmware
   from the stock partitions into `/lib/firmware`. SSH comes up on
   `172.16.42.1` (USB RNDIS). Restart once more so the built-in touch driver
   finds `novatek_ts_tianma_fw.bin`; Wi-Fi and the modem start on their own
   after that. To extract by hand: `ginkgo-firmware` as root.

Back to Android: flash a stock MIUI fastboot ROM and an empty dtbo no longer
applies.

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
  `msm-firmware-loader`.
- [`pmaports/linux-xiaomi-ginkgo/`](pmaports/linux-xiaomi-ginkgo): kernel
  package `linux-xiaomi-ginkgo`, Linux 7.2.3 from
  `sm61x5-mainline/linux` v7.2.3-r2 (SM6115/SM6125 tree, the postmarketOS
  SM61x5 kernel), built from `config-nura-qcom-sm61x5.aarch64` plus
  [`kernel/config-xiaomi-ginkgo.fragment`](kernel/config-xiaomi-ginkgo.fragment).
- [`kernel/*.patch`](kernel): numbered patches:
  - `0001`: DPU video-mode fixes for the SM6125 (no INTF programmable fetch,
    pclk from `mode->clock`, `clk_inefficiency_factor=218`, and no
    `dsi_sw_reset()` from `dsi_err_worker` during video-mode scanout).
  - `0002`: `qcom,sm6125` compatible for `qcom_pd_mapper` (PD map for
    Wi-Fi/modem).
  - `0003`: WCN3990 `ath10k` fixes for the `WLAN.HL.3.x` firmware shipped by
    the phone (single-antenna chain mask, delayed STA vdev start, thermal
    quiet off, and the empty-CAL `QMI_WLFW_INITIATE_CAL_DOWNLOAD_IND_V01`
    handshake gated on `xiaomi,ginkgo`).
  - `0004`: Tianma NT36672A 1080×2340 panel driver for ginkgo
    (`xiaomi,ginkgo-tianma-nt36672a`) with DCS 0x51 backlight and a
    touch-safe (no reset, no sleep-in) power sequence.
  - `0005`: Huaxing (CSOT) FT8719 panel driver (`huaxing,ginkgo-ft8719`).
  - `0006`: Novatek NT36xxx SPI touchscreen driver (QUP SE2, IRQ GPIO88) with
    firmware loaded from `/lib/firmware/novatek_ts_tianma_fw.bin`.
  - `0007`: PMI632 QG battery gauge (`qcom-battery`: voltage, current,
    capacity).
  - `0008`: SM6125 SoC nodes: modem (MPSS) and ADSP remoteprocs, WCN3990
    Wi-Fi, rmtfs memory, smp2p and Kryo 260 OSM cpufreq.
  - `0009`: ginkgo board: MDSS/DSI display, KTD3136/LM3697 backlight on I2C1,
    touch on SPI2, GPU (Adreno 610 with device-signed `a610_zap.mdt`
    `firmware-name`), PMI632 QG gauge, and the
    `sm6125-xiaomi-ginkgo-huaxing.dtb` variant.
  - `0010`: Kinetic KTD3136 / KTD3137 and TI LM3697 I2C WLED backlight driver
    (ported from `Huabin1010/ginkgo-mainline-linux`, including the LM3697
    brightness register fix).
- [`pkg/`](pkg): `cheip-device-xiaomi-ginkgo`, installed next to
  `postmarketos-ui-cheip`. It depends on `waydroid`, `zram-init`, `openssh`,
  `rmtfs`, `tqftpserv`, `qrtr`, `e2fsprogs-extra`, `iio-sensor-proxy`,
  `linux-firmware-ath10k` and `linux-firmware-qcom`. It ships:
  - `ginkgo-firmware`: copies the phone's own firmware read-only from the
    stock partitions into `/lib/firmware` (no blobs in git).
  - OpenRC services `ginkgo-firmware`, `ginkgo-tqftpserv`, `ginkgo-rmtfs` and
    `ginkgo-modem` (starts MPSS/ADSP after rmtfs/tqftpserv; never stops them
    at shutdown).
  - `shell.env`: Adreno 610 Freedreno (`FD_MESA_DEBUG=inorder`,
    GPU renderer), 3× scale, 56 dp notch, WebKit painting threads.
  - `91-cheip-ginkgo.rules`: lets the shell user write `bl_power`.
- [`build.sh`](build.sh): puts the device package, kernel package and Cheip
  device package into pmaports, makes the checksums and builds them.

## Panels

The Redmi Note 8 ships with one of two 1080×2340 DSI panels:

- Tianma NT36672A: the default `sm6125-xiaomi-ginkgo.dtb`, with the Novatek
  SPI touch controller.
- Huaxing (CSOT) FT8719: `sm6125-xiaomi-ginkgo-huaxing.dtb`. To use it, point
  `deviceinfo_dtb` at `qcom/sm6125-xiaomi-ginkgo-huaxing` and rebuild the boot
  image. Touch is disabled for this SKU (it uses a different touch IC).

## Firmware

No vendor blobs are in git. `ginkgo-firmware` copies them from the phone:

- `modem` partition: `modem.mdt`/`modem.b*`, `adsp.mdt`/`adsp.b*`,
  `wlanmdsp.mbn`, `bdf_c3j.bin` → `board.bin`.
- `vendor` partition: `a610_zap.*`, `novatek_ts_tianma_fw.bin` (and
  `novatek_ts_ebbg_fw.bin` if present).
- `linux-firmware-qcom` / `linux-firmware-ath10k`: `firmware-5.bin`, Adreno
  SQE, etc.

The Android partitions must be from a stock MIUI ROM for this phone.

## Daily use: status

Prepared by the stack above, **not yet verified on a ginkgo phone**:

- display (Tianma and Huaxing), brightness, screen blanking
- touch (Tianma SKU, NT36xxx SPI, host firmware download)
- battery gauge (`qcom-battery`), GPU (Adreno 610/Freedreno), CPU frequency
  (Kryo 260 OSM, 8 cores)
- Wi-Fi 2.4/5 GHz (WCN3990, `ath10k_snoc` + MPSS + pd-mapper)
- USB RNDIS + SSH, zram swap, Waydroid

Still missing: audio, camera, Bluetooth, sensors UI, calls/SMS, mobile data,
suspend, fingerprint. The modem starts and appears in ModemManager, but
calls/SMS/data are untested.

## Waydroid

The kernel has Binder (with binderfs), memfd and zram built in, and
`CONFIG_RT_GROUP_SCHED` is off as Waydroid requires. After the first boot,
initialise Waydroid on the phone (needs network):

```
waydroid init
```

## Halium

Halium (libhybris plus Android vendor HALs) runs on the Android 4.14 vendor
kernel with a Halium/Ubuntu Touch rootfs. postmarketOS dropped libhybris, and
Cheip OS needs mainline DRM/KMS and Mesa for the shell, so a Halium kernel
cannot boot this image. This port gets vendor compatibility from the mainline
drivers, the phone's own firmware (read-only) and Waydroid on the mainline
kernel.

## Building

The `Build ginkgo` workflow (`.github/workflows/build-ginkgo.yml`) runs on
pushes to `port/xiaomi-ginkgo` and by hand (`workflow_dispatch`). It builds
only the Xiaomi Redmi Note 8 image: the Cheip OS packages, the kernel and
device package through `build.sh`, then a pmbootstrap image. It uploads
`boot.img` and the rootfs image (`xiaomi-ginkgo.img`) as GitHub Actions
artifacts.
