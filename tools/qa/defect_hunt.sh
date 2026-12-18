#!/bin/bash
# Xarita kamchiliklari ovchisi (skill .claude/skills/map-defect-hunter). Faqat bulutda ishlatiladi:
# Firdavsning kompyuterida o'yin ishga tushirilmaydi.
# Foydalanish: bash tools/qa/defect_hunt.sh [nom] [--dharea=x0,z0,x1,z1] [--dhstep=260] [--dhshots=3]
#   nom: hisobot nomi (default shx). Natija: production/qa/defects-<sana>-<nom>.md + rasmlar
#   /mnt/project-files/status/defects/<sana>-<nom>/ ga ham nusxa.
cd "$(dirname "$0")/../.."
G=${G:-$HOME/bin/godot}
NAME=${1:-shx}; shift || true
DAY=$(date -u +%Y-%m-%d_%H%M)
U="$HOME/.local/share/godot/app_userdata/Toshkent Simulator"
mkdir -p "$U"
[ -f "$U/settings.cfg" ] && cp "$U/settings.cfg" /tmp/dh_settings.bak
# ENG YUQORI grafika (Firdavsning qoidasi): ultra, to'liq o'lcham, uzoq ko'rish; detect_ver yozilmasa
# avto-sozlash bulut GPU sini "kuchsiz" deb sifatni 0 ga tushirib yuboradi
VER=$(grep -o 'DETECT_VER := "[^"]*"' scripts/settings.gd | cut -d'"' -f2)
printf '[s]\n\nquality=3\nrender_scale=1.0\nview_distance=1200.0\nfullscreen=false\nfov=60.0\ndetect_ver="%s"\n' "$VER" > "$U/settings.cfg"
rm -f "$U/boot.lock"
rm -rf /tmp/defects
# 1-o'tish: tekshiruvlar (kadr yo'q), 2-o'tish: o'sha natija bo'yicha kadrlar eng yuqori grafikada
timeout ${TO:-3000} xvfb-run -a -s "-screen 0 1600x900x24" "$G" --path . --resolution 1600x900 --rendering-driver opengl3 \
  -- --osm --maponly --defecthunt --dhpass=scan --season=Yoz --weather=Ochiq "$@" > /tmp/defect_hunt.log 2>&1
rc=$?
rm -f "$U/boot.lock"
if [ -f /tmp/defects/defects.json ] && [ -z "$NOSHOTS" ]; then
  timeout ${TO2:-5400} xvfb-run -a -s "-screen 0 1600x900x24" "$G" --path . --resolution 1600x900 --rendering-driver opengl3 \
    -- --osm --maponly --defecthunt --dhpass=shots --season=Yoz --weather=Ochiq "$@" > /tmp/defect_hunt2.log 2>&1
  rc=$?
fi
[ -f /tmp/dh_settings.bak ] && cp /tmp/dh_settings.bak "$U/settings.cfg"
rm -f "$U/boot.lock"
grep -a -h "SCRIPT ERROR\|SHADER ERROR" /tmp/defect_hunt.log /tmp/defect_hunt2.log | sort | uniq -c | head -20 > /tmp/defects/xatolar.txt 2>/dev/null
[ -f /tmp/defects/defects.json ] || { echo "defects.json yo'q (rc=$rc), qarang /tmp/defect_hunt.log"; tail -30 /tmp/defect_hunt.log; exit 1; }
OUTMD="production/qa/defects-$DAY-$NAME.md"
SHARE="/mnt/project-files/status/defects/$DAY-$NAME"
python3 -I "$(pwd)/tools/qa/defect_report.py" /tmp/defects "$OUTMD" "$SHARE"
echo "rc=$rc report=$OUTMD shots=$SHARE"
