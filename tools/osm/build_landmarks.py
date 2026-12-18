"""Mashhur binolarning haqiqiy OSM izlari -> assets/city/landmarks.city (JSON).
Ishlatish: python3 -I tools/osm/build_landmarks.py uz.osm.pbf assets/city/landmarks.city
Proyeksiya build_city.py bilan bir xil. Ma'lumot: (c) OpenStreetMap contributors (ODbL)."""
import json, math, sys
import osmium

sys.path.insert(0, __file__.rsplit("/", 1)[0])
LAT0, LON0 = 41.3111, 69.2797
# WGS84 ellipsoidi bo'yicha 1 gradus = necha metr (avval shar formulasi: N-S 0.47%, E-W 0.15% qisqa edi)
_A, _E2 = 6378137.0, 0.0066943799901413165
_W = math.sqrt(1 - _E2 * math.sin(math.radians(LAT0)) ** 2)
KX = math.pi * _A * math.cos(math.radians(LAT0)) / (180 * _W)
KZ = math.pi * _A * (1 - _E2) / (180 * _W ** 3)

BBOX = (69.17, 41.262, 69.312, 41.356)   # build_city.py bilan bir xil
# OSM da izi yo'q yoki noto'g'ri: qo'lda (tools/bldkit, 2026-12-13). Qayta yig'ishda shular saqlanadi.
# Bular WGS84 o'yin koordinatalarida (2026-12-17 da eski shar proyeksiyasidan x*1.001457, z*1.004704 ga o'tkazilgan).
KEEP_FROM_OLD = ["juma", "sohil", "kokaldosh", "hazrati_imom", "taxtapul", "hovendi", "kaldirgochbiy", "yunusxon", "chorsu", "amir_temur", "barakxon", "muyi_muborak", "tilla_shayx", "kaffol_shoshiy", "islom_markazi", "nest", "muftiyat"]

WANT = {
    "minor": ("Минор", "mosque"),
    "hazrati_imom": ("Hazrati Imom masjidi", "mosque"),
    "kokaldosh": ("Koʻkaldosh madrasasi", None),
    "navoi": ("Navoiy Teatri", None),
    "ezgulik": ("Ezgulik Arkasi", None),
    "hilton": ("Hilton Tashkent City", None),
    "dostlik": ("Xalqlar Do'stligi saroyi", None),
    "bunyodkor": ("Milliy Stadion (Bunyodkor)", None),
}


def proj(lon, lat):
    return (-(lon - LON0) * KX, (lat - LAT0) * KZ)


class H(osmium.SimpleHandler):
    def __init__(self):
        super().__init__()
        self.out = {}

    def area(self, a):
        nm = a.tags.get("name", "")
        for k, (want, bt) in WANT.items():
            if nm != want or (bt and a.tags.get("building") != bt) or k in self.out:
                continue
            ring = max(a.outer_rings(), key=lambda r: len(r))
            n0 = ring[0]
            if not (BBOX[0] <= n0.lon <= BBOX[2] and BBOX[1] <= n0.lat <= BBOX[3]):
                continue   # boshqa shahardagi bir xil nomli bino (Buxorodagi Ko'kaldosh)
            pts = [proj(n.lon, n.lat) for n in ring]
            if len(pts) > 1 and pts[0] == pts[-1]:
                pts = pts[:-1]
            h = a.tags.get("height")
            self.out[k] = {"pts": [[round(x, 2), round(z, 2)] for x, z in pts],
                           "h": float(h) if h and h.replace(".", "").isdigit() else 0.0}


h = H()
h.apply_file(sys.argv[1], locations=True)
try:
    old = json.load(open(sys.argv[2]))["landmarks"]
    for k in KEEP_FROM_OLD:
        if k in old:
            h.out[k] = old[k]
except (OSError, ValueError, KeyError):
    pass
missing = [k for k in WANT if k not in h.out]
print("found", sorted(h.out), "missing", missing)
with open(sys.argv[2], "w") as f:
    json.dump({"attribution": "© OpenStreetMap contributors (ODbL)", "landmarks": h.out}, f, ensure_ascii=False)
