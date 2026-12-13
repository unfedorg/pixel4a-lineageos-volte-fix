# Pixel 4a (sunfish) LineageOS VoLTE / IMS Fix for Unsupported Carriers

Enable VoLTE calls and SMS on a Pixel 4a (`sunfish`) running LineageOS when your carrier is not officially supported in Google's `CarrierSettings` or Qualcomm's modem MBN mapping (common after 3G network shutdowns).

## Why Pixel IMS / CarrierConfig Alone Is Not Enough

On unsupported carriers, VoLTE is blocked at **two** independent layers:

1. **Android `CarrierConfig` layer**: Because the carrier is absent from `/product/etc/CarrierSettings/`, `carrier_volte_available_bool` defaults to `false`. Android never enables VoLTE or requests IMS registration.
2. **Qualcomm Modem MBN layer**: When no carrier-specific MBN matches the SIM MCC/MNC, the modem falls back to `WildCard` (`mcfg_sw/generic/common/WildCard/Wildcard/mcfg_sw.mbn`). Modem internal logs (QMDL/QSR4) show the modem's IMS Service Manager (`ISM`) rejecting VoLTE even when the network advertises `IMS VoPS=1`:
   - `handleServingSystemChangesEvent numAvailAPNs 4,apnFound 0`
   - `allowedByPm : retvalue[0]`
   - `allowedByConfig : retvalue[0]`

Both layers must be configured:
- Persistent `CarrierConfig` overrides (`carrier_volte_available_bool=true`, etc.)
- Switching the modem MBN via `IQtiOemHook` (`oemhook0`) to a compatible commercial VoLTE MBN

> Note: On Pixel 4a, `/vendor` is mounted tightly at 100% usage and the modem resets the active MBN back to `WildCard` on every reboot. Therefore, this tool installs a lightweight `init` oneshot service (`/system/etc/init/pixel4a_volte.rc` + `/data/adb/pixel4a_volte/`) and an `addon.d` preservation script (`/system/addon.d/90-pixel4a-volte.sh`) without modifying `/vendor` or requiring Magisk/Shizuku/Pixel IMS.

## Prerequisites

- Pixel 4a (`sunfish`) running LineageOS (`userdebug` build with **Developer options -> Rooted debugging** enabled)
- `adb` installed on your PC
- USB debugging enabled and authorized

## Usage

Make the scripts executable first:

```bash
chmod +x install.sh uninstall.sh find_mbn.sh build.sh
```

### Step 1: Find a Compatible MBN for Your Carrier

Connect your phone via USB and run `find_mbn.sh` to scan candidate MBNs from `/vendor/rfs/msm/mpss/readonly/vendor/mbn/mcfg_sw/mbn_sw.txt`.

Start with regional candidates matching your area (for example `SEA|APAC|AUNZ`, `EU`, or `NA`), or scan all commercial/VoLTE MBNs (takes ~5–10 minutes):

```bash
# Example: scan Asia-Pacific / Oceania MBNs
./find_mbn.sh "SEA|APAC|AUNZ"

# Example: scan European MBNs
./find_mbn.sh "EU/"

# Example: scan all commercial/VoLTE MBNs
./find_mbn.sh "Commercial|VoLTE"
```

`find_mbn.sh` tests each candidate, ranks them into:
- **Recommended (`BEST`)**: `isVolteEnabled=true` and `isUtEnabled=true` (VoLTE + supplementary services)
- **Working (`GOOD`)**: `isVolteEnabled=true` (VoLTE voice enabled)
- **Partial (`PARTIAL`)**: IMS registered, but `isVolteEnabled=false` (not recommended)

At the end, it detects your current SIM's MCC/MNC and prints the exact `./install.sh` command for the best candidate.

### Step 2: Install the Boot-Time Auto-Switch

Run the `./install.sh` command suggested by `find_mbn.sh`:

```bash
./install.sh <MCCMNC> <MBN_SHA1_ID>
```

If multiple MBNs work for your carrier, test voice calls, SMS, and supplementary services (e.g. call waiting/forwarding) on each candidate and install the one that works most reliably.

## Verified Example

- **SmarTone / Birdie HK (`45406`)**:
  ```bash
  ./install.sh 45406 edf02de85afecaddae5fe32c720ed04e29907545
  ```
  (`mcfg_sw/generic/SEA/ChunghwaTel/Commercial/TW/mcfg_sw.mbn` — verified working for VoLTE voice calls, SMS, and UT on LineageOS 24.0, persisting across reboots)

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

- Tested on Pixel 4a (`sunfish`) running LineageOS 24.0 (`userdebug`). May also work on other Qualcomm-based Pixels (3 / 3a / 4 / 4a 5G / 5 / 5a) running LineageOS, but will **not** work on Tensor-based Pixels (Pixel 6 and newer).
- This script writes `pixel4a_volte.rc` and `90-pixel4a-volte.sh` to `/system`. If a future block-based OTA update rejects modified `/system` files, run `./uninstall.sh`, apply the OTA, and re-run `./install.sh`.
- Manual modem EFS edits (such as `voice_domain_pref`) are **not** required when using a compatible MBN.
- Use at your own risk; always verify voice calls, SMS, and emergency calling behavior on your carrier.
