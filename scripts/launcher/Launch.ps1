# Super Mario Galaxy launcher: a friendly window with a big Play button and the few settings
# anyone needs, then the game with those settings. Play.bat and Launch.bat open it.
#
# The settings are kept in launcher.ini beside this script; the controller attachments are
# written into controllers.ini, so nothing is hand-edited. The defaults are what the port
# does without a launcher: 3x (how the build was made), windowed, sound on, a Nunchuk on
# every remote.
#
#   -SelfTest        build the window, check it, close (no game starts)
#   -Shot FILE       with -SelfTest: save a picture of the window here
#   -ShotMore FILE   with -SelfTest: save a picture with "More options" open here
param(
  [switch]$SelfTest,
  [string]$Shot = '',
  [string]$ShotMore = ''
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
    $script:selftestError = "selftest: unhandled: $($eventArgs.Exception.Message)"
    try { $timer.Stop() } catch { }
    try { $form.Close() } catch { }
  })
}

$play = $PSScriptRoot
$configPath = Join-Path $play 'launcher.ini'
$controllersPath = Join-Path $play 'controllers.ini'

# The save tool (Saves.ps1 beside this script): lists, backs up and restores the game's
# saves. Older builds don't carry it, so the save rows only show when it's here.
$savesScript = Join-Path $play 'Saves.ps1'
if (Test-Path -LiteralPath $savesScript) { . $savesScript }

# A night-sky window with Mario-yellow accents. Every text pair is at least 4.5:1.
$SPACE = '#0c1230'; $CARD = '#161e4c'; $CARD_HI = '#22306e'; $LINE = '#3a4a9c'
$INK = '#eef1ff'; $MUTED = '#a8b3e2'; $SUN = '#ffcc33'; $SUN_HI = '#ffdb63'; $SUN_DOWN = '#e4b224'
function Html([string]$c) { return [System.Drawing.ColorTranslator]::FromHtml($c) }

# One font builder: the four-argument constructor (name, size, style, unit) is the only
# unambiguous Font overload in Windows PowerShell 5.1's New-Object binder.
function New-Font([string]$family, [float]$size, [string]$style = 'Regular') {
  $fontStyle = [System.Drawing.FontStyle]$style
  return (New-Object System.Drawing.Font -ArgumentList ([string]$family), ([float]$size), ([System.Drawing.FontStyle]$fontStyle), ([System.Drawing.GraphicsUnit]::Point))
}

# Picture sizes the runtime accepts, friendliest name first (WII_RECOMP_SCALE).
$pictures = @(
  @{ Label = 'High - 3x (recommended)'; Value = '3/1' },
  @{ Label = 'Sharpest - 4x'; Value = '4' },
  @{ Label = 'Medium - 2.5x'; Value = '5/2' },
  @{ Label = 'Low - 2x'; Value = '2' },
  @{ Label = 'Wii original - 1x'; Value = '1' }
)
# Each remote's attachment (controllers.ini attachment = ...).
$attachmentOptions = @(
  @{ Label = 'Wii Remote + Nunchuk'; Value = 'nunchuk' },
  @{ Label = 'Wii Remote only'; Value = 'none' },
  @{ Label = 'Classic Controller'; Value = 'classic' }
)

$settings = @{
  picture = '3/1'
  fullscreen = 'no'
  sound = 'yes'
  player1 = 'nunchuk'
  player2 = 'nunchuk'
  player3 = 'nunchuk'
  player4 = 'nunchuk'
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
      'player1'    { if ($attachmentOptions.Value -contains $value) { $settings.player1 = $value } }
      'player2'    { if ($attachmentOptions.Value -contains $value) { $settings.player2 = $value } }
      'player3'    { if ($attachmentOptions.Value -contains $value) { $settings.player3 = $value } }
      'player4'    { if ($attachmentOptions.Value -contains $value) { $settings.player4 = $value } }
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
  for ($p = 1; $p -le 4; $p++) { $lines += "player$p = $($settings["player$p"])" }
  [IO.File]::WriteAllLines($configPath, $lines)
}

