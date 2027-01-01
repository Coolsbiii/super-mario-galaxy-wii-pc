# Super Mario Galaxy launcher: the controller model.
#
# controllers.ini is the file the game's own console reads (wii-recomp recomp/runtime/controllers.c):
# [remotes], [player1] to [player4], [board] and [keys]. This file holds the defaults (the
# port's keyboard and mouse preset in scripts/controllers.ini), reads the file back, writes
# it out again, and turns between runtime key names and what the window shows and captures.

$script:PlayerCount = 4

# Every control the runtime accepts in [keys], in the runtime's own order (control_names in
# recomp/runtime/controllers.c).
$script:AllControls = @(
  'up', 'down', 'left', 'right', 'a', 'b', 'one', 'two', 'plus', 'minus', 'home',
  'l', 'r', 'zl', 'zr', 'c', 'z',
  'stick_up', 'stick_down', 'stick_left', 'stick_right',
  'shake', 'next_attachment', 'motionplus', 'board', 'lean_left', 'lean_right', 'lean_forward', 'lean_back'
)

# The controls page shows the list in these groups (each control appears exactly once).
$script:ControlGroups = @(
  @{ Title = 'Wii Remote'; Controls = @('up', 'down', 'left', 'right', 'a', 'b', 'one', 'two', 'plus', 'minus', 'home', 'shake') },
  @{ Title = 'Nunchuk'; Controls = @('stick_up', 'stick_down', 'stick_left', 'stick_right', 'c', 'z') },
  @{ Title = 'Classic Controller'; Controls = @('l', 'r', 'zl', 'zr') },
  @{ Title = 'Extras'; Controls = @('next_attachment', 'motionplus', 'board', 'lean_left', 'lean_right', 'lean_forward', 'lean_back') }
)

$script:ControlLabels = @{
  up = 'D-pad Up'; down = 'D-pad Down'; left = 'D-pad Left'; right = 'D-pad Right'
  a = 'A - Jump, confirm'; b = 'B - Star Bits'; one = '1 - Button 1'; two = '2 - Button 2'
  plus = '+ - Pause'; minus = '- - Minus'; home = 'Home'; shake = 'Shake - Spin attack'
  stick_up = 'Stick Up'; stick_down = 'Stick Down'; stick_left = 'Stick Left'; stick_right = 'Stick Right'
  c = 'C - Camera centre'; z = 'Z - Crouch, pound'
  l = 'Classic L'; r = 'Classic R'; zl = 'Classic ZL'; zr = 'Classic ZR'
  next_attachment = 'Next controller type'; motionplus = 'MotionPlus'
  board = 'Balance Board'; lean_left = 'Board lean Left'; lean_right = 'Board lean Right'
  lean_forward = 'Board lean Forward'; lean_back = 'Board lean Back'
}

# The preset scripts/controllers.ini ships with: WASD or the arrows move, E/Enter is A,
# Backspace is B, Q shakes, F2 changes the attachment, F3 toggles MotionPlus.
$script:DefaultKeys = @{
  up = 'w, up'; down = 's, down'; left = 'a, left'; right = 'd, right'
  a = 'e, enter'; b = 'backspace'; one = '1'; two = '2'
  plus = 'equal'; minus = 'minus'; home = 'h'
  l = 'x'; r = 'c'; zl = 'z'; zr = 'v'; c = 'c'; z = 'z'
  stick_up = 'w, up'; stick_down = 's, down'; stick_left = 'a, left'; stick_right = 'd, right'
  shake = 'q'; next_attachment = 'f2'; motionplus = 'f3'; board = 'space'
  lean_left = 'none'; lean_right = 'none'; lean_forward = 'none'; lean_back = 'none'
}

