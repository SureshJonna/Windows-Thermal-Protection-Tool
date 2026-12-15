param(
    [switch]$SkipUxtu,
    [switch]$TestOnce
)

$ErrorActionPreference = 'SilentlyContinue'
$ScriptDir = $PSScriptRoot
$ApplyScript = Join-Path $ScriptDir "apply-uxtu-80c.ps1"
$UxtuStatus = "Skipped"
$AppVersion = "v2.4"

if (-not $SkipUxtu -and (Test-Path $ApplyScript)) {
    & powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File $ApplyScript | Out-Null
    $UxtuStatus = "85 $([char]0x00B0)C Cap Applied"
} elseif (-not (Test-Path $ApplyScript)) {
    $UxtuStatus = "UXTU Script Missing"
}

# Auto-detect hardware model names once at startup (works on any Windows PC)
function Get-HardwareInfo {
    $cpuName = (Get-CimInstance Win32_Processor | Select-Object -First 1).Name
    if ($cpuName) { $cpuName = ($cpuName -replace '\s+', ' ' -replace ' with Radeon Graphics', '').Trim() } else { $cpuName = "CPU" }

    $mb = Get-CimInstance Win32_BaseBoard | Select-Object -First 1
    $mbName = if ($mb) { "$($mb.Manufacturer) $($mb.Product)".Trim() } else { "Motherboard" }

    $ramSticks = @(Get-CimInstance Win32_PhysicalMemory)
    $ramSpeed = if ($ramSticks.Count -gt 0 -and $ramSticks[0].Speed) { "$($ramSticks[0].Speed) MHz" } else { "" }
    $ramPart = if ($ramSticks.Count -gt 0 -and $ramSticks[0].PartNumber) { $ramSticks[0].PartNumber.Trim() } else { "" }
    $ramDesc = (@($ramSpeed, $ramPart) | Where-Object { $_ -ne "" }) -join " "
    if (-not $ramDesc) { $ramDesc = "System Memory" }

    $gpuName = (& nvidia-smi --query-gpu=name --format=csv,noheader 2>$null | Select-Object -First 1)
    if (-not $gpuName) {
        $vc = Get-CimInstance Win32_VideoController | Select-Object -First 1
        $gpuName = if ($vc) { $vc.Name } else { "GPU" }
    }
    $gpuName = ($gpuName -replace 'NVIDIA GeForce ', '').Trim()

    return [PSCustomObject]@{
        Cpu = $cpuName
        Mb  = $mbName
        Ram = $ramDesc
        Gpu = $gpuName
    }
}

$hw = Get-HardwareInfo

function Get-Metrics {
    $cpuTemp = $null
    $tzPerf = Get-CimInstance -Namespace root/cimv2 -ClassName Win32_PerfFormattedData_Counters_ThermalZoneInformation | Select-Object -First 1
    if ($tzPerf -and $tzPerf.Temperature -gt 200) {
        $cpuTemp = [math]::Round($tzPerf.Temperature - 273.15, 1)
    } else {
        $tz = Get-CimInstance -Namespace root/wmi -ClassName MSAcpi_ThermalZoneTemperature | Select-Object -First 1
        if ($tz -and $tz.CurrentTemperature) {
            $cpuTemp = [math]::Round(($tz.CurrentTemperature - 2732) / 10, 1)
        }
    }

    $cpuPct = [math]::Round((Get-CimInstance Win32_Processor | Measure-Object -Property LoadPercentage -Average).Average, 0)

    $os = Get-CimInstance Win32_OperatingSystem
    $ramTotal = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
    $ramFree = [math]::Round($os.FreePhysicalMemory / 1MB, 1)
    $ramUsed = [math]::Round($ramTotal - $ramFree, 1)
    $ramPct = if ($ramTotal -gt 0) { [math]::Round(($ramUsed / $ramTotal) * 100, 0) } else { 0 }

    $gpuTemp = $null
    $gpuPct = $null
    $gpuRaw = & nvidia-smi --query-gpu=temperature.gpu,utilization.gpu --format=csv,noheader,nounits 2>$null
    if ($gpuRaw) {
        $parts = ($gpuRaw | Select-Object -First 1).Split(',')
        if ($parts.Count -ge 2) {
            $gpuTemp = [double]($parts[0].Trim())
            $gpuPct = [int]($parts[1].Trim())
        }
    }

    return [PSCustomObject]@{
        CpuTemp  = $cpuTemp
        GpuTemp  = $gpuTemp
        CpuPct   = $cpuPct
        RamUsed  = $ramUsed
        RamTotal = $ramTotal
        RamPct   = $ramPct
        GpuPct   = $gpuPct
    }
}

