#requires -Version 5.0
param(
    [switch]$Cli,
    [string]$Serial = '',
    [string[]]$Files = @()
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}
try { Add-Type -AssemblyName System.IO.Compression.FileSystem -ErrorAction Stop } catch {}

$script:AdbPath = $null
$script:LogBox = $null
$script:Form = $null
$script:DeviceCombo = $null
$script:RootLabel = $null
$script:ListView = $null
$script:BtnInstall = $null
$script:Devices = @()
$script:ThemePkg = 'com.huawei.android.thememanager'
$script:MainActivity = 'com.huawei.android.thememanager/.HwThemeManagerActivity'
$script:MyThemesActivity = 'com.huawei.android.thememanager/.mvp.view.activity.myresource.MyResourceActivity'
$script:ThemesDir = '/sdcard/Huawei/Themes'
$script:TmpStage = '/data/local/tmp/hwt_install_tmp.hwt'
$script:TmpHelper = '/data/local/tmp/hwt_install_helper.sh'

function Initialize-AdbPath {
    $candidates = @()
    if ($env:ADB_PATH) { $candidates += $env:ADB_PATH }
    $candidates += (Join-Path $PSScriptRoot 'platform-tools\adb.exe')
    $candidates += (Join-Path $PSScriptRoot 'adb.exe')
    try {
        $cmd = Get-Command adb.exe -ErrorAction Stop
        if ($cmd.Source) { $candidates += $cmd.Source }
    } catch {}
    foreach ($p in $candidates) {
        if ($p -and (Test-Path -LiteralPath $p -PathType Leaf)) {
            $script:AdbPath = (Resolve-Path -LiteralPath $p).Path
            return
        }
    }
    throw '没有找到 adb.exe，请确认 platform-tools 文件夹完整。'
}

function Write-Log {
    param([string]$Message)
    $line = '[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $Message
    if ($script:LogBox -and -not $script:LogBox.IsDisposed) {
        $script:LogBox.AppendText($line + "`r`n")
        $script:LogBox.SelectionStart = $script:LogBox.TextLength
        $script:LogBox.ScrollToCaret()
        [System.Windows.Forms.Application]::DoEvents()
    } else {
        [Console]::Out.WriteLine($line)
    }
}

function ConvertTo-ProcessArg {
    param([string]$Value)
    if ($null -eq $Value) { return '""' }
    if ($Value -notmatch '[\s"]') { return $Value }
    $escaped = $Value -replace '(\\*)"', '$1$1\"'
    $escaped = $escaped -replace '(\\+)$', '$1$1'
    return '"' + $escaped + '"'
}

function Invoke-Adb {
    param(
        [string]$Serial = '',
        [string[]]$AdbArgs = @(),
        [switch]$AllowFail
    )
    if (-not $script:AdbPath) { throw 'adb 路径未初始化。' }
    $argv = @()
    if ($Serial) {
        $argv += '-s'
        $argv += $Serial
    }
    $argv += $AdbArgs

    # Start adb through .NET instead of PowerShell's native-command pipeline.
    # This avoids PowerShell 5.1 console-host/stdio issues when the GUI script
    # is launched without a console, and keeps stderr from being treated as a
    # terminating error.
    $argLine = ($argv | ForEach-Object { ConvertTo-ProcessArg ([string]$_) }) -join ' '
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $script:AdbPath
    $psi.Arguments = $argLine
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
    $psi.StandardErrorEncoding = [System.Text.Encoding]::UTF8
    $proc = New-Object System.Diagnostics.Process
    $proc.StartInfo = $psi
    $null = $proc.Start()
    $stderrTask = $proc.StandardError.ReadToEndAsync()
    $stdout = $proc.StandardOutput.ReadToEnd()
    $proc.WaitForExit()
    $stderr = $stderrTask.Result
    $code = $proc.ExitCode
    $proc.Dispose()

    $text = (($stdout + $stderr) -replace "`r`n", "`n").Trim()
    if ($code -ne 0 -and -not $AllowFail) {
        throw "adb 执行失败 (exit=$code)：$text"
    }
    return [pscustomobject]@{ Code = [int]$code; Output = $text }
}

