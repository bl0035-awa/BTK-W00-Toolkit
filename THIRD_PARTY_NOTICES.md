# Third-party notices

This repository's own scripts and documentation are released under GPL-3.0 (see `LICENSE`). The following components are included or used:

| Component | Version / use | License | Notes |
|---|---|---|---|
| LSPrivilege | W4 exploit binary and modified source under `third_party/LSPrivilege/` | GPL-3.0-or-later; kernel CVE files GPL-2.0-only | See `third_party/licenses/LSPrivilege-NOTICE.txt` and the source `LICENSE`/`NOTICE`. |
| DCO-AL00-FullRoot-Chain | BakaSU donor assets (`kernelsu_shim_v3.ko`, `libksud.so`) | GPL-3.0 | License text in `third_party/licenses/`. |
| BakaSU | Manager `v4.2.0-rc3 (35261)`, libksud, BTK-patched kernelsu shim | GPL-3.0 | License text in `third_party/licenses/BakaSU-GPL-3.0.txt`. |
| LSPosed | `2.2.2 (7954)` release ZIP and Manager APK | GPL-3.0 | Upstream: https://github.com/LSPosed/LSPosed |
| Xposed API | API 82, compile-time API linked into `play-store-fix/PlayStoreFix.apk` | Apache-2.0 | Rovo89 / XposedBridge contributors; upstream: https://github.com/rovo89/XposedBridge; license text in `third_party/licenses/Apache-2.0.txt`. |
| Zygisk Next | `1.5.3 (880-22a1bf5-release)` | GPL-3.0 | Upstream: https://github.com/Dr-TSNG/ZygiskNext |
| Android SDK Platform-Tools | `adb.exe`, WinAPI DLLs, `NOTICE.txt` | Apache-2.0 (and component notices in NOTICE.txt) | https://developer.android.com/tools/releases/platform-tools |

The LSPrivilege `NOTICE` credits DirtyWrap research by Juan Agustin Niccolini (@agusnicco) and related prior work; those credits are preserved in `third_party/licenses/LSPrivilege-NOTICE.txt`.

No Huawei firmware, private device dumps, credentials, or personal data are included. BakaSU/LSPosed/Zygisk assets are unmodified official/upstream binaries except the BTK-adapted BakaSU kernel shim. Source for upstream projects is available from their respective projects; LSPrivilege source is included here.