if ($TestOnce) {
    $m = Get-Metrics
    Write-Output "OK ($AppVersion) | MB: $($hw.Mb) | CPU: $($hw.Cpu) ($($m.CpuPct)%, $($m.CpuTemp) C) | RAM: $($m.RamUsed)/$($m.RamTotal) GB ($($m.RamPct)%) [$($hw.Ram)] | GPU: $($hw.Gpu) ($($m.GpuPct)%, $($m.GpuTemp) C) | UXTU: $UxtuStatus"
    exit 0
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$deg = [char]0x00B0

# Modern dark slate colors
$bgMain     = [System.Drawing.Color]::FromArgb(15, 23, 42)
$bgCard     = [System.Drawing.Color]::FromArgb(30, 41, 59)
$fgText     = [System.Drawing.Color]::FromArgb(241, 245, 249)
$fgMuted    = [System.Drawing.Color]::FromArgb(148, 163, 184)
$accentOk   = [System.Drawing.Color]::FromArgb(52, 211, 153)
$accentWarn = [System.Drawing.Color]::FromArgb(251, 191, 36)
$accentHot  = [System.Drawing.Color]::FromArgb(248, 113, 113)
$accentBlue = [System.Drawing.Color]::FromArgb(56, 189, 248)

$form = New-Object System.Windows.Forms.Form
$form.Text = "Windows Thermal Protection App $AppVersion"
$form.ClientSize = New-Object System.Drawing.Size(960, 680)
$form.MinimumSize = New-Object System.Drawing.Size(780, 560)
$form.StartPosition = "CenterScreen"
$form.FormBorderStyle = "Sizable"
$form.MaximizeBox = $true
$form.AutoScaleMode = "None"
$form.BackColor = $bgMain
$form.ForeColor = $fgText
$form.DoubleBuffered = $true

# Root TableLayoutPanel (4 rows: Header, Temps, Usages, Status+Footer)
$root = New-Object System.Windows.Forms.TableLayoutPanel
$root.Dock = "Fill"
$root.Padding = New-Object System.Windows.Forms.Padding(24)
$root.ColumnCount = 1
$root.RowCount = 5
[void]$root.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 100)))
[void]$root.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Percent, 14)))
[void]$root.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Percent, 32)))
[void]$root.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Percent, 36)))
[void]$root.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Percent, 10)))
[void]$root.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Percent, 8)))
$form.Controls.Add($root)

# ---- ROW 0: Header ----
$hdr = New-Object System.Windows.Forms.TableLayoutPanel
$hdr.Dock = "Fill"
$hdr.ColumnCount = 2
$hdr.RowCount = 2
[void]$hdr.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 85)))
[void]$hdr.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 15)))
[void]$hdr.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Percent, 60)))
[void]$hdr.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Percent, 40)))
$root.Controls.Add($hdr, 0, 0)

$lblTitle = New-Object System.Windows.Forms.Label
$lblTitle.Text = "Windows Thermal Protection"
$lblTitle.UseMnemonic = $false
$lblTitle.Dock = "Fill"
$lblTitle.TextAlign = "MiddleLeft"
$lblTitle.ForeColor = $fgText
$hdr.Controls.Add($lblTitle, 0, 0)

$lblBadge = New-Object System.Windows.Forms.Label
$lblBadge.Text = $AppVersion
$lblBadge.UseMnemonic = $false
$lblBadge.Dock = "Fill"
$lblBadge.Margin = New-Object System.Windows.Forms.Padding(12, 8, 4, 8)
$lblBadge.TextAlign = "MiddleCenter"
$lblBadge.ForeColor = $bgMain
$lblBadge.BackColor = $accentOk
$hdr.Controls.Add($lblBadge, 1, 0)

