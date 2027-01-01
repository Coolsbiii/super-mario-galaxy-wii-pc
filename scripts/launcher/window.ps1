# Super Mario Galaxy launcher: builds the window (header, navigation, pages, footer).
# Dot-sourced by Launch.ps1: this file runs at script scope, so the controls and state it
# creates are what the event handlers and the helper functions below see.

$script:UiLoading = $false
$script:Capture = ''
$script:Pages = @{}
$script:NavButtons = @{}
$script:NavOwners = @{}
$script:ComboOwners = @{}
$script:ChipOwners = @{}
$script:KeyChips = @{}
$script:HomeKeyLabels = @{}
$script:SummaryLabels = @{}
$script:PlayerCombos = @()

# ---- helpers shared by the page builders -------------------------------------------

function Fill-Combo($box, $options, [string]$selected) {
  $wasLoading = $script:UiLoading
  $script:UiLoading = $true
  try {
    $values = @()
    $pick = 0
    $index = 0
    $box.Items.Clear()
    foreach ($opt in $options) {
      [void]$box.Items.Add($opt.Label)
      $values += $opt.Value
      if ($opt.Value -eq $selected) { $pick = $index }
      $index += 1
    }
    $box.Tag = $values
    if ($box.Items.Count -gt 0) { $box.SelectedIndex = $pick }
  } finally {
    $script:UiLoading = $wasLoading
  }
}

function Get-ComboValue($box) {
  $values = $box.Tag
  if ($null -eq $values) { return '' }
  $index = $box.SelectedIndex
  if ($index -lt 0 -or $index -ge $values.Count) { return '' }
  return $values[$index]
}

function Get-AttachmentOptions {
  return @(
    @{ Label = 'Wii Remote + Nunchuk'; Value = 'nunchuk' },
    @{ Label = 'Wii Remote only'; Value = 'none' },
    @{ Label = 'Classic Controller'; Value = 'classic' }
  )
}

function Get-AttachmentFriendly([string]$value) {
  switch ($value) {
    'nunchuk' { return 'Wii Remote + Nunchuk' }
    'classic' { return 'Classic Controller' }
    default { return 'Wii Remote only' }
  }
}

function Get-PointerOptions {
  return @(
    @{ Label = 'Mouse + controller (gyro + right stick)'; Value = 'mouse+controller' },
    @{ Label = 'Mouse only'; Value = 'mouse' },
    @{ Label = 'Controller only (gyro + right stick)'; Value = 'controller' },
    @{ Label = 'Off'; Value = 'off' }
  )
}

function Get-PointerMode($pl) {
  if ($pl.pointerMouse -and $pl.pointerGyro -and $pl.pointerStick) { return 'mouse+controller' }
  if ($pl.pointerMouse -and -not $pl.pointerGyro -and -not $pl.pointerStick) { return 'mouse' }
  if (-not $pl.pointerMouse -and ($pl.pointerGyro -or $pl.pointerStick)) { return 'controller' }
  return 'off'
}

function Get-RecenterOptions {
  $opts = @(
    @{ Label = 'Right stick click'; Value = 'right_stick' },
    @{ Label = 'Left stick click'; Value = 'left_stick' },
    @{ Label = 'A button'; Value = 'a' },
    @{ Label = 'B button'; Value = 'b' },
    @{ Label = 'X button'; Value = 'x' },
    @{ Label = 'Y button'; Value = 'y' },
    @{ Label = 'Left shoulder'; Value = 'l' },
    @{ Label = 'Right shoulder'; Value = 'r' },
    @{ Label = 'Left trigger'; Value = 'zl' },
    @{ Label = 'Right trigger'; Value = 'zr' },
    @{ Label = 'Start'; Value = 'plus' },
    @{ Label = 'Back'; Value = 'minus' },
    @{ Label = 'Guide'; Value = 'home' },
    @{ Label = 'Capture'; Value = 'capture' },
    @{ Label = 'D-pad Up'; Value = 'dpad_up' },
    @{ Label = 'D-pad Down'; Value = 'dpad_down' },
    @{ Label = 'D-pad Left'; Value = 'dpad_left' },
    @{ Label = 'D-pad Right'; Value = 'dpad_right' },
    @{ Label = 'None'; Value = 'none' }
  )
  return $opts
}

function Get-ControllerOptions([int]$playerIndex) {
  $pl = $script:State.players[$playerIndex]
  $opts = @()
  if ($playerIndex -eq 0) { $opts += @{ Label = 'Any controller (first that connects)'; Value = 'any' } }
  else { $opts += @{ Label = 'Any controller'; Value = 'any' } }
  $opts += @{ Label = 'Off (no controller)'; Value = 'off' }
  foreach ($pad in $script:PadInfo.pads) {
    $serial = Get-PinnableSerial $pad.serial
    if ($serial) { $opts += @{ Label = ($pad.name + '  (pinned)'); Value = ('serial:' + $serial) } }
  }
  if ($pl.padMode -eq 'serial' -and $pl.padSerial) {
    $present = $false
    foreach ($opt in $opts) { if ($opt.Value -eq ('serial:' + $pl.padSerial)) { $present = $true } }
    if (-not $present) { $opts += @{ Label = ('Pinned controller (not connected): ' + $pl.padSerial); Value = ('serial:' + $pl.padSerial) } }
  }
  return $opts
}

function Get-ControllerSelection($pl) {
  if ($pl.padMode -eq 'serial' -and $pl.padSerial) { return ('serial:' + $pl.padSerial) }
  if ($pl.padMode -eq 'any') { return 'any' }
  return 'off'
}