# Sets one key in a section of the runtime's controllers.ini. The file the game writes has
# every setting commented out at its default, so a commented line is the one to fill in;
# everything else (key bindings, the other players) is left exactly as it is. The runtime
# names the line and stops on a line it can't read, which is why the value is checked here.
function Set-ControllerSetting([string]$section, [string]$key, [string]$value) {
  $lines = @()
  if (Test-Path $controllersPath) { $lines = [IO.File]::ReadAllLines($controllersPath) }
  $out = New-Object System.Collections.Generic.List[string]
  $inside = $false
  $done = $false
  foreach ($line in $lines) {
    $content = $line.Trim()
    if ($content.StartsWith('[')) {
      if ($inside -and -not $done) { $out.Add("$key = $value"); $done = $true }
      $inside = ($content -eq "[$section]")
      $out.Add($line)
      continue
    }
    if ($inside -and -not $done -and $content -match "^#?\s*$key\s*=") {
      $out.Add("$key = $value")
      $done = $true
      continue
    }
    $out.Add($line)
  }
  if ($inside -and -not $done) { $out.Add("$key = $value"); $done = $true }
  if (-not $done) { $out.Add("[$section]"); $out.Add("$key = $value") }
  [IO.File]::WriteAllLines($controllersPath, $out)
}

