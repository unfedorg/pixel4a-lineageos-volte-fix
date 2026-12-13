#!/usr/bin/env bash
set -euo pipefail

# Remove pixel4a_volte boot service and temporary/persisted files from the device.

echo "[1/3] Waiting for device and enabling adb root..."
adb wait-for-device
adb root
adb wait-for-device

echo "[2/3] Removing init service and addon.d script..."
adb shell "mount -o rw,remount / && rm -f /system/etc/init/pixel4a_volte.rc /system/addon.d/90-pixel4a-volte.sh && sync && mount -o ro,remount /"

echo "[3/3] Removing /data/adb/pixel4a_volte and clearing CarrierConfig overrides..."
adb shell "rm -rf /data/adb/pixel4a_volte && cmd phone cc clear-values -s 0 2>/dev/null || true"

echo "Uninstall complete. Reboot the device to restore default modem MBN."
