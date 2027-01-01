# Super Mario Galaxy launcher: a friendly window with PLAY, controllers, key remapping and
# saves, then the game with those settings. Play.bat and Launch.bat open it.
#
# The build settings are kept in launcher.ini beside this script; the controllers, pads and
# key bindings live in controllers.ini, the file the game's console reads.
#
#   -SelfTest          build the window, check it, close (no game starts)
#   -ShotDir DIR       with -SelfTest: save launcher-*.png pictures here
param(
  [switch]$SelfTest,
  [string]$ShotDir = ''
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()
if ($SelfTest) {
  # A UI-thread error would otherwise open WinForms' error dialog and wait for a click:
  # catch it, record it and close the window. The mode must be set before any window exists.
  [System.Windows.Forms.Application]::SetUnhandledExceptionMode([System.Windows.Forms.UnhandledExceptionMode]::CatchException)
  [System.Windows.Forms.Application]::add_ThreadException({
    param($sender, $eventArgs)
    $script:SelfTestError = "selftest: unhandled: $($eventArgs.Exception.Message)"
    try { $script:SelfTestTimer.Stop() } catch { }
    try { $form.Close() } catch { }
  })
}

$play = $PSScriptRoot
$configPath = Join-Path $play 'launcher.ini'
$controllersPath = Join-Path $play 'controllers.ini'

# The save tool (Saves.ps1 beside this script): lists, backs up and restores the game's
# saves. Older builds don't carry it, so the saves page stays disabled without it.
$savesScript = Join-Path $play 'Saves.ps1'
if (Test-Path -LiteralPath $savesScript) { . $savesScript }

# The launcher's own pieces: controllers.ini model, SDL3 pad list, theme/drawing, window.
. (Join-Path $play 'controllers.ps1')
. (Join-Path $play 'pads.ps1')
. (Join-Path $play 'ui.ps1')

if ($SelfTest) {
  # Official art: the pictures ride in play\assets, so every one of them must load.
  $missingArt = @($script:ArtNames | Where-Object { -not $script:Art[$_] })
  if ($missingArt.Count -eq 0) { Write-Host ("selftest: official art ok ({0} pictures)" -f $script:ArtNames.Count) }
  else { Write-Host ("selftest: official art missing: {0}" -f ($missingArt -join ', ')) }
}

# Picture sizes the runtime accepts, friendliest name first (WII_RECOMP_SCALE).
$pictures = @(
  @{ Label = 'High - 3x (recommended)'; Value = '3/1' },
  @{ Label = 'Sharpest - 4x'; Value = '4' },
  @{ Label = 'Medium - 2.5x'; Value = '5/2' },
  @{ Label = 'Low - 2x'; Value = '2' },
  @{ Label = 'Wii original - 1x'; Value = '1' }
)

$settings = @{
  picture = '3/1'
  fullscreen = 'no'
  sound = 'yes'
}

function Read-Config {
  if (-not (Test-Path $configPath)) { return }
  foreach ($line in [IO.File]::ReadAllLines($configPath)) {
    $content = ($line -replace '#.*$', '').Trim()
    if (-not $content) { continue }
    $parts = $content -split '=', 2
    if ($parts.Count -ne 2) { continue }
    $key = $parts[0].Trim().ToLower()
    $value = $parts[1].Trim().ToLower()
    switch ($key) {
      'picture'    { if ($pictures.Value -contains $value) { $settings.picture = $value } }
      'fullscreen' { if ($value -in 'yes', 'no') { $settings.fullscreen = $value } }
      'sound'      { if ($value -in 'yes', 'no') { $settings.sound = $value } }
    }
  }
}

function Save-Config {
  $lines = @(
    '# Super Mario Galaxy launcher settings. Delete this file to go back to the defaults.',
    "# picture is a scale from 1 (the Wii's own) to 4: 1, 2, 5/2 or 3/1 (how this build was made).",
    "picture = $($settings.picture)",
    "fullscreen = $($settings.fullscreen)",
    "sound = $($settings.sound)"
  )
  [IO.File]::WriteAllLines($configPath, $lines)
}

function Start-Game {
  $exe = Join-Path $play 'wii-recomp.exe'
  if (-not (Test-Path $exe)) { throw "The game isn't built yet: wii-recomp.exe is missing from this folder." }
  $game = Get-ChildItem (Join-Path $play 'games') -Filter '*.wrd' -ErrorAction SilentlyContinue | Select-Object -First 1
  if (-not $game) { throw "The game data is missing: there is no .wrd file in the games folder." }

  # The runtime's switches: WII_RECOMP_SCALE picks the picture's size, WII_RECOMP_FULLSCREEN
  # any value but 0 starts full screen, and WII_RECOMP_MUTE is read as "set at all" -- so
  # it is removed from the environment when the sound should play.
  $env:WII_RECOMP_SCALE = $settings.picture
  if ($settings.fullscreen -eq 'yes') { $env:WII_RECOMP_FULLSCREEN = '1' }
  else { Remove-Item Env:\WII_RECOMP_FULLSCREEN -ErrorAction SilentlyContinue }
  if ($settings.sound -eq 'no') { $env:WII_RECOMP_MUTE = '1' }
  else { Remove-Item Env:\WII_RECOMP_MUTE -ErrorAction SilentlyContinue }

  Start-Process -FilePath $exe -ArgumentList "games\$($game.Name)" -WorkingDirectory $play
}

$script:SelfTestError = ''
$script:PadInfo = @{ ok = $false; error = ''; pads = @() }
$script:State = Parse-ControllersIni $controllersPath

if ($SelfTest) {
  # Launcher settings round-trip, on a temporary file.
  $realConfig = $configPath
  $configPath = Join-Path ([IO.Path]::GetTempPath()) ("smg-launcher-{0}.ini" -f $PID)
  $settings.picture = '4'; $settings.fullscreen = 'yes'; $settings.sound = 'no'
  Save-Config
  $settings.picture = '3/1'; $settings.fullscreen = 'no'; $settings.sound = 'yes'
  Read-Config
  if ($settings.picture -ne '4' -or $settings.fullscreen -ne 'yes' -or $settings.sound -ne 'no') { throw 'config roundtrip failed' }
  Remove-Item -LiteralPath $configPath -Force -ErrorAction SilentlyContinue
  $configPath = $realConfig
  $settings = @{ picture = '3/1'; fullscreen = 'no'; sound = 'yes' }
  Write-Host 'selftest: config roundtrip ok'

  # controllers.ini model round-trip: write a changed state, read it back, check every field.
  $tmpCtl = Join-Path ([IO.Path]::GetTempPath()) ("smg-controllers-{0}.ini" -f $PID)
  $testState = New-DefaultControllerState
  $testState.players[0].attachment = 'classic'
  $testState.players[0].padMode = 'serial'
  $testState.players[0].padSerial = 'ABC123'
  Set-PointerMode $testState.players[0] 'mouse'
  $testState.players[1].attachment = 'none'
  $testState.keys['a'] = 'space'
  $testState.keys['up'] = 'up'
  Write-ControllersIni $tmpCtl $testState
  $loaded = Parse-ControllersIni $tmpCtl
  if ($loaded.players[0].attachment -ne 'classic' -or $loaded.players[0].padMode -ne 'serial' -or $loaded.players[0].padSerial -ne 'ABC123') { throw 'controllers roundtrip: player 1 failed' }
  if (-not $loaded.players[0].pointerMouse -or $loaded.players[0].pointerGyro -or $loaded.players[0].pointerStick) { throw 'controllers roundtrip: pointer failed' }
  if ($loaded.players[1].attachment -ne 'none') { throw 'controllers roundtrip: player 2 failed' }
  if ($loaded.keys['a'] -ne 'space' -or $loaded.keys['up'] -ne 'up') { throw 'controllers roundtrip: keys failed' }
  $written = [IO.File]::ReadAllText($tmpCtl)
  if ($written -notmatch 'source = keyboard, mouse, pad:ABC123') { throw 'controllers write: source line wrong' }
  if ($written -notmatch '(?m)^a = space\r?$') { throw 'controllers write: key line wrong' }
  Reset-DefaultKeys $loaded
  if ((Get-BindingChipText $loaded.keys['a']) -ne 'E, Enter') { throw 'default keys wrong' }
  foreach ($control in $script:AllControls) {
    foreach ($token in ($script:DefaultKeys[$control] -split ',')) {
      if (-not (Test-KeyName ($token.Trim()))) { throw "default key not valid: $token (valid key names known: $($script:ValidKeys.Count))" }
    }
  }
  Write-Host ("selftest: controllers roundtrip ok ({0} valid key names)" -f $script:ValidKeys.Count)
  Remove-Item -LiteralPath $tmpCtl -Force -ErrorAction SilentlyContinue

  # WinForms key codes to the runtime's key names.
  $mapChecks = @(
    @(65, 65, 'a'), @(90, 90, 'z'), @(48, 48, '0'), @(13, 13, 'enter'), @(38, 38, 'up'),
    @(160, 160, 'left_shift'), @(162, 162, 'left_control'), @(187, 187, 'equal'), @(189, 189, 'minus'),
    @(112, 112, 'f1'), @(123, 123, 'f12'), @(32, 32, 'space'), @(8, 8, 'backspace'), @(191, 191, 'slash')
  )
  foreach ($chk in $mapChecks) {
    if ((Map-KeyToRuntime $chk[0] $chk[1]) -ne $chk[2]) { throw ("key map failed for " + $chk[0]) }
  }
  Write-Host 'selftest: key map ok'

  # SDL3 pad detection: SDL3.dll sits beside the game in play\, so the launcher sees the
  # same controllers the game will.
  $padProbe = Get-ConnectedPads $play
  if ($padProbe.ok) {
    Write-Host ("selftest: SDL pad detection ok, pads={0}" -f $padProbe.pads.Count)
  } elseif (Test-Path -LiteralPath (Join-Path $play 'SDL3.dll')) {
    throw ("SDL pad detection failed: " + $padProbe.error)
  } else {
    Write-Host 'selftest: pad detection skipped (SDL3.dll not in this folder)'
  }
}

Read-Config
. (Join-Path $play 'window.ps1')

function Save-LauncherShot([string]$fileName) {
  if (-not $ShotDir) { return }
  $bmp = New-Object System.Drawing.Bitmap -ArgumentList $form.Width, $form.Height
  $form.DrawToBitmap($bmp, (New-Object System.Drawing.Rectangle -ArgumentList 0, 0, $form.Width, $form.Height))
  $seen = New-Object 'System.Collections.Generic.HashSet[int]'
  for ($y = 0; $y -lt $bmp.Height; $y += 19) {
    for ($x = 0; $x -lt $bmp.Width; $x += 23) { [void]$seen.Add($bmp.GetPixel($x, $y).ToArgb()) }
  }
  if ($seen.Count -lt 8) { $script:SelfTestError = "selftest: $fileName looks blank ($($seen.Count) colours)" }
  if (-not (Test-Path -LiteralPath $ShotDir)) { New-Item -ItemType Directory -Force -Path $ShotDir | Out-Null }
  $path = Join-Path $ShotDir $fileName
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  Write-Host ("shot: {0} ({1}x{2}, {3} colours)" -f $path, $bmp.Width, $bmp.Height, $seen.Count)
  $bmp.Dispose()
}

if ($SelfTest) {
  $script:SelfTestStep = 0
  $script:SelfTestTimer = New-Object System.Windows.Forms.Timer
  $script:SelfTestTimer.Interval = 450
  $script:SelfTestTimer.Add_Tick({
    try {
      $script:SelfTestStep += 1
      if ($script:SelfTestStep -eq 1) {
        Save-LauncherShot 'launcher-home.png'
        Show-Page 'controllers'
      } elseif ($script:SelfTestStep -eq 2) {
        Save-LauncherShot 'launcher-controllers.png'
        Show-Page 'controls'
      } elseif ($script:SelfTestStep -eq 3) {
        Save-LauncherShot 'launcher-controls.png'
        # Remap through the same path the key capture uses, then reset to the preset.
        $script:State.keys['a'] = 'space'
        Update-KeyChips
        if ($script:KeyChips['a'].Text -ne 'Space') { $script:SelfTestError = 'selftest: a key chip did not update after remap' }
        Reset-DefaultKeys $script:State
        Update-KeyChips
        if ($script:KeyChips['a'].Text -ne 'E, Enter') { $script:SelfTestError = 'selftest: a key chip did not reset' }
        Show-Page 'saves'
      } elseif ($script:SelfTestStep -eq 4) {
        Save-LauncherShot 'launcher-saves.png'
        if ($script:KeyChips.Count -ne 29) { $script:SelfTestError = ("selftest: expected 29 key chips, found {0}" -f $script:KeyChips.Count) }
        if ($header.Height -lt 90) { $script:SelfTestError = 'selftest: header collapsed' }
        if ($playButton.Height -lt 44) { $script:SelfTestError = 'selftest: PLAY button collapsed' }
        if ($script:NavButtons.Count -ne 4 -or $script:Pages.Count -ne 4) { $script:SelfTestError = 'selftest: pages or navigation missing' }
        if ($script:SummaryLabels.Count -lt 6) { $script:SelfTestError = 'selftest: home summary missing' }
        $script:SelfTestTimer.Stop()
        $form.Close()
      }
    } catch {
      $script:SelfTestError = "selftest: $($_.Exception.Message)"
      try { $script:SelfTestTimer.Stop() } catch { }
      try { $form.Close() } catch { }
    }
  })
  $script:SelfTestTimer.Start()
  [void]$form.ShowDialog()
  if ($script:SelfTestError) { Write-Host $script:SelfTestError; exit 1 }
  Write-Host 'selftest: ok'
  exit 0
}

[void]$form.ShowDialog()