function Apply-Controllers {
  for ($p = 1; $p -le 4; $p++) { Set-ControllerSetting "player$p" 'attachment' $settings["player$p"] }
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

# ---- small UI builders --------------------------------------------------------------

function New-Label([string]$text, [float]$size = 10, [string]$color = $INK, [switch]$Bold) {
  $label = New-Object System.Windows.Forms.Label
  $label.Text = $text
  $label.AutoSize = $true
  $style = 'Regular'
  if ($Bold) { $style = 'Bold' }
  $label.Font = New-Font 'Segoe UI' $size $style
  $label.ForeColor = Html $color
  $label.BackColor = [System.Drawing.Color]::Transparent
  return $label
}

function New-SoftButton([string]$text) {
  $b = New-Object System.Windows.Forms.Button
  $b.Text = $text
  $b.AutoSize = $true
  $b.MinimumSize = New-Object System.Drawing.Size -ArgumentList 96, 34
  $b.FlatStyle = 'Flat'
  $b.UseVisualStyleBackColor = $false
  $b.FlatAppearance.BorderColor = Html $LINE
  $b.FlatAppearance.BorderSize = 1
  $b.FlatAppearance.MouseOverBackColor = Html $CARD_HI
  $b.FlatAppearance.MouseDownBackColor = Html $LINE
  $b.BackColor = Html $CARD
  $b.ForeColor = Html $INK
  $b.Font = New-Font 'Segoe UI' 10
  $b.Cursor = [System.Windows.Forms.Cursors]::Hand
  $b.Padding = New-Object System.Windows.Forms.Padding -ArgumentList 8, 4, 8, 4
  return $b
}

function New-Choice([int]$width = 250) {
  $box = New-Object System.Windows.Forms.ComboBox
  $box.DropDownStyle = 'DropDownList'
  $box.FlatStyle = 'Flat'
  $box.Width = $width
  $box.Font = New-Font 'Segoe UI' 10
  $box.BackColor = Html '#0e1538'
  $box.ForeColor = Html $INK
  return $box
}

function Fill-Choice($box, $options, [string]$selected) {
  # The items go in first: setting SelectedIndex on an empty combo throws.
  for ($i = 0; $i -lt $options.Count; $i++) { [void]$box.Items.Add($options[$i].Label) }
  $box.SelectedIndex = 0
  for ($i = 0; $i -lt $options.Count; $i++) {
    if ($options[$i].Value -eq $selected) { $box.SelectedIndex = $i }
  }
}

function New-Check([string]$text, [bool]$checked) {
  $c = New-Object System.Windows.Forms.CheckBox
  $c.Text = $text
  $c.AutoSize = $true
  $c.Checked = $checked
  $c.FlatStyle = 'Flat'
  $c.ForeColor = Html $INK
  $c.BackColor = [System.Drawing.Color]::Transparent
  $c.Font = New-Font 'Segoe UI' 10.5
  $c.Cursor = [System.Windows.Forms.Cursors]::Hand
  $c.Margin = New-Object System.Windows.Forms.Padding -ArgumentList 0, 0, 28, 0
  return $c
}

# ---- the window ---------------------------------------------------------------------

$controlsLines = @(
  'Keyboard and mouse',
  '  Mouse                     Pointer: aim at the menus, collect Star Bits',
  '  Left click or E / Enter   A: confirm, jump',
  '  Right click or Backspace  B: shoot Star Bits',
  '  W, A, S, D or arrows      Move',
  '  Q                         Shake: spin attack',
  '  1 / 2                     Buttons 1 and 2',
  '  = / -                     Plus / minus',
  '  H                         Home',
  '  C                         Nunchuk C: centre the camera',
  '  Z                         Nunchuk Z: crouch, ground pound',
  '  F2 / F3                   Next controller type / MotionPlus',
  '  F11 or Alt+Enter          Full screen',
  '',
  'Controller (Xbox, PlayStation, Switch Pro)',
  '  Left stick                Move',
  '  Right stick               Pointer (click the right stick to recenter)',
  '  Right face button         A: confirm, jump (Xbox B, PS circle, Switch A)',
  '  Bottom face or right trig B: shoot Star Bits (Xbox A, PS cross, Switch B)',
  '  Right shoulder            Shake: spin attack',
  '  Left shoulder             Nunchuk C: centre the camera',
  '  D-pad                     Move',
  '  Start                     Plus / pause',
  '',
  'The keys live in controllers.ini beside this window; delete a line to go back to its default.'
)

if ($SelfTest) {
  # Check the settings file round-trips, on a temporary file, before the window is built.
  $realConfig = $configPath
  $configPath = Join-Path ([IO.Path]::GetTempPath()) ("smg-launcher-{0}.ini" -f $PID)
  $settings.picture = '4'; $settings.fullscreen = 'yes'; $settings.sound = 'no'; $settings.player2 = 'none'
  Save-Config
  $settings.picture = '3/1'; $settings.fullscreen = 'no'; $settings.sound = 'yes'; $settings.player2 = 'nunchuk'
  Read-Config
  if ($settings.picture -ne '4' -or $settings.fullscreen -ne 'yes' -or $settings.sound -ne 'no' -or $settings.player2 -ne 'none') {
    throw 'config roundtrip failed'
  }
  Remove-Item -LiteralPath $configPath -Force -ErrorAction SilentlyContinue
  $configPath = $realConfig
  $settings = @{ picture = '3/1'; fullscreen = 'no'; sound = 'yes'; player1 = 'nunchuk'; player2 = 'nunchuk'; player3 = 'nunchuk'; player4 = 'nunchuk' }
  Write-Host 'selftest: config roundtrip ok'
}
Read-Config

$form = New-Object System.Windows.Forms.Form
$form.Text = 'Super Mario Galaxy'
$form.StartPosition = 'CenterScreen'
$form.AutoSize = $true
$form.AutoSizeMode = 'GrowAndShrink'
$form.FormBorderStyle = 'FixedSingle'
$form.MaximizeBox = $false
$form.ShowIcon = $false
$form.BackColor = Html $SPACE
$form.Font = New-Font 'Segoe UI' 10

$root = New-Object System.Windows.Forms.TableLayoutPanel
$root.ColumnCount = 1
$root.AutoSize = $true
$root.AutoSizeMode = 'GrowAndShrink'
$root.BackColor = Html $SPACE
[void]$root.ColumnStyles.Add([System.Windows.Forms.ColumnStyle]::new([System.Windows.Forms.SizeType]::Absolute, 760))
$form.Controls.Add($root)

# Header: night sky, a planet, stars and the game's name.
$header = New-Object System.Windows.Forms.Panel
$header.Height = 128
$header.MinimumSize = New-Object System.Drawing.Size -ArgumentList 0, 128
$header.Dock = 'Fill'
$header.Margin = New-Object System.Windows.Forms.Padding -ArgumentList 0
$header.Add_Paint({
  param($sender, $e)
  $g = $e.Graphics
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $w = $sender.ClientSize.Width
  $h = $sender.ClientSize.Height
  $g.Clear([System.Drawing.Color]::FromArgb(10, 14, 46))
  $glow = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(48, 70, 52, 190))
  $g.FillEllipse($glow, $w - 310, -80, 430, 260)
  $planet = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(70, 120, 92, 226))
  $g.FillEllipse($planet, $w - 152, 16, 118, 118)
  $ring = New-Object System.Drawing.Pen -ArgumentList ([System.Drawing.Color]::FromArgb(90, 255, 220, 120)), 2
  $g.DrawEllipse($ring, $w - 168, 50, 150, 50)
  $star = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(200, 255, 255, 255))
  $gold = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, 255, 209, 70))
  $stars = @(@(0.56, 0.18, 2), @(0.66, 0.76, 2), @(0.72, 0.30, 3), @(0.50, 0.64, 2), @(0.86, 0.80, 2), @(0.93, 0.14, 3), @(0.44, 0.30, 2), @(0.70, 0.54, 2))
  foreach ($p in $stars) { $g.FillEllipse($star, [int]($w * $p[0]), [int]($h * $p[1]), $p[2], $p[2]) }
  $g.FillEllipse($gold, [int]($w * 0.70), [int]($h * 0.42), 6, 6)
  $g.FillEllipse($gold, [int]($w * 0.62), [int]($h * 0.68), 4, 4)
  $titleFont = New-Font 'Segoe UI' 25 'Bold'
  $titleBrush = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, 207, 64))
  $subFont = New-Font 'Segoe UI' 10.5
  $subBrush = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(198, 210, 255))
  $g.DrawString('SUPER MARIO GALAXY', $titleFont, $titleBrush, ([single]28), ([single]20))
  $g.DrawString('Native PC port  -  Wii  -  RMGE01  -  60 Hz', $subFont, $subBrush, ([single]31), ([single]80))
  $glow.Dispose(); $planet.Dispose(); $ring.Dispose(); $star.Dispose(); $gold.Dispose()
  $titleFont.Dispose(); $titleBrush.Dispose(); $subFont.Dispose(); $subBrush.Dispose()
})
[void]$root.Controls.Add($header, 0, 0)

