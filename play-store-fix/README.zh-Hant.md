[簡體中文](README.md) | [English](README.en.md) | **繁體中文**

# Play 商店 / GMS 權限修復

[![license: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-blue?style=flat)](../LICENSE) ![language: Java](https://img.shields.io/badge/language-Java-blue?style=flat) ![platform: Android 12](https://img.shields.io/badge/platform-Android%2012-blue?style=flat) ![framework: LSPosed / Xposed API 82](https://img.shields.io/badge/framework-LSPosed%20%2F%20Xposed%20API%2082-blue?style=flat) ![version: 1.0](https://img.shields.io/badge/version-1.0-blue?style=flat) ![root: required](https://img.shields.io/badge/root-required-blue?style=flat)

這是一個實驗性舊版 Xposed/LSPosed 模組，適用於華為 MatePad 11.5 2023（`BTK-W00`，HarmonyOS 4.2 / Android 12，API 31）上以普通使用者應用方式安裝的 Google Play 商店、Google Play 服務（GMS）和 Google 服務框架（GSF）。它繞過會導致 Google 應用崩潰、Google 帳號設定卡住，以及 Play 商店安裝會話被終止的特權權限檢查。

> **風險自負。** 該模組執行在 `system_server` 中，並會修改針對 Google UID 的權限檢查。它僅適用於已臨時 root 的 BTK-W00 測試裝置。配置錯誤可能導致框架不穩定或卡開機迴圈。不提供任何擔保。root 是臨時的，正常重啟後即消失。

## 測試環境

- 華為 MatePad 11.5 2023 `BTK-W00`，HarmonyOS 4.2 / Android 12（API 31）
- BakaSU `4.2.0-rc3`、Zygisk Next `1.5.3`、LSPosed `2.2.2 (7954)`
- Google Play 商店 `45.1.12-29`（versionCode `84511220`）、GMS `21.45.15`、GSF `12`
- Google 應用仍以使用者應用形式安裝在 `/data/app`（未系統化）
- InxLocker `1.6`：在測試配置中，**攔截會話安裝 / session interception 處於關閉狀態**。它不是安裝失敗的原因；真正的原因是缺少安裝權限。
- Google 帳號通過正常的 Play 商店 / GMS 流程登入完成。

## 在測試裝置上已驗證的結果

- Play 商店不再因 `MANAGE_USERS` / `DevicePolicyManager` 權限異常在啟動時崩潰。
- Google 帳號登入完成，Play 商店能載入已登入首頁。
- `GoogleServicesActivity` 的“正在核對資訊…”轉圈不再因缺少 `BACKUP` / `DeviceConfig` / app-ops 權限而卡住。
- 安裝權限 hook 生效後，Play 商店自身更新和 Files by Google 安裝都完成了，結果為 `INSTALL_SUCCEEDED`。
- 此前失敗的安裝會話（`INSTALL_FAILED_ABORTED: Session was abandoned`）是因為 Play 商店缺少可用的安裝權限（`INSTALL_PACKAGES` 被拒絕，且未宣告 `REQUEST_INSTALL_PACKAGES`）。模組會為這些 Google UID 放行相關的權限檢查。

## LSPosed 作用域

在 LSPosed Manager 中啟用模組，並選中以下四個作用域：

- `com.android.vending` — Play 商店
- `com.google.android.gms` — Google Play 服務
- `com.google.android.gsf` — Google 服務框架
- `system` — system_server（`android` 程式）

安裝權限、包跨使用者查詢和系統 UID 權限相關的 hook 需要 `system` 作用域。

## 安裝

1. 使用 `btk-root/Root-BTK.bat` 對平板進行 root，並確認 LSPosed 已啟用。
2. 安裝 `PlayStoreFix.apk`（可通過 ADB 或檔案管理器）。
3. 在 LSPosed Manager 中啟用 **Play商店權限修復**，並選中上面的四個作用域。
4. 對 Android 框架執行軟重啟，例如執行 `btk-root/Activate-Modules.bat`（`libksud soft-reboot`）。這樣可以保留臨時 root。
5. 在測試環境中，為 GMS 授予帳號相關的執行時權限：

   ```sh
   adb shell su -c "pm grant com.google.android.gms android.permission.GET_ACCOUNTS"
   ```

6. 開啟 Play 商店並登入。

正常（硬）重啟後，臨時 root 和 LSPosed 都會消失。再次開啟 Play 商店前，先重新執行 `btk-root/Root-BTK.bat`，再執行 `btk-root/Activate-Modules.bat`。LSPosed 模組及其作用域儲存在 `/data` 中，重啟後仍然存在。

## 模組 hook 的內容

Google 應用程式（Play 商店、GMS、GSF 及其輔助程式）：

- `UserManager.getUsers()`、`getUserCount()`、`getProfileParent()` — 避免非特權 Google 應用因 `MANAGE_USERS` / `INTERACT_ACROSS_USERS` 權限崩潰。
- `DevicePolicyManager` 的裝置/配置所有者查詢 — 向非特權呼叫方返回“沒有裝置/配置所有者”。
- `DeviceConfig.enforceReadPermission()`、`getBoolean()` — 繞過缺少 `READ_DEVICE_CONFIG` 的限制。
- `ActivityManager.getCurrentUser()` — 在 Google 程式中返回使用者 0。
- `ApplicationPackageManager.addOnPermissionsChangeListener()` — 跳過特權權限變更監聽註冊。
- `BackupManager.isBackupServiceActive()` — 避免 `GoogleServicesActivity` 因缺少 `BACKUP` 權限而異常。
- `AppOpsManager.startOpNoThrow()` / `finishOp()` — 放行操作，跳過特權 app-ops 記錄。

`system_server`（`system` 作用域）：

- 在 `ActivityManager.checkUidPermission()` 中為 Google UID 放行 `INTERACT_ACROSS_USERS` 檢查。
- 對 Google UID 跳過 `PackageManagerService$ComputerEngine.enforceCrossUserPermission()`。
- 在 `PermissionManagerService` 中為 Google UID 放行 `INSTALL_PACKAGES`、`DELETE_PACKAGES` 和 `REQUEST_INSTALL_PACKAGES` 權限檢查，使 Play 商店可以使用正常的安裝流程。

這是一種相容性變通方案，不是 Google 認證的安裝方式。從系統的角度看，Play 商店和 GMS 仍然是非特權使用者應用。

## 裝置相關的 UID

系統 hook 針對測試 BTK-W00 上的以下 UID：

- `10271` — GMS 和 GSF 共享 UID
- `10272` — Play 商店

這些值寫死在 `MainHook.java` 中。可在自己的裝置上檢查：

```sh
adb shell dumpsys package com.google.android.gms | grep userId=
adb shell dumpsys package com.google.android.gsf | grep userId=
adb shell dumpsys package com.android.vending | grep userId=
```

如果 UID 不同，請修改 `MainHook.java` 中相應的 `value == 10271 || value == 10272` 判斷並重新構建。此目錄中的 APK 是針對上述 UID 的已測試構建。

## 已知限制

- 這不是 GMS 系統化方案。未來的 Play 商店/GMS 更新可能增加新的特權呼叫，需要補充 hook。
- 只在上面的版本組合上測試過。不支援在其他 ROM、其他裝置或其他 UID 佈局上安裝。
- 對這兩個 Google UID 的權限覆蓋範圍較寬，包括安裝和刪除軟體包。只應在自己擁有的裝置上使用。
- 需要 root 和 LSPosed；硬重啟後必須重新恢復臨時 root。
- 沒有驗證 InxLocker 的會話攔截與本模組的配合。測試配置中該功能保持關閉；APK 檔案重定向到 InstallerX Revived 仍可正常工作。
- 包名是 `com.example.playfix`，應用標籤是 **Play商店權限修復**。請保留現有包名，以免已經配置好的裝置失去 LSPosed 作用域設定。
- 模組 APK 使用除錯/測試金鑰簽名。如果你希望使用自己的金鑰，可以重新構建並簽名。

## 檔案

| 檔案 | 說明 |
|---|---|
| `PlayStoreFix.apk` | 已測試的簽名模組 APK，16,851 位元組 |
| `src/com/example/playfix/MainHook.java` | 模組原始碼 |
| `AndroidManifest.xml` | 舊版 Xposed 模組清單（`xposedminversion=82`） |
| `assets/xposed_init` | 入口類：`com.example.playfix.MainHook` |

APK SHA-256：

```text
d41700e0576c4dc89079b8852ab5c18180fdfac493bf015adb796a21b21a33e8
```

## 構建說明

- JDK 17/21、Android SDK platform 35（`android.jar`）、Android build-tools（`aapt2`、`d8`、`zipalign`、`apksigner`）。
- 舊版 Xposed API 82（`de.robv.android.xposed:api:82`），Apache-2.0。測試構建使用的是從 Maven 構件獲取的 `api-82.jar`。
- 最低 SDK 31；模組編譯為 Java 8 位元組碼，並用 `--min-api 31` 進行 dex。
- 基本流程：

  ```sh
  javac -source 8 -target 8 -classpath "android.jar:api-82.jar" -d build/classes src/com/example/playfix/MainHook.java
  d8 --lib android.jar --lib api-82.jar --min-api 31 --output build/dex build/classes/com/example/playfix/*.class
  aapt2 link -o build/base.apk --manifest AndroidManifest.xml -I android.jar
  # 將 build/dex/classes.dex 和 assets/xposed_init 以不壓縮方式加入 build/base.apk，
  # 然後執行 zipalign -f 4，並使用你的金鑰執行 apksigner sign。
  ```

模組在執行時使用已包含的 Xposed API。此目錄不包含 Android SDK、API jar、金鑰或構建中間產物。

## 許可證

GPL-3.0；見倉庫根目錄的 [`LICENSE`](../LICENSE)。Xposed API 82 使用 Apache-2.0；見 [`THIRD_PARTY_NOTICES.md`](../THIRD_PARTY_NOTICES.md) 和 `../third_party/licenses/Apache-2.0.txt`。