function Get-AdbDevices {
    $res = Invoke-Adb -AdbArgs @('devices', '-l') -AllowFail:$true
    $devices = @()
    foreach ($line in ($res.Output -split "`n")) {
        if ($line -match '^(\S+)\s+device(\s|$)') {
            $serial = $Matches[1]
            $model = ''
            if ($line -match 'model:(\S+)') { $model = $Matches[1] }
            $devices += [pscustomobject]@{ Serial = $serial; Model = $model }
        }
    }
    return @($devices)
}

function Test-Root {
    param([string]$Serial)
    try {
        $res = Invoke-Adb -Serial $Serial -AdbArgs @('shell', 'su -c id') -AllowFail:$true
        return [bool]($res.Output -match '(^|\s)uid=0\b')
    } catch {
        return $false
    }
}

function Format-Size {
    param([long]$Bytes)
    if ($Bytes -ge 1GB) { return ('{0:N2} GB' -f ($Bytes / 1GB)) }
    if ($Bytes -ge 1MB) { return ('{0:N1} MB' -f ($Bytes / 1MB)) }
    if ($Bytes -ge 1KB) { return ('{0:N0} KB' -f ($Bytes / 1KB)) }
    return "$Bytes B"
}

function Get-TargetHwtName {
    param([string]$Path)
    $leaf = [System.IO.Path]::GetFileNameWithoutExtension($Path)
    if ($leaf -match '^[A-Za-z0-9][A-Za-z0-9._-]{0,79}$') {
        return ($leaf + '.hwt')
    }
    $bytes = [System.Text.Encoding]::UTF8.GetBytes([System.IO.Path]::GetFileName($Path).ToLowerInvariant())
    $sha1 = [System.Security.Cryptography.SHA1]::Create()
    try {
        $hash = $sha1.ComputeHash($bytes)
    } finally {
        $sha1.Dispose()
    }
    $hex = (($hash | ForEach-Object { $_.ToString('x2') }) -join '')
    return ('hwt_' + $hex.Substring(0, 12) + '.hwt')
}

function Get-HwtInfo {
    param([string]$Path)
    $fi = $null
    try { $fi = Get-Item -LiteralPath $Path -ErrorAction Stop } catch {}
    if (-not $fi -or $fi.PSIsContainer) {
        return [pscustomobject]@{
            Path = $Path
            Name = [System.IO.Path]::GetFileName($Path)
            Size = [long]0
            Title = ''
            Valid = $false
            Reason = '文件不存在'
            Entries = 0
        }
    }
    $info = [pscustomobject]@{
        Path = $fi.FullName
        Name = $fi.Name
        Size = [long]$fi.Length
        Title = ''
        Valid = $false
        Reason = ''
        Entries = 0
    }
    if ($fi.Extension -notmatch '(?i)^\.hwt$') {
        $info.Reason = '扩展名不是 .hwt'
        return $info
    }
    try {
        $zip = [System.IO.Compression.ZipFile]::OpenRead($fi.FullName)
        try {
            $info.Entries = $zip.Entries.Count
            $desc = $null
            foreach ($entry in $zip.Entries) {
                if ($entry.FullName -ieq 'description.xml') { $desc = $entry; break }
            }
            if (-not $desc) {
                foreach ($entry in $zip.Entries) {
                    if ($entry.FullName -imatch '(^|/)description\.xml$') { $desc = $entry; break }
                }
            }
            if (-not $desc) {
                $info.Reason = '包内缺少 description.xml'
                return $info
            }
            $reader = New-Object System.IO.StreamReader($desc.Open())
            try {
                $xmlText = $reader.ReadToEnd()
            } finally {
                $reader.Close()
            }
            $title = ''
            try {
                $xml = New-Object System.Xml.XmlDocument
                $xml.LoadXml($xmlText)
                $cn = $xml.GetElementsByTagName('title-cn') | Select-Object -First 1
                if ($cn -and $cn.InnerText.Trim()) { $title = $cn.InnerText.Trim() }
                if (-not $title) {
                    $en = $xml.GetElementsByTagName('title') | Select-Object -First 1
                    if ($en) { $title = $en.InnerText.Trim() }
                }
            } catch {
                $title = ''
            }
            if (-not $title) { $title = [System.IO.Path]::GetFileNameWithoutExtension($fi.Name) }
            $info.Title = $title
            if ($info.Entries -lt 3) {
                $info.Reason = 'HWT 内容过少'
                return $info
            }
            $info.Valid = $true
        } finally {
            $zip.Dispose()
        }
    } catch {
        $info.Reason = '不是有效 ZIP：' + $_.Exception.Message
    }
    return $info
}

