BTK-W00 临时 Root 工具（Windows / ADB / BakaSU）
================================================

一、用途
--------
在华为 MatePad 11.5 2023（BTK-W00，HarmonyOS 4.2，内核 5.10.136）上
通过一次 CVE-2026-43499 LSPrivilege W4 写原语获取临时 root，并加载
BTK 适配的 BakaSU LKM（allow_shell=1），提供 /system/bin/su。

仅用于你自己的设备。漏洞利用可能导致设备重启、黑屏或需要重新刷机；
一旦 reboot，临时 root 和 BakaSU LKM 会全部失效，需要重新运行本工具。

二、使用前确认
--------------
1. 设备已连接电脑，USB 调试已开启，adb devices 能看到 BTK-W00。
2. 当前是干净的一次开机、尚未 root；同一 boot 只能尝试一次。
3. 关闭其他占用 ADB 的设备（如也连接了其他手机，本工具会优先找 BTK-W00，
   找不到时不会操作其他设备）。
4. Windows PowerShell 5.1 可用（Windows 自带）。

三、一键使用
------------
双击 Root-BTK.bat。

脚本会：
  1. 找到 BTK-W00，检查是否已 root；已 root 则直接退出；
  2. 检查该 boot 是否已有尝试标记（同一 boot 禁止重复触发）；
  3. 用平板上的 simpleperf 测 KASLR slide；
  4. 以 assets\btk_profile_base.bin 为基准，补丁 kernel_phys_load 字段；
  5. 安装 BakaSU Manager（如缺），推送 exploit、root 脚本与 BakaSU 资源；
  6. 提示确认后，执行一次：
       adb shell -t "LSPRIVILEGE_HOME=/data/local/tmp/btkhome2 \
         /data/local/tmp/lsprivilege_dbg6 --load-prebuilt-profile \
         /data/local/tmp/btk_profile_w4.bin --force-attack"
  7. 等待 root 脚本执行 insmod + late-load，并验证 BakaSU su 可用（uid=0）。

中途提示时输入 YES 才会真正触发漏洞利用。成功后：
  - BakaSU su 可用；
  - BakaSU Manager 已安装；
  - 重启后 root 失效，需要重新运行本工具。

四、可选操作
------------
- 只看 KASLR/profile、不触发漏洞：双击 Prepare-Root.bat。
- 已有 root 后重新激活 LSPosed / Zygisk Next 模块：
  双击 Activate-Modules.bat（调用 libksud.so soft-reboot，会重启 Android 框架，
  内核不重启，root 保持）。
- 自检（不连设备）：在 PowerShell 执行：
    powershell -NoProfile -ExecutionPolicy Bypass -File Root-BTK.ps1 -SelfTest
- 多设备时指定序列号：
    Root-BTK.bat -Serial <序列号>
- 跳过 YES 确认（自动化）：
    Root-BTK.bat -Force

五、失败处理
------------
- 同一 boot 内失败后不要再次运行 Root-BTK.bat（脚本也有 boot 标记会阻止），
  请重启平板，等系统启动完成后重新运行。
- 若设备重启后丢失 root，本工具可再次尝试；booting 状态会改变 boot_id。
- 本工具不修改 /data/themes/0，也不会自动点击主题“应用”；HWT 主题安装请用
  hwt-installer 目录中的工具。

六、文件说明
------------
Root-BTK.bat            主程序（一键临时 root）
Activate-Modules.bat    激活已安装的 LSPosed/Zygisk 模块（软重启）
Prepare-Root.bat        只测 slide/生成 profile/推文件，不触发漏洞
Root-BTK.ps1            主脚本
assets\
  lsprivilege           LSPrivilege W4（leaf=0）可执行文件
  btk_profile_base.bin  基准 profile（kernel_phys_load=0x51d9a00000）
  btk_root_script_w4.sh 自定义 root handoff 脚本
  btk_rootd             root shell daemon
  btk_kernelsu_shim_v3.ko   BTK 适配 BakaSU LKM
  libksud.so            BakaSU ksud
  BakaSU.apk            BakaSU Manager v4.2.0-rc3 (35261)
  sample_perf_report.txt  自检用 simpleperf 报告样例
platform-tools\        自带 adb 及 DLL
modules\               LSPosed 2.2.2 / Zygisk Next 1.5.3（可选）

七、许可与致谢
--------------
本工具及仓库代码按 GPL-3.0 分发；第三方组件及来源见仓库根目录
THIRD_PARTY_NOTICES.md。漏洞链与 BakaSU 资源仅用于授权设备的安全研究。