function Show-Page([string]$name) {
  foreach ($key in $script:Pages.Keys) { $script:Pages[$key].Visible = ($key -eq $name) }
  foreach ($key in $script:NavButtons.Keys) {
    $b = $script:NavButtons[$key]
    if ($key -eq $name) {
      $b.BackColor = Html '#1f2c66'
      $b.ForeColor = Html $GOLD
      $b.Font = New-Font 'Segoe UI' 10.5 'Bold'
    } else {
      $b.BackColor = Html $NAV_BG
      $b.ForeColor = Html $MUTED
      $b.Font = New-Font 'Segoe UI' 10.5 'Regular'
    }
  }
  $script:CurrentPage = $name
  if ($name -eq 'controllers') { Refresh-Pads }
  Update-Status
}

function Update-KeyChips {
  foreach ($control in $script:AllControls) {
    $chip = $script:KeyChips[$control]
    if ($null -eq $chip) { continue }
    if ($script:Capture -eq $control) {
      Set-ChipState $chip 'Press a key...' $true
    } else {
      Set-ChipState $chip (Get-BindingChipText $script:State.keys[$control]) $false
    }
  }
}

function Update-Status {
  if ($script:SummaryLabels.Count -eq 0) { return }
  $pl = $script:State.players[0]
  $parts = @()
  if ($pl.keyboard -or $pl.mouse) { $parts += 'Keyboard + mouse' }
  if ($pl.padMode -eq 'any') { $parts += 'controller (any)' }
  elseif ($pl.padMode -eq 'serial') { $parts += 'pinned controller' }
  if ($parts.Count -eq 0) { $parts = @('No input set') }
  $script:SummaryLabels['p1'].Text = ($parts -join ' + ')
  $script:SummaryLabels['attach'].Text = (Get-AttachmentFriendly $pl.attachment)
  $script:SummaryLabels['pointer'].Text = (Get-PointerLabel $pl)

  if ($script:PadInfo.ok) {
    $count = $script:PadInfo.pads.Count
    if ($count -eq 0) { $script:SummaryLabels['pads'].Text = 'None detected' }
    elseif ($count -eq 1) { $script:SummaryLabels['pads'].Text = ('1 connected: ' + $script:PadInfo.pads[0].name) }
    else { $script:SummaryLabels['pads'].Text = ("$count connected: " + $script:PadInfo.pads[0].name + ' ...') }
  } elseif ($script:PadInfo.error) {
    $script:SummaryLabels['pads'].Text = 'Unavailable'
  } else {
    $script:SummaryLabels['pads'].Text = 'None detected'
  }

  $changed = 0
  foreach ($control in $script:AllControls) {
    if ($script:State.keys[$control] -ne $script:DefaultKeys[$control]) { $changed += 1 }
  }
  if ($changed -eq 0) { $script:SummaryLabels['keys'].Text = 'Preset (default)' }
  else { $script:SummaryLabels['keys'].Text = ("Custom ($changed changed)") }

  if ($script:SummaryLabels.ContainsKey('save')) {
    if (Get-Command Get-SaveSummary -ErrorAction SilentlyContinue) {
      $folder = Get-SavesFolder $play
      $state = Get-SaveSummary $folder
      if (-not $state.Exists -or $state.Count -eq 0) { $script:SummaryLabels['save'].Text = 'No save yet' }
      else { $script:SummaryLabels['save'].Text = ("Save found ({0} files)" -f $state.Count) }
    } else {
      $script:SummaryLabels['save'].Text = 'Save tool not included'
    }
  }

  foreach ($key in $script:HomeKeyLabels.Keys) {
    $control = $script:HomeKeyLabels[$key].Control
    $script:HomeKeyLabels[$key].Label.Text = (Get-BindingChipText $script:State.keys[$control])
  }
}

function Refresh-Pads {
  $script:PadInfo = Get-ConnectedPads $play
  if ($script:PadRows -and $script:PadRows.Handle) {
    foreach ($ctrl in @($script:PadRows.Controls)) { $ctrl.Dispose() }
    $script:PadRows.Controls.Clear()
    if (-not $script:PadInfo.ok) {
      $message = 'Controller detection needs SDL3.dll, which ships beside the game in play\.'
      if ($script:PadInfo.error) { $message = ($script:PadInfo.error + '. Controllers still work in the game; the list here just cannot see them.') }
      $errLabel = New-WrapLabel $message 9 $MUTED 860 24
      $errLabel.Location = New-Object System.Drawing.Point -ArgumentList 0, 4
      $script:PadRows.Controls.Add($errLabel)
    } elseif ($script:PadInfo.pads.Count -eq 0) {
      $none = New-Label 'No controller detected. Plug in an Xbox, PlayStation, Switch or other controller and press Refresh.' 9.5 $INK
      $none.Location = New-Object System.Drawing.Point -ArgumentList 0, 2
      $script:PadRows.Controls.Add($none)
      $note = New-Label 'Controllers are also picked up by the game when you plug them in while it runs.' 8.5 $MUTED
      $note.Location = New-Object System.Drawing.Point -ArgumentList 0, 28
      $script:PadRows.Controls.Add($note)
    } else {
      $shown = 0
      foreach ($pad in $script:PadInfo.pads) {
        if ($shown -ge 3) { break }
        $y = $shown * 32
        $name = New-Label $pad.name 10 $INK -Bold
        $name.AutoSize = $false
        $name.Size = New-Object System.Drawing.Size -ArgumentList 400, 20
        $name.AutoEllipsis = $true
        $name.Location = New-Object System.Drawing.Point -ArgumentList 0, ($y + 2)
        $script:PadRows.Controls.Add($name)
        $serialText = 'no serial (taken as the next controller)'
        if ($pad.serial) { $serialText = ('serial ' + $pad.serial) }
        $typeLabel = New-Label ($pad.typeName + '  -  ' + $serialText) 8.5 $MUTED
        $typeLabel.AutoSize = $false
        $typeLabel.Size = New-Object System.Drawing.Size -ArgumentList 430, 18
        $typeLabel.AutoEllipsis = $true
        $typeLabel.Location = New-Object System.Drawing.Point -ArgumentList 408, ($y + 3)
        $script:PadRows.Controls.Add($typeLabel)
        $badge = New-Label 'CONNECTED' 8.5 $GREEN -Bold
        $badge.Location = New-Object System.Drawing.Point -ArgumentList 848, ($y + 3)
        $script:PadRows.Controls.Add($badge)
        $shown += 1
      }
      if ($script:PadInfo.pads.Count -gt 3) {
        $more = New-Label ("+{0} more connected" -f ($script:PadInfo.pads.Count - 3)) 8.5 $MUTED
        $more.Location = New-Object System.Drawing.Point -ArgumentList 0, ($shown * 32 + 2)
        $script:PadRows.Controls.Add($more)
      }
    }
  }

  # Rebuild the controller choices in every player card from the state and the new pad list.
  $wasLoading = $script:UiLoading
  $script:UiLoading = $true
  try {
    foreach ($entry in $script:PlayerCombos) {
      $box = $entry.Box
      $playerIndex = $entry.Player
      $pl = $script:State.players[$playerIndex]
      if ($entry.Field -eq 'pad') {
        Fill-Combo $box (Get-ControllerOptions $playerIndex) (Get-ControllerSelection $pl)
      } elseif ($entry.Field -eq 'attachment') {
        Fill-Combo $box (Get-AttachmentOptions) $pl.attachment
      } elseif ($entry.Field -eq 'pointer') {
        Fill-Combo $box (Get-PointerOptions) (Get-PointerMode $pl)
      } elseif ($entry.Field -eq 'recenter') {
        Fill-Combo $box (Get-RecenterOptions) $pl.recenter
      }
    }
  } finally {
    $script:UiLoading = $wasLoading
  }
}