function Initialize-RootInstall {
    param([string]$Serial)
    $helper = Join-Path $PSScriptRoot 'hwt_install_helper.sh'
    if (-not (Test-Path -LiteralPath $helper -PathType Leaf)) {
        throw "缺少 root helper：$helper"
    }
    $null = Invoke-Adb -Serial $Serial -AdbArgs @('push', $helper, $script:TmpHelper)
}

function Install-HwtFile {
    param([string]$Serial, [string]$Path)
    $target = Get-TargetHwtName -Path $Path
    $null = Invoke-Adb -Serial $Serial -AdbArgs @('push', $Path, $script:TmpStage)

    $cmd = "su -c 'sh $($script:TmpHelper) $($script:TmpStage) $target'"
    $null = Invoke-Adb -Serial $Serial -AdbArgs @('shell', $cmd)

    $cachePath = "$($script:ThemesDir)/.cache/$target"
    $cacheCmd = "su -c 'test -d $cachePath && echo HWT_CACHE_YES || echo HWT_CACHE_NO'"
    $scanned = $false
    for ($i = 0; $i -lt 40; $i++) {
        Start-Sleep -Milliseconds 500
        $check = Invoke-Adb -Serial $Serial -AdbArgs @('shell', $cacheCmd) -AllowFail:$true
        if ($check.Output -match 'HWT_CACHE_YES') {
            $scanned = $true
            break
        }
    }

    $null = Invoke-Adb -Serial $Serial -AdbArgs @('shell', "rm -f $($script:TmpStage)") -AllowFail:$true
    return [pscustomobject]@{
        Path = $Path
        Target = $target
        Scanned = $scanned
        CachePath = $cachePath
    }
}

function Start-MyThemes {
    param([string]$Serial)
    $cmd = "su -c 'input keyevent KEYCODE_WAKEUP >/dev/null 2>&1; wm dismiss-keyguard >/dev/null 2>&1; am start -n $($script:MainActivity) >/dev/null 2>&1; sleep 2; am start -n $($script:MyThemesActivity) >/dev/null 2>&1'"
    $null = Invoke-Adb -Serial $Serial -AdbArgs @('shell', $cmd) -AllowFail:$true
}

function Resolve-CliSerial {
    param([string]$Preferred = '')
    $devices = @(Get-AdbDevices)
    if ($devices.Count -eq 0) { throw '未检测到在线的 ADB 设备。' }
    if ($Preferred) {
        $match = @($devices | Where-Object { $_.Serial -eq $Preferred })
        if ($match.Count -eq 1) { return $Preferred }
        throw "找不到设备 $Preferred"
    }
    if ($devices.Count -eq 1) { return $devices[0].Serial }
    $btk = @($devices | Where-Object { $_.Model -match 'BTK' -or $_.Serial -match '^MEE' })
    if ($btk.Count -eq 1) { return $btk[0].Serial }
    throw '检测到多个设备，请用 -Serial <序列号> 指定目标设备。'
}

