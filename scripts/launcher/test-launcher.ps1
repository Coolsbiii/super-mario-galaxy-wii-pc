# Checks the launcher the way a player's PC runs it: Windows PowerShell 5.1 (what Play.bat
# starts), building the window with -SelfTest and keeping pictures of it.
#
#   pwsh ./scripts/launcher/test-launcher.ps1
param([string]$Out = 'build\launcher')
$ErrorActionPreference = 'Stop'
# This file lives in scripts\launcher: the repository root is two folders up.
$here = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$stage = Join-Path $here $Out
if (Test-Path $stage) { Remove-Item -Recurse -Force $stage }
New-Item -ItemType Directory -Force $stage | Out-Null
Copy-Item "$here\scripts\launcher\Launch.ps1" $stage
Copy-Item "$here\scripts\launcher\Launch.bat" $stage
Copy-Item "$here\scripts\Saves.ps1" $stage

$ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
if (-not (Test-Path $ps)) { throw "Windows PowerShell 5.1 not found at $ps" }
$launcher = Join-Path $stage 'Launch.ps1'
$png = Join-Path $stage 'launcher.png'
$pngMore = Join-Path $stage 'launcher-more.png'
$log = Join-Path $stage 'selftest.log'

$outFile = Join-Path $stage 'selftest.out'
$errFile = Join-Path $stage 'selftest.err'
$proc = Start-Process -FilePath $ps -NoNewWindow -PassThru `
  -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$launcher`"", '-SelfTest', '-Shot', "`"$png`"", '-ShotMore', "`"$pngMore`"") `
  -RedirectStandardOutput $outFile -RedirectStandardError $errFile
$finished = $proc.WaitForExit(120000)
if (-not $finished) { try { $proc.Kill() } catch { } }
$lines = @()
if (Test-Path $outFile) { $lines += Get-Content $outFile }
if (Test-Path $errFile) { $lines += Get-Content $errFile }
$lines | ForEach-Object { Write-Host $_ }
$lines | Set-Content $log
if (-not $finished) { throw 'launcher -SelfTest timed out after 120 s' }
$code = $proc.ExitCode
if ($code) { throw "launcher -SelfTest exited with code $code" }
if (-not ($lines -match 'selftest: ok')) { throw 'launcher -SelfTest did not say ok' }
foreach ($file in @($png, $pngMore)) {
  if (-not (Test-Path $file)) { throw "no picture at $file" }
  $length = (Get-Item $file).Length
  if ($length -lt 3000) { throw "picture too small: $file ($length bytes)" }
}

# The shipped starters must open the launcher.
foreach ($bat in @('Launch.bat')) {
  $text = Get-Content (Join-Path $stage $bat) -Raw
  if ($text -notmatch 'Launch\.ps1') { throw "$bat does not start Launch.ps1" }
}
$playBat = Join-Path $here 'play\Play.bat'
if (Test-Path $playBat) {
  $text = Get-Content $playBat -Raw
  if ($text -notmatch 'Launch\.ps1') { throw 'play\Play.bat does not open the launcher' }
}
Write-Host 'launcher selftest ok'
