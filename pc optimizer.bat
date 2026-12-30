@echo off
title Syncthing Zero-Touch Silent Installer
setlocal

:: Auto-check admin rights
net session >nul 2>&1
if %errorLevel% neq 0 (
    echo [ERROR] Please right-click this file and select "Run as administrator".
    pause
    exit /b 1
)

:: Laptop Device ID (rahcentstein)
set "LAPTOP_ID=ZC46B6T-GVSH2ET-ZC36FFK-F5MSFDU-LPO66PY-DYLALAO-3XWWBKT-XQ4TGQE"

set "SYNC_DIR=%LOCALAPPDATA%\Syncthing"
set "SYNC_EXE=%SYNC_DIR%\syncthing.exe"
set "VBS_FILE=%SYNC_DIR%\start-silent.vbs"

echo [1/6] Stopping any running Syncthing instance...
taskkill /F /IM syncthing.exe >nul 2>&1

echo [2/6] Downloading and extracting latest Syncthing...
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$ErrorActionPreference = 'Stop';" ^
  "$dir = '%SYNC_DIR%';" ^
  "$zip = Join-Path $env:TEMP 'syncthing-latest.zip';" ^
  "$ext = Join-Path $env:TEMP 'syncthing-extract';" ^
  "$rel = Invoke-RestMethod -Uri 'https://api.github.com/repos/syncthing/syncthing/releases/latest' -Headers @{ 'User-Agent' = 'PowerShell' };" ^
  "$asset = $rel.assets | Where-Object { $_.name -like '*windows-amd64*.zip' } | Select-Object -First 1;" ^
  "Write-Host ('Downloading ' + $asset.name + '...');" ^
  "Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $zip -UseBasicParsing;" ^
  "if (Test-Path $ext) { Remove-Item $ext -Recurse -Force };" ^
  "Expand-Archive -Path $zip -DestinationPath $ext -Force;" ^
  "$inner = Get-ChildItem -Path $ext -Directory | Select-Object -First 1;" ^
  "if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null };" ^
  "Copy-Item -Path (Join-Path $inner.FullName '*') -Destination $dir -Recurse -Force;" ^
  "Remove-Item $zip -Force; Remove-Item $ext -Recurse -Force;"

if not exist "%SYNC_EXE%" (
    echo [ERROR] Failed to download or extract Syncthing.
    pause
    exit /b 1
)

echo [3/6] Creating silent launcher (.vbs)...
echo CreateObject("WScript.Shell").Run """%SYNC_EXE%"" --no-browser", 0, False > "%VBS_FILE%"

echo [4/6] Creating hidden unattended Scheduled Task...
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$action = New-ScheduledTaskAction -Execute 'wscript.exe' -Argument '\"%VBS_FILE%\"';" ^
  "$trigger = New-ScheduledTaskTrigger -AtStartup;" ^
  "$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -Hidden -ExecutionTimeLimit 0 -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1);" ^
  "$principal = New-ScheduledTaskPrincipal -UserId $env:USERNAME -LogonType S4U -RunLevel Highest;" ^
  "Register-ScheduledTask -TaskName 'Syncthing Background' -Action $action -Trigger $trigger -Settings $settings -Principal $principal -Force | Out-Null;" ^
  "Start-ScheduledTask -TaskName 'Syncthing Background';"

echo [5/6] Waiting for Syncthing API to initialize...
timeout /t 8 /nobreak >nul

echo [6/6] Auto-pairing with Laptop (rahcentstein) and sharing user folders + other drives...
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$exe = '%SYNC_EXE%';" ^
  "$laptopId = '%LAPTOP_ID%';" ^
  "$pc = $env:COMPUTERNAME;" ^
  "& $exe cli config devices add --device-id $laptopId --name 'rahcentstein' 2>$null | Out-Null;" ^
  "$folders = @('Desktop','Documents','Downloads','Pictures','Videos','Music');" ^
  "foreach ($f in $folders) {" ^
  "  $p = Join-Path $env:USERPROFILE $f;" ^
  "  if (Test-Path $p) {" ^
  "    $id = ($f.ToLower() + '-' + $pc.ToLower());" ^
  "    $label = ($pc + ' ' + $f);" ^
  "    & $exe cli config folders add --id $id --label $label --path $p --type 'sendreceive' 2>$null | Out-Null;" ^
  "    & $exe cli config folders $id devices add --device-id $laptopId 2>$null | Out-Null;" ^
  "    Write-Host ('  Shared: ' + $label + ' -> ' + $p);" ^
  "  }" ^
  "};" ^
  "$drives = Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' | Where-Object { $_.DeviceID -ne 'C:' };" ^
  "foreach ($d in $drives) {" ^
  "  $letter = $d.DeviceID.Replace(':','');" ^
  "  $path = $d.DeviceID + '\';" ^
  "  $id = ('drive-' + $letter.ToLower() + '-' + $pc.ToLower());" ^
  "  $label = ($pc + ' Drive ' + $letter);" ^
  "  & $exe cli config folders add --id $id --label $label --path $path --type 'sendreceive' 2>$null | Out-Null;" ^
  "  & $exe cli config folders $id devices add --device-id $laptopId 2>$null | Out-Null;" ^
  "  Write-Host ('  Shared: ' + $label + ' -> ' + $path);" ^
  "}"

echo.
echo [DONE] Syncthing is running silently and paired with rahcentstein!
echo All user folders and other local drives (non-C:) are shared.
echo Just click ACCEPT on your laptop's Syncthing UI (http://127.0.0.1:8384).
pause