# The one button that matters.
$playButton = New-Object System.Windows.Forms.Button
$playButton.Text = 'PLAY'
$playButton.Height = 66
$playButton.MinimumSize = New-Object System.Drawing.Size -ArgumentList 0, 66
$playButton.Dock = 'Fill'
$playButton.Margin = New-Object System.Windows.Forms.Padding -ArgumentList 24, 18, 24, 6
$playButton.FlatStyle = 'Flat'
$playButton.UseVisualStyleBackColor = $false
$playButton.FlatAppearance.BorderSize = 0
$playButton.FlatAppearance.MouseOverBackColor = Html $SUN_HI
$playButton.FlatAppearance.MouseDownBackColor = Html $SUN_DOWN
$playButton.BackColor = Html $SUN
$playButton.ForeColor = Html '#1a1300'
$playButton.Font = New-Font 'Segoe UI' 18 'Bold'
$playButton.Cursor = [System.Windows.Forms.Cursors]::Hand
[void]$root.Controls.Add($playButton, 0, 1)

$hint = New-Label 'Press Enter to play  -  F11 or Alt+Enter switches full screen in the game  -  Esc closes' 9 $MUTED
$hint.AutoSize = $false
$hint.Dock = 'Fill'
$hint.Height = 22
$hint.MinimumSize = New-Object System.Drawing.Size -ArgumentList 0, 22
$hint.TextAlign = 'MiddleCenter'
$hint.Margin = New-Object System.Windows.Forms.Padding -ArgumentList 0
[void]$root.Controls.Add($hint, 0, 2)

