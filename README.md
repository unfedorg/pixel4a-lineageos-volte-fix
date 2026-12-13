# Pixel 4a (sunfish) LineageOS VoLTE / IMS Fix for Unsupported Carriers

Enable VoLTE calls and SMS on a Pixel 4a (`sunfish`) running LineageOS when your carrier is not officially supported in Google's `CarrierSettings` or Qualcomm's modem MBN mapping (for example, SmarTone / Birdie `45406` in Hong Kong after the 3G shutdown).

## Why Pixel IMS / CarrierConfig Alone Is Not Enough

On unsupported carriers, VoLTE is blocked at **two** independent layers:

1. **Android `CarrierConfig` layer**: Because the carrier is absent from `/product/etc/CarrierSettings/`, `carrier_volte_available_bool` defaults to `false`. Android never enables VoLTE or requests IMS registration.
2. **Qualcomm Modem MBN layer**: When no carrier-specific MBN matches the SIM MCC/MNC, the modem falls back to `WildCard` (`mcfg_sw/generic/common/WildCard/Wildcard/mcfg_sw.mbn`). Modem internal logs (QMDL/QSR4) show the modem's IMS Service Manager (`ISM`) rejecting VoLTE even when the network advertises `IMS VoPS=1`:
   - `handleServingSystemChangesEvent numAvailAPNs 4,apnFound 0`
   - `allowedByPm : retvalue[0]`
   - `allowedByConfig : retvalue[0]`

Both layers must be configured:
- Persistent `CarrierConfig` overrides (`carrier_volte_available_bool=true`, etc.)
- Switching the modem MBN via `IQtiOemHook` (`oemhook0`) to a compatible commercial VoLTE MBN (e.g. `mcfg_sw/generic/SEA/ChunghwaTel/Commercial/TW/mcfg_sw.mbn` for SmarTone `45406`)

> Note: On Pixel 4a, `/vendor` is mounted tightly at 100% usage and the modem resets the active MBN back to `WildCard` on every reboot. Therefore, this tool installs a lightweight `init` oneshot service (`/system/etc/init/pixel4a_volte.rc` + `/data/adb/pixel4a_volte/`) and an `addon.d` preservation script (`/system/addon.d/90-pixel4a-volte.sh`) without modifying `/vendor` or requiring Magisk/Shizuku/Pixel IMS.

## Prerequisites

- Pixel 4a (`sunfish`) running LineageOS (`userdebug` build with **Developer options -> Rooted debugging** enabled)
- `adb` installed on your PC
- USB debugging enabled and authorized

## Quick Start (SmarTone HK `45406`)

```bash
chmod +x install.sh uninstall.sh find_mbn.sh build.sh
./install.sh
```

By default, `./install.sh` targets `45406` with `ChunghwaTel/Commercial/TW` (`edf02de85afecaddae5fe32c720ed04e29907545`), installs the boot-time service, preserves it via `addon.d`, and applies it immediately.

## Finding a Working MBN for Other Carriers

If you use a different unsupported carrier, use `find_mbn.sh` to scan candidate MBNs from `/vendor/rfs/msm/mpss/readonly/vendor/mbn/mcfg_sw/mbn_sw.txt` and detect which one achieves `isImsRegistered =true`:

```bash
# Test regional commercial MBNs (e.g., SEA/APAC, EU, etc.)
./find_mbn.sh "SEA|APAC"
```

Once `find_mbn.sh` reports a working MBN ID, install it permanently with your SIM's MCC/MNC:

```bash
./install.sh <YOUR_MCCMNC> <MBN_SHA1_ID>
```

Check your SIM's MCC/MNC with:
```bash
adb shell getprop gsm.sim.operator.numeric
```

## Uninstall

```bash
./uninstall.sh
```

Then reboot the device to return to the stock `WildCard` modem configuration.

## Rebuilding JARs from Source (Optional)

Prebuilt DEX JARs are included in `prebuilt/`. To rebuild them from `src/` (requires JDK 17+ and Android SDK):

```bash
./build.sh
```

## Notes & Disclaimer

- Tested on Pixel 4a (`sunfish`) running LineageOS 24.0 (`userdebug`).
- This script writes `pixel4a_volte.rc` and `90-pixel4a-volte.sh` to `/system`. If a future block-based OTA update rejects modified `/system` files, run `./uninstall.sh`, apply the OTA, and re-run `./install.sh`.
- Manual modem EFS edits (such as `voice_domain_pref`) are **not** required when using a compatible MBN.
- Use at your own risk; always verify voice calls, SMS, and emergency calling behavior on your carrier.
