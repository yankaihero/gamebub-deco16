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
1. Download `yank.deco16-v1.0.0.zip` from the **Releases** page.
2. Extract the `yank.deco16` folder to `/cores/` on your Game Bub SD card:
   - `SD:/cores/yank.deco16/Deco16Core-gamebub_rev4.bit`
   - `SD:/cores/yank.deco16/core.json`
   - `SD:/cores/yank.deco16/files.json`
   - `SD:/cores/yank.deco16/settings.json`
3. Copy your generated `.rom` files to the SD card and launch **Data East DECO-16** from the Game Bub menu.

## Generating ROM Files (`.rom`)

### Method 1: Windows One-Click Builder (Recommended)
A standalone, dependency-free Windows batch script is provided at [`tools/build_roms.bat`](tools/build_roms.bat) (no external `mra.exe` or Python required):
1. Download `tools/build_roms.bat` into a folder on your Windows PC.
2. Place the `.mra` files (from [jotego/jtbin](https://github.com/jotego/jtbin/tree/master/mra)) and matching MAME `.zip` ROM sets (`edrandy.zip`, `cninja.zip`, `cbuster.zip`, `vaportra.zip`, `darkseal.zip`) into the **same folder**.
3. Double-click `build_roms.bat`. All `.rom` images will be generated automatically in the `output\` subfolder.
4. Copy the generated `.rom` files from `output\` to your Game Bub SD card.

### Method 2: Command-Line (`mra-tools-c`)
Alternatively, build `.rom` files via [mra-tools-c](https://github.com/sebdel/mra-tools-c):
```bash
mra -z /path/to/mame_roms "The Cliffhanger - Edward Randy.mra"
```

## Building from Source
Requires **Mill**, **Chisel**, and **AMD Vivado** configured for `gamebub_rev4`:
```bash
./mill root.buildCore --coreClass Deco16Core --target gamebub_rev4
```

## Credits & License
- Original FPGA core by **Andrea Bogazzi**, **JOTEGO** (`jtcninja` / `jtframe`) and the **MiSTer FPGA** community.
- Game Bub rev 4 port by **yank**.
- Licensed under **GPL-3.0-or-later**.
