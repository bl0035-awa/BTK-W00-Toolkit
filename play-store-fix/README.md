**简体中文** | [English](README.en.md) | [繁體中文](README.zh-Hant.md)

# Play 商店 / GMS 权限修复

[![license: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-blue?style=flat)](../LICENSE) ![language: Java](https://img.shields.io/badge/language-Java-blue?style=flat) ![platform: Android 12](https://img.shields.io/badge/platform-Android%2012-blue?style=flat) ![framework: LSPosed / Xposed API 82](https://img.shields.io/badge/framework-LSPosed%20%2F%20Xposed%20API%2082-blue?style=flat) ![version: 1.0](https://img.shields.io/badge/version-1.0-blue?style=flat) ![root: required](https://img.shields.io/badge/root-required-blue?style=flat)

这是一个实验性旧版 Xposed/LSPosed 模块，适用于华为 MatePad 11.5 2023（`BTK-W00`，HarmonyOS 4.2 / Android 12，API 31）上以普通用户应用方式安装的 Google Play 商店、Google Play 服务（GMS）和 Google 服务框架（GSF）。它绕过会导致 Google 应用崩溃、Google 账号设置卡住，以及 Play 商店安装会话被终止的特权权限检查。

> **风险自负。** 该模块运行在 `system_server` 中，并会修改针对 Google UID 的权限检查。它仅适用于已临时 root 的 BTK-W00 测试设备。配置错误可能导致框架不稳定或卡开机循环。不提供任何担保。root 是临时的，正常重启后即消失。

## 测试环境

- 华为 MatePad 11.5 2023 `BTK-W00`，HarmonyOS 4.2 / Android 12（API 31）
- BakaSU `4.2.0-rc3`、Zygisk Next `1.5.3`、LSPosed `2.2.2 (7954)`
- Google Play 商店 `45.1.12-29`（versionCode `84511220`）、GMS `21.45.15`、GSF `12`
- Google 应用仍以用户应用形式安装在 `/data/app`（未系统化）
- InxLocker `1.6`：在测试配置中，**拦截会话安装 / session interception 处于关闭状态**。它不是安装失败的原因；真正的原因是缺少安装权限。
- Google 账号通过正常的 Play 商店 / GMS 流程登录完成。

## 在测试设备上已验证的结果

- Play 商店不再因 `MANAGE_USERS` / `DevicePolicyManager` 权限异常在启动时崩溃。
- Google 账号登录完成，Play 商店能加载已登录首页。
- `GoogleServicesActivity` 的“正在核对信息…”转圈不再因缺少 `BACKUP` / `DeviceConfig` / app-ops 权限而卡住。
- 安装权限 hook 生效后，Play 商店自身更新和 Files by Google 安装都完成了，结果为 `INSTALL_SUCCEEDED`。
- 此前失败的安装会话（`INSTALL_FAILED_ABORTED: Session was abandoned`）是因为 Play 商店缺少可用的安装权限（`INSTALL_PACKAGES` 被拒绝，且未声明 `REQUEST_INSTALL_PACKAGES`）。模块会为这些 Google UID 放行相关的权限检查。

## LSPosed 作用域

在 LSPosed Manager 中启用模块，并选中以下四个作用域：

- `com.android.vending` — Play 商店
- `com.google.android.gms` — Google Play 服务
- `com.google.android.gsf` — Google 服务框架
- `system` — system_server（`android` 进程）

安装权限、包跨用户查询和系统 UID 权限相关的 hook 需要 `system` 作用域。

## 安装

1. 使用 `btk-root/Root-BTK.bat` 对平板进行 root，并确认 LSPosed 已激活。
2. 安装 `PlayStoreFix.apk`（可通过 ADB 或文件管理器）。
3. 在 LSPosed Manager 中启用 **Play商店权限修复**，并选中上面的四个作用域。
4. 对 Android 框架执行软重启，例如运行 `btk-root/Activate-Modules.bat`（`libksud soft-reboot`）。这样可以保留临时 root。
5. 在测试环境中，为 GMS 授予账号相关的运行时权限：

   ```sh
   adb shell su -c "pm grant com.google.android.gms android.permission.GET_ACCOUNTS"
   ```

6. 打开 Play 商店并登录。

正常（硬）重启后，临时 root 和 LSPosed 都会消失。再次打开 Play 商店前，先重新运行 `btk-root/Root-BTK.bat`，再运行 `btk-root/Activate-Modules.bat`。LSPosed 模块及其作用域保存在 `/data` 中，重启后仍然存在。

## 模块 hook 的内容

Google 应用进程（Play 商店、GMS、GSF 及其辅助进程）：

- `UserManager.getUsers()`、`getUserCount()`、`getProfileParent()` — 避免非特权 Google 应用因 `MANAGE_USERS` / `INTERACT_ACROSS_USERS` 权限崩溃。
- `DevicePolicyManager` 的设备/配置所有者查询 — 向非特权调用方返回“没有设备/配置所有者”。
- `DeviceConfig.enforceReadPermission()`、`getBoolean()` — 绕过缺少 `READ_DEVICE_CONFIG` 的限制。
- `ActivityManager.getCurrentUser()` — 在 Google 进程中返回用户 0。
- `ApplicationPackageManager.addOnPermissionsChangeListener()` — 跳过特权权限变更监听注册。
- `BackupManager.isBackupServiceActive()` — 避免 `GoogleServicesActivity` 因缺少 `BACKUP` 权限而异常。
- `AppOpsManager.startOpNoThrow()` / `finishOp()` — 放行操作，跳过特权 app-ops 记录。

`system_server`（`system` 作用域）：

- 在 `ActivityManager.checkUidPermission()` 中为 Google UID 放行 `INTERACT_ACROSS_USERS` 检查。
- 对 Google UID 跳过 `PackageManagerService$ComputerEngine.enforceCrossUserPermission()`。
- 在 `PermissionManagerService` 中为 Google UID 放行 `INSTALL_PACKAGES`、`DELETE_PACKAGES` 和 `REQUEST_INSTALL_PACKAGES` 权限检查，使 Play 商店可以使用正常的安装流程。

这是一种兼容性变通方案，不是 Google 认证的安装方式。从系统的角度看，Play 商店和 GMS 仍然是非特权用户应用。

## 设备相关的 UID

系统 hook 针对测试 BTK-W00 上的以下 UID：

- `10271` — GMS 和 GSF 共享 UID
- `10272` — Play 商店

这些值写死在 `MainHook.java` 中。可在自己的设备上检查：

```sh
adb shell dumpsys package com.google.android.gms | grep userId=
adb shell dumpsys package com.google.android.gsf | grep userId=
adb shell dumpsys package com.android.vending | grep userId=
```

如果 UID 不同，请修改 `MainHook.java` 中相应的 `value == 10271 || value == 10272` 判断并重新构建。此目录中的 APK 是针对上述 UID 的已测试构建。

## 已知限制

- 这不是 GMS 系统化方案。未来的 Play 商店/GMS 更新可能增加新的特权调用，需要补充 hook。
- 只在上面的版本组合上测试过。不支持在其他 ROM、其他设备或其他 UID 布局上安装。
- 对这两个 Google UID 的权限覆盖范围较宽，包括安装和删除软件包。只应在自己拥有的设备上使用。
- 需要 root 和 LSPosed；硬重启后必须重新恢复临时 root。
- 没有验证 InxLocker 的会话拦截与本模块的配合。测试配置中该功能保持关闭；APK 文件重定向到 InstallerX Revived 仍可正常工作。
- 包名是 `com.example.playfix`，应用标签是 **Play商店权限修复**。请保留现有包名，以免已经配置好的设备失去 LSPosed 作用域设置。
- 模块 APK 使用调试/测试密钥签名。如果你希望使用自己的密钥，可以重新构建并签名。

## 文件

| 文件 | 说明 |
|---|---|
| `PlayStoreFix.apk` | 已测试的签名模块 APK，16,851 字节 |
| `src/com/example/playfix/MainHook.java` | 模块源码 |
| `AndroidManifest.xml` | 旧版 Xposed 模块清单（`xposedminversion=82`） |
| `assets/xposed_init` | 入口类：`com.example.playfix.MainHook` |

APK SHA-256：

```text
d41700e0576c4dc89079b8852ab5c18180fdfac493bf015adb796a21b21a33e8
```

## 构建说明

- JDK 17/21、Android SDK platform 35（`android.jar`）、Android build-tools（`aapt2`、`d8`、`zipalign`、`apksigner`）。
- 旧版 Xposed API 82（`de.robv.android.xposed:api:82`），Apache-2.0。测试构建使用的是从 Maven 构件获取的 `api-82.jar`。
- 最低 SDK 31；模块编译为 Java 8 字节码，并用 `--min-api 31` 进行 dex。
- 基本流程：

  ```sh
  javac -source 8 -target 8 -classpath "android.jar:api-82.jar" -d build/classes src/com/example/playfix/MainHook.java
  d8 --lib android.jar --lib api-82.jar --min-api 31 --output build/dex build/classes/com/example/playfix/*.class
  aapt2 link -o build/base.apk --manifest AndroidManifest.xml -I android.jar
  # 将 build/dex/classes.dex 和 assets/xposed_init 以不压缩方式加入 build/base.apk，
  # 然后执行 zipalign -f 4，并使用你的密钥执行 apksigner sign。
  ```

模块在运行时使用已包含的 Xposed API。此目录不包含 Android SDK、API jar、密钥或构建中间产物。

## 许可证

GPL-3.0；见仓库根目录的 [`LICENSE`](../LICENSE)。Xposed API 82 使用 Apache-2.0；见 [`THIRD_PARTY_NOTICES.md`](../THIRD_PARTY_NOTICES.md) 和 `../third_party/licenses/Apache-2.0.txt`。