function Apply-ControllerField([int]$playerIndex, [string]$field, [string]$value) {
  $pl = $script:State.players[$playerIndex]
  if ($field -eq 'pad') {
    if ($value -eq 'any') { $pl.padMode = 'any'; $pl.padSerial = '' }
    elseif ($value -eq 'off') { $pl.padMode = 'off'; $pl.padSerial = '' }
    elseif ($value.StartsWith('serial:')) { $pl.padMode = 'serial'; $pl.padSerial = $value.Substring(7) }
  } elseif ($field -eq 'attachment') {
    if ($value -in 'nunchuk', 'none', 'classic') { $pl.attachment = $value }
  } elseif ($field -eq 'pointer') {
    Set-PointerMode $pl $value
  } elseif ($field -eq 'recenter') {
    $pl.recenter = $value
  }
  Update-Status
}

function On-ComboChanged($sender) {
  if ($script:UiLoading) { return }
  $owner = $script:ComboOwners[$sender]
  if ($null -ne $owner) { Apply-ControllerField $owner.Player $owner.Field (Get-ComboValue $sender) }
}

function Begin-KeyCapture([string]$control) {
  $script:Capture = $control
  Update-KeyChips
}

function Save-All {
  Save-Config
  Write-ControllersIni $controllersPath $script:State
}

# ---- the window ---------------------------------------------------------------------

$form = New-Object System.Windows.Forms.Form
$form.Text = 'Super Mario Galaxy'
$form.StartPosition = 'CenterScreen'
$form.FormBorderStyle = 'FixedSingle'
$form.MaximizeBox = $false
$form.ShowIcon = $false
$form.ClientSize = New-Object System.Drawing.Size -ArgumentList 1120, 700
$form.BackColor = Html $BG0
$form.Font = New-Font 'Segoe UI' 10
$form.KeyPreview = $true

# Header: night sky, the game's name and the port's badge.
$header = New-Object System.Windows.Forms.Panel
$header.Location = New-Object System.Drawing.Point -ArgumentList 0, 0
$header.Size = New-Object System.Drawing.Size -ArgumentList 1120, 104
$header.BackColor = Html '#0a1230'
$header.Add_Paint({
  param($sender, $e)
  $g = $e.Graphics
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $w = $sender.ClientSize.Width
  $h = $sender.ClientSize.Height
  $g.Clear([System.Drawing.Color]::FromArgb(9, 14, 42))
  $glow = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(46, 70, 52, 190))
  $g.FillEllipse($glow, $w - 330, -90, 460, 260)
  $planet = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(72, 120, 92, 226))
  $g.FillEllipse($planet, $w - 150, 8, 96, 96)
  $ring = New-Object System.Drawing.Pen -ArgumentList ([System.Drawing.Color]::FromArgb(92, 255, 220, 120)), 2
  $g.DrawEllipse($ring, $w - 164, 36, 124, 42)
  $star = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(200, 255, 255, 255))
  $gold = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, 255, 209, 70))
  $stars = @(@(0.50, 0.20, 2), @(0.60, 0.72, 2), @(0.66, 0.28, 3), @(0.45, 0.66, 2), @(0.80, 0.76, 2), @(0.88, 0.14, 3), @(0.42, 0.34, 2), @(0.64, 0.56, 2), @(0.74, 0.42, 2))
  foreach ($p in $stars) { $g.FillEllipse($star, [int]($w * $p[0]), [int]($h * $p[1]), $p[2], $p[2]) }
  $g.FillEllipse($gold, [int]($w * 0.55), [int]($h * 0.48), 5, 5)
  $g.FillEllipse($gold, [int]($w * 0.70), [int]($h * 0.66), 4, 4)
  $titleFont = New-Font 'Segoe UI' 24 'Bold'
  $subFont = New-Font 'Segoe UI' 9.5
  $titleBrush = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, 207, 64))
  $subBrush = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(176, 192, 245))
  $g.DrawString('SUPER MARIO GALAXY', $titleFont, $titleBrush, ([single]34), ([single]10))
  $g.DrawString('PC PORT  -  WII  -  RMGE01  -  60 Hz  -  NATIVE', $subFont, $subBrush, ([single]37), ([single]64))
  $lineBrush = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(210, 255, 206, 58))
  $g.FillRectangle($lineBrush, 0, $h - 3, $w, 3)
  $glow.Dispose(); $planet.Dispose(); $ring.Dispose(); $star.Dispose(); $gold.Dispose()
  $titleFont.Dispose(); $subFont.Dispose(); $titleBrush.Dispose(); $subBrush.Dispose(); $lineBrush.Dispose()
})
$form.Controls.Add($header)

