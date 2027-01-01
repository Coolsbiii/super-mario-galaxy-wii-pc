# Super Mario Galaxy — native PC port

Super Mario Galaxy (Wii, 2007) running as a native program on Windows and Linux. The game's
PowerPC code is translated to C and compiled for your PC ([wii-recomp](https://github.com/Zontex/wii-recomp)),
so there is no emulator and no interpreter at run time.

Sourced disc: **RMGE01 — USA (NTSC-U), 60 Hz**, built at **3× Wii resolution** (1920×1440,
scaled to the window).

## Play it now (Windows)

1. Open the [`latest` release](../../releases/tag/latest) and download what is there:
   `super-mario-galaxy-wii-pc-windows.zip`, or the two parts
   `super-mario-galaxy-wii-pc-windows.zip.001` and `.002` when the zip is split.
2. Extract it. For the `.001`/`.002` parts, open `.001` with 7-Zip or WinRAR and extract;
   you get a `play` folder.
3. Double-click `Play Super Mario Galaxy.bat` in the extracted folder (it opens the
   launcher inside `play`): press **PLAY** (or Enter). `play\Play.bat` does the same.

Pressing Enter plays straight away; the mouse is the pointer in the game, left click is
A and right click shoots Star Bits (`Q` spins). Everything else is in
[docs/CONTROLS-PC.md](docs/CONTROLS-PC.md).

## What's in here

| Path | What it is |
| --- | --- |
| `game.json` | Port config: game ID, scale, pinned runtime commit, the sourced disc (URL + SHA-1) |
| `scripts/setup-linux.sh` | Builds `play/` from a disc on Linux (downloads + checks the disc if asked) |
| `scripts/setup-windows.ps1` | Same on Windows |
| `scripts/patch-runtime.py` | Fixes the pinned runtime predates (2 GB `.wrd` on Windows, resting-pad pointer, scrubbed-WBFS extraction, HD texture hook) |
| `scripts/smoke-linux.sh` | CI play test: boots the built game under Xvfb + lavapipe, drives it through the control pipe and takes screenshots; writes the fps/frame-time report to `smoke/fps.txt` |
| `scripts/launcher/` | Launcher: a window with a big PLAY button, picture quality, start full screen, sound, and under "More options" each controller and the save rows (back up now, start from a backup or a fresh save); `Controls` shows the keys. Copied into `play/` by the setup scripts; `test-launcher.ps1` checks it in CI |
| `runtime-extra/` | HD texture loader compiled into the console (`hd_textures.c`/`.h`, hooked into `gx_texture.c` by `patch-runtime.py`), `stb_image.h`, and `HD-TEXTURES.md` |
| `scripts/saves-cli.ps1`, `scripts/saves.py`, `scripts/Saves.ps1` | Save tool: lists the game's saves, makes timestamped backups in `play/save-backups/`, restores one (backing up the current save and checking the copy first), and starts from a backup or a fresh Wii-style save |
| `scripts/release-windows.ps1` | CI: publish the Windows build to the rolling `latest` release |
| `docs/CONTROLS-PC.md` | Every input → key/mouse → pad, the pointer, the launcher, saves, HD textures and the headless play test |
| `.github/workflows/build.yml` | CI: sources the disc, builds Linux + Windows, smoke-tests, publishes |

## Get a build

The [`latest` release](../../releases/tag/latest) holds the Windows build as
`super-mario-galaxy-wii-pc-windows.zip` — a single zip when it fits GitHub's 2 GiB asset
limit, otherwise the split volumes `super-mario-galaxy-wii-pc-windows.zip.001` and `.002`
(open `.001` with 7-Zip or WinRAR and extract). Then double-click `Play Super Mario Galaxy.bat`
in the extracted folder (inside it, `play\Play.bat` does the same): the launcher opens, press
**PLAY**. It is built by the Actions workflow on every push. The
[`playtest` release](../../releases/tag/playtest) holds screenshots of the launcher and of
the headless Linux play test.

**Build it yourself from your own disc:**

```sh
# Linux
bash scripts/setup-linux.sh /path/to/your/game.iso   # .iso, .rvz, .wbfs
play/play.sh
```

```powershell
# Windows (needs MSYS2, Python 3, Git)
.\scripts\setup-windows.ps1 -Disc "D:\path\to\your\game.rvz"
play\Play.bat
```

Leave the disc path off / pass `-Fetch` to download the USA disc named in `game.json`
(SHA-1 checked) instead.

## Launcher

`play\Play.bat` (Windows, also `Launch.bat`) opens the launcher window: a big **PLAY**
button (Enter also plays), picture quality, start full screen, sound, and behind the
"More options" link the controllers (Nunchuk by default) and save data (list, back up,
restore, start fresh). `Controls` lists every key and pad button. The choices are saved
in `play/launcher.ini` beside the build; delete that file for the defaults. On Linux,
`play/launch.sh` is the same menu in the terminal.

## Keyboard controls

Keyboard and mouse drive the simulated Wii Remote out of the box on both Windows and Linux,
and any controller SDL3 knows (Xbox, PlayStation, Switch Pro) also works. Super Mario Galaxy
is played with the Wii Remote and Nunchuk: the mouse is the Wii pointer (Star Bits, menus),
the left hand's stick and buttons are the Nunchuk.

| Key / button | Wii Remote / Nunchuk |
| --- | --- |
| Mouse | Pointer (menus, Star Bits) |
| Left click or `E`/`Enter` | A — confirm, jump |
| Right click or `Backspace` | B — shoot Star Bits |
| `W`, `S`, `A`, `D` or arrows | Nunchuk stick — move |
| `Q` | Shake — spin attack |
| `1`, `2` | 1, 2 |
| `=` / `-` | + / − |
| `H` | Home |
| `C`, `Z` | Nunchuk C (centre camera), Z (crouch, ground pound) |
| `F2` / `F3` | Next attachment / MotionPlus |
| `F11` or `Alt+Enter` | Full screen |

## Status

- Runtime pinned to upstream `Zontex/wii-recomp` main at `b4ffa87`.
- CI sources the USA disc (`RMGE01`), builds Linux and Windows in the cloud, runs a headless
  play test and uploads the Windows build to the `latest` release. The play test drives the
  game from power-on through the title, the six-planet file select and a new save file into
  the Star Festival grounds by Peach's Castle (in game, with the HUD), then jumps, walks,
  shoots Star Bits and spins; CI gates on the save file being written and on in-game draw
  activity.
- Saves: the runtime's own layout (`play/saves/`, or `WII_RECOMP_SAVES`); a new console's
  first-start files are made by the runtime itself.

## Legal

No game code or data lives in this repository — only config and scripts. The CI-built
artifacts and release contain the game's data because the build is made from the disc.
Licensed GPL-3.0 (see `LICENSE`). Credits in `CREDITS.md`. Not affiliated with or endorsed
by Nintendo.
