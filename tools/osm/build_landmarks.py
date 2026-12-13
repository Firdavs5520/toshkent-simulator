"""Mashhur binolarning haqiqiy OSM izlari -> assets/city/landmarks.city (JSON).
Ishlatish: python3 -I tools/osm/build_landmarks.py uz.osm.pbf assets/city/landmarks.city
Proyeksiya build_city.py bilan bir xil. Ma'lumot: (c) OpenStreetMap contributors (ODbL)."""
import json, math, sys
import osmium

sys.path.insert(0, __file__.rsplit("/", 1)[0])
LAT0, LON0 = 41.3111, 69.2797
KX = 111320.0 * math.cos(math.radians(LAT0))
KZ = 110540.0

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
            pts = [proj(n.lon, n.lat) for n in ring]
            if len(pts) > 1 and pts[0] == pts[-1]:
                pts = pts[:-1]
            h = a.tags.get("height")
            self.out[k] = {"pts": [[round(x, 2), round(z, 2)] for x, z in pts],
                           "h": float(h) if h and h.replace(".", "").isdigit() else 0.0}


h = H()
h.apply_file(sys.argv[1], locations=True)
missing = [k for k in WANT if k not in h.out]
print("found", sorted(h.out), "missing", missing)
with open(sys.argv[2], "w") as f:
    json.dump({"attribution": "© OpenStreetMap contributors (ODbL)", "landmarks": h.out}, f, ensure_ascii=False)