$lblSub = New-Object System.Windows.Forms.Label
$lblSub.Text = "MB: $($hw.Mb)   |   Safeguard: 85 ${deg}C / 72 ${deg}C   |   $UxtuStatus"
$lblSub.UseMnemonic = $false
$lblSub.Dock = "Fill"
$lblSub.TextAlign = "MiddleLeft"
$lblSub.ForeColor = $fgMuted
$hdr.SetColumnSpan($lblSub, 2)
$hdr.Controls.Add($lblSub, 0, 1)

# ---- Card Helper (TableLayoutPanel inside = ZERO overlap at any size!) ----
function New-AdaptiveCard($titleText, $hasBar) {
    $card = New-Object System.Windows.Forms.TableLayoutPanel
    $card.Dock = "Fill"
    $card.Margin = New-Object System.Windows.Forms.Padding(8)
    $card.Padding = New-Object System.Windows.Forms.Padding(16, 12, 16, 12)
    $card.BackColor = $bgCard
    $card.ColumnCount = 1
    [void]$card.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 100)))

    $t = New-Object System.Windows.Forms.Label
    $t.Text = $titleText
    $t.UseMnemonic = $false
    $t.Dock = "Fill"
    $t.TextAlign = "MiddleLeft"
    $t.ForeColor = $fgMuted

    $v = New-Object System.Windows.Forms.Label
    $v.Text = "--"
    $v.UseMnemonic = $false
    $v.Dock = "Fill"
    $v.TextAlign = "MiddleLeft"
    $v.ForeColor = $fgText

    if ($hasBar) {
        $card.RowCount = 4
        [void]$card.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Percent, 22)))
        [void]$card.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Percent, 44)))
        [void]$card.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Percent, 14)))
        [void]$card.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Percent, 20)))

        $bar = New-Object System.Windows.Forms.ProgressBar
        $bar.Dock = "Fill"
        $bar.Margin = New-Object System.Windows.Forms.Padding(0, 4, 0, 4)

        $sub = New-Object System.Windows.Forms.Label
        $sub.Text = ""
        $sub.UseMnemonic = $false
        $sub.Dock = "Fill"
        $sub.TextAlign = "MiddleLeft"
        $sub.ForeColor = $fgMuted

        $card.Controls.Add($t, 0, 0)
        $card.Controls.Add($v, 0, 1)
        $card.Controls.Add($bar, 0, 2)
        $card.Controls.Add($sub, 0, 3)
        return @{ Panel = $card; Title = $t; Value = $v; Bar = $bar; Sub = $sub }
    } else {
        $card.RowCount = 2
        [void]$card.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Percent, 30)))
        [void]$card.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Percent, 70)))
        $card.Controls.Add($t, 0, 0)
        $card.Controls.Add($v, 0, 1)
        return @{ Panel = $card; Title = $t; Value = $v }
    }
}

# ---- ROW 1: Temperature Cards (2 columns) ----
$tempRow = New-Object System.Windows.Forms.TableLayoutPanel
$tempRow.Dock = "Fill"
$tempRow.ColumnCount = 2
$tempRow.RowCount = 1
[void]$tempRow.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 50)))
[void]$tempRow.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 50)))
[void]$tempRow.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Percent, 100)))
$root.Controls.Add($tempRow, 0, 1)

$cCpuTemp = New-AdaptiveCard "CPU / SYSTEM TEMP" $false
$cGpuTemp = New-AdaptiveCard "NVIDIA GPU TEMP" $false
$tempRow.Controls.Add($cCpuTemp.Panel, 0, 0)
$tempRow.Controls.Add($cGpuTemp.Panel, 1, 0)

