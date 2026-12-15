# Registers zero-touch Windows Thermal Protection v4.3 scheduled tasks (run as Administrator)
$ErrorActionPreference = 'Stop'
$GuardScript = Join-Path $PSScriptRoot "thermal-guard.ps1"
$UxtuCli = Join-Path $PSScriptRoot "UXTU\net10.0-windows10.0.22621.0\Universal X86 Tuning Utility CLI.exe"
$User = "$env:USERDOMAIN\$env:USERNAME"

# 1. Laptop-Thermal-Guard (Logon +20s, auto-restart 3x, no timeout)
$gAction = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$GuardScript`""
$gLogon = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME
$gLogon.Delay = 'PT20S'
$gPrincipal = New-ScheduledTaskPrincipal -UserId $User -LogonType Interactive -RunLevel Highest
$gSettings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Seconds 0) -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1)
Register-ScheduledTask -TaskName "Laptop-Thermal-Guard" -Action $gAction -Trigger $gLogon -Principal $gPrincipal -Settings $gSettings -Force | Out-Null
Start-ScheduledTask -TaskName "Laptop-Thermal-Guard"

# 2. Optional UXTU 85 C cap (Logon +15s AND Wake from Sleep +10s)
if (Test-Path $UxtuCli) {
    $uAction = New-ScheduledTaskAction -Execute $UxtuCli -Argument "--tctl-temp=85"
    $uLogon = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME
    $uLogon.Delay = 'PT15S'
    $cimTriggerClass = Get-CimClass -ClassName MSFT_TaskEventTrigger -Namespace Root/Microsoft/Windows/TaskScheduler
    $uWake = New-CimInstance -CimClass $cimTriggerClass -ClientOnly
    $uWake.Enabled = $true
    $uWake.Subscription = '<QueryList><Query Id="0" Path="System"><Select Path="System">*[System[Provider[@Name="Microsoft-Windows-Power-Troubleshooter"] and EventID=1]]</Select></Query></QueryList>'
    $uWake.Delay = 'PT10S'
    $uSettings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1)
    Register-ScheduledTask -TaskName "UXTU-85C-AutoCap" -Action $uAction -Trigger @($uLogon, $uWake) -Principal $gPrincipal -Settings $uSettings -Force | Out-Null
}

Write-Host "Installed Windows Thermal Protection v4.3 tasks successfully."
