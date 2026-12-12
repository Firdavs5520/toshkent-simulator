#!/usr/bin/env bash
# O'yinning yangi versiyasini avto-yangilanish uchun chiqaradi.
# "updates" shoxchasiga latest.json va ToshkentSimulator.zip ni yozadi (har safar bitta commit).
# Ishlatish: tools/publish_update.sh   (avval build/ToshkentSimulator.exe eksport qilingan bo'lsin)
set -euo pipefail
cd "$(dirname "$0")/.."
VER=$(grep -oP 'const VERSION := "\K[^"]+' scripts/updater.gd)
REPO=$(grep -oP 'const REPO := "\K[^"]+' scripts/updater.gd)
TMP=$(mktemp -d)
cp build/ToshkentSimulator.exe "$TMP/"
(cd "$TMP" && zip -q -9 ToshkentSimulator.zip ToshkentSimulator.exe && rm ToshkentSimulator.exe)
SIZE=$(stat -c %s "$TMP/ToshkentSimulator.zip")
cat > "$TMP/latest.json" <<J
{"version": "$VER", "url": "https://raw.githubusercontent.com/$REPO/updates/ToshkentSimulator.zip", "size": $SIZE, "date": "$(date -u +%F)"}
J
REMOTE=$(git remote get-url origin)
cd "$TMP"
git init -q -b updates
git add latest.json ToshkentSimulator.zip
git -c user.name="Toshkent Simulator" -c user.email="noreply@users.noreply.github.com" commit -q -m "update: v$VER"
git push -q -f "$REMOTE" updates
echo "Chiqarildi: v$VER ($SIZE bayt)"