# Navigation rail.
$nav = New-Object System.Windows.Forms.Panel
$nav.Location = New-Object System.Drawing.Point -ArgumentList 0, 104
$nav.Size = New-Object System.Drawing.Size -ArgumentList 190, 596
$nav.BackColor = Html $NAV_BG
$nav.Add_Paint({
  param($sender, $e)
  $g = $e.Graphics
  $pen = New-Object System.Drawing.Pen -ArgumentList ([System.Drawing.Color]::FromArgb(255, 22, 34, 78)), 1
  $g.DrawLine($pen, $sender.Width - 1, 0, $sender.Width - 1, $sender.Height)
  $pen.Dispose()
})
$form.Controls.Add($nav)

$navCaption = New-Label 'MENU' 8 $MUTED -Bold
$navCaption.Location = New-Object System.Drawing.Point -ArgumentList 26, 18
$nav.Controls.Add($navCaption)

$navItems = @(
  @{ Key = 'play'; Label = 'PLAY' },
  @{ Key = 'controllers'; Label = 'CONTROLLERS' },
  @{ Key = 'controls'; Label = 'CONTROLS' },
  @{ Key = 'saves'; Label = 'SAVES' }
)
$navY = 46
foreach ($item in $navItems) {
  $b = New-Object System.Windows.Forms.Button
  $b.Text = $item.Label
  $b.Location = New-Object System.Drawing.Point -ArgumentList 14, $navY
  $b.Size = New-Object System.Drawing.Size -ArgumentList 162, 44
  $b.FlatStyle = 'Flat'
  $b.UseVisualStyleBackColor = $false
  $b.FlatAppearance.BorderSize = 0
  $b.FlatAppearance.MouseOverBackColor = Html '#18245a'
  $b.FlatAppearance.MouseDownBackColor = Html '#22306e'
  $b.TextAlign = 'MiddleLeft'
  $b.Padding = New-Object System.Windows.Forms.Padding -ArgumentList 20, 0, 0, 0
  $b.Font = New-Font 'Segoe UI' 10.5
  $b.BackColor = Html $NAV_BG
  $b.ForeColor = Html $MUTED
  $b.Cursor = [System.Windows.Forms.Cursors]::Hand
  $nav.Controls.Add($b)
  $script:NavButtons[$item.Key] = $b
  $script:NavOwners[$b] = $item.Key
  $navY += 54
}
foreach ($key in $script:NavButtons.Keys) {
  $script:NavButtons[$key].Add_Click({
    param($sender, $e)
    Show-Page $script:NavOwners[$sender]
  })
}
$navFoot = New-WrapLabel "Super Mario Galaxy`nNative PC port on wii-recomp`nWii release (RMGE01)" 8 $MUTED 160 60
$navFoot.Location = New-Object System.Drawing.Point -ArgumentList 20, 500
$nav.Controls.Add($navFoot)

# Footer: hint, close and the persistent PLAY button.
$footer = New-Object System.Windows.Forms.Panel
$footer.Location = New-Object System.Drawing.Point -ArgumentList 190, 610
$footer.Size = New-Object System.Drawing.Size -ArgumentList 930, 90
$footer.BackColor = Html '#0a1028'
$footer.Add_Paint({
  param($sender, $e)
  $g = $e.Graphics
  $pen = New-Object System.Drawing.Pen -ArgumentList ([System.Drawing.Color]::FromArgb(255, 22, 34, 78)), 1
  $g.DrawLine($pen, 0, 0, $sender.Width, 0)
  $pen.Dispose()
})
$form.Controls.Add($footer)

$footerHint = New-Label 'Enter - play     Esc - close     Click a binding on CONTROLS to rebind it' 9 $MUTED
$footerHint.Location = New-Object System.Drawing.Point -ArgumentList 4, 38
$footer.Controls.Add($footerHint)

$playButton = New-AccentButton 'PLAY' 210 52 16
$playButton.Location = New-Object System.Drawing.Point -ArgumentList 930 - 210 - 20, 19
$footer.Controls.Add($playButton)

$closeButton = New-SoftButton 'Close' 108
$closeButton.Location = New-Object System.Drawing.Point -ArgumentList 930 - 210 - 20 - 118, 28
$footer.Controls.Add($closeButton)

# Page host: the four pages stacked in the same rectangle.
$pageHost = New-Object System.Windows.Forms.Panel
$pageHost.Location = New-Object System.Drawing.Point -ArgumentList 190, 104
$pageHost.Size = New-Object System.Drawing.Size -ArgumentList 930, 506
$pageHost.BackColor = Html $BG0
$form.Controls.Add($pageHost)

foreach ($key in @('play', 'controllers', 'controls', 'saves')) {
  $page = New-Object System.Windows.Forms.Panel
  $page.Location = New-Object System.Drawing.Point -ArgumentList 0, 0
  $page.Size = New-Object System.Drawing.Size -ArgumentList 930, 506
  $page.BackColor = Html $BG0
  $page.Visible = $false
  $pageHost.Controls.Add($page)
  $script:Pages[$key] = $page
}

# ---- PLAY page ----------------------------------------------------------------------

$pagePlay = $script:Pages['play']

