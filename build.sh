#!/usr/bin/env bash
set -euo pipefail

# Rebuild prebuilt/mbnswitch.jar and prebuilt/carrieroverride.jar from src/.
# Requires javac (JDK 17+), Android SDK android.jar, and d8.

DIR="$(cd "$(dirname "$0")" && pwd)"
SDK_DIR="${ANDROID_HOME:-$HOME/Android/Sdk}"
PLATFORM_JAR="${PLATFORM_JAR:-$(ls -1 "$SDK_DIR"/platforms/android-*/android.jar | tail -n 1)}"
D8_BIN="${D8_BIN:-$(ls -1 "$SDK_DIR"/build-tools/*/d8 | tail -n 1)}"

BUILD_TMP="$DIR/.build_tmp"
rm -rf "$BUILD_TMP"
mkdir -p "$BUILD_TMP/mbn" "$BUILD_TMP/co" "$DIR/prebuilt"

echo "Using platform: $PLATFORM_JAR"
echo "Using d8:       $D8_BIN"

javac --release 17 -cp "$PLATFORM_JAR" -d "$BUILD_TMP/mbn" \
    "$DIR"/src/vendor/qti/hardware/radio/qcrilhook/V1_0/*.java \
    "$DIR/src/MbnSwitch.java"
"$D8_BIN" --output "$DIR/prebuilt/mbnswitch.jar" "$BUILD_TMP"/mbn/MbnSwitch*.class

javac --release 17 -cp "$PLATFORM_JAR" -d "$BUILD_TMP/co" \
    "$DIR/src/CarrierOverride.java"
"$D8_BIN" --output "$DIR/prebuilt/carrieroverride.jar" "$BUILD_TMP"/co/CarrierOverride.class

rm -rf "$BUILD_TMP"
echo "Built prebuilt/mbnswitch.jar and prebuilt/carrieroverride.jar"