# Quick settings card: the two switches and the picture size.
$quick = New-Object System.Windows.Forms.TableLayoutPanel
$quick.ColumnCount = 2
$quick.AutoSize = $true
$quick.AutoSizeMode = 'GrowAndShrink'
$quick.Dock = 'Fill'
$quick.BackColor = Html $CARD
$quick.Padding = New-Object System.Windows.Forms.Padding -ArgumentList 18, 14, 18, 14
$quick.Margin = New-Object System.Windows.Forms.Padding -ArgumentList 24, 12, 24, 0
[void]$quick.ColumnStyles.Add([System.Windows.Forms.ColumnStyle]::new([System.Windows.Forms.SizeType]::AutoSize))
[void]$quick.ColumnStyles.Add([System.Windows.Forms.ColumnStyle]::new([System.Windows.Forms.SizeType]::Percent, 100))

$pictureLabel = New-Label 'Picture quality' 10.5 $INK
$pictureLabel.Margin = New-Object System.Windows.Forms.Padding -ArgumentList 0, 6, 18, 0
$pictureBox = New-Choice 280
Fill-Choice $pictureBox $pictures $settings.picture
$pictureBox.Anchor = 'Left'
[void]$quick.Controls.Add($pictureLabel, 0, 0)
[void]$quick.Controls.Add($pictureBox, 1, 0)

$fullscreenBox = New-Check 'Start full screen' ($settings.fullscreen -eq 'yes')
$soundBox = New-Check 'Sound' ($settings.sound -eq 'yes')
$quickFlow = New-Object System.Windows.Forms.FlowLayoutPanel
$quickFlow.AutoSize = $true
$quickFlow.FlowDirection = 'LeftToRight'
$quickFlow.WrapContents = $false
$quickFlow.Margin = New-Object System.Windows.Forms.Padding -ArgumentList 0, 14, 0, 0
$quickFlow.Controls.Add($fullscreenBox)
$quickFlow.Controls.Add($soundBox)
[void]$quick.Controls.Add($quickFlow, 0, 1)
$quick.SetColumnSpan($quickFlow, 2)
[void]$root.Controls.Add($quick, 0, 3)

# More options card: hidden until asked for. Players' controllers and save data live here.
$adv = New-Object System.Windows.Forms.TableLayoutPanel
$adv.ColumnCount = 2
$adv.AutoSize = $true
$adv.AutoSizeMode = 'GrowAndShrink'
$adv.Dock = 'Fill'
$adv.BackColor = Html $CARD
$adv.Padding = New-Object System.Windows.Forms.Padding -ArgumentList 18, 12, 18, 12
$adv.Margin = New-Object System.Windows.Forms.Padding -ArgumentList 24, 10, 24, 0
$adv.Visible = $false
[void]$adv.ColumnStyles.Add([System.Windows.Forms.ColumnStyle]::new([System.Windows.Forms.SizeType]::AutoSize))
[void]$adv.ColumnStyles.Add([System.Windows.Forms.ColumnStyle]::new([System.Windows.Forms.SizeType]::Percent, 100))

$advTitle = New-Label 'More options' 10.5 $MUTED -Bold
$advTitle.Margin = New-Object System.Windows.Forms.Padding -ArgumentList 0, 0, 0, 6
[void]$adv.Controls.Add($advTitle, 0, 0)
$adv.SetColumnSpan($advTitle, 2)

$script:playerBoxes = @()
for ($p = 1; $p -le 4; $p++) {
  $row = New-Label "Player $p controller" 10 $INK
  $row.Margin = New-Object System.Windows.Forms.Padding -ArgumentList 0, 8, 18, 0
  $box = New-Choice 250
  Fill-Choice $box $attachmentOptions $settings["player$p"]
  $box.Anchor = 'Left'
  $box.Margin = New-Object System.Windows.Forms.Padding -ArgumentList 0, 4, 0, 0
  [void]$adv.Controls.Add($row, 0, $p)
  [void]$adv.Controls.Add($box, 1, $p)
  $script:playerBoxes += $box
}

