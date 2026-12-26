[简体中文](README.md) | **English** | [繁體中文](README.zh-Hant.md)

# BTK-W00 Toolkit

[![license: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-blue?style=flat)](LICENSE) ![language: PowerShell](https://img.shields.io/badge/language-PowerShell-blue?style=flat) ![platform: Windows / Android 12](https://img.shields.io/badge/platform-Windows%20%2F%20Android%2012-blue?style=flat) ![device: BTK-W00](https://img.shields.io/badge/device-BTK--W00-blue?style=flat) ![root: BakaSU + LSPosed](https://img.shields.io/badge/root-BakaSU%20%2B%20LSPosed-blue?style=flat)

Temporary root toolkit for the Huawei MatePad 11.5 2023 (`BTK-W00`, HarmonyOS 4.2 / Android 12, kernel `5.10.136-gdbc3851d0f01-dirty`) plus a Windows HWT theme installer.

> For your own device only. The root is temporary and disappears on every reboot. The exploit may crash or reboot the device and can cause data loss. One exploit attempt per clean boot.

## Contents

- `btk-root/` — Windows one-click temporary root tool (LSPrivilege W4 + BakaSU late-load), KASLR slide measurement, profile generation, ADB, BakaSU assets.
- `hwt-installer/` — Windows `.hwt` theme installer using root (GUI, drag-and-drop BAT, CLI).
- `play-store-fix/` — experimental LSPosed module for the sideloaded Google Play Store, GMS and GSF (privileged-permission workarounds and Play Store installation fixes). Requires temporary root and LSPosed.
- `btk-root/modules/` — optional LSPosed 2.2.2 and Zygisk Next 1.5.3 release ZIPs plus LSPosed Manager APK.
- `third_party/LSPrivilege/` — LSPrivilege source used to build the W4 exploit binary.
- `third_party/licenses/` — third-party notices and license texts.
- `LICENSE`, `THIRD_PARTY_NOTICES.md`, `DISCLAIMER.md`.

## Root quick start

1. Connect the BTK-W00 with USB debugging enabled and confirm `adb devices` shows it. The tool also ships its own `platform-tools\adb.exe`.
2. Double-click `btk-root\Root-BTK.bat` and type `YES` when asked. `Prepare-Root.bat` only measures the slide/generates and pushes files, without triggering the exploit.
3. The tool measures the KASLR slide with the device's `simpleperf`, patches `kernel_phys_load` in the proven base profile, pushes the exploit/root script/BakaSU assets, runs the W4 exploit once through `adb shell -t`, then verifies BakaSU `su`.
4. To re-activate already installed LSPosed/Zygisk modules after rerooting, run `btk-root\Activate-Modules.bat` (calls `libksud.so soft-reboot`).
5. If the exploit fails, do **not** run it again in the same boot. Reboot the tablet and run the tool again.

Useful options (passed to the BAT/PowerShell): `-Serial <serial>`, `-Force`, `-PrepareOnly`, `-ActivateOnly`, `-SelfTest`. The tool only auto-selects a BTK-W00 and refuses other devices.

## HWT installer

Run `hwt-installer\Install-HWT-Drop.bat` and drag a `.hwt` file onto it, or use `Install-HWT.bat` / `Install-HWT-CLI.bat`. Root is required. Details are in `hwt-installer\README.txt`.

## Play Store / GMS fix (experimental)

`play-store-fix/PlayStoreFix.apk` is an LSPosed module for Play Store, GMS and GSF installed as ordinary user apps. It works around privileged-permission crashes, Google account setup stalls, and Play Store install sessions that are aborted because those apps lack system privileges on the BTK-W00. It requires temporary root, LSPosed, and the module's `system` scope. Known limitations, hard-coded Google UIDs, tested versions and installation steps are in [`play-store-fix/README.en.md`](play-store-fix/README.en.md).

## Root chain notes

- Kernel text range used for the slide search: `0xffffffc010000000`..`0xffffffc011830000`, 2 MB aligned.
- The profile base's `kernel_phys_load` for `slide=0x1149a00000` is `0x51d9a00000`; for a measured slide `s`, the field is written as `s + 0x4090000000`.
- W4 writes `sig_enforce` through `empty_zero_page=0x280e300`; the root handoff script insmods the BTK-adapted BakaSU shim and late-loads it.
- A boot-id marker blocks a second exploit attempt in the same boot.

## License

GPL-3.0. See `LICENSE`, `THIRD_PARTY_NOTICES.md` and `DISCLAIMER.md`. Third-party components remain under their own licenses; their notices are reproduced under `third_party/licenses/` and in the bundled release archives.