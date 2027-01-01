# Controls on PC — Super Mario Galaxy (Wii, RMGE01)

The port runs the game's own Wii Remote + Nunchuk code against a simulated remote
(wii-recomp), so everything below is that simulated remote, driven by your keyboard and
mouse, by any controller SDL3 knows, or by the control pipe the CI play test uses.

## Keyboard and mouse

| Key / mouse | Wii Remote / Nunchuk |
| --- | --- |
| Mouse | Wii pointer — Star Bits aiming, menus, the Pull Star |
| Left click or `E` / `Enter` | A — confirm, jump |
| Right click or `Backspace` | B — shoot Star Bits |
| `W`, `S`, `A`, `D` or the arrows | Nunchuk stick — move (also D-pad / Classic stick) |
| `C` | Nunchuk C — centre the camera |
| `Z` | Nunchuk Z — crouch, ground pound |
| `Q` | Shake — spin attack |
| `1`, `2` | 1, 2 |
| `=` / `-` | + / − |
| `H` | Home |
| `X`, `C`, `Z`, `V` | Classic Controller L, R, ZL, ZR (when a Classic Controller is attached) |
| `Space` | Balance Board step |
| `F2` / `F3` | Next attachment (Nunchuk → Classic → none) / MotionPlus on-off |
| `F11` or `Alt+Enter` | Full screen |

The bindings live in `play/controllers.ini` (copied from `scripts/controllers.ini` on the
first build). The file is commented; delete a line to fall back to the runtime's default.

## Pointer

The mouse is the pointer everywhere the game shows one (file select, menus, Star Bits).
`controllers.ini` sets `pointer = mouse, gyro, stick` for player 1: the mouse moves it,
a pad's right stick moves it too, and turning a pad with a gyro moves it with the gyro.
The control script the CI play test sends uses `pointer x y` in the same range the mouse
gives (-1..1 across the window), so the pointer path proven there is the same one the
mouse uses.

## Pads

Any controller SDL3 knows works with no setup: Xbox, PlayStation, Switch Pro, Joy-Cons, GameCube
and the rest. The pad layout follows each button's position on the pad, not its letter
(PlayStation's Cross, Circle, Square and Triangle sit where Xbox's A, B, X and Y are):

| Pad button | Xbox / PlayStation | In the game |
| --- | --- | --- |
| Bottom face | A / Cross | Wii B - shoot Star Bits |
| Right face | B / Circle | Wii A - confirm, jump |
| Left face | X / Square | Button 1 |
| Top face | Y / Triangle | Button 2 |
| Left shoulder / trigger | LB / LT | Nunchuk C (camera centre) / Nunchuk Z (crouch, ground pound) |
| Right shoulder | RB | Shake - spin attack |
| Right trigger | RT | Wii B - shoot Star Bits |
| Left stick | L | Nunchuk stick - move |
| Right stick | R | Pointer (click the re-centre button, right stick by default, to centre it) |
| D-pad | D-pad | D-pad |
| Start / Back | Menu / View | + (pause) / - |
| Guide / Capture | Guide / Share | Home / Capture |

With a Classic Controller attached for a player, X / Y become 1 / 2 and LB, RB, LT, RT become
Classic L, R, ZL, ZR. The pad layout itself is fixed by the port; which pad belongs to which
player, each player's attachment, the pointer source and the re-centre button are set in the
launcher.

What is proven in CI: the control-pipe route (keyboard-equivalent presses, pointer moves,
Nunchuk stick, shake) from power-on to the title screen and on into a new file. A physical
pad has not been sat in front of here — plug one in and the runtime's own controller layer
(`SDL 3.x is reading controllers` in the log) takes it; the launcher's CONTROLLERS page shows
the pads the same SDL library reports.

## Launcher and saves

- `Play Super Mario Galaxy.bat` at the top of the extracted zip (Windows) opens the launcher
  (`play\Play.bat` and `play\Launch.bat` do the same). It wears Nintendo's own art from
  `play/assets/` (the Super Mario Galaxy logo, the cover, Rosalina/Luma/Mario, the key art, the
  official Xbox/PlayStation/Switch pad pictures and the Wii Remote and Nunchuk), and four pages
  sit on the left:
  - **PLAY**: the big PLAY button (Enter works too), picture quality (High 3x / Sharpest 4x /
    Medium 2.5x / Low 2x / Wii original), start full screen and sound, an at-a-glance summary
    and a quick controls sheet that follows your bindings.
  - **CONTROLLERS**: the controllers SDL3 sees right now (Refresh re-reads them); Player 1's
    keyboard and mouse switch, pad (any controller, off, or a pinned pad), Wii attachment,
    pointer source (mouse, controller gyro, right stick or a mix) and re-centre button;
    Players 2-4 with their own pad and attachment.
  - **CONTROLS**: the controller map drawn out with every button's job, and the full keyboard
    and mouse binding list (all 29 controls). Click a binding and press the key you want; Esc
    cancels; Reset defaults restores the preset. The mouse is always the pointer.
  - **SAVES**: save data for this run (keep the current save, start from a fresh Wii save, or
    restore a backup), Back up save now, and where the saves live.
  Choices are kept in `play/launcher.ini` (picture, full screen, sound) and `play/controllers.ini`
  (controllers and keys, in the format the game itself reads).
- `play\Play (debug).bat` starts the game directly and prints to the window, for logs.
- Saves live under `play/saves/` (Wii paths inside, e.g. `/title/00010000/524d4745/data/`).
  `play\Saves.ps1` and `play/saves-cli.ps1` list, back up and restore them.
- HD textures: Dolphin-style `tex1_<w>x<h>_<hash>_<fmt>.png` files in `play/mods/textures`
  (see `play/HD-TEXTURES.txt`). The loader logs how many replacements it applied.

## Headless play test (what CI does)

`scripts/smoke-linux.sh` boots `play/wii-recomp` under Xvfb with Mesa's lavapipe. The Wii
Remote strap notice clears itself; the script watches the runtime's per-second draw counts
and waits for the title screen's 3D scene (the first screen that draws thousands of
pictures' worth of draws), then holds **A and B together** (the title's own prompt). On the
six-planet file select it points at planet 1 and presses A, clicks Yes on "Create a game
file on this planet?", picks Mario on "Select an icon." and clicks Yes on "Do you want to
use this icon?", then selects the new file and clicks "Play with this File". It taps A
through the storybook prologue pages and the opening, which lands in the **Star Festival
grounds outside Peach's Castle** — the game's first playable area, with the HUD up. There
it jumps (A held), walks (Nunchuk stick forward), shoots Star Bits (B with the pointer)
and spins (shake). The CI gate fails unless the run reports no panic, writes the fps/frame
report, calls the HD texture loader, **wrote the save file** (`GameData.bin` opened ok in
the log) and spent **at least 20 seconds in game** (the menus draw 2,500-9,000 draws a
displayed frame, the playable world 25,000-40,000). Every gate writes
`smoke/shot-NN.ppm`, converted to PNG, and the run writes `smoke/route.txt`,
`smoke/fps.txt` and `smoke/run.log`; the `playtest` release carries the latest set.
