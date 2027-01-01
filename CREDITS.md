# Credits

This port stands on other people's work:

- **[wii-recomp](https://github.com/Zontex/wii-recomp)** by Zontex — the Wii rebuilt as
  native software: static PowerPC-to-C recompiler + native runtime. Pinned at main
  `b4ffa87a4efb188340b9a4d87008ef670b576adc` (2026-12-14). GPL-3.0-or-later.
- **[wii-recomp `windows-port` fork](https://github.com/SirWinstonChurchillTheFirst/wii-recomp)**
  by SirWinstonChurchillTheFirst — where the Windows port and the >2 GB `.wrd` fix
  (`-D_FILE_OFFSET_BITS=64`) were first worked out; `scripts/patch-runtime.py` still adds
  that flag on older pins (a no-op on main, which has it). GPL-3.0-or-later.
- **[Dolphin](https://dolphin-emu.org/)** — hardware behaviour reference for the runtime.
- **[nod](https://github.com/encounter/nod)** — reads the disc image (`nodtool`).
- **[stb_image](https://github.com/nothings/stb)** by Sean Barrett — PNG decoding in the HD
  texture loader (`runtime-extra/stb_image.h`). Public domain / MIT.
- **[WiiBrew](https://wiibrew.org)**, YAGCD, Hector Martin and others — console docs.

Super Mario Galaxy is a trademark of Nintendo. This project is not affiliated with or
endorsed by Nintendo.

## Launcher art

- Super Mario Galaxy logo, key art, North American cover, Rosalina, Luma and Mario
  artwork, and the Wii Remote and Nunchuk pictures: Nintendo's official game and console
  artwork, shown in the launcher to identify the game and its controllers (via the Super
  Mario Wiki gallery).
- Xbox and PlayStation controller pictures: official controller renders from PNGimg
  (https://pngimg.com, CC BY-NC 4.0); Switch Pro Controller: Nintendo's official picture
  (via the Super Mario Wiki), shown beside the controller settings.
