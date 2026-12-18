#!/bin/bash
# Har kecha (37): Shayxontohurning qat'iy joylarini bir xil kamera bilan suratga oladi va oldingi kechaga
# solishtiradi (ui_diff.py: o'zgargan piksel ulushi, diff rasm, HISOBOT.md). Kutilmagan o'zgarishni
# (yo'qolgan bino, qora tekstura, uchib ketgan narsa) birlashtirilgan PR lardan keyin darrov ko'rsatadi.
# Foydalanish: bash tools/qa/map_nightly.sh [preview_dir]   (PLACES env bilan joylarni almashtirish mumkin)
cd "$(dirname "$0")/../.."
G=${G:-$HOME/bin/godot}
PREV=${1:-/mnt/project-files/toshkent-simulator/preview}
DAY=$(date -u +%Y-%m-%d)
OUT="$PREV/map-nightly/$DAY"
PLACES=${PLACES:-"chorsu:4097,928;hazratiimom:3216,2932;taxtapul:1850,3000;sebzor:2140,2902;rivier:2128,3150;mahalla:1289,3160"}
U="$HOME/.local/share/godot/app_userdata/Toshkent Simulator"
mkdir -p "$OUT" "$U"
[ -f "$U/settings.cfg" ] && cp "$U/settings.cfg" /tmp/nightly_settings.bak
# bir xil sifat: har kecha bir xil sozlamalar, xavfsiz rejim (boot.lock) yo'q
printf '[s]\n\nquality=2\nfullscreen=false\nview_distance=700.0\n' > "$U/settings.cfg"
rm -f "$U/boot.lock"
rm -rf /tmp/tour
IFS=';' read -ra PL <<< "$PLACES"
for p in "${PL[@]}"; do
  # bitta joy = bitta ishga tushirish (bir nechtasi bir ishda vaqtdan oshib ketardi)
  timeout ${TO:-900} xvfb-run -a -s "-screen 0 1280x720x24" "$G" --path . --resolution 1280x720 --rendering-driver opengl3 \
    -- --osm --maptour --layers=7 --season=Yoz --weather=Ochiq --tourhour=13 --floatcheck --tourplaces="$p" > "/tmp/nightly_${p%%:*}.log" 2>&1
  cp /tmp/tour/*.png /tmp/tour/floatcheck_*.txt "$OUT"/ 2>/dev/null
  rm -rf /tmp/tour
  rm -f "$U/boot.lock"
done
[ -f /tmp/nightly_settings.bak ] && cp /tmp/nightly_settings.bak "$U/settings.cfg"
n=$(ls "$OUT"/*.png 2>/dev/null | wc -l)
[ "$n" -eq 0 ] && { echo "no shots, see /tmp/nightly_*.log"; exit 1; }
LAST=$(ls -d "$PREV"/map-nightly/*/ 2>/dev/null | grep -v "/$DAY/" | sort | tail -1)
python3 -I "$(pwd)/tools/qa/ui_diff.py" "$OUT" "${LAST%/}" "$DAY"
grep -a -h "SCRIPT ERROR\|SHADER ERROR" /tmp/nightly_*.log | sort | uniq -c | head -20 > "$OUT/xatolar.txt"
grep -a -h "^\[floatcheck\]" /tmp/nightly_*.log > "$OUT/havoda.txt"     # 38: havoda/ko'milgan narsalar soni joy bo'yicha
echo "nightly: $OUT ($n shots, errors: $(wc -l < "$OUT/xatolar.txt"))"
