#!/usr/bin/env python3
"""
Rebuild prebuilt/mbnswitch.jar and prebuilt/carrieroverride.jar from src/.
Requires javac (JDK 17+), Android SDK android.jar, and d8.
"""

import os
import shutil
import subprocess
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent
SDK_DIR = Path(os.environ.get("ANDROID_HOME") or (Path.home() / "Android" / "Sdk"))

platforms = sorted((SDK_DIR / "platforms").glob("android-*/android.jar"))
d8_bins = sorted((SDK_DIR / "build-tools").glob("*/d8*"))
if not platforms or not d8_bins:
    raise SystemExit(f"Could not find android.jar or d8 under {SDK_DIR}")

platform_jar = str(platforms[-1])
d8_bin = str(d8_bins[-1])

build_tmp = BASE_DIR / ".build_tmp"
shutil.rmtree(build_tmp, ignore_errors=True)
(build_tmp / "mbn").mkdir(parents=True)
(build_tmp / "co").mkdir(parents=True)
(BASE_DIR / "prebuilt").mkdir(exist_ok=True)

print(f"Using platform: {platform_jar}")
print(f"Using d8:       {d8_bin}")

stub_srcs = [str(p) for p in (BASE_DIR / "src" / "vendor" / "qti" / "hardware" / "radio" / "qcrilhook" / "V1_0").glob("*.java")]
subprocess.run(
    ["javac", "--release", "17", "-cp", platform_jar, "-d", str(build_tmp / "mbn")]
    + stub_srcs
    + [str(BASE_DIR / "src" / "MbnSwitch.java")],
    check=True,
)
mbn_classes = [str(p) for p in (build_tmp / "mbn").glob("MbnSwitch*.class")]
subprocess.run([d8_bin, "--output", str(BASE_DIR / "prebuilt" / "mbnswitch.jar")] + mbn_classes, check=True)

subprocess.run(
    ["javac", "--release", "17", "-cp", platform_jar, "-d", str(build_tmp / "co"), str(BASE_DIR / "src" / "CarrierOverride.java")],
    check=True,
)
subprocess.run(
    [d8_bin, "--output", str(BASE_DIR / "prebuilt" / "carrieroverride.jar"), str(build_tmp / "co" / "CarrierOverride.class")],
    check=True,
)

shutil.rmtree(build_tmp, ignore_errors=True)
print("Built prebuilt/mbnswitch.jar and prebuilt/carrieroverride.jar")
