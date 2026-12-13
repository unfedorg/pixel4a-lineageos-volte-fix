#!/system/bin/sh
# Boot-time VoLTE fix for Pixel 4a (sunfish) on LineageOS.
# Applies CarrierConfig overrides and switches the Qualcomm modem MBN.

TARGET_MCCMNC="__TARGET_MCCMNC__"
TARGET_MBN_ID="__TARGET_MBN_ID__"

BASE_DIR="/data/adb/pixel4a_volte"
LOG="$BASE_DIR/boot.log"

echo "=== pixel4a_volte start: $(date) ===" > "$LOG"

# Wait up to 45s for qcrild and target SIM MCC/MNC
i=0
while [ "$i" -lt 45 ]; do
    qcril=$(getprop init.svc.vendor.qcrild)
    op=$(getprop gsm.sim.operator.numeric)
    if [ "$qcril" = "running" ] && echo "$op" | grep -q "$TARGET_MCCMNC"; then
        break
    fi
    sleep 1
    i=$((i + 1))
done

echo "Ready at i=${i}s: qcrild=$(getprop init.svc.vendor.qcrild) op=$(getprop gsm.sim.operator.numeric)" >> "$LOG"

# Only apply if the target carrier SIM is present
if ! echo "$(getprop gsm.sim.operator.numeric)" | grep -q "$TARGET_MCCMNC"; then
    echo "SIM is not $TARGET_MCCMNC, skipping." >> "$LOG"
    exit 0
fi

# Give qcrilmsgtunnel and carrier_config a moment to settle after SIM load
sleep 4

# Resolve active subId for simSlotIndex=0
SUB_ID=$(dumpsys isub | sed -n 's/.*id=\([0-9]*\) .*simSlotIndex=0.*/\1/p' | head -n 1)
[ -z "$SUB_ID" ] && SUB_ID=1

# 1. Apply persistent CarrierConfig overrides
CLASSPATH="$BASE_DIR/carrieroverride.jar" \
    /system/bin/app_process "$BASE_DIR" CarrierOverride "$SUB_ID" >> "$LOG" 2>&1

# 2. Switch modem MBN
CLASSPATH="$BASE_DIR/mbnswitch.jar:/system_ext/priv-app/qcrilmsgtunnel/qcrilmsgtunnel.apk" \
    /system/bin/app_process "$BASE_DIR" MbnSwitch "$TARGET_MBN_ID" >> "$LOG" 2>&1

echo "=== pixel4a_volte done: $(date) ===" >> "$LOG"