$script:saveChoices = @()
$script:saveCombo = $null
$script:saveInfo = $null
if (Get-Command Get-SaveBackups -ErrorAction SilentlyContinue) {
  $saveRow = 5   # row 0 is the title, rows 1 to 4 are the players
  $saveLabel = New-Label 'Save data' 10 $INK
  $saveLabel.Margin = New-Object System.Windows.Forms.Padding -ArgumentList 0, 12, 18, 0
  $script:saveCombo = New-Choice 430
  $script:saveCombo.Anchor = 'Left'
  $script:saveCombo.Margin = New-Object System.Windows.Forms.Padding -ArgumentList 0, 8, 0, 0

  $saveButton = New-SoftButton 'Back up save now'
  $script:saveInfo = New-Label '' 9 $MUTED
  $script:saveInfo.Margin = New-Object System.Windows.Forms.Padding -ArgumentList 16, 8, 0, 0
  $savePanel = New-Object System.Windows.Forms.FlowLayoutPanel
  $savePanel.AutoSize = $true
  $savePanel.WrapContents = $false
  $savePanel.Margin = New-Object System.Windows.Forms.Padding -ArgumentList 0, 8, 0, 0
  $savePanel.Controls.Add($saveButton)
  $savePanel.Controls.Add($script:saveInfo)

  function Update-SaveRows([int]$keep = 0) {
    $script:saveChoices = @('current', 'fresh')
    $script:saveCombo.Items.Clear()
    [void]$script:saveCombo.Items.Add('Keep the current save')
    [void]$script:saveCombo.Items.Add('Start fresh - a new game (current save is backed up first)')
    foreach ($backup in @(Get-SaveBackups $play)) {
      [void]$script:saveCombo.Items.Add(("Restore backup {0:yyyy-MM-dd HH:mm} - {1} ({2} files)" -f $backup.Created, $backup.Reason, $backup.FileCount))
      $script:saveChoices += ('backup:' + $backup.Id)
    }
    if ($keep -lt 0 -or $keep -ge $script:saveCombo.Items.Count) { $keep = 0 }
    $script:saveCombo.SelectedIndex = $keep
    $state = Get-SaveSummary (Get-SavesFolder $play)
    if (-not $state.Exists -or $state.Count -eq 0) {
      $script:saveInfo.Text = 'No save yet - the game makes one on its first start.'
    } else {
      $script:saveInfo.Text = ("Saved: {0} files, last written {1:yyyy-MM-dd HH:mm}" -f $state.Count, $state.Newest)
    }
  }

  $saveButton.Add_Click({
    try {
      $keep = $script:saveCombo.SelectedIndex
      $id = New-SaveBackup $play 'manual'
      if ($id) { [System.Windows.Forms.MessageBox]::Show($form, "Saved as $id", 'Super Mario Galaxy') | Out-Null }
      else { [System.Windows.Forms.MessageBox]::Show($form, 'There is no save yet to back up.', 'Super Mario Galaxy') | Out-Null }
      Update-SaveRows $keep
    } catch {
      [System.Windows.Forms.MessageBox]::Show($form, $_.Exception.Message, 'Super Mario Galaxy') | Out-Null
    }
  })

  Update-SaveRows
  [void]$adv.Controls.Add($saveLabel, 0, $saveRow)
  [void]$adv.Controls.Add($script:saveCombo, 1, $saveRow)
  [void]$adv.Controls.Add($savePanel, 0, $saveRow + 1)
  $adv.SetColumnSpan($savePanel, 2)
}
[void]$root.Controls.Add($adv, 0, 4)

# Footer: More options, Controls and Close.
$footer = New-Object System.Windows.Forms.TableLayoutPanel
$footer.ColumnCount = 2
$footer.AutoSize = $true
$footer.AutoSizeMode = 'GrowAndShrink'
$footer.Dock = 'Fill'
$footer.BackColor = Html $SPACE
$footer.Margin = New-Object System.Windows.Forms.Padding -ArgumentList 24, 14, 24, 18
[void]$footer.ColumnStyles.Add([System.Windows.Forms.ColumnStyle]::new([System.Windows.Forms.SizeType]::AutoSize))
[void]$footer.ColumnStyles.Add([System.Windows.Forms.ColumnStyle]::new([System.Windows.Forms.SizeType]::Percent, 100))

