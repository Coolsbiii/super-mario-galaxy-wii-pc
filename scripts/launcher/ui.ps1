# Super Mario Galaxy launcher: theme, small WinForms builders and the controller drawing.
# Every object is built with overload-safe constructors for Windows PowerShell 5.1.

$BG0 = '#070b1c'; $BG1 = '#101b46'; $PANEL = '#101838'; $PANEL_HI = '#1a2658'; $FIELD = '#0a112c'
$LINE = '#2b3b82'; $LINE_HI = '#4a62c8'; $INK = '#f2f5ff'; $MUTED = '#9aa8dc'
$GOLD = '#ffce3a'; $GOLD_HI = '#ffe06a'; $GOLD_DN = '#e0b025'; $GREEN = '#64e6a4'
$RED = '#ff7d7d'; $BLUE = '#7fb2ff'; $NAV_BG = '#0a1028'; $ACCENT_DARK = '#141000'

function Html([string]$c) { return [System.Drawing.ColorTranslator]::FromHtml($c) }

# One font builder: the four-argument constructor is the only unambiguous Font overload in
# Windows PowerShell 5.1's New-Object binder (the three-argument one is ambiguous).
function New-Font([string]$family, [float]$size, [string]$style = 'Regular') {
  $fontStyle = [System.Drawing.FontStyle]$style
  return (New-Object System.Drawing.Font -ArgumentList ([string]$family), ([float]$size), ([System.Drawing.FontStyle]$fontStyle), ([System.Drawing.GraphicsUnit]::Point))
}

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

# Wrapping label with a fixed box, for hints and paragraphs.
function New-WrapLabel([string]$text, [float]$size, [string]$color, [int]$width, [int]$height = 0) {
  $label = New-Object System.Windows.Forms.Label
  $label.Text = $text
  $label.AutoSize = $false
  $label.Width = $width
  if ($height -gt 0) { $label.Height = $height }
  $label.Font = New-Font 'Segoe UI' $size
  $label.ForeColor = Html $color
  $label.BackColor = [System.Drawing.Color]::Transparent
  return $label
}

function New-SoftButton([string]$text, [int]$minWidth = 96) {
  $b = New-Object System.Windows.Forms.Button
  $b.Text = $text
  $b.AutoSize = $true
  $b.MinimumSize = New-Object System.Drawing.Size -ArgumentList $minWidth, 34
  $b.FlatStyle = 'Flat'
  $b.UseVisualStyleBackColor = $false
  $b.FlatAppearance.BorderColor = Html $LINE
  $b.FlatAppearance.BorderSize = 1
  $b.FlatAppearance.MouseOverBackColor = Html $PANEL_HI
  $b.FlatAppearance.MouseDownBackColor = Html $LINE
  $b.BackColor = Html '#18224e'
  $b.ForeColor = Html $INK
  $b.Font = New-Font 'Segoe UI' 10
  $b.Cursor = [System.Windows.Forms.Cursors]::Hand
  $b.Padding = New-Object System.Windows.Forms.Padding -ArgumentList 8, 4, 8, 4
  return $b
}

function New-AccentButton([string]$text, [int]$width = 210, [int]$height = 52, [float]$size = 16) {
  $b = New-Object System.Windows.Forms.Button
  $b.Text = $text
  $b.Size = New-Object System.Drawing.Size -ArgumentList $width, $height
  $b.FlatStyle = 'Flat'
  $b.UseVisualStyleBackColor = $false
  $b.FlatAppearance.BorderSize = 0
  $b.FlatAppearance.MouseOverBackColor = Html $GOLD_HI
  $b.FlatAppearance.MouseDownBackColor = Html $GOLD_DN
  $b.BackColor = Html $GOLD
  $b.ForeColor = Html $ACCENT_DARK
  $b.Font = New-Font 'Segoe UI' $size 'Bold'
  $b.Cursor = [System.Windows.Forms.Cursors]::Hand
  return $b
}

function New-Choice([int]$width = 250) {
  $box = New-Object System.Windows.Forms.ComboBox
  $box.DropDownStyle = 'DropDownList'
  $box.FlatStyle = 'Flat'
  $box.Width = $width
  $box.Font = New-Font 'Segoe UI' 9.5
  $box.BackColor = Html $FIELD
  $box.ForeColor = Html $INK
  return $box
}

function New-Check([string]$text, [bool]$checked = $false) {
  $c = New-Object System.Windows.Forms.CheckBox
  $c.Text = $text
  $c.AutoSize = $true
  $c.Checked = $checked
  $c.FlatStyle = 'Flat'
  $c.ForeColor = Html $INK
  $c.BackColor = [System.Drawing.Color]::Transparent
  $c.Font = New-Font 'Segoe UI' 10
  $c.Cursor = [System.Windows.Forms.Cursors]::Hand
  return $c
}