# ---- ROW 2: Usage Cards (3 columns) ----
$useRow = New-Object System.Windows.Forms.TableLayoutPanel
$useRow.Dock = "Fill"
$useRow.ColumnCount = 3
$useRow.RowCount = 1
[void]$useRow.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 33.33)))
[void]$useRow.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 33.34)))
[void]$useRow.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 33.33)))
[void]$useRow.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Percent, 100)))
$root.Controls.Add($useRow, 0, 2)

$cCpuUse = New-AdaptiveCard "CPU USAGE" $true
$cRamUse = New-AdaptiveCard "RAM USAGE" $true
$cGpuUse = New-AdaptiveCard "GPU USAGE" $true
$useRow.Controls.Add($cCpuUse.Panel, 0, 0)
$useRow.Controls.Add($cRamUse.Panel, 1, 0)
$useRow.Controls.Add($cGpuUse.Panel, 2, 0)

# ---- ROW 3: Status Bar ----
$pStatus = New-Object System.Windows.Forms.Panel
$pStatus.Dock = "Fill"
$pStatus.Margin = New-Object System.Windows.Forms.Padding(8)
$pStatus.Padding = New-Object System.Windows.Forms.Padding(16, 4, 16, 4)
$pStatus.BackColor = $bgCard
$root.Controls.Add($pStatus, 0, 3)

$lblStatus = New-Object System.Windows.Forms.Label
$lblStatus.Text = "Checking sensors..."
$lblStatus.UseMnemonic = $false
$lblStatus.Dock = "Fill"
$lblStatus.TextAlign = "MiddleLeft"
$lblStatus.ForeColor = $accentOk
$pStatus.Controls.Add($lblStatus)

# ---- ROW 4: Footer + Close Button ----
$ftr = New-Object System.Windows.Forms.TableLayoutPanel
$ftr.Dock = "Fill"
$ftr.ColumnCount = 2
$ftr.RowCount = 1
[void]$ftr.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 80)))
[void]$ftr.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 20)))
[void]$ftr.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Percent, 100)))
$root.Controls.Add($ftr, 0, 4)

$lblNote = New-Object System.Windows.Forms.Label
$lblNote.Text = "Developed by Suresh Jonnalagadda   |   Safe to close - protection stays active."
$lblNote.UseMnemonic = $false
$lblNote.Dock = "Fill"
$lblNote.Margin = New-Object System.Windows.Forms.Padding(8, 0, 0, 0)
$lblNote.TextAlign = "MiddleLeft"
$lblNote.ForeColor = $fgMuted
$ftr.Controls.Add($lblNote, 0, 0)

$btnClose = New-Object System.Windows.Forms.Button
$btnClose.Text = "Close"
$btnClose.Dock = "Fill"
$btnClose.Margin = New-Object System.Windows.Forms.Padding(8, 6, 8, 6)
$btnClose.FlatStyle = "Flat"
$btnClose.BackColor = $bgCard
$btnClose.ForeColor = $fgText
$ftr.Controls.Add($btnClose, 1, 0)

# Adaptive font scaling based on current window size
$applyFonts = {
    $scale = [math]::Max(0.85, [math]::Min(1.85, [math]::Min($form.ClientSize.Width / 960.0, $form.ClientSize.Height / 680.0)))

    $lblTitle.Font  = New-Object System.Drawing.Font("Segoe UI", [single](24 * $scale), [System.Drawing.FontStyle]::Bold)
    $lblBadge.Font  = New-Object System.Drawing.Font("Segoe UI", [single](13 * $scale), [System.Drawing.FontStyle]::Bold)
    $lblSub.Font    = New-Object System.Drawing.Font("Segoe UI", [single](12 * $scale))

    foreach ($tc in @($cCpuTemp, $cGpuTemp)) {
        $tc.Title.Font = New-Object System.Drawing.Font("Segoe UI", [single](13 * $scale), [System.Drawing.FontStyle]::Bold)
        $tc.Value.Font = New-Object System.Drawing.Font("Segoe UI", [single](42 * $scale), [System.Drawing.FontStyle]::Bold)
    }

    foreach ($uc in @($cCpuUse, $cRamUse, $cGpuUse)) {
        $uc.Title.Font = New-Object System.Drawing.Font("Segoe UI", [single](12 * $scale), [System.Drawing.FontStyle]::Bold)
        $uc.Value.Font = New-Object System.Drawing.Font("Segoe UI", [single](36 * $scale), [System.Drawing.FontStyle]::Bold)
        $uc.Sub.Font   = New-Object System.Drawing.Font("Segoe UI", [single](11 * $scale))
    }

    $lblStatus.Font = New-Object System.Drawing.Font("Segoe UI", [single](13 * $scale), [System.Drawing.FontStyle]::Bold)
    $lblNote.Font   = New-Object System.Drawing.Font("Segoe UI", [single](11 * $scale))
    $btnClose.Font  = New-Object System.Drawing.Font("Segoe UI", [single](12 * $scale), [System.Drawing.FontStyle]::Bold)
}