function Expand-InputFiles {
    param([string[]]$InputFiles)
    $paths = New-Object System.Collections.Generic.List[string]
    $bad = 0
    foreach ($entry in $InputFiles) {
        if ([string]::IsNullOrWhiteSpace($entry)) { continue }
        $text = $entry.Trim()
        if ($text -match '[\*\?]') {
            $matches = @(Get-ChildItem -Path $text -File -ErrorAction SilentlyContinue)
            if ($matches.Count -eq 0) {
                Write-Log "找不到匹配文件：$text"
                $bad++
                continue
            }
            foreach ($m in $matches) {
                if ($m.Extension -ieq '.hwt') { $paths.Add($m.FullName) }
            }
        } elseif (Test-Path -LiteralPath $text -PathType Container) {
            $matches = @(Get-ChildItem -LiteralPath $text -File -Filter '*.hwt' -Recurse -ErrorAction SilentlyContinue)
            if ($matches.Count -eq 0) {
                Write-Log "目录中没有 .hwt：$text"
                $bad++
                continue
            }
            foreach ($m in $matches) { $paths.Add($m.FullName) }
        } elseif (Test-Path -LiteralPath $text -PathType Leaf) {
            $paths.Add((Resolve-Path -LiteralPath $text).Path)
        } else {
            Write-Log "文件不存在：$text"
            $bad++
        }
    }
    return [pscustomobject]@{
        Paths = @($paths | Select-Object -Unique)
        Bad = $bad
    }
}

function Invoke-Cli {
    Initialize-AdbPath
    $serial = Resolve-CliSerial -Preferred $Serial
    Write-Log "目标设备：$serial"
    if (-not (Test-Root -Serial $serial)) {
        throw '设备没有 root。请先在电脑上完成临时 root（BakaSU），再重试。'
    }
    if (-not $Files -or $Files.Count -eq 0) {
        throw '未指定 .hwt 文件。用法：Install-HWT-CLI.bat -Serial <序列号> -Files "<主题.hwt>"'
    }
    $expanded = Expand-InputFiles -InputFiles $Files
    if ($expanded.Paths.Count -eq 0) {
        throw '没有可安装的 .hwt 文件。'
    }
    Initialize-RootInstall -Serial $serial

    $installed = 0
    $scanned = 0
    $failed = $expanded.Bad
    foreach ($path in $expanded.Paths) {
        $info = Get-HwtInfo -Path $path
        if (-not $info.Valid) {
            Write-Log "无效 .hwt：$path（$($info.Reason)）"
            $failed++
            continue
        }
        Write-Log "安装 $($info.Name) → 主题名：$($info.Title)"
        try {
            $result = Install-HwtFile -Serial $serial -Path $info.Path
            $installed++
            if ($result.Scanned) {
                $scanned++
                Write-Log "成功：已复制并被主题 App 扫描（缓存 $($result.CachePath)）"
            } else {
                Write-Log "警告：已复制到 $($script:ThemesDir)，但主题 App 未在限定时间内识别（$($result.Target)）"
            }
        } catch {
            $failed++
            Write-Log "失败：$($_.Exception.Message)"
        }
    }
    if ($installed -gt 0) {
        Start-MyThemes -Serial $serial
    }
    Write-Log "完成：安装 $installed 个，已识别 $scanned 个，失败/无效 $failed 个。"
    if ($failed -eq 0 -and $installed -gt 0 -and $scanned -eq $installed) { return 0 }
    if ($installed -gt 0) { return 2 }
    return 1
}

function Add-HwtFiles {
    param([string[]]$Paths)
    $expanded = New-Object System.Collections.Generic.List[string]
    foreach ($p in $Paths) {
        if ([string]::IsNullOrWhiteSpace($p)) { continue }
        if (Test-Path -LiteralPath $p -PathType Container) {
            foreach ($m in @(Get-ChildItem -LiteralPath $p -File -Filter '*.hwt' -Recurse -ErrorAction SilentlyContinue)) {
                $expanded.Add($m.FullName)
            }
        } elseif (Test-Path -LiteralPath $p -PathType Leaf) {
            $expanded.Add((Resolve-Path -LiteralPath $p).Path)
        }
    }
    $added = 0
    foreach ($full in ($expanded | Select-Object -Unique)) {
        $exists = $false
        foreach ($item in $script:ListView.Items) {
            if ($item.Tag -and $item.Tag.Path -eq $full) { $exists = $true; break }
        }
        if ($exists) { continue }

        $info = Get-HwtInfo -Path $full
        $li = New-Object System.Windows.Forms.ListViewItem -ArgumentList $info.Name
        $li.SubItems.Add($info.Title) | Out-Null
        $li.SubItems.Add((Format-Size $info.Size)) | Out-Null
        if ($info.Valid) {
            $li.SubItems.Add('等待安装') | Out-Null
            $li.ForeColor = [System.Drawing.Color]::FromArgb(30, 30, 30)
        } else {
            $li.SubItems.Add('无效：' + $info.Reason) | Out-Null
            $li.ForeColor = [System.Drawing.Color]::FromArgb(140, 140, 140)
        }
        $li.Tag = $info
        $li.Checked = $info.Valid
        $script:ListView.Items.Add($li) | Out-Null
        $added++
    }
    Write-Log "已添加 $added 个 .hwt 文件。"
}

