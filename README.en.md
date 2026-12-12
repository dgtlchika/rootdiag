# rootdiag (English)

[日本語版はこちら / Japanese README](README.md)

**rootdiag** is a read-only diagnostic tool that shows what a rooted Android environment "looks like" from the outside — built to help narrow down why banking apps, Wallet and similar apps refuse to run on a device. It is a single POSIX shell script (`rootdiag.sh`) that runs from Termux or an adb shell, plus an APK version with similar checks.

> **Diagnostics only.** rootdiag only *looks* at the state of a device. It does not perform any detection evasion or hiding, and it does not cover techniques for either. It also does not provide per-app bypass instructions. Its purpose is triage: identifying *which kind* of check a device is likely to trip.

## Principles

- **Read-only** — it never changes any setting or file on the device.
- **No network access** — it makes no external connections of any kind.
- **No detection evasion** — no hiding, spoofing or bypass features, by design.
- **No root required** — items that cannot be read due to permissions or missing tools are reported honestly as "unverified", never as "clean".

## Usage

```sh
# Termux / adb shell
sh rootdiag.sh

# Also save the result as a text file
sh rootdiag.sh --save
sh rootdiag.sh --save result.txt

# Also save the result as JSON (machine-readable)
sh rootdiag.sh --json
sh rootdiag.sh --json result.json

# Compare two JSON reports and show only what changed
# (exit code: 0 = no changes, 1 = changes found, 2 = error)
sh rootdiag.sh --diff old.json new.json
```

## What it checks

Each item is reported as **Detected / Not found / Unverified / Info**:

| # | Item | Details |
|---|------|---------|
| 1 | su binaries | Common locations (e.g. `/system/xbin/su`) and `su` on PATH |
| 2 | Root managers & related tools | Known packages (Magisk / KernelSU / APatch families), related commands, traces under `/data/adb`, Zygisk / LSPosed module-name matching |
| 3 | Key properties | `ro.boot.verifiedbootstate`, `ro.boot.vbmeta.device_state`, `ro.boot.flash.locked`, `ro.debuggable`, `ro.build.tags`, `ro.build.type`, `ro.secure`, fingerprint & security patch level (info) |
| 4 | SELinux | `getenforce` result (Enforcing / Permissive) |
| 5 | Developer settings | USB debugging (`adb_enabled`), developer options on/off |
| 6 | busybox / system modification | busybox presence (info), `/system` mounted rw, overlay mounts |
| 7 | Play Integrity / SafetyNet | Cannot be determined on-device — always reported as "Unverified (server-side verdict)" |
| 8 | Google services & DRM | Presence of Google Play services and friends (info only; package names cannot distinguish genuine GMS from microG). The Widevine level (L1/L3) cannot be judged from a shell and is reported as "Unverified" with the reason |
| 9 | Aftermarket ROM traces (shell only) | Checks `ro.lineage.version`, `ro.mod.version`, `ro.cm.version`, and package names matching `org.lineageos.*` / `com.cyanogenmod.*` (visible names and values only) |

At the end it prints a categorized triage summary (su binaries / root managers / boot state / build properties / SELinux / system modification / developer settings / aftermarket ROM / Play Integrity). The aftermarket ROM check is shell-only; the APK retains its existing seven categories.
| 10 | Dynamic instrumentation (shell only) | Frida server/agent files in common locations, `frida`, `frida-ps` and `objection` commands, visible process names, and a TCP listener on port 27042 |

At the end it prints a categorized triage summary (su binaries / root managers / boot state / build properties / SELinux / system modification / developer settings / dynamic instrumentation / Play Integrity).

The instrumentation checks only cover visible traces, not every possible installation or process. A listener on port 27042 is not necessarily Frida. If a source cannot be inspected and no trace is found, the category is "Unverified".

**How to read the results:** "Detected" means that kind of check can see something on this device — a candidate cause when an app refuses to run. "Unverified" does *not* mean "no problem": it means the item could not be judged. App-side verdict logic is not public, so results are a triage aid, not a guarantee that any given app will or will not run. Play Integrity / SafetyNet in particular are server-side: a device can be refused even when every local item reads "Not found".

## APK version

Similar checks as a regular Android app (`app/` in this repository); the dynamic instrumentation section is shell-only:

- Package: `com.dgtlchika.rootdiag`, version 1.0.0 — Android 8.0 (API 26) or later
- **Requests no permissions at all**, and works fully offline
- Same 7 categories; locations an app cannot reach (e.g. under `/data/adb`) are reported as "Unverified"
- Verified on a real device: Pixel 9 Pro XL, Android 17 (2026-11-23)

## Honest limitations

- The **shell version has not yet been verified on a real device** — development testing so far is the bundled mock suite (`tests/run_tests.sh`). Output may differ on some devices/ROMs.
- The **APK version is device-verified** (Pixel 9 Pro XL, Android 17, 2026-11-23); its 2 detections matched the test device's rooted state, and its 4 "unverified" items were due to normal app-permission limits.
- Under Termux, more items tend to come back "Unverified" for permission reasons.

## Tests

```sh
sh tests/run_tests.sh
```

Runs mock scenarios (near-stock / rooted / missing commands / `--save` / aftermarket ROM traces, among others) against stubbed `getprop` / `pm` / `settings` / `getenforce` commands.
Runs mock scenarios for near-stock, rooted, missing-command, save/JSON/diff, Google service and instrumentation checks.

## License

MIT License. See [LICENSE](LICENSE).

---

Part of the open-source tools published by **Digital Basement**:

- note (article index): https://note.com/sumaho_lab/n/n96ded41773ed
- BOOTH: https://digital-basement.booth.pm/
- X: https://x.com/dgtl_chika
