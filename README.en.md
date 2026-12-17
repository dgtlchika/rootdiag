# rootdiag

**[日本語版 README →](README.md)**

rootdiag is a read-only diagnostic tool for checking what is visible around an Android device's root environment and helping narrow down why banking apps, Wallet, and similar apps stop working. It runs as a single POSIX shell script (`rootdiag.sh`) from Termux or an adb shell. The current shell script version is **1.2.0**.

> **Diagnostics only.** rootdiag only looks at the device's state. It does not evade or hide detection, and does not cover how to do so. It does not provide bypass instructions for individual banking apps. Its purpose is to identify which kinds of checks are likely to be triggered.

## Usage

Place `rootdiag.sh` on the device and run it:

```sh
# Termux or adb shell
sh rootdiag.sh

# Also save the results to a text file
sh rootdiag.sh --save
sh rootdiag.sh --save result.txt

# Also save the results to a machine-readable JSON file (Issue #2)
sh rootdiag.sh --json
sh rootdiag.sh --json result.json

# Compare two JSON reports and show only changes (Issue #2)
# For example, compare before and after an OS update or app installation.
# Exit codes: no changes = 0 / changes = 1 / error = 2
sh rootdiag.sh --diff old.json new.json
```

- Root access is not required. Checks that cannot be performed because of permissions or missing tools are reported as "Unverified", and the script continues.
- The tool makes no external network connections.

## Checks

Each item is reported as **Detected / Not found / Unverified / Info**:

| # | Item | Details |
|---|------|---------|
| 1 | su binaries | Common locations (such as `/system/xbin/su`) and `su` on PATH |
| 2 | Root managers and related tools | Known packages such as Magisk, KernelSU and APatch, related commands, traces under `/data/adb`, and Zygisk / LSPosed modules (name matching only) |
| 3 | Key properties | `ro.boot.verifiedbootstate`, `ro.boot.vbmeta.device_state`, `ro.boot.flash.locked`, `ro.debuggable`, `ro.build.tags`, `ro.build.type`, `ro.secure`, `ro.build.fingerprint` and `ro.build.version.security_patch` (the last two are informational) |
| 4 | SELinux | `getenforce` result (Enforcing / Permissive) |
| 5 | Developer settings | USB debugging (`adb_enabled`) and whether developer options are enabled |
| 6 | busybox / system modifications | busybox presence (informational), read-write `/system` mounts and overlay mounts |
| 7 | Play Integrity / SafetyNet | Cannot be determined on the device alone; always reported as "Unverified (server-side verdict)" |
| 8 | Google services and DRM | Presence of Google Play services and related packages (informational; genuine GMS cannot be distinguished from microG). Widevine level (L1/L3) cannot be determined from the shell and is reported as "Unverified" |
| 9 | Custom ROM traces (shell only) | Checks `ro.lineage.version`, `ro.mod.version`, `ro.cm.version`, and `org.lineageos.*` / `com.cyanogenmod.*` package names (visible names and values only) |
| 10 | Dynamic instrumentation (shell only) | Frida server/agent files in common locations, `frida`, `frida-ps` and `objection` commands, visible process names, and a TCP listener on port 27042 |

Finally, the shell version prints a categorized triage summary in Japanese for su binaries, root managers, boot state, build properties, SELinux, system modifications, developer settings, custom ROM traces, dynamic instrumentation, and Play Integrity. The custom ROM and dynamic instrumentation checks are shell-only; the APK retains its existing seven categories.

Dynamic instrumentation checks are limited to visible traces and do not cover every possible location or process. A listener on TCP port 27042 is not necessarily Frida. If some information cannot be inspected and no trace is found, the category is reported as "Unverified".

## Reading the output

- **Detected**: Something is visible to that kind of check and may be a reason an app stops working.
- **Not found**: The item was close to a stock state.
- **Unverified**: The item could not be judged, for example because of insufficient permissions or a missing command. This does not mean there is no problem.
- **Info**: A value is displayed without making a judgment (for example, the fingerprint).

Individual apps' decision logic is not public. Results are a triage aid, not a guarantee that an app will or will not work. In particular, Play Integrity / SafetyNet verdicts are server-side, so a device may be rejected even when all local items are "Not found".

