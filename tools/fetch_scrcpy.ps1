# Downloads the official scrcpy release (Apache-2.0) and copies the server
# and the FFmpeg decoder DLLs into windows/scrcpy for bundling.
$ErrorActionPreference = 'Stop'
$version = '5.0.1'
$sha256 = 'b12a2c4ee8be317422451fc7dcf8ee20a71b5ea7ef9ad73ddd825a25316227a5'
$url = "https://github.com/Genymobile/scrcpy/releases/download/v$version/scrcpy-win64-v$version.zip"
$tmp = Join-Path ([IO.Path]::GetTempPath()) "scrcpy-$version"
New-Item -ItemType Directory -Force $tmp | Out-Null
$zip = Join-Path $tmp 'scrcpy.zip'
if (-not (Test-Path $zip)) { Invoke-WebRequest $url -OutFile $zip -UseBasicParsing }
if ((Get-FileHash $zip -Algorithm SHA256).Hash.ToLower() -ne $sha256) { Remove-Item $zip; throw 'SHA256 mismatch' }
Expand-Archive $zip -DestinationPath $tmp -Force
$src = Get-ChildItem $tmp -Directory | Where-Object Name -like 'scrcpy-win64*' | Select-Object -First 1
$dest = Join-Path $PSScriptRoot '..\windows\scrcpy'
New-Item -ItemType Directory -Force $dest | Out-Null
foreach ($f in 'scrcpy-server', 'avcodec-63.dll', 'avutil-61.dll', 'swresample-7.dll', 'LICENSE.txt') {
  Copy-Item (Join-Path $src.FullName $f) $dest -Force
}
Set-Content (Join-Path $dest 'VERSION') $version
Write-Host "scrcpy $version copied to $dest"
