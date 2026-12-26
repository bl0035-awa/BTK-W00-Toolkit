**简体中文** | [English](README.en.md) | [繁體中文](README.zh-Hant.md)

# BTK-W00 Toolkit

[![license: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-blue?style=flat)](LICENSE) ![language: PowerShell](https://img.shields.io/badge/language-PowerShell-blue?style=flat) ![platform: Windows / Android 12](https://img.shields.io/badge/platform-Windows%20%2F%20Android%2012-blue?style=flat) ![device: BTK-W00](https://img.shields.io/badge/device-BTK--W00-blue?style=flat) ![root: BakaSU + LSPosed](https://img.shields.io/badge/root-BakaSU%20%2B%20LSPosed-blue?style=flat)

华为 MatePad 11.5 2023（`BTK-W00`，HarmonyOS 4.2 / Android 12，内核 `5.10.136-gdbc3851d0f01-dirty`）的临时 root 工具包，附带一个 Windows HWT 主题安装器。

> 仅限在自己的设备上使用。root 是临时的，每次重启都会消失。漏洞利用可能导致设备崩溃或重启，也可能造成数据丢失。每次干净开机只能尝试一次漏洞利用。

## 内容

- `btk-root/` — Windows 一键临时 root 工具（LSPrivilege W4 + BakaSU 延迟加载），包含 KASLR 偏移测量、profile 生成、ADB 和 BakaSU 资源。
- `hwt-installer/` — 使用 root 的 Windows `.hwt` 主题安装器（GUI、拖放 BAT、CLI）。
- `play-store-fix/` — 实验性 LSPosed 模块，用于修复以普通用户应用安装的 Google Play 商店、GMS 和 GSF 的特权权限问题及 Play 商店安装失败。需要临时 root 和 LSPosed。
- `btk-root/modules/` — 可选的 LSPosed 2.2.2 和 Zygisk Next 1.5.3 发布 ZIP，以及 LSPosed Manager APK。
- `third_party/LSPrivilege/` — 用于构建 W4 漏洞利用程序的 LSPrivilege 源码。
- `third_party/licenses/` — 第三方声明和许可证文本。
- `LICENSE`、`THIRD_PARTY_NOTICES.md`、`DISCLAIMER.md`。

## Root 快速开始

1. 开启 USB 调试并连接 BTK-W00，确认 `adb devices` 能看到设备。工具也自带 `platform-tools\adb.exe`。
2. 双击 `btk-root\Root-BTK.bat`，按提示输入 `YES`。`Prepare-Root.bat` 只测量偏移、生成并推送文件，不会触发漏洞利用。
3. 工具会使用设备上的 `simpleperf` 测量 KASLR 偏移，在已验证的基础 profile 中修改 `kernel_phys_load`，推送漏洞利用程序、root 脚本和 BakaSU 资源，通过 `adb shell -t` 执行一次 W4 漏洞利用，然后验证 BakaSU 的 `su` 是否可用。
4. 重新 root 后，如果需要重新激活已经安装的 LSPosed/Zygisk 模块，运行 `btk-root\Activate-Modules.bat`（调用 `libksud.so soft-reboot`）。
5. 如果漏洞利用失败，**不要在同一次开机中再次运行**。重启平板后再运行工具。

常用参数（传给 BAT/PowerShell）：`-Serial <serial>`、`-Force`、`-PrepareOnly`、`-ActivateOnly`、`-SelfTest`。工具只会自动选择 BTK-W00，并拒绝其他设备。

## HWT 安装器

运行 `hwt-installer\Install-HWT-Drop.bat` 并将 `.hwt` 文件拖到其上，或使用 `Install-HWT.bat` / `Install-HWT-CLI.bat`。需要 root。详情见 `hwt-installer\README.txt`。

## Play 商店 / GMS 修复（实验性）

`play-store-fix/PlayStoreFix.apk` 是一个 LSPosed 模块，用于修复以普通用户应用安装的 Play 商店、GMS 和 GSF。它绕过特权权限崩溃、Google 账号设置卡住和 Play 商店安装会话被错误终止的问题（这些应用在 BTK-W00 上缺少系统特权）。需要临时 root、LSPosed 和模块的 `system` 作用域。已知限制、写死的 Google UID、测试版本和安装步骤见 [`play-store-fix/README.md`](play-store-fix/README.md)。

## Root 链说明

- 用于搜索偏移的内核文本范围：`0xffffffc010000000`..`0xffffffc011830000`，按 2 MB 对齐。
- 基础 profile 中 `slide=0x1149a00000` 对应的 `kernel_phys_load` 为 `0x51d9a00000`；对于测得的偏移 `s`，该字段写入 `s + 0x4090000000`。
- W4 通过 `empty_zero_page=0x280e300` 写入 `sig_enforce`；root 交接脚本会 insmod 适配 BTK 的 BakaSU shim 并进行延迟加载。
- boot-id 标记会阻止在同一次开机中第二次尝试漏洞利用。

## 许可证

GPL-3.0。见 `LICENSE`、`THIRD_PARTY_NOTICES.md` 和 `DISCLAIMER.md`。第三方组件仍受各自许可证约束；相关声明位于 `third_party/licenses/` 和随附的发布压缩包中。