function Update-UiRoot {
    $serial = ''
    if ($script:DeviceCombo) { $serial = [string]$script:DeviceCombo.SelectedItem }
    if (-not $serial) {
        $script:RootLabel.Text = 'root：无设备'
        $script:RootLabel.ForeColor = [System.Drawing.Color]::FromArgb(150, 60, 60)
        return
    }
    try {
        if (Test-Root -Serial $serial) {
            $script:RootLabel.Text = 'root：可用（su 已就绪）'
            $script:RootLabel.ForeColor = [System.Drawing.Color]::FromArgb(20, 120, 40)
        } else {
            $script:RootLabel.Text = 'root：不可用，请先完成临时 root'
            $script:RootLabel.ForeColor = [System.Drawing.Color]::FromArgb(170, 40, 40)
        }
    } catch {
        $script:RootLabel.Text = 'root：检测失败'
        $script:RootLabel.ForeColor = [System.Drawing.Color]::FromArgb(170, 40, 40)
    }
}

function Refresh-UiDevices {
    param([string]$Preferred = '')
    $old = ''
    if ($script:DeviceCombo -and $script:DeviceCombo.SelectedItem) { $old = [string]$script:DeviceCombo.SelectedItem }
    $devices = @()
    try {
        $devices = @(Get-AdbDevices)
    } catch {
        Write-Log "读取设备列表失败：$($_.Exception.Message)"
    }
    $script:Devices = $devices
    $script:DeviceCombo.Items.Clear()
    foreach ($d in $devices) { [void]$script:DeviceCombo.Items.Add($d.Serial) }
    if ($devices.Count -eq 0) {
        Update-UiRoot
        return
    }
    $target = ''
    if ($Preferred) {
        if (@($devices | Where-Object { $_.Serial -eq $Preferred }).Count -gt 0) { $target = $Preferred }
    }
    if (-not $target -and $old) {
        if (@($devices | Where-Object { $_.Serial -eq $old }).Count -gt 0) { $target = $old }
    }
    if (-not $target) {
        $btk = @($devices | Where-Object { $_.Model -match 'BTK' -or $_.Serial -match '^MEE' })
        if ($btk.Count -gt 0) { $target = $btk[0].Serial } else { $target = $devices[0].Serial }
    }
    $script:DeviceCombo.SelectedItem = $target
    Update-UiRoot
}

function Add-HwtDialog {
    $dialog = New-Object System.Windows.Forms.OpenFileDialog
    $dialog.Title = '选择 .hwt 主题文件'
    $dialog.Filter = 'HWT 主题 (*.hwt)|*.hwt|所有文件 (*.*)|*.*'
    $dialog.Multiselect = $true
    if ($dialog.ShowDialog($script:Form) -eq [System.Windows.Forms.DialogResult]::OK) {
        Add-HwtFiles -Paths $dialog.FileNames
    }
}

function Remove-SelectedHwt {
    $count = $script:ListView.SelectedItems.Count
    for ($i = $count - 1; $i -ge 0; $i--) {
        $script:ListView.Items.Remove($script:ListView.SelectedItems[$i])
    }
}