$quickCard = New-Card 0 0 440 232 'Quick settings'
$pagePlay.Controls.Add($quickCard)
$qualityLabel = New-Label 'Picture quality' 9.5 $INK
$qualityLabel.Location = New-Object System.Drawing.Point -ArgumentList 20, 60
$quickCard.Controls.Add($qualityLabel)
$pictureBox = New-Choice 252
$pictureBox.Location = New-Object System.Drawing.Point -ArgumentList 168, 54
Fill-Combo $pictureBox $pictures $settings.picture
$quickCard.Controls.Add($pictureBox)
$fullscreenBox = New-Check 'Start full screen' ($settings.fullscreen -eq 'yes')
$fullscreenBox.Location = New-Object System.Drawing.Point -ArgumentList 20, 100
$quickCard.Controls.Add($fullscreenBox)
$soundBox = New-Check 'Sound' ($settings.sound -eq 'yes')
$soundBox.Location = New-Object System.Drawing.Point -ArgumentList 20, 134
$quickCard.Controls.Add($soundBox)
$quickHint = New-WrapLabel 'Saved when you press PLAY. F11 or Alt+Enter switches full screen in the game.' 8.5 $MUTED 400 36
$quickHint.Location = New-Object System.Drawing.Point -ArgumentList 20, 176
$quickCard.Controls.Add($quickHint)

$glanceCard = New-Card 456 0 474 232 'At a glance'
$pagePlay.Controls.Add($glanceCard)
$glanceRows = @(
  @{ Key = 'p1'; Label = 'Player 1 input' },
  @{ Key = 'pads'; Label = 'Connected pads' },
  @{ Key = 'attach'; Label = 'Wii attachment' },
  @{ Key = 'pointer'; Label = 'Pointer' },
  @{ Key = 'keys'; Label = 'Key bindings' },
  @{ Key = 'save'; Label = 'Save data' }
)
$gy = 54
foreach ($row in $glanceRows) {
  $rowLabel = New-Label $row.Label 9 $MUTED
  $rowLabel.Location = New-Object System.Drawing.Point -ArgumentList 20, $gy
  $glanceCard.Controls.Add($rowLabel)
  $valueLabel = New-Label '' 9.5 $INK -Bold
  $valueLabel.AutoSize = $false
  $valueLabel.Size = New-Object System.Drawing.Size -ArgumentList 300, 18
  $valueLabel.AutoEllipsis = $true
  $valueLabel.Location = New-Object System.Drawing.Point -ArgumentList 148, $gy
  $glanceCard.Controls.Add($valueLabel)
  $script:SummaryLabels[$row.Key] = $valueLabel
  $gy += 28
}

$howCard = New-Card 0 248 930 258 'How to play'
$pagePlay.Controls.Add($howCard)
$kbHead = New-Label 'Keyboard and mouse' 9 $GOLD -Bold
$kbHead.Location = New-Object System.Drawing.Point -ArgumentList 20, 50
$howCard.Controls.Add($kbHead)
$homeRows = @(
  @{ Key = 'move'; Label = 'Move'; Control = 'stick_up' },
  @{ Key = 'jump'; Label = 'Jump, confirm'; Control = 'a' },
  @{ Key = 'bits'; Label = 'Shoot Star Bits'; Control = 'b' },
  @{ Key = 'spin'; Label = 'Spin attack'; Control = 'shake' },
  @{ Key = 'camera'; Label = 'Camera centre'; Control = 'c' }
)
$hy = 76
foreach ($row in $homeRows) {
  $action = New-Label $row.Label 9.5 $MUTED
  $action.Location = New-Object System.Drawing.Point -ArgumentList 20, $hy
  $howCard.Controls.Add($action)
  $keyLabel = New-Label '' 9.5 $INK -Bold
  $keyLabel.Location = New-Object System.Drawing.Point -ArgumentList 176, $hy
  $howCard.Controls.Add($keyLabel)
  $script:HomeKeyLabels[$row.Key] = @{ Label = $keyLabel; Control = $row.Control }
  $hy += 24
}
$kbNote = New-WrapLabel 'Change any key on the CONTROLS page. The mouse is always the pointer in menus and Star Bits.' 8.5 $MUTED 420 38
$kbNote.Location = New-Object System.Drawing.Point -ArgumentList 20, 200
$howCard.Controls.Add($kbNote)

$padHead = New-Label 'Controller (Xbox names; PlayStation sits the same)' 9 $GOLD -Bold
$padHead.Location = New-Object System.Drawing.Point -ArgumentList 480, 50
$howCard.Controls.Add($padHead)
$padRows = @(
  @{ Name = 'A / Cross'; What = 'Shoot Star Bits' },
  @{ Name = 'B / Circle'; What = 'Jump, confirm' },
  @{ Name = 'X / Y'; What = 'Buttons 1 and 2' },
  @{ Name = 'RB / RT'; What = 'Spin attack / Shoot' },
  @{ Name = 'Sticks'; What = 'Left: move  -  Right: pointer' }
)
$py = 76
foreach ($row in $padRows) {
  $nameLabel = New-Label $row.Name 9.5 $INK -Bold
  $nameLabel.Location = New-Object System.Drawing.Point -ArgumentList 480, $py
  $howCard.Controls.Add($nameLabel)
  $whatLabel = New-Label $row.What 9.5 $MUTED
  $whatLabel.Location = New-Object System.Drawing.Point -ArgumentList 580, $py
  $howCard.Controls.Add($whatLabel)
  $py += 24
}
$padNote = New-WrapLabel 'The pad layout is fixed by the port. Pick pads, attachment and pointer on the CONTROLLERS page.' 8.5 $MUTED 420 38
$padNote.Location = New-Object System.Drawing.Point -ArgumentList 480, 200
$howCard.Controls.Add($padNote)

# ---- CONTROLLERS page ---------------------------------------------------------------

$pageControllers = $script:Pages['controllers']

$padsCard = New-Card 0 0 930 168 'Connected controllers'
$pageControllers.Controls.Add($padsCard)
$refreshButton = New-SoftButton 'Refresh' 96
$refreshButton.Location = New-Object System.Drawing.Point -ArgumentList 930 - 20 - 100, 12
$padsCard.Controls.Add($refreshButton)
$refreshButton.Add_Click({
  param($sender, $e)
  Refresh-Pads
  Update-Status
})
$script:PadRows = New-Object System.Windows.Forms.Panel
$script:PadRows.Location = New-Object System.Drawing.Point -ArgumentList 20, 52
$script:PadRows.Size = New-Object System.Drawing.Size -ArgumentList 890, 104
$script:PadRows.BackColor = Html $PANEL
$padsCard.Controls.Add($script:PadRows)

