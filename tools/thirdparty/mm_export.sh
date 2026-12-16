#!/usr/bin/env bash
# Render Material Maker .ptex files to Godot PBR textures (albedo/normal/orm/height + .tres), no GPU needed.
# Usage: mm_export.sh OUT_DIR SIZE file1.ptex [file2.ptex ...]
# Needs: tools/thirdparty/fetch.sh RodZill4/material-maker (once), xvfb-run. Uses Vulkan llvmpipe (compute shaders).
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd); mm="$here/vendor/RodZill4__material-maker"
G=${GODOT:-/home/claude/godot/Godot_v4.7-stable_linux.x86_64}
mkdir -p "$1"; out=$(readlink -f "$1"); size=$2; shift 2
[ -d "$mm/.godot" ] || timeout 900 "$G" --headless --path "$mm" --import >/dev/null 2>&1 || true
files=(); for f in "$@"; do files+=("$(readlink -f "$f")"); done
mkdir -p "$out"
timeout 900 xvfb-run -a "$G" --rendering-driver vulkan --path "$mm" --export-material \
  -t "Godot/Godot 4 Standard" -o "$out" --size "$size" "${files[@]}" 2>&1 | grep -E "Output dir|ERROR" || true
ls "$out"
