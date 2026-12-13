#!/usr/bin/env python3
"""
Install boot-time VoLTE fix on Pixel 4a (sunfish) running LineageOS.
Works on Windows, macOS, and Linux (requires Python 3.8+ and adb in PATH).
Usage: python3 install.py <MCCMNC> <MBN_SHA1_ID>
"""

import subprocess
import sys
import tempfile
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent
DEVICE_DIR = "/data/adb/pixel4a_volte"


def run_adb(args, check=True):
    return subprocess.run(
        ["adb"] + args,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        check=check,
    )


def adb_shell(cmd, check=True):
    res = run_adb(["shell", cmd], check=check)
    if res.stdout:
        print(res.stdout, end="")
    if res.stderr:
        print(res.stderr, end="", file=sys.stderr)
    return res


def main():
    if len(sys.argv) < 3 or not sys.argv[1].strip() or not sys.argv[2].strip():
        print(f"Usage: {sys.argv[0]} <MCCMNC> <MBN_SHA1_ID>\n")
        print("Step 1: Find a compatible MBN for your carrier:")
        print("  python3 find_mbn.py\n")
        print("Step 2: Install using your SIM MCC/MNC and the MBN SHA-1 ID printed by find_mbn.py:")
        print(f"  {sys.argv[0]} 45406 edf02de85afecaddae5fe32c720ed04e29907545")
        sys.exit(1)

    target_mccmnc = sys.argv[1].strip()
    target_mbn_id = sys.argv[2].strip()

    print("[1/6] Waiting for device and enabling adb root...")
    run_adb(["wait-for-device"])
    run_adb(["root"])
    run_adb(["wait-for-device"])

    print(f"[2/6] Preparing apply_volte.sh for MCCMNC={target_mccmnc} MBN_ID={target_mbn_id}...")
    template = (BASE_DIR / "scripts" / "apply_volte.sh").read_text(encoding="utf-8")
    rendered = (
        template.replace("__TARGET_MCCMNC__", target_mccmnc)
        .replace("__TARGET_MBN_ID__", target_mbn_id)
        .replace("\r\n", "\n")
    )

    with tempfile.NamedTemporaryFile("w", encoding="utf-8", newline="\n", delete=False) as tf:
        tf.write(rendered)
        tmp_apply = Path(tf.name)

    try:
        print(f"[3/6] Installing files to {DEVICE_DIR}/...")
        adb_shell(f"mkdir -p {DEVICE_DIR} && chmod 0700 {DEVICE_DIR}")
        run_adb(["push", str(BASE_DIR / "prebuilt" / "mbnswitch.jar"), f"{DEVICE_DIR}/mbnswitch.jar"])
        run_adb(["push", str(BASE_DIR / "prebuilt" / "carrieroverride.jar"), f"{DEVICE_DIR}/carrieroverride.jar"])
        run_adb(["push", str(tmp_apply), f"{DEVICE_DIR}/apply_volte.sh"])
        adb_shell(
            f"chmod 0644 {DEVICE_DIR}/mbnswitch.jar {DEVICE_DIR}/carrieroverride.jar && "
            f"chmod 0755 {DEVICE_DIR}/apply_volte.sh"
        )
    finally:
        tmp_apply.unlink(missing_ok=True)

    print("[4/6] Installing init service & addon.d OTA preservation...")
    adb_shell("mount -o rw,remount /")
    run_adb(["push", str(BASE_DIR / "scripts" / "pixel4a_volte.rc"), "/system/etc/init/pixel4a_volte.rc"])
    run_adb(["push", str(BASE_DIR / "scripts" / "90-pixel4a-volte.sh"), "/system/addon.d/90-pixel4a-volte.sh"])
    adb_shell(
        "chmod 0644 /system/etc/init/pixel4a_volte.rc && "
        "chmod 0755 /system/addon.d/90-pixel4a-volte.sh && "
        "restorecon /system/etc/init/pixel4a_volte.rc /system/addon.d/90-pixel4a-volte.sh && "
        "sync && mount -o ro,remount /"
    )

    print("[5/6] Applying VoLTE config now...")
    adb_shell(f"/system/bin/sh {DEVICE_DIR}/apply_volte.sh")
    print("--- boot.log ---")
    adb_shell(f"cat {DEVICE_DIR}/boot.log")

    print("[6/6] Toggling airplane mode to refresh modem IMS registration...")
    adb_shell("cmd connectivity airplane-mode enable && sleep 2 && cmd connectivity airplane-mode disable")
    print("Done! VoLTE/IMS should register within a few seconds.")


if __name__ == "__main__":
    main()
