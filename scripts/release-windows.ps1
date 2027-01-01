# Publishes the built play\ folder to the rolling "latest" GitHub release as ONE zip.
#
# GitHub caps a release asset at 2 GiB (2,147,483,648 bytes), and this payload sits just
# over it with plain deflate. So the zip is made with 7-Zip's LZMA (method 14, opened by
# 7-Zip, WinRAR and PeaZip; note zip has LZMA, not LZMA2 — 7-Zip answers LZMA2 with
# "Not implemented"); if that still lands over 2 GiB the archive falls back to a plain zip
# split into .001/.002 volumes.
$ErrorActionPreference = "Stop"
$here = Split-Path -Parent $PSScriptRoot
Set-Location $here
if (-not (Test-Path "play\wii-recomp.exe")) { throw "no play\ build to publish" }

$tag = "latest"
$zip = "dist\super-mario-galaxy-wii-pc-windows.zip"
$assetLimit = 2GB   # GitHub's per-file release asset ceiling

New-Item -ItemType Directory -Force dist | Out-Null
Remove-Item dist\* -Force -ErrorAction SilentlyContinue

# The one file to double-click at the top of the extracted zip: it opens the launcher
# inside play\, so nobody has to dig through the folder to find Play.bat.
$starter = "Play Super Mario Galaxy.bat"
$starterText = @"
@echo off
rem Double-click this to play Super Mario Galaxy (opens the launcher).
call "%~dp0play\Play.bat" %*
"@
Set-Content $starter $starterText -Encoding ASCII

$single = $false
$sevenZip = "C:\Program Files\7-Zip\7z.exe"
if (Test-Path $sevenZip) {
  & $sevenZip a -tzip -m0=LZMA -mx=9 -mmt=on $zip $starter ".\play\*" | Out-Null
  if ($LASTEXITCODE -eq 0 -and (Test-Path $zip) -and ((Get-Item $zip).Length -lt $assetLimit)) {
    $single = $true
  } else {
    Remove-Item $zip -ErrorAction SilentlyContinue
  }
}
if (-not $single) {
  # Fallback: plain zip (bsdtar), split over 1.9 GB into .001/.002 volumes.
  & tar.exe -a -cf $zip $starter play
  if ($LASTEXITCODE) { throw "tar failed" }
  $size = (Get-Item $zip).Length
  if ($size -gt $assetLimit) {
    $partSize = 1800MB
    $in = [System.IO.File]::OpenRead((Join-Path $here $zip))
    $buffer = New-Object byte[] (8MB)
    $index = 1
    while ($in.Position -lt $in.Length) {
      $name = Join-Path $here ("dist\super-mario-galaxy-wii-pc-windows.zip.{0:d3}" -f $index)
      $out = [System.IO.File]::Create($name)
      $written = 0L
      while ($written -lt $partSize) {
        $read = $in.Read($buffer, 0, $buffer.Length)
        if ($read -le 0) { break }
        $out.Write($buffer, 0, $read)
        $written += $read
      }
      $out.Close()
      $index++
    }
    $in.Close()
    Remove-Item $zip
  }
}
Get-ChildItem dist | Format-Table Name, Length
Write-Host ("Single zip: {0}" -f $single)
Remove-Item $starter -Force -ErrorAction SilentlyContinue

& gh release view $tag *> $null
$notes = "Rolling native port builds made in CI from the USA disc (RMGE01). The archives contain the game's data, prepared for your own use. Windows: extract the zip (for the split .zip.001/.002 volumes open .001 with 7-Zip or WinRAR), then double-click Play Super Mario Galaxy.bat in the extracted folder: the launcher opens - press PLAY. Play-test screenshots and the launcher picture are on the playtest release."
if ($LASTEXITCODE) {
  & gh release create $tag --title "Latest build" --notes $notes
} else {
  & gh release edit $tag --title "Latest build" --notes $notes
}
$files = @(Get-ChildItem dist | ForEach-Object { $_.Name })
# Bare file names from inside dist: absolute Windows paths (D:\...) tripped gh's CLI
# argument handling ("no matches found for `D`") when the list held a single file.
$uploadCode = 1
for ($attempt = 1; $attempt -le 5; $attempt++) {
  Push-Location dist
  & gh release upload $tag @files --clobber
  $uploadCode = $LASTEXITCODE
  Pop-Location
  if (-not $uploadCode) { break }
  Start-Sleep -Seconds 10
}
if ($uploadCode) { throw "gh release upload failed" }

# A single zip replaces the old split volumes; clear them so the release has one download.
if ($single) {
  foreach ($part in @("super-mario-galaxy-wii-pc-windows.zip.001", "super-mario-galaxy-wii-pc-windows.zip.002", "super-mario-galaxy-wii-pc-windows.zip.003")) {
    & gh release delete-asset $tag $part -y *> $null
  }
}
Write-Host "Published to the '$tag' release."
# gh answers a missing asset with exit code 1; the step must not inherit it as its own.
exit 0
