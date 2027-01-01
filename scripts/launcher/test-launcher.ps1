# Checks the launcher the way a player's PC runs it: Windows PowerShell 5.1 (what Play.bat
# starts), building the window with -SelfTest, exercising every page and keeping pictures
# of them.
#
#   pwsh ./scripts/launcher/test-launcher.ps1
param([string]$Out = 'build\launcher')
$ErrorActionPreference = 'Stop'
# This file lives in scripts\launcher: the repository root is two folders up.
$here = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$stage = Join-Path $here $Out
if (Test-Path $stage) { Remove-Item -Recurse -Force $stage }
New-Item -ItemType Directory -Force $stage | Out-Null
foreach ($file in @('Launch.ps1', 'controllers.ps1', 'pads.ps1', 'ui.ps1', 'window.ps1', 'Launch.bat')) {
  Copy-Item (Join-Path $here "scripts\launcher\$file") $stage
}
Copy-Item (Join-Path $here 'scripts\Saves.ps1') $stage
Copy-Item (Join-Path $here 'scripts\launcher\assets') (Join-Path $stage 'assets') -Recurse
# SDL3.dll and the DLLs beside it from the built play folder, when the runner has them: the
# self test then proves the gamepad list code really loads SDL and starts it.
$playDir = Join-Path $here 'play'
$sdl = Join-Path $playDir 'SDL3.dll'
$hasSdl = Test-Path -LiteralPath $sdl
if ($hasSdl) {
  Get-ChildItem -LiteralPath $playDir -Filter '*.dll' | ForEach-Object { Copy-Item -LiteralPath $_.FullName $stage }
}

$ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
if (-not (Test-Path $ps)) { throw "Windows PowerShell 5.1 not found at $ps" }
$launcher = Join-Path $stage 'Launch.ps1'
$log = Join-Path $stage 'selftest.log'

$outFile = Join-Path $stage 'selftest.out'
$errFile = Join-Path $stage 'selftest.err'
$proc = Start-Process -FilePath $ps -NoNewWindow -PassThru `
  -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$launcher`"", '-SelfTest', '-ShotDir', "`"$stage`"") `
  -RedirectStandardOutput $outFile -RedirectStandardError $errFile
$finished = $proc.WaitForExit(180000)
if (-not $finished) { try { $proc.Kill() } catch { } }
$lines = @()
if (Test-Path $outFile) { $lines += Get-Content $outFile }
if (Test-Path $errFile) { $lines += Get-Content $errFile }
$lines | ForEach-Object { Write-Host $_ }
$lines | Set-Content $log
if (-not $finished) { throw 'launcher -SelfTest timed out after 180 s' }
$code = $proc.ExitCode
if ($code) { throw "launcher -SelfTest exited with code $code" }
if (-not ($lines -match 'selftest: ok')) { throw 'launcher -SelfTest did not say ok' }
foreach ($marker in @('selftest: official art ok', 'selftest: config roundtrip ok', 'selftest: controllers roundtrip ok', 'selftest: key map ok')) {
  if (-not ($lines -match [regex]::Escape($marker))) { throw "missing self-test result: $marker" }
}
if ($hasSdl -and -not ($lines -match 'selftest: SDL pad detection ok')) {
  throw 'SDL pad detection did not run with SDL3.dll present'
}

foreach ($name in @('launcher-home.png', 'launcher-controllers.png', 'launcher-controls.png', 'launcher-saves.png')) {
  $file = Join-Path $stage $name
  if (-not (Test-Path $file)) { throw "no picture at $file" }
  $length = (Get-Item $file).Length
  if ($length -lt 6000) { throw "picture too small: $file ($length bytes)" }
}

# The shipped starters must open the launcher.
$bat = Get-Content (Join-Path $stage 'Launch.bat') -Raw
if ($bat -notmatch 'Launch\.ps1') { throw 'Launch.bat does not start Launch.ps1' }
$playBat = Join-Path $here 'play\Play.bat'
if (Test-Path $playBat) {
  $bat = Get-Content $playBat -Raw
  if ($bat -notmatch 'Launch\.ps1') { throw 'play\Play.bat does not open the launcher' }
}
Write-Host 'launcher selftest ok'