$moreLink = New-Object System.Windows.Forms.LinkLabel
$moreLink.Text = 'More options'
$moreLink.AutoSize = $true
$moreLink.Font = New-Font 'Segoe UI' 10
$moreLink.LinkColor = Html '#9fc3ff'
$moreLink.ActiveLinkColor = Html $SUN
$moreLink.VisitedLinkColor = Html '#9fc3ff'
$moreLink.LinkBehavior = [System.Windows.Forms.LinkBehavior]::HoverUnderline
$moreLink.BackColor = [System.Drawing.Color]::Transparent
$moreLink.Margin = New-Object System.Windows.Forms.Padding -ArgumentList 0, 10, 20, 0
$moreLink.Add_LinkClicked({
  $adv.Visible = -not $adv.Visible
  if ($adv.Visible) { $moreLink.Text = 'Fewer options' } else { $moreLink.Text = 'More options' }
  $form.PerformLayout()
})

function New-ControlsWindow {
  $dlg = New-Object System.Windows.Forms.Form
  $dlg.Text = 'Controls'
  $dlg.StartPosition = 'CenterParent'
  $dlg.FormBorderStyle = 'FixedDialog'
  $dlg.MaximizeBox = $false
  $dlg.MinimizeBox = $false
  $dlg.ShowIcon = $false
  $dlg.ClientSize = New-Object System.Drawing.Size -ArgumentList 640, 620
  $dlg.BackColor = Html $SPACE
  $text = New-Object System.Windows.Forms.TextBox
  $text.Multiline = $true
  $text.ReadOnly = $true
  $text.BorderStyle = 'None'
  $text.BackColor = Html $CARD
  $text.ForeColor = Html $INK
  $text.Font = New-Font 'Consolas' 10
  $text.ScrollBars = 'Vertical'
  $text.Location = New-Object System.Drawing.Point -ArgumentList 16, 16
  $text.Size = New-Object System.Drawing.Size -ArgumentList 608, 520
  $text.Text = ($controlsLines -join "`r`n")
  $ok = New-SoftButton 'Close'
  $ok.Location = New-Object System.Drawing.Point -ArgumentList 536, 552
  # The dialog lives in a script variable: the click handler runs outside this function's scope.
  $script:controlsDialog = $dlg
  $ok.Add_Click({ $script:controlsDialog.Close() })
  $dlg.Controls.Add($text)
  $dlg.Controls.Add($ok)
  $dlg.AcceptButton = $ok
  $dlg.CancelButton = $ok
  return $dlg
}

$controlsButton = New-SoftButton 'Controls'
$controlsButton.Add_Click({
  $dlg = New-ControlsWindow
  [void]$dlg.ShowDialog($form)
  $script:controlsDialog = $null
})

$left = New-Object System.Windows.Forms.FlowLayoutPanel
$left.AutoSize = $true
$left.WrapContents = $false
$left.Margin = New-Object System.Windows.Forms.Padding -ArgumentList 0
$left.Controls.Add($moreLink)
$left.Controls.Add($controlsButton)
[void]$footer.Controls.Add($left, 0, 0)

