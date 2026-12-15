param(
    [int]$TriggerTempC = 85,
    [int]$RecoverTempC = 72,
    [int]$CheckIntervalSec = 30,
    [switch]$TestOnce
)

$ErrorActionPreference = 'SilentlyContinue'
$LogPath = Join-Path $PSScriptRoot "thermal-guard.log"
$BalancedGuid = "381b4222-f694-41f0-9685-ff5bb260df2e"

# Non-essential background/media/torrent apps safe to close during overheating (Process Lasso, cFosSpeed & AI apps stay protected)
$SafeToStopApps = @(
    "RazerCortex",
    "CortexLauncher",
    "DriverBooster",
    "SmartGameBoost",
    "OneDrive",
    "Teams",
    "Spotify",
    "Discord",
    "Steam",
    "qbittorrent",
    "IDMan",
    "mpc-hc64",
    "vlc",
    "MediaPlayerClassic",
    "ShareX",
    "SnippingTool",
    "Greenshot",
    "Lightshot"
)

function Write-Log {
    param([string]$Message)
    $ts = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $line = "[$ts] $Message"
    Add-Content -Path $LogPath -Value $line
    if ($TestOnce) { Write-Output $line }
}

function Get-Temperatures {
    $acpiTemp = $null
    $gpuTemp = $null

    # 1. Read Windows Thermal Zone counter (works reliably with or without elevation)
    $tzPerf = Get-CimInstance -Namespace root/cimv2 -ClassName Win32_PerfFormattedData_Counters_ThermalZoneInformation | Select-Object -First 1
    if ($tzPerf -and $tzPerf.Temperature -gt 200) {
        $acpiTemp = [math]::Round($tzPerf.Temperature - 273.15, 1)
    } else {
        # Fallback to MSAcpi_ThermalZoneTemperature
        $tz = Get-CimInstance -Namespace root/wmi -ClassName MSAcpi_ThermalZoneTemperature | Select-Object -First 1
        if ($tz -and $tz.CurrentTemperature) {
            $acpiTemp = [math]::Round(($tz.CurrentTemperature - 2732) / 10, 1)
        }
    }

    $gpuRaw = & nvidia-smi --query-gpu=temperature.gpu --format=csv,noheader 2>$null
    if ($gpuRaw -match '^\d+') {
        $gpuTemp = [double]($gpuRaw.Trim())
    }

    $maxTemp = @($acpiTemp, $gpuTemp | Where-Object { $_ -ne $null }) | Measure-Object -Maximum | Select-Object -ExpandProperty Maximum
    return [PSCustomObject]@{
        AcpiTempC = $acpiTemp
        GpuTempC  = $gpuTemp
        MaxTempC  = $maxTemp
    }
}

function Show-Alert {
    param([string]$Title, [string]$Body)
    try {
        Add-Type -AssemblyName System.Windows.Forms
        $notify = New-Object System.Windows.Forms.NotifyIcon
        $notify.Icon = [System.Drawing.SystemIcons]::Warning
        $notify.Visible = $true
        $notify.ShowBalloonTip(6000, $Title, $Body, [System.Windows.Forms.ToolTipIcon]::Warning)
        Start-Sleep -Milliseconds 500
        $notify.Dispose()
    } catch {}
}