# Key names the runtime's key_named() accepts (recomp/runtime/controllers.c).
$script:ValidKeys = New-Object 'System.Collections.Generic.HashSet[string]'
for ($code = 97; $code -le 122; $code++) { [void]$script:ValidKeys.Add([string][char]$code) }   # a to z
for ($code = 48; $code -le 57; $code++) { [void]$script:ValidKeys.Add([string][char]$code) }    # 0 to 9
for ($i = 1; $i -le 12; $i++) { [void]$script:ValidKeys.Add("f$i") }
foreach ($name in @('up', 'down', 'left', 'right', 'enter', 'backspace', 'space', 'tab', 'escape', 'minus', 'equal',
    'comma', 'period', 'slash', 'semicolon', 'apostrophe', 'left_bracket', 'right_bracket', 'backslash', 'grave',
    'left_shift', 'right_shift', 'left_control', 'right_control', 'left_alt', 'right_alt', 'insert', 'delete',
    'home_key', 'end', 'page_up', 'page_down', 'none')) {
  [void]$script:ValidKeys.Add($name)
}

# Buttons a player's `recenter` may name (pad_buttons in controllers.c).
$script:PadButtonNames = @('right_stick', 'left_stick', 'a', 'b', 'x', 'y', 'l', 'r', 'zl', 'zr', 'plus', 'minus',
  'home', 'capture', 'dpad_up', 'dpad_down', 'dpad_left', 'dpad_right')

# SDL_GamepadType names (include/SDL3/SDL_gamepad.h), for the connected-controllers list.
$script:PadTypeNames = @(
  'Controller', 'Controller', 'Xbox 360 controller', 'Xbox controller',
  'PlayStation 3 controller', 'PlayStation 4 controller', 'PlayStation 5 controller',
  'Switch Pro controller', 'Joy-Con (left)', 'Joy-Con (right)', 'Joy-Con pair',
  'GameCube controller', 'Steam controller', 'NES controller', 'SNES controller',
  'N64 controller', 'Wii Remote', 'Genesis controller'
)

function Test-KeyName([string]$name) {
  return $script:ValidKeys.Contains($name)
}

function New-PlayerState([int]$index) {
  $pl = @{
    keyboard = $false; mouse = $false; padMode = 'any'; padSerial = ''
    attachment = 'nunchuk'; motionplus = $false; sideways = $false
    pointerMouse = $false; pointerGyro = $true; pointerStick = $true
    gyroSpeed = '1.0'; recenter = 'right_stick'
  }
  if ($index -eq 0) { $pl.keyboard = $true; $pl.mouse = $true; $pl.pointerMouse = $true }
  return $pl
}

function New-DefaultControllerState {
  $players = @()
  for ($i = 0; $i -lt $script:PlayerCount; $i++) { $players += (New-PlayerState $i) }
  $keys = @{}
  foreach ($control in $script:AllControls) { $keys[$control] = $script:DefaultKeys[$control] }
  return @{ remotesMode = 'auto'; board = 'keyboard'; players = $players; keys = $keys }
}

function Reset-DefaultKeys($state) {
  foreach ($control in $script:AllControls) { $state.keys[$control] = $script:DefaultKeys[$control] }
}

