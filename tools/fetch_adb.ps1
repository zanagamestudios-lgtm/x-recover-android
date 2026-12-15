# Copies adb (Android SDK platform-tools) into windows/adb so it is bundled
# next to XRecoverAndroid.exe by the CMake install step.
# Usage: powershell -File tools\fetch_adb.ps1 [-Source <platform-tools folder>]
param([string]$Source)
$ErrorActionPreference = 'Stop'
if (-not $Source) {
  $roots = @($env:ANDROID_HOME, $env:ANDROID_SDK_ROOT, "$env:LOCALAPPDATA\Android\Sdk", "$env:USERPROFILE\Android\Sdk") | Where-Object { $_ }
  $Source = $roots | ForEach-Object { Join-Path $_ 'platform-tools' } | Where-Object { Test-Path (Join-Path $_ 'adb.exe') } | Select-Object -First 1
  if (-not $Source) { throw 'Android SDK platform-tools not found. Install them with Android Studio or pass -Source <folder>.' }
}
$dest = Join-Path $PSScriptRoot '..\windows\adb'
New-Item -ItemType Directory -Force $dest | Out-Null
foreach ($f in 'adb.exe', 'AdbWinApi.dll', 'AdbWinUsbApi.dll', 'NOTICE.txt', 'source.properties') {
  $src = Join-Path $Source $f
  if (Test-Path $src) { Copy-Item $src $dest -Force }
}
if (-not (Test-Path (Join-Path $dest 'adb.exe'))) { throw "adb.exe not found in $Source" }
Write-Host "adb copied to $dest"
