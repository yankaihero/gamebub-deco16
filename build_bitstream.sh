#!/usr/bin/env bash
set -e

echo "=== Game Bub CPS-1 / 1.5 / 2 Core Builder ==="
if ! command -v vivado &> /dev/null; then
    source /tools/Xilinx/2026.1/Vivado/settings64.sh
fi

echo "[3/3] Synthesizing & Building Bitstream for gamebub_rev4..."
./mill root.buildCore --target gamebub_rev4

echo "Done! Copy out/root/buildCore.dest/CpsCore-gamebub_rev4.bit into SD_Card_Root/cores/Arcade.CPS/"