# Reads controllers.ini over the defaults; anything unreadable keeps its default rather
# than stopping the launcher (the game's console is the strict reader).
function Parse-ControllersIni([string]$path) {
  $state = New-DefaultControllerState
  if (-not (Test-Path -LiteralPath $path)) { return $state }
  $section = ''
  foreach ($raw in [IO.File]::ReadAllLines($path)) {
    $line = $raw
    $hash = $line.IndexOf('#')
    if ($hash -ge 0) { $line = $line.Substring(0, $hash) }
    $line = $line.Trim()
    if (-not $line) { continue }
    if ($line.StartsWith('[')) {
      $end = $line.IndexOf(']')
      if ($end -gt 1) { $section = $line.Substring(1, $end - 1).Trim().ToLower() }
      continue
    }
    $eq = $line.IndexOf('=')
    if ($eq -lt 1) { continue }
    $key = $line.Substring(0, $eq).Trim().ToLower()
    $value = $line.Substring($eq + 1).Trim()
    if ($section -eq 'remotes' -and $key -eq 'mode') {
      if ($value -in 'auto', 'real', 'simulated', 'loopback') { $state.remotesMode = $value.ToLower() }
    } elseif ($section -eq 'board' -and $key -eq 'source') {
      if ($value -in 'keyboard', 'none') { $state.board = $value.ToLower() }
    } elseif ($section -match '^player([1-4])$') {
      $pl = $state.players[[int]$Matches[1] - 1]
      switch ($key) {
        'source' {
          $pl.keyboard = $false; $pl.mouse = $false; $pl.padMode = 'off'; $pl.padSerial = ''
          foreach ($part in ($value -split ',')) {
            $rawPart = $part.Trim()
            $token = $rawPart.ToLower()
            if ($token -eq 'keyboard') { $pl.keyboard = $true }
            elseif ($token -eq 'mouse') { $pl.mouse = $true }
            elseif ($token -eq 'pad') { $pl.padMode = 'any'; $pl.padSerial = '' }
            elseif ($token.StartsWith('pad:') -and $token.Length -gt 4) {
              $pl.padMode = 'serial'
              $pl.padSerial = $rawPart.Substring(4)
            }
          }
        }
        'attachment' { if ($value -in 'none', 'nunchuk', 'classic') { $pl.attachment = $value.ToLower() } }
        'motionplus' { if ($value -ieq 'yes') { $pl.motionplus = $true } elseif ($value -ieq 'no') { $pl.motionplus = $false } }
        'sideways' { if ($value -ieq 'yes') { $pl.sideways = $true } elseif ($value -ieq 'no') { $pl.sideways = $false } }
        'pointer' {
          $pl.pointerMouse = $false; $pl.pointerGyro = $false; $pl.pointerStick = $false
          foreach ($part in ($value -split ',')) {
            $token = $part.Trim().ToLower()
            if ($token -eq 'mouse') { $pl.pointerMouse = $true }
            elseif ($token -eq 'gyro') { $pl.pointerGyro = $true }
            elseif ($token -eq 'stick') { $pl.pointerStick = $true }
          }
        }
        'gyro_speed' {
          if ($value -match '^[0-9]+(\.[0-9]+)?$') {
            $number = [double]$value
            if ($number -gt 0 -and $number -le 20) { $pl.gyroSpeed = $value }
          }
        }
        'recenter' {
          $token = $value.ToLower()
          if ($token -eq 'none' -or ($script:PadButtonNames -contains $token)) { $pl.recenter = $token }
        }
      }
    } elseif ($section -eq 'keys' -and ($script:AllControls -contains $key)) {
      $tokens = @()
      foreach ($part in ($value -split ',')) {
        $token = $part.Trim().ToLower()
        if ($token -and (Test-KeyName $token) -and $tokens.Count -lt 4) { $tokens += $token }
      }
      if ($tokens.Count -eq 0) { $tokens = @('none') }
      $state.keys[$key] = ($tokens -join ', ')
    }
  }
  return $state
}

# A controller serial can be pinned with `pad:<serial>` only when the runtime's 32-byte list
# token holds it whole (recomp/runtime/settings_file.c settings_list) and no comma splits it.
function Get-PinnableSerial([string]$serial) {
  if (-not $serial) { return '' }
  $s = $serial.Trim()
  if ($s.Length -lt 1 -or $s.Length -gt 27) { return '' }
  if ($s.Contains(',') -or $s.Contains('#') -or $s.Contains("`t")) { return '' }
  return $s
}