function Invoke-GuiInstall {
    if (-not $script:DeviceCombo.SelectedItem) {
        [System.Windows.Forms.MessageBox]::Show('请选择设备。', 'HWT 安装器', [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Warning) | Out-Null
        return
    }
    $serial = [string]$script:DeviceCombo.SelectedItem
    $isRoot = Test-Root -Serial $serial
    Update-UiRoot
    if (-not $isRoot) {
        [System.Windows.Forms.MessageBox]::Show('当前设备没有 root。请先运行临时 root（BakaSU），再刷新设备。', 'HWT 安装器', [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Warning) | Out-Null
        return
    }
    $selected = @()
    foreach ($item in $script:ListView.Items) {
        if ($item.Checked -and $item.Tag -and $item.Tag.Valid) { $selected += $item }
    }
    if ($selected.Count -eq 0) {
        [System.Windows.Forms.MessageBox]::Show('没有已勾选的有效 .hwt。', 'HWT 安装器', [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Warning) | Out-Null
        return
    }
    $answer = [System.Windows.Forms.MessageBox]::Show(
        "将使用 root 安装 $($selected.Count) 个主题到：`n$($script:ThemesDir)`n`n安装完成后会重启主题 App 并打开「我的主题」。继续？",
        '确认安装', [System.Windows.Forms.MessageBoxButtons]::YesNo, [System.Windows.Forms.MessageBoxIcon]::Question)
    if ($answer -ne [System.Windows.Forms.DialogResult]::Yes) { return }

    $script:BtnInstall.Enabled = $false
    $installed = 0
    $scanned = 0
    $failed = 0
    try {
        Initialize-RootInstall -Serial $serial
        foreach ($item in $selected) {
            $path = $item.Tag.Path
            $item.SubItems[3].Text = '安装中...'
            $item.ForeColor = [System.Drawing.Color]::FromArgb(30, 80, 170)
            Write-Log "开始安装：$($item.Text) → $($item.Tag.Title)"
            [System.Windows.Forms.Application]::DoEvents()
            try {
                $result = Install-HwtFile -Serial $serial -Path $path
                $installed++
                if ($result.Scanned) {
                    $scanned++
                    $item.SubItems[3].Text = '已导入（已扫描）'
                    $item.ForeColor = [System.Drawing.Color]::FromArgb(20, 120, 40)
                    Write-Log "成功：$($item.Text)，缓存 $($result.CachePath)"
                } else {
                    $item.SubItems[3].Text = '已复制，未被识别'
                    $item.ForeColor = [System.Drawing.Color]::FromArgb(180, 100, 0)
                    Write-Log "警告：$($item.Text) 已复制，但主题 App 未在限定时间内识别。"
                }
            } catch {
                $failed++
                $item.SubItems[3].Text = '失败'
                $item.ForeColor = [System.Drawing.Color]::FromArgb(180, 40, 40)
                Write-Log "失败：$($item.Text) — $($_.Exception.Message)"
            }
            [System.Windows.Forms.Application]::DoEvents()
        }
        if ($installed -gt 0) { Start-MyThemes -Serial $serial }
        $msg = "安装结束。`n已复制：$installed 个`n主题 App 已识别：$scanned 个`n失败：$failed 个`n`n请在打开的「我的主题」页面点击主题并应用。"
        [System.Windows.Forms.MessageBox]::Show($msg, '完成', [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Information) | Out-Null
    } catch {
        Write-Log "安装流程失败：$($_.Exception.Message)"
        [System.Windows.Forms.MessageBox]::Show($_.Exception.Message, '安装失败', [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Error) | Out-Null
    } finally {
        $script:BtnInstall.Enabled = $true
    }
}

function Open-GuiMyThemes {
    if (-not $script:DeviceCombo.SelectedItem) { return }
    $serial = [string]$script:DeviceCombo.SelectedItem
    if (-not (Test-Root -Serial $serial)) {
        [System.Windows.Forms.MessageBox]::Show('当前设备没有 root，无法启动受保护的主题 App。请先临时 root。', 'HWT 安装器', [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Warning) | Out-Null
        return
    }
    try {
        Start-MyThemes -Serial $serial
        Write-Log '已尝试打开「我的主题」。'
    } catch {
        Write-Log "打开主题 App 失败：$($_.Exception.Message)"
    }
}

function Initialize-GuiAfterShown {
    try {
        Refresh-UiDevices -Preferred $Serial
        if ($Files -and $Files.Count -gt 0) {
            Add-HwtFiles -Paths $Files
        }
        Write-Log '就绪。先确认设备 root 可用，再添加 .hwt 并点击「安装（Root）」。'
    } catch {
        Write-Log ('初始化失败：' + $_.Exception.Message)
    }
}

function Show-MainWindow {
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing
    [System.Windows.Forms.Application]::EnableVisualStyles()

    $form = New-Object System.Windows.Forms.Form
    $form.Text = '华为 HWT 主题安装器（Root / ADB）'
    $form.StartPosition = [System.Windows.Forms.FormStartPosition]::CenterScreen
    $form.ClientSize = New-Object System.Drawing.Size(960, 700)
    $form.MinimumSize = New-Object System.Drawing.Size(900, 650)
    $form.Font = New-Object System.Drawing.Font -ArgumentList @('Microsoft YaHei UI', 9)
    $form.AllowDrop = $true
    $script:Form = $form

    $lblDevice = New-Object System.Windows.Forms.Label
    $lblDevice.Text = '设备:'
    $lblDevice.Location = New-Object System.Drawing.Point(12, 14)
    $lblDevice.AutoSize = $true

    $combo = New-Object System.Windows.Forms.ComboBox
    $combo.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
    $combo.Location = New-Object System.Drawing.Point(64, 10)
    $combo.Size = New-Object System.Drawing.Size(280, 26)
    $script:DeviceCombo = $combo

    $btnRefresh = New-Object System.Windows.Forms.Button
    $btnRefresh.Text = '刷新设备'
    $btnRefresh.Location = New-Object System.Drawing.Point(352, 9)
    $btnRefresh.Size = New-Object System.Drawing.Size(88, 28)

    $lblRoot = New-Object System.Windows.Forms.Label
    $lblRoot.Text = 'root：检测中...'
    $lblRoot.Location = New-Object System.Drawing.Point(452, 14)
    $lblRoot.AutoSize = $true
    $script:RootLabel = $lblRoot

    $lblTip = New-Object System.Windows.Forms.Label
    $lblTip.Text = '需要设备已临时 root（adb shell su -c id 返回 uid=0）。只能安装标准 .hwt 主题包。'
    $lblTip.Location = New-Object System.Drawing.Point(12, 46)
    $lblTip.AutoSize = $true

    $lblFiles = New-Object System.Windows.Forms.Label
    $lblFiles.Text = '待安装主题（可多选；也可以把 .hwt 文件或文件夹拖进本窗口）'
    $lblFiles.Location = New-Object System.Drawing.Point(12, 74)
    $lblFiles.AutoSize = $true

    $listView = New-Object System.Windows.Forms.ListView
    $listView.Location = New-Object System.Drawing.Point(12, 98)
    $listView.Size = New-Object System.Drawing.Size(936, 250)
    $listView.View = [System.Windows.Forms.View]::Details
    $listView.CheckBoxes = $true
    $listView.FullRowSelect = $true
    $listView.GridLines = $true
    $listView.Anchor = 'Top,Left,Right'
    $listView.AllowDrop = $true
    $listView.Columns.Add('文件名', 280) | Out-Null
    $listView.Columns.Add('主题名（description.xml）', 300) | Out-Null
    $listView.Columns.Add('大小', 90) | Out-Null
    $listView.Columns.Add('状态', 240) | Out-Null
    $script:ListView = $listView

    $btnAdd = New-Object System.Windows.Forms.Button
    $btnAdd.Text = '添加 .hwt'
    $btnAdd.Location = New-Object System.Drawing.Point(12, 358)
    $btnAdd.Size = New-Object System.Drawing.Size(110, 32)

    $btnRemove = New-Object System.Windows.Forms.Button
    $btnRemove.Text = '移除选中'
    $btnRemove.Location = New-Object System.Drawing.Point(128, 358)
    $btnRemove.Size = New-Object System.Drawing.Size(110, 32)

    $btnClear = New-Object System.Windows.Forms.Button
    $btnClear.Text = '清空列表'
    $btnClear.Location = New-Object System.Drawing.Point(244, 358)
    $btnClear.Size = New-Object System.Drawing.Size(110, 32)

    $btnInstall = New-Object System.Windows.Forms.Button
    $btnInstall.Text = '安装（Root）'
    $btnInstall.Location = New-Object System.Drawing.Point(368, 358)
    $btnInstall.Size = New-Object System.Drawing.Size(160, 32)
    $btnInstall.BackColor = [System.Drawing.Color]::FromArgb(230, 242, 255)
    $script:BtnInstall = $btnInstall

    $btnOpen = New-Object System.Windows.Forms.Button
    $btnOpen.Text = '打开「我的主题」'
    $btnOpen.Location = New-Object System.Drawing.Point(540, 358)
    $btnOpen.Size = New-Object System.Drawing.Size(160, 32)

    $lblLog = New-Object System.Windows.Forms.Label
    $lblLog.Text = '日志'
    $lblLog.Location = New-Object System.Drawing.Point(12, 402)
    $lblLog.AutoSize = $true

    $logBox = New-Object System.Windows.Forms.TextBox
    $logBox.Location = New-Object System.Drawing.Point(12, 426)
    $logBox.Size = New-Object System.Drawing.Size(936, 252)
    $logBox.Multiline = $true
    $logBox.ReadOnly = $true
    $logBox.ScrollBars = [System.Windows.Forms.ScrollBars]::Vertical
    $logBox.Anchor = 'Top,Bottom,Left,Right'
    $script:LogBox = $logBox

    $btnAdd.Add_Click({ try { Add-HwtDialog } catch { Write-Log ("添加文件失败：" + $_.Exception.Message) } })
    $btnRemove.Add_Click({ Remove-SelectedHwt })
    $btnClear.Add_Click({ $script:ListView.Items.Clear() })
    $btnInstall.Add_Click({ Invoke-GuiInstall })
    $btnOpen.Add_Click({ Open-GuiMyThemes })
    $btnRefresh.Add_Click({
        try { Refresh-UiDevices } catch { Write-Log ("刷新设备失败：" + $_.Exception.Message) }
    })
    $combo.Add_SelectedIndexChanged({ Update-UiRoot })

    $dragEnter = {
        param($sender, $e)
        if ($e.Data.GetDataPresent([System.Windows.Forms.DataFormats]::FileDrop)) {
            $e.Effect = [System.Windows.Forms.DragDropEffects]::Copy
        } else {
            $e.Effect = [System.Windows.Forms.DragDropEffects]::None
        }
    }
    $dragDrop = {
        param($sender, $e)
        try {
            $paths = @($e.Data.GetData([System.Windows.Forms.DataFormats]::FileDrop))
            if ($paths.Count -gt 0) { Add-HwtFiles -Paths $paths }
        } catch {
            Write-Log ("拖放失败：" + $_.Exception.Message)
        }
    }
    $form.Add_DragEnter($dragEnter)
    $form.Add_DragDrop($dragDrop)
    $listView.Add_DragEnter($dragEnter)
    $listView.Add_DragDrop($dragDrop)

    $form.Controls.AddRange(@(
        $lblDevice, $combo, $btnRefresh, $lblRoot, $lblTip, $lblFiles, $listView,
        $btnAdd, $btnRemove, $btnClear, $btnInstall, $btnOpen, $lblLog, $logBox
    ))

    $form.Add_Shown({ Initialize-GuiAfterShown })
    [void]$form.ShowDialog()
}

try {
    if ($Cli) {
        $rc = Invoke-Cli
        exit $rc
    }
    Initialize-AdbPath
    Show-MainWindow
    exit 0
} catch {
    $message = $_.Exception.Message
    if ($Cli) {
        [Console]::Error.WriteLine('ERROR: ' + $message)
    } else {
        try {
            Add-Type -AssemblyName System.Windows.Forms
            [System.Windows.Forms.MessageBox]::Show($message, 'HWT 安装器', [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Error) | Out-Null
        } catch {
            [Console]::Error.WriteLine($message)
        }
    }
    exit 1
}
