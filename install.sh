#!/usr/bin/env bash
set -euo pipefail

# Install boot-time VoLTE fix on Pixel 4a (sunfish) running LineageOS.
# Usage: ./install.sh [MCCMNC] [MBN_SHA1_ID]
# Defaults to SmarTone HK (45406) with ChunghwaTel TW MBN (edf02de85afecaddae5fe32c720ed04e29907545).

TARGET_MCCMNC="${1:-45406}"
TARGET_MBN_ID="${2:-edf02de85afecaddae5fe32c720ed04e29907545}"

DIR="$(cd "$(dirname "$0")" && pwd)"
BASE_DIR="/data/adb/pixel4a_volte"

echo "[1/5] Waiting for device and enabling adb root..."
adb wait-for-device
adb root
adb wait-for-device

echo "[2/5] Preparing apply_volte.sh for MCCMNC=$TARGET_MCCMNC MBN_ID=$TARGET_MBN_ID..."
TMP_APPLY="$(mktemp)"
sed -e "s/__TARGET_MCCMNC__/$TARGET_MCCMNC/g" \
    -e "s/__TARGET_MBN_ID__/$TARGET_MBN_ID/g" \
    "$DIR/scripts/apply_volte.sh" > "$TMP_APPLY"

echo "[3/5] Installing files to $BASE_DIR/..."
adb shell "mkdir -p $BASE_DIR && chmod 0700 $BASE_DIR"
adb push "$DIR/prebuilt/mbnswitch.jar" "$BASE_DIR/mbnswitch.jar"
adb push "$DIR/prebuilt/carrieroverride.jar" "$BASE_DIR/carrieroverride.jar"
adb push "$TMP_APPLY" "$BASE_DIR/apply_volte.sh"
rm -f "$TMP_APPLY"
adb shell "chmod 0644 $BASE_DIR/mbnswitch.jar $BASE_DIR/carrieroverride.jar && chmod 0755 $BASE_DIR/apply_volte.sh"

echo "[4/5] Installing init service & addon.d OTA preservation..."
adb shell "mount -o rw,remount /"
adb push "$DIR/scripts/pixel4a_volte.rc" /system/etc/init/pixel4a_volte.rc
adb push "$DIR/scripts/90-pixel4a-volte.sh" /system/addon.d/90-pixel4a-volte.sh
adb shell "chmod 0644 /system/etc/init/pixel4a_volte.rc && chmod 0755 /system/addon.d/90-pixel4a-volte.sh && restorecon /system/etc/init/pixel4a_volte.rc /system/addon.d/90-pixel4a-volte.sh && sync && mount -o ro,remount /"

echo "[5/5] Applying VoLTE config now..."
adb shell "/system/bin/sh $BASE_DIR/apply_volte.sh"
echo "--- boot.log ---"
adb shell "cat $BASE_DIR/boot.log"