function Write-ControllersIni([string]$path, $state) {
  $lines = New-Object 'System.Collections.Generic.List[string]'
  $lines.Add('# Super Mario Galaxy controllers. The launcher writes this file; every setting is listed.')
  $lines.Add('# Keys: letters, digits, f1-f12, up, down, left, right, enter, backspace, space, tab, escape,')
  $lines.Add('# minus, equal, comma, period, slash, semicolon, apostrophe, brackets, backslash, grave,')
  $lines.Add('# left_shift/right_shift/left_control/right_control/left_alt/right_alt, insert, delete,')
  $lines.Add('# home_key, end, page_up, page_down, or none; up to four per control, with commas.')
  $lines.Add('')
  $lines.Add('[remotes]')
  $lines.Add("mode = $($state.remotesMode)")
  for ($i = 0; $i -lt $script:PlayerCount; $i++) {
    $pl = $state.players[$i]
    $sources = @()
    if ($pl.keyboard) { $sources += 'keyboard' }
    if ($pl.mouse) { $sources += 'mouse' }
    if ($pl.padMode -eq 'any') { $sources += 'pad' }
    elseif ($pl.padMode -eq 'serial' -and $pl.padSerial) { $sources += ('pad:' + $pl.padSerial) }
    if ($sources.Count -eq 0) { $sources = @('none') }
    $pointer = @()
    if ($pl.pointerMouse) { $pointer += 'mouse' }
    if ($pl.pointerGyro) { $pointer += 'gyro' }
    if ($pl.pointerStick) { $pointer += 'stick' }
    if ($pointer.Count -eq 0) { $pointer = @('none') }
    $lines.Add('')
    $lines.Add("[player$($i + 1)]")
    $lines.Add("source = $($sources -join ', ')")
    $lines.Add("attachment = $($pl.attachment)")
    $lines.Add("motionplus = $(if ($pl.motionplus) { 'yes' } else { 'no' })")
    $lines.Add("sideways = $(if ($pl.sideways) { 'yes' } else { 'no' })")
    $lines.Add("pointer = $($pointer -join ', ')")
    $lines.Add("gyro_speed = $($pl.gyroSpeed)")
    $lines.Add("recenter = $($pl.recenter)")
  }
  $lines.Add('')
  $lines.Add('[board]')
  $lines.Add("source = $($state.board)")
  $lines.Add('')
  $lines.Add('[keys]')
  foreach ($control in $script:AllControls) {
    $value = $state.keys[$control]
    if (-not $value) { $value = 'none' }
    $lines.Add("$control = $value")
  }
  $tmp = "$path.tmp"
  [IO.File]::WriteAllLines($tmp, $lines.ToArray())
  if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Force }
  Move-Item -LiteralPath $tmp -Destination $path
}

function Get-PointerLabel($pl) {
  if ($pl.pointerMouse -and $pl.pointerGyro -and $pl.pointerStick) { return 'Mouse + controller gyro + right stick' }
  if ($pl.pointerMouse -and -not $pl.pointerGyro -and -not $pl.pointerStick) { return 'Mouse only' }
  if ($pl.pointerMouse -and $pl.pointerGyro -and -not $pl.pointerStick) { return 'Mouse + controller gyro' }
  if ($pl.pointerMouse -and -not $pl.pointerGyro -and $pl.pointerStick) { return 'Mouse + right stick' }
  if (-not $pl.pointerMouse -and ($pl.pointerGyro -or $pl.pointerStick)) { return 'Controller only' }
  return 'Off'
}

function Set-PointerMode($pl, [string]$mode) {
  switch ($mode) {
    'mouse' { $pl.pointerMouse = $true; $pl.pointerGyro = $false; $pl.pointerStick = $false }
    'controller' { $pl.pointerMouse = $false; $pl.pointerGyro = $true; $pl.pointerStick = $true }
    'off' { $pl.pointerMouse = $false; $pl.pointerGyro = $false; $pl.pointerStick = $false }
    default { $pl.pointerMouse = $true; $pl.pointerGyro = $true; $pl.pointerStick = $true }
  }
}