function New-Chip([int]$width = 96) {
  $b = New-Object System.Windows.Forms.Button
  $b.Size = New-Object System.Drawing.Size -ArgumentList $width, 20
  $b.FlatStyle = 'Flat'
  $b.UseVisualStyleBackColor = $false
  $b.FlatAppearance.BorderSize = 1
  $b.FlatAppearance.BorderColor = Html $LINE
  $b.FlatAppearance.MouseOverBackColor = Html $PANEL_HI
  $b.FlatAppearance.MouseDownBackColor = Html $LINE
  $b.BackColor = Html $FIELD
  $b.ForeColor = Html $INK
  $b.Font = New-Font 'Segoe UI' 8.5 'Bold'
  $b.Cursor = [System.Windows.Forms.Cursors]::Hand
  $b.TextAlign = 'MiddleCenter'
  $b.AutoEllipsis = $true
  return $b
}

function Set-ChipState($chip, [string]$text, [bool]$capturing = $false) {
  $chip.Text = $text
  if ($capturing) {
    $chip.BackColor = Html $GOLD
    $chip.ForeColor = Html $ACCENT_DARK
    $chip.FlatAppearance.BorderColor = Html $GOLD
  } else {
    $chip.BackColor = Html $FIELD
    $chip.ForeColor = Html $INK
    $chip.FlatAppearance.BorderColor = Html $LINE
  }
}

function New-RoundPath([single]$x, [single]$y, [single]$w, [single]$h, [single]$radius) {
  $p = New-Object System.Drawing.Drawing2D.GraphicsPath
  $d = $radius * 2
  if ($d -gt $w) { $d = $w }
  if ($d -gt $h) { $d = $h }
  $p.AddArc([single]$x, [single]$y, [single]$d, [single]$d, [single]180, [single]90)
  $p.AddArc([single]($x + $w - $d), [single]$y, [single]$d, [single]$d, [single]270, [single]90)
  $p.AddArc([single]($x + $w - $d), [single]($y + $h - $d), [single]$d, [single]$d, [single]0, [single]90)
  $p.AddArc([single]$x, [single]($y + $h - $d), [single]$d, [single]$d, [single]90, [single]90)
  $p.CloseFigure()
  return $p
}

# A rounded dark card with a border. Children are added in the card's own coordinates.
function New-Card([int]$x, [int]$y, [int]$w, [int]$h, [string]$title = '', [string]$subtitle = '') {
  $card = New-Object System.Windows.Forms.Panel
  $card.Location = New-Object System.Drawing.Point -ArgumentList $x, $y
  $card.Size = New-Object System.Drawing.Size -ArgumentList $w, $h
  $card.BackColor = Html $PANEL
  $card.Add_Paint({
    param($sender, $e)
    $g = $e.Graphics
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $path = New-RoundPath ([single]1) ([single]1) ([single]($sender.Width - 2)) ([single]($sender.Height - 2)) ([single]16)
    $pen = New-Object System.Drawing.Pen -ArgumentList ([System.Drawing.Color]::FromArgb(80, 96, 128, 236)), 1.4
    $g.DrawPath($pen, $path)
    $pen.Dispose()
    $path.Dispose()
  })
  $regionPath = New-RoundPath ([single]0) ([single]0) ([single]$w) ([single]$h) ([single]16)
  $card.Region = New-Object System.Drawing.Region -ArgumentList $regionPath
  $regionPath.Dispose()
  if ($title) {
    $titleLabel = New-Label $title 11 $GOLD -Bold
    $titleLabel.Location = New-Object System.Drawing.Point -ArgumentList 20, 13
    $card.Controls.Add($titleLabel)
  }
  if ($subtitle) {
    $subLabel = New-Label $subtitle 8.5 $MUTED
    $subLabel.Location = New-Object System.Drawing.Point -ArgumentList 20, 36
    $card.Controls.Add($subLabel)
  }
  return $card
}

