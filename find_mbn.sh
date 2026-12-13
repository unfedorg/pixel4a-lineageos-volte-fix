#!/usr/bin/env bash
set -euo pipefail

# Test candidate Qualcomm MBNs on a connected Pixel 4a to find one that enables VoLTE/IMS.
# Usage: ./find_mbn.sh [FILTER_REGEX]
# Examples:
#   ./find_mbn.sh "SEA|APAC"
#   ./find_mbn.sh "EU/DT|EU/Vodafone"
#   ./find_mbn.sh "Commercial"

FILTER="${1:-.*}"
DIR="$(cd "$(dirname "$0")" && pwd)"
MBN_BASE="/vendor/rfs/msm/mpss/readonly/vendor/mbn"
MBN_LIST="$MBN_BASE/mcfg_sw/mbn_sw.txt"
TMP_DIR="/data/local/tmp/mbn_scan"

cleanup() {
    adb shell "rm -rf $TMP_DIR" >/dev/null 2>&1 || true
}
trap cleanup EXIT

echo "[1/4] Preparing device (adb root)..."
adb wait-for-device
adb root
adb wait-for-device

adb shell "mkdir -p $TMP_DIR"
adb push "$DIR/prebuilt/carrieroverride.jar" "$TMP_DIR/carrieroverride.jar" >/dev/null
adb push "$DIR/prebuilt/mbnswitch.jar" "$TMP_DIR/mbnswitch.jar" >/dev/null

echo "[2/4] Applying CarrierConfig override on slot 0..."
SUB_ID=$(adb shell "dumpsys isub | sed -n 's/.*id=\([0-9]*\) .*simSlotIndex=0.*/\1/p' | head -n 1" | tr -d '\r')
SUB_ID="${SUB_ID:-1}"
adb shell "CLASSPATH=$TMP_DIR/carrieroverride.jar app_process $TMP_DIR CarrierOverride $SUB_ID" >/dev/null

echo "[3/4] Collecting candidate MBNs matching: $FILTER"
CANDIDATES=$(adb shell "grep -E '$FILTER' $MBN_LIST" | tr -d '\r')
if [ -z "$CANDIDATES" ]; then
    echo "No MBNs matched filter '$FILTER'."
    exit 1
fi

COUNT=$(echo "$CANDIDATES" | wc -l | tr -d ' ')
echo "Found $COUNT candidate MBN(s). Testing each (approx 7s per MBN)..."
echo ""

BEST=()
GOOD=()
PARTIAL=()
IDX=0
while IFS= read -r rel_path <&3; do
    [ -z "$rel_path" ] && continue
    IDX=$((IDX + 1))
    mbn_id=$(adb shell -n "sha1sum $MBN_BASE/$rel_path" | awk '{print $1}' | tr -d '\r')
    printf "[%d/%d] Testing %-58s (%s) ... " "$IDX" "$COUNT" "$rel_path" "$mbn_id"

    adb shell -n "logcat -b radio -c"
    adb shell -n "CLASSPATH=$TMP_DIR/mbnswitch.jar:/system_ext/priv-app/qcrilmsgtunnel/qcrilmsgtunnel.apk app_process $TMP_DIR MbnSwitch $mbn_id" >/dev/null 2>&1
    sleep 7

    reg=$(adb shell -n "logcat -d -b radio | grep -i 'isImsRegistered =' | tail -n 1" | tr -d '\r')
    volte=$(adb shell -n "logcat -d -b radio | grep -i 'isVolteEnabled=' | tail -n 1" | tr -d '\r')
    ims_pdn=$(adb shell -n "dumpsys telephony.registry 2>/dev/null | grep -m 1 'mPreciseDataConnectionStates' | grep -o 'ApnSetting\] IMS.*state: CONNECTED' || true" | tr -d '\r')

    if echo "$volte" | grep -q "isVolteEnabled=true"; then
        if echo "$volte" | grep -q "isUtEnabled=true"; then
            echo "BEST! (VoLTE + UT enabled)"
            BEST+=("$rel_path|$mbn_id")
        else
            echo "GOOD! (VoLTE enabled, UT disabled)"
            GOOD+=("$rel_path|$mbn_id")
        fi
    elif echo "$reg" | grep -q "isImsRegistered =true" || [ -n "$ims_pdn" ]; then
        echo "PARTIAL (IMS registered, but isVolteEnabled=false)"
        PARTIAL+=("$rel_path|$mbn_id")
    else
        echo "not registered"
    fi
done 3<<< "$CANDIDATES"

CUR_MCCMNC=$(adb shell -n "getprop gsm.sim.operator.numeric" | tr -d '\r' | cut -d',' -f1)
CUR_MCCMNC="${CUR_MCCMNC:-<YOUR_MCCMNC>}"

echo ""
echo "[4/4] Summary of results (current SIM MCC/MNC: $CUR_MCCMNC):"
if [ ${#BEST[@]} -eq 0 ] && [ ${#GOOD[@]} -eq 0 ]; then
    echo "  No VoLTE-capable MBN found in this run."
    if [ ${#PARTIAL[@]} -gt 0 ]; then
        echo "  IMS-only (no VoLTE voice):"
        for item in "${PARTIAL[@]}"; do echo "    - ${item/|/ | }"; done
    fi
    echo "  Try broadening your filter (e.g. ./find_mbn.sh 'Commercial|VoLTE')."
else
    if [ ${#BEST[@]} -gt 0 ]; then
        echo "  Recommended (VoLTE + UT):"
        for item in "${BEST[@]}"; do echo "    * ${item/|/ | }"; done
    fi
    if [ ${#GOOD[@]} -gt 0 ]; then
        echo "  Working (VoLTE only):"
        for item in "${GOOD[@]}"; do echo "    + ${item/|/ | }"; done
    fi
    if [ ${#PARTIAL[@]} -gt 0 ]; then
        echo "  Partial (IMS registered, VoLTE disabled - not recommended):"
        for item in "${PARTIAL[@]}"; do echo "    - ${item/|/ | }"; done
    fi

    TOP_ENTRY="${BEST[0]:-${GOOD[0]}}"
    TOP_PATH="${TOP_ENTRY%%|*}"
    TOP_ID="${TOP_ENTRY##*|}"
    echo ""
    echo "Best candidate: $TOP_PATH"
    echo "To install permanently for your current SIM ($CUR_MCCMNC), run:"
    echo "  ./install.sh $CUR_MCCMNC $TOP_ID"
fi