$p1Card = New-Card 0 184 462 322 'Player 1'
$pageControllers.Controls.Add($p1Card)
$p1 = $script:State.players[0]

$kbLabel = New-Label 'Keyboard and mouse' 9.5 $MUTED
$kbLabel.Location = New-Object System.Drawing.Point -ArgumentList 20, 58
$p1Card.Controls.Add($kbLabel)
$keyboardCheck = New-Check 'Use keyboard and mouse' ($p1.keyboard -or $p1.mouse)
$keyboardCheck.Location = New-Object System.Drawing.Point -ArgumentList 206, 54
$p1Card.Controls.Add($keyboardCheck)
$keyboardCheck.Add_CheckedChanged({
  param($sender, $e)
  if ($script:UiLoading) { return }
  $on = $sender.Checked
  $script:State.players[0].keyboard = $on
  $script:State.players[0].mouse = $on
  if ($on) {
    for ($i = 1; $i -lt $script:PlayerCount; $i++) {
      $script:State.players[$i].keyboard = $false
      $script:State.players[$i].mouse = $false
    }
  }
  Update-Status
})

$p1Rows = @(
  @{ Field = 'pad'; Label = 'Controller'; Options = (Get-ControllerOptions 0); Value = (Get-ControllerSelection $p1) },
  @{ Field = 'attachment'; Label = 'Wii attachment'; Options = (Get-AttachmentOptions); Value = $p1.attachment },
  @{ Field = 'pointer'; Label = 'Pointer'; Options = (Get-PointerOptions); Value = (Get-PointerMode $p1) },
  @{ Field = 'recenter'; Label = 'Re-centre pointer'; Options = (Get-RecenterOptions); Value = $p1.recenter }
)
$ry = 96
foreach ($row in $p1Rows) {
  $rowLabel = New-Label $row.Label 9.5 $MUTED
  $rowLabel.Location = New-Object System.Drawing.Point -ArgumentList 20, ($ry + 4)
  $p1Card.Controls.Add($rowLabel)
  $box = New-Choice 236
  $box.Location = New-Object System.Drawing.Point -ArgumentList 206, $ry
  Fill-Combo $box $row.Options $row.Value
  $p1Card.Controls.Add($box)
  $script:PlayerCombos += @{ Box = $box; Player = 0; Field = $row.Field }
  $script:ComboOwners[$box] = @{ Player = 0; Field = $row.Field }
  $box.Add_SelectedIndexChanged({
    param($sender, $e)
    On-ComboChanged $sender
  })
  $ry += 44
}
$p1Hint = New-WrapLabel 'The keyboard and mouse drive one player, so they belong to Player 1. Re-centre snaps the Star Bits pointer back to the middle.' 8.5 $MUTED 420 44
$p1Hint.Location = New-Object System.Drawing.Point -ArgumentList 20, 272
$p1Card.Controls.Add($p1Hint)

$othersCard = New-Card 478 184 452 322 'Players 2-4'
$pageControllers.Controls.Add($othersCard)
for ($pIndex = 1; $pIndex -lt 4; $pIndex++) {
  $baseY = 52 + ($pIndex - 1) * 86
  $playerLabel = New-Label ("Player $($pIndex + 1)") 10 $INK -Bold
  $playerLabel.Location = New-Object System.Drawing.Point -ArgumentList 20, $baseY
  $othersCard.Controls.Add($playerLabel)
  $cap1 = New-Label 'Controller' 8.5 $MUTED
  $cap1.Location = New-Object System.Drawing.Point -ArgumentList 20, ($baseY + 24)
  $othersCard.Controls.Add($cap1)
  $cap2 = New-Label 'Wii attachment' 8.5 $MUTED
  $cap2.Location = New-Object System.Drawing.Point -ArgumentList 244, ($baseY + 24)
  $othersCard.Controls.Add($cap2)
  $pl = $script:State.players[$pIndex]
  $padBox = New-Choice 212
  $padBox.Location = New-Object System.Drawing.Point -ArgumentList 20, ($baseY + 42)
  Fill-Combo $padBox (Get-ControllerOptions $pIndex) (Get-ControllerSelection $pl)
  $othersCard.Controls.Add($padBox)
  $script:PlayerCombos += @{ Box = $padBox; Player = $pIndex; Field = 'pad' }
  $script:ComboOwners[$padBox] = @{ Player = $pIndex; Field = 'pad' }
  $padBox.Add_SelectedIndexChanged({
    param($sender, $e)
    On-ComboChanged $sender
  })
  $attachBox = New-Choice 188
  $attachBox.Location = New-Object System.Drawing.Point -ArgumentList 244, ($baseY + 42)
  Fill-Combo $attachBox (Get-AttachmentOptions) $pl.attachment
  $othersCard.Controls.Add($attachBox)
  $script:PlayerCombos += @{ Box = $attachBox; Player = $pIndex; Field = 'attachment' }
  $script:ComboOwners[$attachBox] = @{ Player = $pIndex; Field = 'attachment' }
  $attachBox.Add_SelectedIndexChanged({
    param($sender, $e)
    On-ComboChanged $sender
  })
}
$othersHint = New-WrapLabel 'A player joins with a controller when its source is Any or a pinned pad and that pad is plugged in.' 8.5 $MUTED 412 26
$othersHint.Location = New-Object System.Drawing.Point -ArgumentList 20, 293
$othersCard.Controls.Add($othersHint)

# ---- CONTROLS page ------------------------------------------------------------------

$pageControls = $script:Pages['controls']

