[简体中文](README.md) | **English** | [繁體中文](README.zh-Hant.md)

# Play Store / GMS permission fix

[![license: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-blue?style=flat)](../LICENSE) ![language: Java](https://img.shields.io/badge/language-Java-blue?style=flat) ![platform: Android 12](https://img.shields.io/badge/platform-Android%2012-blue?style=flat) ![framework: LSPosed / Xposed API 82](https://img.shields.io/badge/framework-LSPosed%20%2F%20Xposed%20API%2082-blue?style=flat) ![version: 1.0](https://img.shields.io/badge/version-1.0-blue?style=flat) ![root: required](https://img.shields.io/badge/root-required-blue?style=flat)

An experimental legacy-Xposed/LSPosed module for a Huawei MatePad 11.5 2023 (`BTK-W00`, HarmonyOS 4.2 / Android 12, API 31) where Google Play Store, Google Play services (GMS) and Google Services Framework (GSF) are installed as ordinary user apps. It bypasses privileged permission checks that otherwise crash the Google apps, stall Google account setup, or abort Play Store install sessions.

> **Use at your own risk.** The module runs inside `system_server` and changes permission checks for Google UIDs. It is intended only for a rooted, temporarily rooted BTK-W00 test device. A wrong setup can cause framework instability or a bootloop. There is no warranty. The root is temporary and disappears after a normal reboot.

## Tested environment

- Huawei MatePad 11.5 2023 `BTK-W00`, HarmonyOS 4.2 / Android 12 (API 31)
- BakaSU `4.2.0-rc3`, Zygisk Next `1.5.3`, LSPosed `2.2.2 (7954)`
- Google Play Store `45.1.12-29` (versionCode `84511220`), GMS `21.45.15`, GSF `12`
- Google apps remain installed under `/data/app` (not systemized)
- InxLocker `1.6`: in the tested configuration, **拦截会话安装 / session interception was turned off**. It was not the cause of the install failure; the missing install permission was.
- The Google account was signed in through the normal Play Store / GMS flow.

## Verified results on the test device

- Play Store no longer crashes at startup with `MANAGE_USERS` / `DevicePolicyManager` permission exceptions.
- Google account sign-in completes and Google Play Store loads its signed-in home page.
- The `GoogleServicesActivity` "正在核对信息…" spinner completes instead of hanging on missing `BACKUP` / `DeviceConfig` / app-ops permissions.
- Play Store self-update and Files by Google installation both finished with `INSTALL_SUCCEEDED` after the install-permission hooks.
- Previously failing install sessions (`INSTALL_FAILED_ABORTED: Session was abandoned`) were caused by Play Store lacking usable install privileges (`INSTALL_PACKAGES` denied and no declared `REQUEST_INSTALL_PACKAGES`). The module grants the associated permission checks for the Google UIDs.

## LSPosed scopes

Enable the module in LSPosed Manager and select all four scopes:

- `com.android.vending` — Play Store
- `com.google.android.gms` — Google Play services
- `com.google.android.gsf` — Google Services Framework
- `system` — system_server (`android` process)

The `system` scope is required for the install-permission, package cross-user, and system UID-permission hooks.

## Installation

1. Root the tablet with `btk-root/Root-BTK.bat` and make sure LSPosed is active.
2. Install `PlayStoreFix.apk` (ADB or a file manager).
3. In LSPosed Manager, enable **Play商店权限修复** and set the four scopes above.
4. Soft reboot the Android framework, for example with `btk-root/Activate-Modules.bat` (`libksud soft-reboot`). This preserves the temporary root.
5. On the tested setup, grant the runtime accounts permission used by GMS:

   ```sh
   adb shell su -c "pm grant com.google.android.gms android.permission.GET_ACCOUNTS"
   ```

6. Open Play Store and sign in.

After a normal (hard) reboot, the temporary root and LSPosed are gone. Re-run `btk-root/Root-BTK.bat`, then `btk-root/Activate-Modules.bat`, before opening Play Store again. The LSPosed module and its scopes are stored in `/data` and survive.

## What the module hooks

App processes (Play Store, GMS, GSF and their auxiliary processes):

- `UserManager.getUsers()`, `getUserCount()`, `getProfileParent()` — avoid `MANAGE_USERS` / `INTERACT_ACROSS_USERS` crashes for unprivileged Google apps.
- `DevicePolicyManager` owner/profile queries — return "no device/profile owner" to unprivileged callers.
- `DeviceConfig.enforceReadPermission()`, `getBoolean()` — bypass missing `READ_DEVICE_CONFIG`.
- `ActivityManager.getCurrentUser()` — return user 0 in Google processes.
- `ApplicationPackageManager.addOnPermissionsChangeListener()` — skip the privileged listener registration.
- `BackupManager.isBackupServiceActive()` — avoid the `BACKUP` permission exception in `GoogleServicesActivity`.
- `AppOpsManager.startOpNoThrow()` / `finishOp()` — allow the operation and skip privileged app-ops bookkeeping.

`system_server` (the `system` scope):

- Grants `INTERACT_ACROSS_USERS` checks in `ActivityManager.checkUidPermission()` for the Google UIDs.
- Skips `PackageManagerService$ComputerEngine.enforceCrossUserPermission()` for the Google UIDs.
- Grants `INSTALL_PACKAGES`, `DELETE_PACKAGES`, and `REQUEST_INSTALL_PACKAGES` permission checks in `PermissionManagerService` for the Google UIDs, which lets Play Store use its normal install flow.

This is a compatibility workaround, not a Google-certified installation. Play Store and GMS remain unprivileged user applications from the system's point of view.

## Device-specific UIDs

The system hooks target these UIDs from the tested BTK-W00:

- `10271` — GMS and GSF shared UID
- `10272` — Play Store

They are hard-coded in `MainHook.java`. Check your device with:

```sh
adb shell dumpsys package com.google.android.gms | grep userId=
adb shell dumpsys package com.google.android.gsf | grep userId=
adb shell dumpsys package com.android.vending | grep userId=
```

If a UID differs, edit the relevant `value == 10271 || value == 10272` checks in `MainHook.java` and rebuild. The APK in this directory is the tested build for the UIDs above.

## Known limitations

- Not a GMS systemizer. A future Play Store/GMS update may add more privileged calls and need more hooks.
- Only tested with the versions listed above. Installation on other ROMs, devices, or UID layouts is unsupported.
- The permission overrides are broad for the two Google UIDs, including package installation and deletion. Use only on a device you own.
- Requires root and LSPosed; after a hard reboot the temporary root must be restored.
- The installer-handoff behavior of InxLocker's session interception is not validated with this module. In the tested configuration it was left off; APK-file redirection to InstallerX Revived still worked.
- Package name is `com.example.playfix`; label is **Play商店权限修复**. Keep the existing package so LSPosed scopes remain compatible with an already configured device.
- The module's APK is signed with a test/debug key. Rebuild and sign with your own key if you prefer.

## Contents

| File | Description |
|---|---|
| `PlayStoreFix.apk` | Tested signed module APK, 16,851 bytes |
| `src/com/example/playfix/MainHook.java` | Module source |
| `AndroidManifest.xml` | Legacy Xposed module manifest (`xposedminversion=82`) |
| `assets/xposed_init` | Entry class: `com.example.playfix.MainHook` |

APK SHA-256:

```text
d41700e0576c4dc89079b8852ab5c18180fdfac493bf015adb796a21b21a33e8
```

## Build notes

- JDK 17/21, Android SDK platform 35 (`android.jar`), Android build-tools (`aapt2`, `d8`, `zipalign`, `apksigner`).
- Legacy Xposed API 82 (`de.robv.android.xposed:api:82`), Apache-2.0. The tested build used an `api-82.jar` obtained from the Maven artifact.
- Minimum SDK 31; the module is compiled to Java 8 bytecode and dexed with `--min-api 31`.
- Basic flow:

  ```sh
  javac -source 8 -target 8 -classpath "android.jar:api-82.jar" -d build/classes src/com/example/playfix/MainHook.java
  d8 --lib android.jar --lib api-82.jar --min-api 31 --output build/dex build/classes/com/example/playfix/*.class
  aapt2 link -o build/base.apk --manifest AndroidManifest.xml -I android.jar
  # Add build/dex/classes.dex and assets/xposed_init to build/base.apk (no compression),
  # then zipalign -f 4 and apksigner sign with your keystore.
  ```

The build uses the Xposed API included by the module at runtime. No Android SDK, API jar, keystore, or build intermediates are included in this folder.

## License

GPL-3.0; see the repository root [`LICENSE`](../LICENSE). Xposed API 82 is Apache-2.0; see [`THIRD_PARTY_NOTICES.md`](../THIRD_PARTY_NOTICES.md) and [`../third_party/licenses/Apache-2.0.txt`](../third_party/licenses/Apache-2.0.txt).