# Draws the controller map: a stylised gamepad with its buttons named as an Xbox pad has them
# (PlayStation pads sit the same way: Cross, Circle, Square, Triangle).
function Invoke-GamepadPaint($sender, $e) {
  $g = $e.Graphics
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $g.Clear([System.Drawing.Color]::FromArgb(16, 24, 56))
  $sx = [single]($sender.Width / 300.0)
  $sy = [single]($sender.Height / 220.0)
  $s = $sx
  if ($sy -lt $s) { $s = $sy }
  $g.TranslateTransform([single](($sender.Width - 300 * $s) / 2), [single](($sender.Height - 220 * $s) / 2))
  $g.ScaleTransform($s, $s)

  $bodyFill = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(27, 39, 88))
  $bodyLine = New-Object System.Drawing.Pen -ArgumentList ([System.Drawing.Color]::FromArgb(74, 99, 200)), 2
  $partFill = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(14, 22, 56))
  $partLine = New-Object System.Drawing.Pen -ArgumentList ([System.Drawing.Color]::FromArgb(74, 99, 200)), 1.5
  $goldFill = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, 206, 58))
  $textBrush = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(242, 245, 255))
  $goldBrush = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, 206, 58))
  $labelFont = New-Font 'Segoe UI' 7.5 'Bold'

  # Shoulder tabs and triggers.
  $path = New-RoundPath ([single]26) ([single]8) ([single]64) ([single]26) ([single]10)
  $g.FillPath($partFill, $path); $g.DrawPath($partLine, $path); $path.Dispose()
  $path = New-RoundPath ([single]210) ([single]8) ([single]64) ([single]26) ([single]10)
  $g.FillPath($partFill, $path); $g.DrawPath($partLine, $path); $path.Dispose()
  $path = New-RoundPath ([single]26) ([single]40) ([single]72) ([single]20) ([single]8)
  $g.FillPath($partFill, $path); $g.DrawPath($partLine, $path); $path.Dispose()
  $path = New-RoundPath ([single]202) ([single]40) ([single]72) ([single]20) ([single]8)
  $g.FillPath($partFill, $path); $g.DrawPath($partLine, $path); $path.Dispose()

  # Body.
  $path = New-RoundPath ([single]30) ([single]66) ([single]240) ([single]124) ([single]48)
  $g.FillPath($bodyFill, $path); $g.DrawPath($bodyLine, $path); $path.Dispose()

  # Helper: a circle with a label in it.
  $drawCircle = {
    param([single]$cx, [single]$cy, [single]$r, [string]$label, $fill, $line, $brush)
    $g.FillEllipse($fill, [single]($cx - $r), [single]($cy - $r), [single](2 * $r), [single](2 * $r))
    if ($line) { $g.DrawEllipse($line, [single]($cx - $r), [single]($cy - $r), [single](2 * $r), [single](2 * $r)) }
    if ($label) {
      $sizeText = $g.MeasureString($label, $labelFont)
      $g.DrawString($label, $labelFont, $brush, [single]($cx - $sizeText.Width / 2), [single]($cy - $sizeText.Height / 2))
    }
  }

  # Face buttons: Y top, X left, B right, A bottom.
  & $drawCircle 216 84 13 'Y' $partFill $partLine $textBrush
  & $drawCircle 190 108 13 'X' $partFill $partLine $textBrush
  & $drawCircle 242 108 13 'B' $partFill $partLine $textBrush
  & $drawCircle 216 132 13 'A' $partFill $partLine $goldBrush

  # Left stick and D-pad.
  & $drawCircle 96 110 21 '' $partFill $partLine $textBrush
  & $drawCircle 96 110 11 'L' $bodyFill $null $textBrush
  $g.FillRectangle($partFill, [single]80, [single]156, [single]32, [single]10)
  $g.DrawRectangle($partLine, [single]80, [single]156, [single]32, [single]10)
  $g.FillRectangle($partFill, [single]91, [single]145, [single]10, [single]32)
  $g.DrawRectangle($partLine, [single]91, [single]145, [single]10, [single]32)

  # Right stick.
  & $drawCircle 228 152 17 '' $partFill $partLine $textBrush
  & $drawCircle 228 152 9 'R' $bodyFill $null $textBrush

  # Start and Back.
  $path = New-RoundPath ([single]138) ([single]92) ([single]10) ([single]20) ([single]5)
  $g.FillPath($partFill, $path); $path.Dispose()
  $path = New-RoundPath ([single]154) ([single]92) ([single]10) ([single]20) ([single]5)
  $g.FillPath($partFill, $path); $path.Dispose()

  $silver = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(154, 168, 220))
  $put = {
    param([single]$x, [single]$y, [string]$text, $brush)
    $g.DrawString($text, $labelFont, $brush, [single]$x, [single]$y)
  }
  & $put 48 18 'LT' $silver
  & $put 231 18 'RT' $silver
  & $put 52 44 'LB' $silver
  & $put 228 44 'RB' $silver

  $bodyFill.Dispose(); $bodyLine.Dispose(); $partFill.Dispose(); $partLine.Dispose(); $goldFill.Dispose()
  $textBrush.Dispose(); $goldBrush.Dispose(); $silver.Dispose(); $labelFont.Dispose()
}
