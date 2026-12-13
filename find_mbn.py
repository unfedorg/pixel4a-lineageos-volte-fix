#!/usr/bin/env python3
"""
Test all Qualcomm MBNs on a connected Pixel 4a to find which ones enable VoLTE/IMS.
Works on Windows, macOS, and Linux (requires Python 3.8+ and adb in PATH).
Usage: python3 find_mbn.py
"""

import re
import subprocess
import sys
import time
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent
MBN_BASE = "/vendor/rfs/msm/mpss/readonly/vendor/mbn"
MBN_LIST = f"{MBN_BASE}/mcfg_sw/mbn_sw.txt"
TMP_DIR = "/data/local/tmp/mbn_scan"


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
    return run_adb(["shell", cmd], check=check).stdout.strip()


def main():
    try:
        print("[1/4] Preparing device (adb root)...")
        run_adb(["wait-for-device"])
        run_adb(["root"])
        run_adb(["wait-for-device"])

        adb_shell(f"mkdir -p {TMP_DIR}")
        run_adb(["push", str(BASE_DIR / "prebuilt" / "carrieroverride.jar"), f"{TMP_DIR}/carrieroverride.jar"])
        run_adb(["push", str(BASE_DIR / "prebuilt" / "mbnswitch.jar"), f"{TMP_DIR}/mbnswitch.jar"])

        print("[2/4] Applying CarrierConfig override on slot 0...")
        isub_out = adb_shell("dumpsys isub", check=False)
        m = re.search(r"id=(\d+)\s+[^\n]*simSlotIndex=0", isub_out)
        sub_id = m.group(1) if m else "1"
        adb_shell(f"CLASSPATH={TMP_DIR}/carrieroverride.jar app_process {TMP_DIR} CarrierOverride {sub_id}")

        print("[3/4] Loading MBN list from device...")
        mbn_text = adb_shell(f"cat {MBN_LIST}")
        candidates = [line.strip() for line in mbn_text.splitlines() if line.strip()]
        if not candidates:
            print(f"Failed to read {MBN_LIST} from device.")
            sys.exit(1)

        count = len(candidates)
        est_min = (count * 8 + 59) // 60
        print(f"Found {count} MBN(s). Testing all (approx {est_min} min; mobile data will reconnect briefly)...\n")

        # Store tuples of (score, rel_path, mbn_id, caps_label)
        working = []
        partial = []

        for idx, rel_path in enumerate(candidates, 1):
            sha_out = adb_shell(f"sha1sum {MBN_BASE}/{rel_path}")
            mbn_id = sha_out.split()[0]
            print(f"[{idx}/{count}] Testing {rel_path:<58} ({mbn_id}) ... ", end="", flush=True)

            adb_shell("logcat -b radio -c", check=False)
            adb_shell(
                f"CLASSPATH={TMP_DIR}/mbnswitch.jar:/system_ext/priv-app/qcrilmsgtunnel/qcrilmsgtunnel.apk "
                f"app_process {TMP_DIR} MbnSwitch {mbn_id}",
                check=False,
            )
            time.sleep(7)

            radio_log = adb_shell("logcat -d -b radio", check=False)
            reg_lines = [l for l in radio_log.splitlines() if "isimsregistered =" in l.lower()]
            volte_lines = [l for l in radio_log.splitlines() if "isvolteenabled=" in l.lower()]
            mmtel_lines = [l for l in radio_log.splitlines() if "mmtel capabilities -" in l.lower()]

            last_reg = reg_lines[-1] if reg_lines else ""
            last_volte = volte_lines[-1] if volte_lines else ""
            last_mmtel = mmtel_lines[-1] if mmtel_lines else ""

            tel_reg = adb_shell("dumpsys telephony.registry", check=False)
            ims_pdn = bool(re.search(r"ApnSetting\] IMS.*?state: CONNECTED", tel_reg))

            has_volte = ("isVolteEnabled=true" in last_volte) or ("Voice: true" in last_mmtel)
            has_ut = ("isUtEnabled=true" in last_volte) or ("UT: true" in last_mmtel)
            has_sms = "SMS: true" in last_mmtel
            has_video = ("isVideoCallEnabled=true" in last_volte) or ("Video: true" in last_mmtel)
            has_vowifi = "isVowifiEnabled=true" in last_volte

            if has_volte:
                caps = ["VoLTE"]
                score = 10
                if has_sms:
                    caps.append("SMS")
                    score += 4
                if has_ut:
                    caps.append("UT")
                    score += 2
                if has_video:
                    caps.append("Video")
                    score += 1
                if has_vowifi:
                    caps.append("VoWiFi")
                    score += 1
                label = ", ".join(caps)
                print(f"OK [{label}]")
                working.append((score, rel_path, mbn_id, label))
            elif "isImsRegistered =true" in last_reg or ims_pdn:
                print("PARTIAL (IMS registered, but isVolteEnabled=false)")
                partial.append((rel_path, mbn_id))
            else:
                print("not registered")

        op_raw = adb_shell("getprop gsm.sim.operator.numeric", check=False)
        cur_mccmnc = op_raw.split(",")[0].strip() or "<YOUR_MCCMNC>"

        working.sort(key=lambda x: -x[0])

        print(f"\n[4/4] Summary of results (current SIM MCC/MNC: {cur_mccmnc}):")
        if not working:
            print("  No VoLTE-capable MBN found in this run.")
            if partial:
                print("  IMS-only (no VoLTE voice):")
                for path, mid in partial:
                    print(f"    - {path} | {mid}")
        else:
            print("  Working VoLTE MBNs (ranked by enabled capabilities):")
            for score, path, mid, label in working:
                print(f"    * [{label}] {path} | {mid}")
            if partial:
                print("  Partial (IMS registered, VoLTE disabled - not recommended):")
                for path, mid in partial:
                    print(f"    - {path} | {mid}")

            _, top_path, top_id, top_label = working[0]
            print(f"\nBest candidate: {top_path} [{top_label}]")
            print(f"To install permanently for your current SIM ({cur_mccmnc}), run:")
            print(f"  python3 install.py {cur_mccmnc} {top_id}")
    finally:
        run_adb(["shell", f"rm -rf {TMP_DIR}"], check=False)


if __name__ == "__main__":
    main()
