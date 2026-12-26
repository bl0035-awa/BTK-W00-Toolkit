[簡體中文](README.md) | [English](README.en.md) | **繁體中文**

# BTK-W00 Toolkit

[![license: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-blue?style=flat)](LICENSE) ![language: PowerShell](https://img.shields.io/badge/language-PowerShell-blue?style=flat) ![platform: Windows / Android 12](https://img.shields.io/badge/platform-Windows%20%2F%20Android%2012-blue?style=flat) ![device: BTK-W00](https://img.shields.io/badge/device-BTK--W00-blue?style=flat) ![root: BakaSU + LSPosed](https://img.shields.io/badge/root-BakaSU%20%2B%20LSPosed-blue?style=flat)

華為 MatePad 11.5 2023（`BTK-W00`，HarmonyOS 4.2 / Android 12，核心 `5.10.136-gdbc3851d0f01-dirty`）的臨時 root 工具包，附帶一個 Windows HWT 主題安裝器。

> 僅限在自己的裝置上使用。root 是臨時的，每次重啟都會消失。漏洞利用可能導致裝置崩潰或重啟，也可能造成資料遺失。每次乾淨開機只能嘗試一次漏洞利用。

## 內容

- `btk-root/` — Windows 一鍵臨時 root 工具（LSPrivilege W4 + BakaSU 延遲載入），包含 KASLR 偏移測量、profile 生成、ADB 和 BakaSU 資源。
- `hwt-installer/` — 使用 root 的 Windows `.hwt` 主題安裝器（GUI、拖放 BAT、CLI）。
- `play-store-fix/` — 實驗性 LSPosed 模組，用於修復以普通使用者應用安裝的 Google Play 商店、GMS 和 GSF 的特權權限問題及 Play 商店安裝失敗。需要臨時 root 和 LSPosed。
- `btk-root/modules/` — 可選的 LSPosed 2.2.2 和 Zygisk Next 1.5.3 釋出 ZIP，以及 LSPosed Manager APK。
- `third_party/LSPrivilege/` — 用於構建 W4 漏洞利用程式的 LSPrivilege 原始碼。
- `third_party/licenses/` — 第三方宣告和許可證文本。
- `LICENSE`、`THIRD_PARTY_NOTICES.md`、`DISCLAIMER.md`。

## Root 快速開始

1. 開啟 USB 除錯並連線 BTK-W00，確認 `adb devices` 能看到裝置。工具也自帶 `platform-tools\adb.exe`。
2. 雙擊 `btk-root\Root-BTK.bat`，按提示輸入 `YES`。`Prepare-Root.bat` 只測量偏移、生成並推送檔案，不會觸發漏洞利用。
3. 工具會使用裝置上的 `simpleperf` 測量 KASLR 偏移，在已驗證的基礎 profile 中修改 `kernel_phys_load`，推送漏洞利用程式、root 指令碼和 BakaSU 資源，通過 `adb shell -t` 執行一次 W4 漏洞利用，然後驗證 BakaSU 的 `su` 是否可用。
4. 重新 root 後，如果需要重新啟用已經安裝的 LSPosed/Zygisk 模組，執行 `btk-root\Activate-Modules.bat`（呼叫 `libksud.so soft-reboot`）。
5. 如果漏洞利用失敗，**不要在同一次開機中再次執行**。重啟平板後再執行工具。

常用引數（傳給 BAT/PowerShell）：`-Serial <serial>`、`-Force`、`-PrepareOnly`、`-ActivateOnly`、`-SelfTest`。工具只會自動選擇 BTK-W00，並拒絕其他裝置。

## HWT 安裝器

執行 `hwt-installer\Install-HWT-Drop.bat` 並將 `.hwt` 檔案拖到其上，或使用 `Install-HWT.bat` / `Install-HWT-CLI.bat`。需要 root。詳情見 `hwt-installer\README.txt`。

## Play 商店 / GMS 修復（實驗性）

`play-store-fix/PlayStoreFix.apk` 是一個 LSPosed 模組，用於修復以普通使用者應用安裝的 Play 商店、GMS 和 GSF。它繞過特權權限崩潰、Google 帳號設定卡住和 Play 商店安裝會話被錯誤終止的問題（這些應用在 BTK-W00 上缺少系統特權）。需要臨時 root、LSPosed 和模組的 `system` 作用域。已知限制、寫死的 Google UID、測試版本和安裝步驟見 [`play-store-fix/README.zh-Hant.md`](play-store-fix/README.zh-Hant.md)。

## Root 鏈說明

- 用於搜尋偏移的核心文本範圍：`0xffffffc010000000`..`0xffffffc011830000`，按 2 MB 對齊。
- 基礎 profile 中 `slide=0x1149a00000` 對應的 `kernel_phys_load` 為 `0x51d9a00000`；對於測得的偏移 `s`，該欄位寫入 `s + 0x4090000000`。
- W4 通過 `empty_zero_page=0x280e300` 寫入 `sig_enforce`；root 交接指令碼會 insmod 適配 BTK 的 BakaSU shim 並進行延遲載入。
- boot-id 標記會阻止在同一次開機中第二次嘗試漏洞利用。

## 許可證

GPL-3.0。見 `LICENSE`、`THIRD_PARTY_NOTICES.md` 和 `DISCLAIMER.md`。第三方元件仍受各自許可證約束；相關宣告位於 `third_party/licenses/` 和隨附的釋出壓縮包中。
