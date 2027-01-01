#!/bin/sh
# Builds what the Xiaomi Redmi Note 8 (xiaomi-ginkgo, SM6125) needs besides the
# shared system: its mainline kernel package (linux-xiaomi-ginkgo), the
# postmarketOS device package and the Cheip OS device package.
#   build.sh <pmaports-dir> <repo-dir>
# pmbootstrap must be installed and initialised. Contains no vendor files.
# The Port images / Build ginkgo workflows run it before pmbootstrap install.
set -eu

HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
APORTS=${1:-}
REPO=${2:-$ROOT}
PMB=${PMB:-pmbootstrap}
[ -n "$APORTS" ] || APORTS=$($PMB config aports)

DEV=device-xiaomi-ginkgo
KERN=linux-xiaomi-ginkgo
CHIP=cheip-device-xiaomi-ginkgo
DEST="$APORTS/device/testing"

# 1. Device package: deviceinfo + kernel command line.
rm -rf "$DEST/$DEV"
cp -r "$HERE/$DEV" "$DEST/$DEV"

# 2. Kernel package: APKBUILD, base SM61x5 config, Cheip fragment and the
#    numbered patch series.
rm -rf "$DEST/$KERN"
cp -r "$HERE/pmaports/$KERN" "$DEST/$KERN"
cp "$HERE/kernel/config-nura-qcom-sm61x5.aarch64" "$DEST/$KERN/"
cp "$HERE/kernel/config-xiaomi-ginkgo.fragment" "$DEST/$KERN/"
cp "$HERE"/kernel/*.patch "$DEST/$KERN/"

# 3. Cheip OS device package (shell.env, udev rule, firmware/OpenRC services).
mkdir -p "$APORTS/cheip"
rm -rf "$APORTS/cheip/$CHIP"
cp -r "$HERE/pkg" "$APORTS/cheip/$CHIP"

# 4. Checksums for the local packages, then the kernel and device packages.
#    A mirror that fails once is tried again.
for pk in "$KERN" "$DEV" "$CHIP"; do
	$PMB checksum "$pk" || { sleep 30; $PMB checksum "$pk"; }
done
$PMB -y build --arch aarch64 "$KERN" "$DEV" "$CHIP" || {
	sleep 60
	$PMB -y build --arch aarch64 "$KERN" "$DEV" "$CHIP"
}