## APK version (Android app)

An Android app with similar checks is also available under `app/`. Dynamic instrumentation checks are shell-only.

- Package: `com.dgtlchika.rootdiag` / version: 1.0.0 (versionCode 1)
- Requires Android 8.0 (API 26) or later.
- Tap "Run diagnostics" to see the results and a triage summary in Japanese. Results can be shared with another app or saved as text in the app-specific folder.
- It requests no permissions and makes no external network connections (offline operation).
- The APK checks only what ordinary app permissions allow. Inaccessible locations such as `/data/adb` are reported as "Unverified"; its visibility may differ from the shell version, especially adb shell.
- Only the APK obtains and displays the Widevine security level (L1/L3) using MediaDrm; the shell reports it as "Unverified". Both versions report the presence of GMS-related packages.
- Artifact: `app/rootdiag.apk` (signed release build).

![APK running on Pixel 9 Pro XL, Android 17](docs/screenshot-apk.png)

*APK running on Pixel 9 Pro XL, Android 17*

### Building

The app has no dependencies and uses Android SDK command-line tools directly instead of the Android Gradle Plugin.

```sh
# Requirements: JDK 17 and Android SDK (platform android-34 / build-tools 34.0.0)
#               signing keystore (stored securely outside the repository)
cd app
./build.sh
```

`build.sh` runs aapt2 → javac → d8 → zipalign → apksigner and verifies the signature. Toolchain and keystore paths can be overridden with environment variables (`JAVA_HOME`, `ANDROID_HOME`, `KEYSTORE`, `KEYSTORE_PASS_FILE`).

## Limitations and honest caveats

- **The shell version has not been tested on a physical device.** Development has only reached mock-environment testing (`tests/run_tests.sh`); output may differ on some devices or ROMs.
- **The APK has been tested on a Pixel 9 Pro XL (Android 17), on 2026-11-23.** Two detections (su binary and Magisk traces) matched the test device's rooted state, and four unverified items reflected app-permission limits. Signature and package information were also verified using apksigner and aapt.
- Under Termux, more items may be "Unverified" because of app permissions (for example, `/data/adb` may be inaccessible).
- Legitimate su wrappers such as Termux's `tsu` may be detected as su binaries in some environments.

## Tests

```sh
sh tests/run_tests.sh
```

Mock commands (including getprop, pm, settings and getenforce) exercise near-stock, rooted, missing-command, save/JSON/diff, custom ROM, Google service and dynamic instrumentation scenarios.

## Roadmap

- [v1.1: Key Attestation result display (APK)](https://github.com/dgtlchika/rootdiag/issues/1) — Add Key Attestation result display to the APK and move releases to Japanese and English APK flavors built from one codebase.
- [v1.2: JSON report output and run-to-run diff](https://github.com/dgtlchika/rootdiag/issues/2) — JSON report output and comparison between runs.
- [v1.3: Additional checks (Widevine level, GMS presence, Zygisk/LSPosed traces)](https://github.com/dgtlchika/rootdiag/issues/3) — Expand checks for Widevine level, GMS presence and Zygisk/LSPosed traces.

## English summary

rootdiag is an offline, read-only Android diagnostic tool, not a detection-evasion tool. Its shell output is in Japanese, and Play Integrity / SafetyNet verdicts cannot be determined locally. The APK has been tested on a physical device; the shell version has only been tested with mocks.

## License

MIT License. See [LICENSE](LICENSE).

---

## Measured baselines

Measurements on the same device (Pixel 9 Pro XL / Android 17), changing only its state:

- [Three Verified Boot states](docs/baseline-verified-boot.md) — stock locked, stock unlocked, and with spoofed properties.
- [Rooting and adding modules (Stage C–K)](docs/baseline-root-stages.md) — nine stages from immediately after Magisk rooting, adding modules one at a time.

## Related links

This tool is one of the open-source projects published by Digital Basement. Explanations of rooting, the development process and related tools are collected here:

- note (Digital Basement article index): https://note.com/sumaho_lab/n/n96ded41773ed
- BOOTH (Digital Basement): https://digital-basement.booth.pm/
- X: https://x.com/dgtl_chika