$closeButton = New-SoftButton 'Close'
$closeButton.Anchor = [System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Right
$closeButton.Add_Click({
  try { Save-Config } catch { }
  $form.Close()
})
[void]$footer.Controls.Add($closeButton, 1, 0)
[void]$root.Controls.Add($footer, 0, 5)

$playButton.Add_Click({
  try {
    $settings.picture = $pictures[$pictureBox.SelectedIndex].Value
    $settings.fullscreen = if ($fullscreenBox.Checked) { 'yes' } else { 'no' }
    $settings.sound = if ($soundBox.Checked) { 'yes' } else { 'no' }
    for ($p = 1; $p -le 4; $p++) {
      $box = $script:playerBoxes[$p - 1]
      $settings["player$p"] = $attachmentOptions[$box.SelectedIndex].Value
    }
    Save-Config
    Apply-Controllers
    if ($script:saveCombo) {
      $choice = $script:saveChoices[$script:saveCombo.SelectedIndex]
      if ($choice -and $choice -ne 'current') { [void](Prepare-SaveForLaunch $play $choice) }
    }
    Start-Game
    $form.Close()
  } catch {
    [System.Windows.Forms.MessageBox]::Show($form, $_.Exception.Message, 'Super Mario Galaxy', 'OK', 'Warning') | Out-Null
  }
})

$form.AcceptButton = $playButton
$form.CancelButton = $closeButton

function Save-Shot([string]$path) {
  if (-not $path) { return }
  $bmp = New-Object System.Drawing.Bitmap -ArgumentList $form.Width, $form.Height
  $form.DrawToBitmap($bmp, (New-Object System.Drawing.Rectangle -ArgumentList 0, 0, $form.Width, $form.Height))
  $dir = Split-Path -Parent $path
  if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Force $dir | Out-Null }
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  if ($SelfTest) {
    # A black or blank capture means the window did not draw: count the colours on a coarse grid.
    $seen = New-Object System.Collections.Generic.HashSet[int]
    for ($y = 0; $y -lt $bmp.Height; $y += 17) {
      for ($x = 0; $x -lt $bmp.Width; $x += 19) { [void]$seen.Add($bmp.GetPixel($x, $y).ToArgb()) }
    }
    Write-Host ("shot: {0} ({1}x{2}, {3} colours)" -f $path, $bmp.Width, $bmp.Height, $seen.Count)
    if ($seen.Count -lt 4) { $script:selftestError = "selftest: $path looks blank ($($seen.Count) colours)" }
  } else {
    Write-Host "shot: $path"
  }
  $bmp.Dispose()
}

if ($SelfTest) {
  $script:selftestTicks = 0
  $script:selftestError = ''
  $script:selftestCollapsed = 0
  $timer = New-Object System.Windows.Forms.Timer
  $timer.Interval = 600
  $timer.Add_Tick({
    try {
      $script:selftestTicks += 1
      if ($script:selftestTicks -eq 1) {
        $script:selftestCollapsed = $form.Height
        if ($Shot) { Save-Shot $Shot }
        $notes = 'no'
        if ($script:saveCombo) { $notes = 'yes' }
        Write-Host ("selftest: window open, pictures={0} player boxes={1} save rows={2}" -f $pictures.Count, $script:playerBoxes.Count, $notes)
        if ($script:playerBoxes.Count -ne 4 -or $pictures.Count -lt 2) { $script:selftestError = 'selftest: controls missing' }
        $controls = New-ControlsWindow
        $controlsText = ''
        foreach ($c in $controls.Controls) { if ($c -is [System.Windows.Forms.TextBox]) { $controlsText = $c.Text } }
        if ($controlsText.Length -lt 200) { $script:selftestError = 'selftest: the Controls window is empty' }
        $controls.Dispose()
        if ($header.Height -lt 100 -or $playButton.Height -lt 60) {
          $script:selftestError = ("selftest: layout collapsed (header {0}, play {1})" -f $header.Height, $playButton.Height)
        }
        $adv.Visible = $true
        $moreLink.Text = 'Fewer options'
        $form.PerformLayout()
      } elseif ($script:selftestTicks -eq 2) {
        $expanded = $form.Height
        if ($script:selftestError -eq '' -and $expanded -le $script:selftestCollapsed) {
          $script:selftestError = ("selftest: More options did not grow the window ({0} -> {1})" -f $script:selftestCollapsed, $expanded)
        }
        if ($ShotMore) { Save-Shot $ShotMore }
        Write-Host ("selftest: window grew {0} -> {1}" -f $script:selftestCollapsed, $expanded)
        $timer.Stop()
        $form.Close()
      }
    } catch {
      # Never hang a headless run: record the failure and close.
      $script:selftestError = "selftest: $($_.Exception.Message)"
      try { $timer.Stop() } catch { }
      try { $form.Close() } catch { }
    }
  })
  $timer.Start()
  [void]$form.ShowDialog()
  if ($script:selftestError) {
    Write-Host $script:selftestError
    exit 1
  }
  Write-Host 'selftest: ok'
  exit 0
}

$form.Add_Shown({ $playButton.Focus() })
[void]$form.ShowDialog()
