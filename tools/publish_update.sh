#!/usr/bin/env bash
# O'yinning yangi versiyasini avto-yangilanish uchun chiqaradi.
# "updates" shoxchasiga latest.json va ToshkentSimulator.zip ni yozadi (har safar bitta commit).
# Ishlatish: tools/publish_update.sh   (avval build/ToshkentSimulator.exe eksport qilingan bo'lsin)
set -euo pipefail
cd "$(dirname "$0")/.."
VER=$(grep -oP 'const VERSION := "\K[^"]+' scripts/updater.gd)
REPO=$(grep -oP 'const REPO := "\K[^"]+' scripts/updater.gd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
cp build/ToshkentSimulator.exe "$TMP/"
SHA=$(sha256sum build/ToshkentSimulator.exe | cut -d' ' -f1)
(cd "$TMP" && zip -q -9 ToshkentSimulator.zip ToshkentSimulator.exe && rm ToshkentSimulator.exe)
SIZE=$(stat -c %s "$TMP/ToshkentSimulator.zip")
BASE="https://raw.githubusercontent.com/$REPO/updates"
# GitHub 100 MB chegarasi: zip 40 MB lik qismlarga bo'linadi (v0.8.0+ updater qismlarni birlashtiradi).
# Eski updaterlar uchun butun zip ham qo'yiladi, agar u 95 MB dan kichik bo'lsa.
(cd "$TMP" && split -b 40m -d -a 2 ToshkentSimulator.zip part_)
PARTS=$(cd "$TMP" && ls part_* | sed "s#^#\"$BASE/#; s#\$#\"#" | paste -sd, -)
URL=""
if [ "$SIZE" -lt 95000000 ]; then URL="$BASE/ToshkentSimulator.zip"; else rm "$TMP/ToshkentSimulator.zip"; fi
# Yamoq: oldingi chiqarilgan exe ga nisbatan faqat o'zgargan bo'laklar (v0.9.71+ updater).
# Oldingi exe keshda turadi; bo'lmasa yamoq bo'sh bo'lmaydi (hamma bo'lak blobda), to'liq zip baribir bor.
CACHE=${UPDATE_CACHE:-/mnt/project-files/toshkent-simulator/build-cache/published.exe}
PATCH=$(python3 tools/update_patch.py build/ToshkentSimulator.exe "$CACHE" "$TMP" "$BASE")
PATCH=${PATCH#\{}; PATCH=${PATCH%\}}
cat > "$TMP/latest.json" <<J
{"version": "$VER", "url": "$URL", "parts": [$PARTS], "part_size": 41943040, "size": $SIZE, "exe_sha256": "$SHA", "exe_size": $(stat -c %s build/ToshkentSimulator.exe), $PATCH, "date": "$(date -u +%F)"}
J
REMOTE=$(git remote get-url origin)
cd "$TMP"
git init -q -b updates
git add -A
git -c user.name="Toshkent Simulator" -c user.email="noreply@users.noreply.github.com" commit -q -m "update: v$VER"
git push -q -f "$REMOTE" updates
mkdir -p "$(dirname "$CACHE")" && cp "$OLDPWD/build/ToshkentSimulator.exe" "$CACHE.tmp" && mv "$CACHE.tmp" "$CACHE"
echo "Chiqarildi: v$VER ($SIZE bayt)"
