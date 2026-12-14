#!/bin/bash
# Har versiyada barcha UI ekranlarini haqiqiy xaritada suratga oladi va oldingi versiya bilan solishtiradi
# (shisha maslahati 80). Natija: <preview>/v<VER>/auto/ui_*.png + diff/ (o'zgargan ekranlar) + HISOBOT.md
# Foydalanish: bash tools/qa/ui_capture.sh [preview_dir]
set -e
cd "$(dirname "$0")/../.."
G=${G:-/home/claude/godot/Godot_v4.7-stable_linux.x86_64}
PREV=${1:-/mnt/project-files/toshkent-simulator/preview}
VER=$(grep -o 'VERSION := "[0-9.]*"' scripts/updater.gd | grep -o '[0-9.]*')
OUT="$PREV/v$VER/auto"
mkdir -p "$OUT"
rm -f /tmp/ui_*.png
PREVIEW=1 timeout ${TO:-900} xvfb-run -a -s "-screen 0 1920x1080x24" "$G" --path . --resolution 1920x1080 \
  --rendering-driver opengl3 --rendering-method gl_compatibility -- --uishots --osm > /tmp/ui_capture.log 2>&1 || true
cp /tmp/ui_*.png "$OUT"/ 2>/dev/null || { echo "no shots, see /tmp/ui_capture.log"; exit 1; }
# eng yaqin oldingi versiyaning auto papkasi
LAST=$(ls -d "$PREV"/v*/auto 2>/dev/null | grep -v "/v$VER/" | sort -V | tail -1)
python3 -I "$(pwd)/tools/qa/ui_diff.py" "$OUT" "${LAST:-}" "$VER"
echo "UI capture: $OUT"
