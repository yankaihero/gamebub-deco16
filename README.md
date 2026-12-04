# Data East DECO-16 Core for Game Bub

An FPGA port of the **Data East DECO-16** (`jtcninja`) arcade hardware core for the **Game Bub (rev 4)** handheld console, based on [jtcores by JOTEGO](https://github.com/jotego/jtcores).

## Features
- **Hardware**: Data East DECO-16 (`jtcninja` architecture)
- **Native Video**: 256x240 @ 58 Hz (supports Aspect 1:1 & Fullscreen scaling)
- **CRT Scanlines**: Off / 25% / 50% / 75% (configurable via Core Settings)
- **Audio**: Full FM + ADPCM sound output
- **ROM Support**: `.rom` / `.dec` images up to 32 MB

## Supported Games
- *The Cliffhanger: Edward Randy* (`edrandy`)
- *Caveman Ninja / Joe & Mac* (`cninja`)
- *Crude Buster / Two Crude* (`cbuster`)
- *Vapor Trail / Kuuga* (`vaportra`)
- *Dark Seal / Gate of Doom* (`darkseal`)

## Installation
1. Download the latest release zip from the **Releases** page.
2. Extract the `yank.deco16` folder to `/cores/` on your Game Bub SD card:
   - `SD:/cores/yank.deco16/Deco16Core-gamebub_rev4.bit`
   - `SD:/cores/yank.deco16/core.json`
   - `SD:/cores/yank.deco16/files.json`
   - `SD:/cores/yank.deco16/settings.json`
3. Copy your generated `.rom` files to the SD card and launch **Data East DECO-16** from the Game Bub menu.

## Generating ROM Files (`.rom`)
This core uses standard MiSTer/JOTEGO `.rom` images built from MAME ROM sets via `.mra` files:
1. Download the corresponding `.mra` files from [jotego/jtbin](https://github.com/jotego/jtbin/tree/master/mra).
2. Obtain the matching MAME `.zip` ROM sets (e.g. `edrandy.zip`, `cninja.zip`, `cbuster.zip`, `vaportra.zip`, `darkseal.zip`).
3. Use [mra-tools-c](https://github.com/sebdel/mra-tools-c) (or the MiSTer `mra` utility) to build the `.rom` file:

```bash
mra -z /path/to/mame_roms "The Cliffhanger - Edward Randy.mra"
```

4. Copy the resulting `.rom` file to your Game Bub SD card.

## Building from Source
Requires **Mill**, **Chisel**, and **AMD Vivado** configured for `gamebub_rev4`:

```bash
./mill root.buildCore --coreClass Deco16Core --target gamebub_rev4
```

## Credits & License
- Original FPGA core by **JOTEGO** (`jtcninja` / `jtframe`) and the **MiSTer FPGA** community.
- Game Bub rev 4 port by **yank**.
- Licensed under **GPL-3.0-or-later**.