function Get-FriendlyKeyName([string]$name) {
  switch ($name) {
    'up' { return 'Up' }
    'down' { return 'Down' }
    'left' { return 'Left' }
    'right' { return 'Right' }
    'enter' { return 'Enter' }
    'backspace' { return 'Backspace' }
    'space' { return 'Space' }
    'tab' { return 'Tab' }
    'escape' { return 'Esc' }
    'minus' { return '-' }
    'equal' { return '=' }
    'comma' { return ',' }
    'period' { return '.' }
    'slash' { return '/' }
    'semicolon' { return ';' }
    'apostrophe' { return "'" }
    'left_bracket' { return '[' }
    'right_bracket' { return ']' }
    'backslash' { return '\' }
    'grave' { return '`' }
    'left_shift' { return 'L Shift' }
    'right_shift' { return 'R Shift' }
    'left_control' { return 'L Ctrl' }
    'right_control' { return 'R Ctrl' }
    'left_alt' { return 'L Alt' }
    'right_alt' { return 'R Alt' }
    'insert' { return 'Insert' }
    'delete' { return 'Delete' }
    'home_key' { return 'Home' }
    'end' { return 'End' }
    'page_up' { return 'PgUp' }
    'page_down' { return 'PgDn' }
    'none' { return 'None' }
    default {
      if ($name -match '^f([0-9]+)$') { return ('F' + $Matches[1]) }
      return $name.ToUpper()
    }
  }
}

# What a binding chip shows: the keys in words, or the first key and a count when long.
function Get-BindingChipText([string]$value) {
  if (-not $value) { return 'None' }
  $parts = @()
  foreach ($part in ($value -split ',')) {
    $token = $part.Trim().ToLower()
    if ($token) { $parts += (Get-FriendlyKeyName $token) }
  }
  if ($parts.Count -eq 0) { return 'None' }
  $joined = ($parts -join ', ')
  if ($joined.Length -le 11 -or $parts.Count -eq 1) { return $joined }
  return ($parts[0] + ' +' + ($parts.Count - 1))
}

# A WinForms key (e.KeyCode and e.KeyValue as ints) as the runtime names it, or $null when
# the runtime has no name for it.
function Map-KeyToRuntime([int]$code, [int]$value) {
  if ($code -ge 65 -and $code -le 90) { return ([string][char]($code + 32)) }       # A to Z
  if ($code -ge 48 -and $code -le 57) { return ([string][char]$code) }              # 0 to 9
  if ($code -ge 96 -and $code -le 105) { return ([string][char]($code - 96 + 48)) } # numpad 0 to 9
  if ($code -ge 112 -and $code -le 123) { return ('f' + ($code - 111)) }            # F1 to F12
  switch ($value) {
    160 { return 'left_shift' }
    161 { return 'right_shift' }
    162 { return 'left_control' }
    163 { return 'right_control' }
    164 { return 'left_alt' }
    165 { return 'right_alt' }
    16 { return 'left_shift' }
    17 { return 'left_control' }
    18 { return 'left_alt' }
  }
  switch ($code) {
    38 { return 'up' }
    40 { return 'down' }
    37 { return 'left' }
    39 { return 'right' }
    13 { return 'enter' }
    8 { return 'backspace' }
    32 { return 'space' }
    9 { return 'tab' }
    27 { return 'escape' }
    189 { return 'minus' }
    187 { return 'equal' }
    188 { return 'comma' }
    190 { return 'period' }
    191 { return 'slash' }
    186 { return 'semicolon' }
    222 { return 'apostrophe' }
    219 { return 'left_bracket' }
    221 { return 'right_bracket' }
    220 { return 'backslash' }
    192 { return 'grave' }
    45 { return 'insert' }
    46 { return 'delete' }
    36 { return 'home_key' }
    35 { return 'end' }
    33 { return 'page_up' }
    34 { return 'page_down' }
  }
  return $null
}
