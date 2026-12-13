#!/usr/bin/env python3
"""
Remove qcom_volte boot service and persisted files from the device.
Works on Windows, macOS, and Linux (requires Python 3.8+ and adb in PATH).
Usage: python3 uninstall.py
"""

import subprocess


def run_adb(args, check=True):
    return subprocess.run(["adb"] + args, check=check)


def main():
    print("[1/3] Waiting for device and enabling adb root...")
    run_adb(["wait-for-device"])
    run_adb(["root"])
    run_adb(["wait-for-device"])

    print("[2/3] Removing init service and addon.d script...")
    run_adb([
        "shell",
        "mount -o rw,remount / && "
        "rm -f /system/etc/init/qcom_volte.rc /system/addon.d/90-qcom-volte.sh "
        "/system/etc/init/pixel4a_volte.rc /system/addon.d/90-pixel4a-volte.sh && "
        "sync && mount -o ro,remount /",
    ])

    print("[3/3] Removing /data/adb/qcom_volte and clearing CarrierConfig overrides...")
    run_adb([
        "shell",
        "rm -rf /data/adb/qcom_volte /data/adb/pixel4a_volte && "
        "cmd phone cc clear-values -s 0 2>/dev/null || true",
    ])

    print("Uninstall complete. Reboot the device to restore default modem MBN.")


if __name__ == "__main__":
    main()