$mapCard = New-Card 0 0 340 506 'Controller map'
$pageControls.Controls.Add($mapCard)
$diagram = New-Object System.Windows.Forms.Panel
$diagram.Location = New-Object System.Drawing.Point -ArgumentList 20, 46
$diagram.Size = New-Object System.Drawing.Size -ArgumentList 300, 212
$diagram.BackColor = Html '#101838'
$diagram.Add_Paint({
  param($sender, $e)
  Invoke-GamepadPaint $sender $e
})
$mapCard.Controls.Add($diagram)

$legendRows = @(
  @{ Name = 'A / Cross'; What = 'Shoot Star Bits' },
  @{ Name = 'B / Circle'; What = 'Jump, confirm' },
  @{ Name = 'X / Square'; What = 'Button 1' },
  @{ Name = 'Y / Triangle'; What = 'Button 2' },
  @{ Name = 'LB / LT'; What = 'Camera centre / Crouch' },
  @{ Name = 'RB / RT'; What = 'Spin attack / Star Bits' },
  @{ Name = 'Start / Back'; What = 'Pause / Minus' },
  @{ Name = 'L-Stick / D-pad'; What = 'Move' },
  @{ Name = 'R-Stick'; What = 'Pointer (click: centre)' }
)
$ly = 270
foreach ($row in $legendRows) {
  $nameLabel = New-Label $row.Name 8.5 $GOLD -Bold
  $nameLabel.Location = New-Object System.Drawing.Point -ArgumentList 20, $ly
  $nameLabel.AutoSize = $false
  $nameLabel.Size = New-Object System.Drawing.Size -ArgumentList 108, 16
  $nameLabel.AutoEllipsis = $true
  $mapCard.Controls.Add($nameLabel)
  $whatLabel = New-Label $row.What 8.5 $INK
  $whatLabel.Location = New-Object System.Drawing.Point -ArgumentList 132, $ly
  $mapCard.Controls.Add($whatLabel)
  $ly += 19
}
$classicNote = New-WrapLabel 'Classic Controller attachment: X / Y become 1 / 2 and L, R, ZL, ZR become the Classic buttons. The pad layout itself is fixed.' 8 $MUTED 300 40
$classicNote.Location = New-Object System.Drawing.Point -ArgumentList 20, 448
$mapCard.Controls.Add($classicNote)

$keysCard = New-Card 356 0 574 506 'Keyboard and mouse'
$pageControls.Controls.Add($keysCard)
$keysHint = New-Label 'Click a binding, then press the key you want. Esc cancels.' 8.5 $MUTED
$keysHint.Location = New-Object System.Drawing.Point -ArgumentList 20, 40
$keysCard.Controls.Add($keysHint)
$resetButton = New-SoftButton 'Reset defaults' 110
$resetButton.Location = New-Object System.Drawing.Point -ArgumentList 574 - 20 - 116, 8
$keysCard.Controls.Add($resetButton)
$resetButton.Add_Click({
  param($sender, $e)
  Reset-DefaultKeys $script:State
  $script:Capture = ''
  Update-KeyChips
  Update-Status
})

# The binding grid: groups and rows flow down two columns.
$gridTop = 64
$colX = @(18, 293)
$colY = @($gridTop, $gridTop)
$rowHeight = 21
$groupHeight = 20
$gridBottom = 494
$currentCol = 0
foreach ($group in $script:ControlGroups) {
  $need = $groupHeight + $group.Controls.Count * $rowHeight
  if ($currentCol -eq 0 -and ($colY[0] + $need) -gt $gridBottom) { $currentCol = 1 }
  $headLabel = New-Label $group.Title.ToUpper() 8 $BLUE -Bold
  $headLabel.Location = New-Object System.Drawing.Point -ArgumentList $colX[$currentCol], $colY[$currentCol]
  $keysCard.Controls.Add($headLabel)
  $colY[$currentCol] += $groupHeight
  foreach ($control in $group.Controls) {
    $label = New-Label $script:ControlLabels[$control] 8.5 $INK
    $label.AutoSize = $false
    $label.Size = New-Object System.Drawing.Size -ArgumentList 164, 18
    $label.AutoEllipsis = $true
    $label.Location = New-Object System.Drawing.Point -ArgumentList $colX[$currentCol], ($colY[$currentCol] + 1)
    $keysCard.Controls.Add($label)
    $chip = New-Chip 96
    $chip.Location = New-Object System.Drawing.Point -ArgumentList ($colX[$currentCol] + 164), $colY[$currentCol]
    $keysCard.Controls.Add($chip)
    $script:KeyChips[$control] = $chip
    $script:ChipOwners[$chip] = $control
    $chip.Add_Click({
      param($sender, $e)
      Begin-KeyCapture $script:ChipOwners[$sender]
    })
    $colY[$currentCol] += $rowHeight
  }
}

# ---- SAVES page ---------------------------------------------------------------------

$pageSaves = $script:Pages['saves']

$saveCard = New-Card 0 0 600 330 'Save data'
$pageSaves.Controls.Add($saveCard)
$saveRunLabel = New-Label 'Save for this run' 9.5 $MUTED
$saveRunLabel.Location = New-Object System.Drawing.Point -ArgumentList 20, 56
$saveCard.Controls.Add($saveRunLabel)
$script:SaveCombo = New-Choice 408
$script:SaveCombo.Location = New-Object System.Drawing.Point -ArgumentList 20, 78
$saveCard.Controls.Add($script:SaveCombo)
$script:SaveButton = New-SoftButton 'Back up save now' 128
$script:SaveButton.Location = New-Object System.Drawing.Point -ArgumentList 440, 74
$saveCard.Controls.Add($script:SaveButton)
$script:SaveInfo = New-Label '' 9 $MUTED
$script:SaveInfo.Location = New-Object System.Drawing.Point -ArgumentList 20, 116
$saveCard.Controls.Add($script:SaveInfo)
$saveHint = New-WrapLabel 'Restoring a backup or starting fresh backs up the current save first. Backups are kept in play\save-backups with a timestamp, and nothing is deleted before the copy is checked.' 8.5 $MUTED 560 54
$saveHint.Location = New-Object System.Drawing.Point -ArgumentList 20, 150
$saveCard.Controls.Add($saveHint)
$saveHint2 = New-WrapLabel 'Saves are stored the way the Wii stored them under play\saves, and the game opens and checks GameData.bin on every start.' 8.5 $MUTED 560 54
$saveHint2.Location = New-Object System.Drawing.Point -ArgumentList 20, 214
$saveCard.Controls.Add($saveHint2)

