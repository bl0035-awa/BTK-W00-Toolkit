华为 HWT 主题安装器（Windows / ADB / Root）
============================================

一、用途
--------
把本地 .hwt 主题包安装到华为平板的本地主题目录，并让“主题”App 重新扫描。
适用设备：华为 / 荣耀手机或平板（本工具在 BTK-W00 HarmonyOS 4.2 / Android 12 上实测）。

二、前置条件
------------
1. Windows 10/11，已连接设备并开启 USB 调试。
2. 设备当前已经完成临时 root，且 adb shell 里能执行 su：
     adb shell su -c id
   输出必须包含 uid=0。
   本工具不会自动 root；BTK 重启后需先重新执行临时 root（BakaSU）。

三、使用方法（拖拽，最省事）
----------------------------
把 .hwt 文件（可一次拖多个）拖到 Install-HWT-Drop.bat 上即可。
每个文件会在大约 10 秒内完成 root 复制 -> 强制主题 App 扫描 -> 检查 .cache，
最后自动打开“我的主题”页面；在页面里点击主题并应用。
（批量拖动时每个文件会分别重启一次主题 App，稍慢但更稳。）

四、使用方法（图形界面）
------------------------
1. 双击 Install-HWT.bat。
2. 顶部选择设备，确认显示“root：可用”。
3. 点击“添加 .hwt”，或直接把 .hwt 文件/文件夹拖进窗口。
4. 勾选要安装的主题，点击“安装（Root）”。
5. 工具会自动：
   - 用 root 创建/修复 /sdcard/Huawei/Themes；
   - 复制 .hwt 并修正属主/权限；
   - 强制重启华为主题管理器，让它扫描并解包到 .cache；
   - 检查 .cache/<文件名>.hwt 是否生成；
   - 自动打开“我的主题”页面。
6. 在“我的主题”里点击刚出现的主题，再点“应用”即可。
如果当前会话无法显示图形窗口（例如非交互式远程会话），请改用上面的拖拽版
或下面的命令行版，三者执行的是同一套安装逻辑。

五、命令行用法
--------------
Install-HWT-CLI.bat -Serial <设备序列号> -Files "<主题1.hwt>","<主题2.hwt>"

- 设备只有一个在线时可省略 -Serial；多个设备时必须指定。
- 也可以直接调用 PowerShell：
    powershell -NoProfile -ExecutionPolicy Bypass -File Install-HWT.ps1 -Cli -Serial <序列号> -Files "C:\theme.hwt"
- 退出码：0 = 全部安装且被主题 App 扫描；2 = 已复制但部分未被扫描/有失败；1 = 无法执行。

六、实现说明
------------
- 安装目录：/sdcard/Huawei/Themes（华为主题 App 的本地主题入口）。
- 目标文件名只使用安全的 [A-Za-z0-9._-]，非 ASCII 文件名会变成 hwt_<哈希>.hwt；
  主题显示名来自 .hwt 内的 description.xml，不受文件名影响。
- 本工具不会修改 /data/themes/0，也不会自动点击“应用”；主题应用由华为主题 App 完成。
- 本工具只用 root 做：目录/文件权限和属主修正、复制、强制重启受系统权限保护的主题 App；
  不会改变 SELinux 开关。

七、常见问题
------------
- “root：不可用”：临时 root 不在了，先重新 root（重启后必现）。
- “已复制，但主题 App 未识别”：该 .hwt 包不被当前系统/主题 App 支持，
  或者包结构不完整；请换一个标准 .hwt 再试。
- 主题列表未立刻刷新：工具会自动打开“我的主题”；若仍没看到，退出该页面再进入一次。
- 卸载主题：删除 /sdcard/Huawei/Themes 下对应 .hwt；可手动删除
  /sdcard/Huawei/Themes/.cache 下的同名缓存目录。

文件清单
--------
Install-HWT.bat          GUI 启动器（双击）
Install-HWT-Drop.bat     拖拽启动器（把 .hwt 拖上去即装）
Install-HWT-CLI.bat      命令行启动器（支持 -Serial/-Files）
Install-HWT.ps1          主程序（PowerShell + WinForms）
hwt_install_helper.sh    设备端 root 安装 helper
platform-tools\          自带 adb.exe 及依赖