function Get-TempColor($t) {
    if ($null -eq $t) { return $fgMuted }
    if ($t -ge 85) { return $accentHot }
    if ($t -ge 75) { return $accentWarn }
    return $accentOk
}

$updateUI = {
    $m = Get-Metrics

    if ($null -ne $m.CpuTemp) {
        $cCpuTemp.Value.Text = "$($m.CpuTemp) ${deg}C"
        $cCpuTemp.Value.ForeColor = Get-TempColor $m.CpuTemp
    } else {
        $cCpuTemp.Value.Text = "N/A"
        $cCpuTemp.Value.ForeColor = $fgMuted
    }

    if ($null -ne $m.GpuTemp) {
        $cGpuTemp.Value.Text = "$($m.GpuTemp) ${deg}C"
        $cGpuTemp.Value.ForeColor = Get-TempColor $m.GpuTemp
    } else {
        $cGpuTemp.Value.Text = "N/A"
        $cGpuTemp.Value.ForeColor = $fgMuted
    }

    $cCpuUse.Value.Text = "$($m.CpuPct)%"
    $cCpuUse.Value.ForeColor = $accentBlue
    $cCpuUse.Bar.Value = [math]::Max(0, [math]::Min(100, [int]$m.CpuPct))
    $cCpuUse.Sub.Text = $hw.Cpu

    $cRamUse.Value.Text = "$($m.RamPct)%"
    $cRamUse.Value.ForeColor = $accentBlue
    $cRamUse.Bar.Value = [math]::Max(0, [math]::Min(100, [int]$m.RamPct))
    $cRamUse.Sub.Text = "$($m.RamUsed)/$($m.RamTotal) GB  ($($hw.Ram))"

    if ($null -ne $m.GpuPct) {
        $cGpuUse.Value.Text = "$($m.GpuPct)%"
        $cGpuUse.Value.ForeColor = $accentBlue
        $cGpuUse.Bar.Value = [math]::Max(0, [math]::Min(100, [int]$m.GpuPct))
        $cGpuUse.Sub.Text = $hw.Gpu
    } else {
        $cGpuUse.Value.Text = "N/A"
        $cGpuUse.Value.ForeColor = $fgMuted
        $cGpuUse.Bar.Value = 0
        $cGpuUse.Sub.Text = ""
    }

    $maxT = @($m.CpuTemp, $m.GpuTemp | Where-Object { $_ -ne $null }) | Measure-Object -Maximum | Select-Object -ExpandProperty Maximum
    if ($null -ne $maxT -and $maxT -ge 85) {
        $lblStatus.Text = "* COOLING ACTIVE ($maxT ${deg}C >= 85 ${deg}C) - Limiting CPU & closing clutter"
        $lblStatus.ForeColor = $accentHot
    } else {
        $lblStatus.Text = "* NORMAL & PROTECTED   |   Peak: $maxT ${deg}C   |   Auto-refresh: 4s"
        $lblStatus.ForeColor = $accentOk
    }
}

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 4000
$timer.Add_Tick($updateUI)

$btnClose.Add_Click({
    $timer.Stop()
    $form.Close()
})

$form.Add_Resize($applyFonts)
$form.Add_Shown({
    & $applyFonts
    & $updateUI
    $timer.Start()
})
$form.Add_FormClosing({
    $timer.Stop()
})

[void]$form.ShowDialog()