$whereCard = New-Card 616 0 314 330 'Where saves live'
$pageSaves.Controls.Add($whereCard)
$whereText = New-WrapLabel 'Saves are kept under play\saves with the Wii folder layout, for example /title/00010000/524d4745/data/saveA.bin. They stay beside the game when you move the folder.' 8.5 $MUTED 274 96
$whereText.Location = New-Object System.Drawing.Point -ArgumentList 20, 52
$whereCard.Controls.Add($whereText)
$whereCode = New-Label ("play\saves`n`nplay\save-backups`n`nplay\mods\textures`n`nplay\controllers.ini`n`nplay\launcher.ini") 8.5 $BLUE
$whereCode.Font = New-Font 'Consolas' 8.5
$whereCode.Location = New-Object System.Drawing.Point -ArgumentList 20, 160
$whereCard.Controls.Add($whereCode)
$whereLegend = New-WrapLabel 'saves, backups, HD textures, controllers and keys, launcher settings' 8 $MUTED 274 34
$whereLegend.Location = New-Object System.Drawing.Point -ArgumentList 20, 286
$whereCard.Controls.Add($whereLegend)

$script:SaveChoices = @('current', 'fresh')
function Update-SaveRows([int]$keep = 0) {
  if (-not (Get-Command Get-SaveBackups -ErrorAction SilentlyContinue)) { return }
  $script:SaveChoices = @('current', 'fresh')
  $script:SaveCombo.Items.Clear()
  [void]$script:SaveCombo.Items.Add('Keep the current save')
  [void]$script:SaveCombo.Items.Add('Start fresh - a new game (current save is backed up first)')
  foreach ($backup in @(Get-SaveBackups $play)) {
    [void]$script:SaveCombo.Items.Add(("Restore backup {0:yyyy-MM-dd HH:mm} - {1} ({2} files)" -f $backup.Created, $backup.Reason, $backup.FileCount))
    $script:SaveChoices += ('backup:' + $backup.Id)
  }
  if ($keep -lt 0 -or $keep -ge $script:SaveCombo.Items.Count) { $keep = 0 }
  $script:SaveCombo.SelectedIndex = $keep
  $state = Get-SaveSummary (Get-SavesFolder $play)
  if (-not $state.Exists -or $state.Count -eq 0) {
    $script:SaveInfo.Text = 'No save yet - the game makes one on its first start.'
  } else {
    $script:SaveInfo.Text = ("Saved: {0} files, last written {1:yyyy-MM-dd HH:mm}" -f $state.Count, $state.Newest)
  }
}

if (Get-Command Get-SaveBackups -ErrorAction SilentlyContinue) {
  $script:SaveButton.Add_Click({
    try {
      $keep = $script:SaveCombo.SelectedIndex
      $id = New-SaveBackup $play 'manual'
      if ($id) { [System.Windows.Forms.MessageBox]::Show($form, "Saved as $id", 'Super Mario Galaxy') | Out-Null }
      else { [System.Windows.Forms.MessageBox]::Show($form, 'There is no save yet to back up.', 'Super Mario Galaxy') | Out-Null }
      Update-SaveRows $keep
      Update-Status
    } catch {
      [System.Windows.Forms.MessageBox]::Show($form, $_.Exception.Message, 'Super Mario Galaxy') | Out-Null
    }
  })
  Update-SaveRows
} else {
  $script:SaveCombo.Enabled = $false
  $script:SaveButton.Enabled = $false
  $script:SaveInfo.Text = 'The save tool (Saves.ps1) is not beside this window.'
}

# ---- the footer buttons and keyboard ------------------------------------------------

$playButton.Add_Click({
  try {
    $settings.picture = $pictures[$pictureBox.SelectedIndex].Value
    $settings.fullscreen = if ($fullscreenBox.Checked) { 'yes' } else { 'no' }
    $settings.sound = if ($soundBox.Checked) { 'yes' } else { 'no' }
    Save-All
    if ($script:SaveCombo -and $script:SaveCombo.Enabled -and (Get-Command Prepare-SaveForLaunch -ErrorAction SilentlyContinue)) {
      $choice = $script:SaveChoices[$script:SaveCombo.SelectedIndex]
      if ($choice -and $choice -ne 'current') { [void](Prepare-SaveForLaunch $play $choice) }
    }
    Start-Game
    $form.Close()
  } catch {
    [System.Windows.Forms.MessageBox]::Show($form, $_.Exception.Message, 'Super Mario Galaxy', 'OK', 'Warning') | Out-Null
  }
})

$closeButton.Add_Click({
  param($sender, $e)
  try { Save-All } catch { }
  $form.Close()
})

$form.AcceptButton = $playButton
$form.CancelButton = $closeButton

$form.Add_KeyDown({
  param($sender, $e)
  if (-not $script:Capture) { return }
  $control = $script:Capture
  if ([int]$e.KeyCode -eq 27) {
    $script:Capture = ''
    Update-KeyChips
    $e.SuppressKeyPress = $true
    $e.Handled = $true
    return
  }
  $name = Map-KeyToRuntime ([int]$e.KeyCode) ([int]$e.KeyValue)
  if ($name) {
    $script:State.keys[$control] = $name
    $script:Capture = ''
    Update-KeyChips
    Update-Status
  }
  $e.SuppressKeyPress = $true
  $e.Handled = $true
})

# ---- initial state ------------------------------------------------------------------

Refresh-Pads
Update-KeyChips
Show-Page 'play'