function Enable-CoolingMode {
    param([double]$CurrentMax)
    Write-Log "HOT ($CurrentMax C >= $TriggerTempC C): Activating emergency cooling mode."

    # 1. Force Balanced power plan & cap CPU to 60%
    & powercfg /setactive $BalancedGuid | Out-Null
    & powercfg /setacvalueindex $BalancedGuid SUB_PROCESSOR PROCTHROTTLEMAX 60 | Out-Null
    & powercfg /setdcvalueindex $BalancedGuid SUB_PROCESSOR PROCTHROTTLEMAX 55 | Out-Null
    & powercfg /setactive $BalancedGuid | Out-Null

    # 2. Stop safe non-essential background/booster apps
    $stopped = @()
    foreach ($app in $SafeToStopApps) {
        $procs = Get-Process -Name $app -ErrorAction SilentlyContinue
        if ($procs) {
            $procs | Stop-Process -Force -ErrorAction SilentlyContinue
            $stopped += $app
        }
    }
    if ($stopped.Count -gt 0) {
        Write-Log "Stopped background apps: $($stopped -join ', ')"
    }

    # 3. Throttle heavy non-system, non-AI CPU hogs (protect AI apps so they keep priority)
    $protected = @(
        "System", "Idle", "explorer", "svchost", "csrss", "wininit", "services", "lsass", "dwm",
        "powershell", "pwsh", "ProcessLasso", "ProcessGovernor", "cfosspeed",
        "Antigravity", "OpenCode", "LM Studio", "AnythingLLM", "Claude", "ChatGPT", "Codex",
        "Bionic", "Expanse", "Lumo", "Qwen", "NeverWrite", "Stability", "Topaz", "VideoProc",
        "python", "node", "ollama", "llama-server"
    )
    Get-CimInstance Win32_PerfFormattedData_PerfProc_Process |
        Where-Object { $_.PercentProcessorTime -ge 20 -and $_.Name -notin $protected -and $_.Name -notmatch 'LM Studio|AnythingLLM|OpenCode|Antigravity|Claude|ChatGPT|Codex|Topaz|Stability|python|node|ollama' } |
        ForEach-Object {
            $p = Get-Process -Id $_.IDProcess -ErrorAction SilentlyContinue
            if ($p -and $p.PriorityClass -ne 'BelowNormal' -and $p.PriorityClass -ne 'Idle') {
                $p.PriorityClass = 'BelowNormal'
                Write-Log "Lowered CPU priority for $($p.Name) (PID $($p.Id))"
            }
        }

    Show-Alert -Title "Laptop Overheating ($CurrentMax °C)" -Body "Thermal Guard capped CPU to 60% and closed heavy background clutter to cool down."
}

function Restore-NormalMode {
    param([double]$CurrentMax)
    Write-Log "COOLED ($CurrentMax C <= $RecoverTempC C): Restoring Balanced mode (100% AC / 90% DC for full AI speed)."
    & powercfg /setactive $BalancedGuid | Out-Null
    & powercfg /setacvalueindex $BalancedGuid SUB_PROCESSOR PROCTHROTTLEMAX 100 | Out-Null
    & powercfg /setdcvalueindex $BalancedGuid SUB_PROCESSOR PROCTHROTTLEMAX 90 | Out-Null
    & powercfg /setactive $BalancedGuid | Out-Null
}

$coolingActive = $false
Write-Log "Thermal Guard started (Trigger: $TriggerTempC C, Recover: $RecoverTempC C, Interval: $CheckIntervalSec s)."

do {
    $temps = Get-Temperatures
    if ($TestOnce) {
        Write-Log "Sensor check -> System Thermal Zone: $($temps.AcpiTempC) C | NVIDIA GPU: $($temps.GpuTempC) C | Max: $($temps.MaxTempC) C"
        break
    }

    if ($temps.MaxTempC -ne $null) {
        if (-not $coolingActive -and $temps.MaxTempC -ge $TriggerTempC) {
            Enable-CoolingMode -CurrentMax $temps.MaxTempC
            $coolingActive = $true
        }
        elseif ($coolingActive -and $temps.MaxTempC -le $RecoverTempC) {
            Restore-NormalMode -CurrentMax $temps.MaxTempC
            $coolingActive = $false
        }
        elseif (-not $coolingActive) {
            # Guard against Process Lasso forcing Bitsum Highest Performance after reboot
            $activeScheme = (& powercfg /getactivescheme) -join " "
            if ($activeScheme -notmatch $BalancedGuid) {
                & powercfg /setactive $BalancedGuid | Out-Null
            }
        }
    }

    Start-Sleep -Seconds $CheckIntervalSec
} while ($true)
