#!/usr/bin/env python3
"""OpenStreetMap -> Toshkent Simulator shahar ma'lumoti.

Data (c) OpenStreetMap contributors, ODbL 1.0 (https://www.openstreetmap.org/copyright).

Ishlatish:
    python3 -I tools/osm/build_city.py uzbekistan-latest.osm.pbf assets/city/tashkent.city

Chiqish fayli (gzip):  [u32 json_len][json][float32 / int32 bloklar]
  json: meta, tiles, roads, junctions, areas, lines, pois, stations
  float32 "pts": barcha nuqtalar (x, z) ketma-ket. Har yozuvda [boshi, soni].
Koordinata: metr, o'yindagidek: shimol = +Z, sharq = -X. Origin = Amir Temur xiyoboni.
Yer tekis (Toshkent deyarli tekis), balandlik yo'q.
"""
import os, sys, math, json, gzip, struct, zlib
from collections import defaultdict

import osmium
from shapely.geometry import Polygon, LineString, Point, MultiPolygon
from shapely.validation import make_valid
from shapely import ops as sops

# ---------------------------------------------------------------- sozlamalar
LAT0, LON0 = 41.31110, 69.27970           # Amir Temur xiyoboni
# Chilonzor (janubi-g'arb) dan TV minorasi (shimol) gacha, Chorsu va markaz bilan
BBOX = (69.170, 41.262, 69.312, 41.356)    # lon_min, lat_min, lon_max, lat_max
TILE = 256.0
# WGS84 ellipsoidi bo'yicha 1 gradus = necha metr (avval shar formulasi: N-S 0.47%, E-W 0.15% qisqa edi)
_A, _E2 = 6378137.0, 0.0066943799901413165
_W = math.sqrt(1 - _E2 * math.sin(math.radians(LAT0)) ** 2)
KX = math.pi * _A * math.cos(math.radians(LAT0)) / (180 * _W)
KZ = math.pi * _A * (1 - _E2) / (180 * _W ** 3)

ROAD_CLASSES = {
    # sinf: (bir yo'nalishdagi qatorlar (standart), qator eni, trotuar eni, tezlik km/h, daraja)
    "motorway":      (3, 3.6, 0.0, 90, 6),
    "trunk":         (3, 3.5, 4.5, 70, 5),
    "primary":       (3, 3.5, 4.0, 60, 4),
    "secondary":     (2, 3.4, 3.5, 60, 3),
    "tertiary":      (1, 3.4, 3.0, 50, 2),
    "unclassified":  (1, 3.2, 2.0, 40, 1),
    "residential":   (1, 3.1, 2.0, 40, 1),
    "living_street": (1, 3.0, 1.5, 20, 0),
    "service":       (1, 3.0, 0.0, 20, 0),
}
LINK_OF = {"motorway_link": "motorway", "trunk_link": "trunk", "primary_link": "primary",
           "secondary_link": "secondary", "tertiary_link": "tertiary"}
FOOT = {"pedestrian", "footway", "path", "steps", "cycleway"}

BUILDING_KINDS = ["panel", "mahalla", "low", "commercial", "public", "religious", "industrial", "tower"]


def proj(lon, lat):
    return (-(lon - LON0) * KX, (lat - LAT0) * KZ)


def in_bbox(lon, lat, pad=0.0):
    return BBOX[0] - pad <= lon <= BBOX[2] + pad and BBOX[1] - pad <= lat <= BBOX[3] + pad


def hval(s):
    """'12', '12 m', '12.5' -> float; aks holda None."""
    if not s:
        return None
    try:
        return float(s.replace("m", "").replace(",", ".").strip().split(";")[0])
    except ValueError:
        return None


def ival(s):
    v = hval(s)
    return None if v is None else int(round(v))


def nm(tags):
    return tags.get("name:uz") or tags.get("name") or tags.get("name:ru") or ""


def stable_rand(i, salt=0):
    """Way id dan barqaror tasodifiy son [0,1)."""
    return (zlib.crc32(struct.pack("<qq", int(i), salt)) & 0xFFFFFF) / float(0x1000000)


# ---------------------------------------------------------------- o'qish
class H(osmium.SimpleHandler):
    def __init__(self):
        super().__init__()
        self.roads, self.buildings, self.areas, self.lines = [], [], [], []
        self.signals, self.pois, self.stations, self.trees = [], [], [], []
        self.crossings = []
        self.rsigns = []
        self.stop_nodes = {}     # node id -> (p, name): bekat / platforma nuqtalari (avtobus yo'nalishlari uchun)
        self.way_pts = {}        # yo'l way id -> nuqtalar (yo'nalish relation larini yig'ish uchun)
        self.routes = []         # OSM route=bus/trolleybus relation lari

    def relation(self, r):
        t = r.tags
        if t.get("type") != "route" or t.get("route") not in ("bus", "trolleybus", "minibus", "share_taxi"):
            return
        ways = [m.ref for m in r.members if m.type == "w" and m.role in ("", "forward", "backward")]
        stops = [m.ref for m in r.members if m.type == "n" and m.role.startswith(("stop", "platform"))]
        self.routes.append({"id": r.id, "ref": t.get("ref", ""), "name": nm(t), "from": t.get("from", ""),
                            "to": t.get("to", ""), "kind": t.get("route"), "ways": ways, "stops": stops})

    def node(self, n):
        if not n.location.valid() or not in_bbox(n.location.lon, n.location.lat):
            return
        t = n.tags
        p = proj(n.location.lon, n.location.lat)
        hw = t.get("highway")
        if hw == "traffic_signals" or t.get("crossing") == "traffic_signals":
            self.signals.append(p)
        if hw == "crossing" or (t.get("crossing") and t.get("footway") != "crossing"):
            ct = t.get("crossing", "")
            mk = t.get("crossing:markings", "")
            k = 2 if ct == "traffic_signals" else 0 if (ct in ("unmarked", "no") or mk == "no") else 1
            self.crossings.append((p, k))
        # yo'l belgilari va to'siqlar: 1 asosiy yo'lga yo'l ber, 2 STOP, 3 sun'iy notekislik, 4 kamera
        rk = (1 if hw == "give_way" else 2 if hw == "stop" else
              3 if t.get("traffic_calming") in ("bump", "hump", "table", "cushion") else
              4 if t.get("man_made") == "surveillance" or hw == "speed_camera" else 0)
        if rk:
            self.rsigns.append((p, rk))
        if t.get("natural") == "tree":
            self.trees.append(p)
        if t.get("railway") == "station" and t.get("station") == "subway" or t.get("subway") == "yes" and t.get("public_transport") == "station":
            self.stations.append({"name": nm(t), "kind": "metro", "p": p})
        elif t.get("railway") == "tram_stop":
            self.stations.append({"name": nm(t), "kind": "tram", "p": p})
        elif hw == "bus_stop":
            self.stations.append({"name": nm(t), "kind": "bus", "p": p})
        if hw == "bus_stop" or t.get("public_transport") in ("stop_position", "platform"):
            self.stop_nodes[n.id] = (p, nm(t))
        elif t.get("railway") == "subway_entrance":
            self.stations.append({"name": nm(t), "kind": "metro_entrance", "p": p})
        name = nm(t)
        if name:
            kind = (t.get("tourism") or t.get("historic") or t.get("amenity") or t.get("shop")
                    or t.get("leisure") or t.get("place") or t.get("man_made") or "")
            if kind:
                self.pois.append({"name": name, "kind": kind, "p": p})

    def _coords(self, w):
        out = []
        try:
            for nd in w.nodes:
                out.append((nd.ref, nd.lon, nd.lat))
        except osmium.InvalidLocationError:
            return None
        return out

    def way(self, w):
        t = w.tags
        hw = t.get("highway")
        rw = t.get("railway")
        ww = t.get("waterway")
        bar = t.get("barrier")
        if not (hw or rw or ww or bar or t.get("building") or t.get("landuse") or t.get("leisure")
                or t.get("natural") or t.get("amenity") or t.get("place") == "square"):
            return
        c = self._coords(w)
        if not c or len(c) < 2:
            return
        if not any(in_bbox(lon, lat, 0.002) for _, lon, lat in c):
            return
        pts = [proj(lon, lat) for _, lon, lat in c]
        refs = [r for r, _, _ in c]
        closed = refs[0] == refs[-1] and len(refs) >= 4
        if hw and (hw in ROAD_CLASSES or hw in LINK_OF) and t.get("area") != "yes":
            self.way_pts[w.id] = pts
            if t.get("access") in ("private", "no") and hw == "service":
                # yopiq hovli/ichki yo'l: grafda emas (mashina/GPS kirmaydi), lekin asfalti ko'rinadi
                self.lines.append({"kind": "priv", "pts": pts, "w": 3.0, "name": nm(t)})
                return
            self.roads.append({"id": w.id, "hw": hw, "tags": dict(t), "refs": refs, "pts": pts})
            return
        if hw in FOOT and not closed:
            self.lines.append({"kind": "foot", "pts": pts, "w": 2.5 if hw != "steps" else 2.0, "name": nm(t)})
            return
        if rw in ("tram", "rail", "light_rail") and t.get("tunnel") != "yes":
            self.lines.append({"kind": rw, "pts": pts, "w": 3.0, "name": nm(t)})
            return
        if rw == "subway":
            self.lines.append({"kind": "subway", "pts": pts, "w": 0.0, "name": nm(t)})
            return
        if ww in ("river", "canal", "stream", "ditch", "drain") and t.get("tunnel") not in ("culvert", "yes"):
            width = hval(t.get("width")) or {"river": 22.0, "canal": 14.0, "stream": 4.0}.get(ww, 1.2)
            name = nm(t)
            if any(k in name for k in ("Anhor", "Анхор", "Ankhor", "Bo'zsuv", "Bozsuv", "Бозсу", "Salor", "Салар")):
                width = max(width, 16.0)
            self.lines.append({"kind": "water", "pts": pts, "w": width, "name": name})
            return
        if bar in ("wall", "fence", "retaining_wall", "city_wall") and not t.get("building"):
            kind = "fence" if bar == "fence" else "wall"
            ht = hval(t.get("height")) or (1.6 if kind == "fence" else 2.3)
            self.lines.append({"kind": kind, "pts": pts, "w": min(max(ht, 0.8), 4.0), "name": ""})
            return
        if not closed:
            return
        b = t.get("building")
        if b and b not in ("no", "roof", "construction"):
            self.buildings.append({"id": w.id, "tags": dict(t), "pts": pts})
            return
        kind = None
        lu, le, na, am = t.get("landuse"), t.get("leisure"), t.get("natural"), t.get("amenity")
        sub = ""
        if le in ("park", "garden") or lu in ("grass", "greenery", "recreation_ground", "village_green", "forest", "meadow") or na in ("wood", "scrub", "grassland"):
            kind = "park"
            # yer turi: o'rilgan maysa (yo'l bo'yi, skver) yoki yovvoyi o't/butazor
            sub = "lawn" if lu in ("grass", "greenery", "village_green") else ("wild" if (na in ("wood", "scrub", "grassland") or lu in ("forest", "meadow")) else "")
        elif lu in ("construction", "brownfield"):
            kind = "site"
        elif lu == "cemetery" or am == "grave_yard":
            kind = "cemetery"
        elif na == "water" or lu in ("reservoir", "basin") or le == "swimming_pool":
            kind = "water"
        elif le in ("pitch", "stadium", "track", "playground"):
            kind = "sport"
        elif t.get("place") == "square" or (hw == "pedestrian") or am == "parking":
            kind = "plaza" if am != "parking" else "parking"
        elif lu in ("industrial", "railway", "garages"):
            kind = "industrial"
        elif lu == "residential":
            kind = "residential"
        elif am in ("school", "university", "college", "kindergarten", "hospital"):
            kind = "campus"
        if kind:
            self.areas.append({"kind": kind, "pts": pts, "name": nm(t), "s": sub})


# ---------------------------------------------------------------- yo'llar
def lanes_of(r):
    """(oldinga, orqaga) qatorlar soni, qator eni, trotuar, tezlik, daraja, bir tomonlama."""
    hw = r["hw"]
    t = r["tags"]
    link = hw in LINK_OF
    cls = LINK_OF.get(hw, hw)
    base, lw, sw, spd, rank = ROAD_CLASSES[cls]
    oneway = t.get("oneway") in ("yes", "1", "-1") or t.get("junction") in ("roundabout", "circular") or hw == "motorway"
    rev = t.get("oneway") == "-1"
    total = ival(t.get("lanes"))
    fw, bw = ival(t.get("lanes:forward")), ival(t.get("lanes:backward"))
    if oneway:
        f = fw or total or (1 if link else base)
        if t.get("junction") in ("roundabout", "circular") and not total:
            f = max(2, min(base, 3))
        b = 0
    else:
        if fw and bw:
            f, b = fw, bw
        elif total:
            f = max(1, total // 2 + (total % 2))
            b = max(1, total - f)
        else:
            f = b = 1 if link else base
    if rev:
        f, b = b, f
        if f == 0:
            f, b = b, 0
    sidewalk = t.get("sidewalk", "")
    if sidewalk in ("no", "none") or hw in ("motorway", "service") or link:
        sw = 0.0
    if hw == "service" and t.get("service") in ("parking_aisle", "driveway"):
        lw = 2.8
    spd = ival(t.get("maxspeed")) or spd
    return f, b, lw, sw, spd, rank, oneway, rev


def median_of(r, f, b):
    if f == 0 or b == 0:
        return 0.0
    cls = LINK_OF.get(r["hw"], r["hw"])
    if cls in ("trunk", "primary") and f + b >= 6:
        return 4.0       # keng ko'chalarda o'rtada daraxtli bo'lak
    if cls in ("trunk", "primary", "secondary") and f + b >= 4:
        return 1.2       # beton bordyur
    return 0.0


def lots_to_asphalt(h):
    """Parkovka ichidagi yo'laklar (parking_aisle yoki o'rtasi amenity=parking ichidagi service yo'l) ko'cha emas:
    bordyur, trotuar, chorraha "dog'i"siz, maydon bilan bir xil keng asfalt bo'lib chiziladi (Sohil oldi)."""
    from shapely.geometry import Polygon, LineString
    from shapely.strtree import STRtree
    lots = []
    for a in h.areas:
        if a["kind"] == "parking" and len(a["pts"]) >= 3:
            pg = Polygon(a["pts"])
            if pg.is_valid and pg.area > 30.0:
                lots.append(pg.buffer(1.0))
    tree = STRtree(lots) if lots else None
    # ko'chaga ulangan yo'lak (kirish/chiqish) grafda qoladi: mashina parkovkaga kira olsin
    street = set()
    for r in h.roads:
        if r["hw"] != "service":
            street.update(r["refs"])
    keep, moved = [], 0
    for r in h.roads:
        t = r["tags"]
        inside = False
        if r["hw"] == "service" and t.get("service") in (None, "parking_aisle") and tree is not None:
            ln = LineString(r["pts"])
            if ln.length > 0.5:
                mid = ln.interpolate(0.5, normalized=True)
                inside = any(lots[i].contains(mid) for i in tree.query(mid))
        if r["hw"] == "service" and (t.get("service") == "parking_aisle" or inside) and not (set(r["refs"]) & street):
            h.lines.append({"kind": "priv", "pts": r["pts"], "w": 6.0, "name": ""})
            moved += 1
        else:
            keep.append(r)
    h.roads = keep
    print(f"parkovka yo'laklari asfaltga: {moved}", file=sys.stderr)


def build_roads(h):
    # tugun -> nechta yo'lda ishlatiladi
    use = defaultdict(int)
    for r in h.roads:
        for i, ref in enumerate(r["refs"]):
            use[ref] += 2 if i in (0, len(r["refs"]) - 1) else 1
    pos = {}
    for r in h.roads:
        for ref, p in zip(r["refs"], r["pts"]):
            pos[ref] = p
    junction_ids = {ref for ref, k in use.items() if k >= 3}
    # yo'llarni chorrahalarda bo'lish -> qirralar
    edges = []
    for r in h.roads:
        f, b, lw, sw, spd, rank, oneway, rev = lanes_of(r)
        med = median_of(r, f, b)
        t = r["tags"]
        refs, pts = r["refs"], r["pts"]
        if rev:
            refs, pts = refs[::-1], pts[::-1]
        cut = [0] + [i for i in range(1, len(refs) - 1) if refs[i] in junction_ids] + [len(refs) - 1]
        for a, z in zip(cut, cut[1:]):
            seg = pts[a:z + 1]
            ls = LineString(seg)
            if ls.length < 0.5:
                continue
            ls = ls.simplify(0.4)
            edges.append({
                "a": refs[a], "b": refs[z], "pts": list(ls.coords), "len": ls.length,
                "f": f, "bk": b, "lw": lw, "sw": sw, "med": med, "spd": spd, "rank": rank,
                "hw": r["hw"], "name": nm(t), "ring": t.get("junction") in ("roundabout", "circular"),
                "bridge": t.get("bridge") not in (None, "no"), "tunnel": t.get("tunnel") not in (None, "no"),
                "sf": t.get("surface", ""), "sm": t.get("smoothness", ""),
                "lt": bool(t.get("lanes") or t.get("lanes:forward") or t.get("width")),
            })
    # tugun ma'lumotlari
    deg = defaultdict(list)
    for i, e in enumerate(edges):
        deg[e["a"]].append(i)
        deg[e["b"]].append(i)
    sig_pts = h.signals
    from shapely.strtree import STRtree
    sig_tree = STRtree([Point(p) for p in sig_pts]) if sig_pts else None

    nodes = {}
    for ref, lst in deg.items():
        p = pos[ref]
        width = max(edge_half_width(edges[i]) for i in lst)
        maxrank = sorted((edges[i]["rank"] for i in lst), reverse=True)
        signal = False
        if sig_tree is not None and len(lst) >= 3:
            near = sig_tree.query(Point(p).buffer(width + 18.0))
            signal = len(near) > 0
        # OSM da belgilanmagan bo'lsa ham: ikki katta ko'cha kesishsa svetofor. Shayxontohurda OSM svetoforlari
        # to'liq (296 ta), u yerda faqat haqiqiylari: qoida 179 ta soxta chorraha qo'shardi (har 60 m da).
        if not signal and not in_shx(p) and len(lst) >= 3 and len(maxrank) >= 2 and maxrank[1] >= 4 and not any(edges[i]["ring"] for i in lst):
            signal = True
        nodes[ref] = {"p": p, "edges": lst, "signal": signal, "ring": any(edges[i]["ring"] for i in lst)}
    # svetoforlar bir-biriga juda yaqin bo'lsa (ikki qatnov qismli ko'chalar) bitta guruhga
    return edges, nodes


def edge_half_width(e):
    return (e["f"] + e["bk"]) * e["lw"] / 2.0 + e["med"] / 2.0 + e["sw"]


def junction_setbacks(edges, nodes):
    """Har qirraning boshi/oxirini chorrahadan qancha kesish (m) va chorraha ko'pburchagi."""
    juncs = []
    for ref, n in nodes.items():
        lst = n["edges"]
        if len(lst) < 3 or n["ring"]:
            for i in lst:
                edges[i].setdefault("cut", {})[ref] = 0.0
            continue
        hw = max(edge_half_width(edges[i]) - edges[i]["sw"] for i in lst)
        sb = min(hw + 2.0, 26.0)
        poly_parts = []
        for i in lst:
            e = edges[i]
            cut = min(sb, e["len"] * 0.45)
            e.setdefault("cut", {})[ref] = cut
            ls = LineString(e["pts"])
            pt_at = ls.interpolate(cut if e["a"] == ref else ls.length - cut)
            half = edge_half_width(e) - e["sw"]
            poly_parts.append(LineString([n["p"], (pt_at.x, pt_at.y)]).buffer(half + 0.3, cap_style="flat"))
        poly = sops.unary_union(poly_parts).buffer(1.5).buffer(-1.5)
        if poly.geom_type == "MultiPolygon":
            poly = max(poly.geoms, key=lambda g: g.area)
        poly = poly.simplify(0.3)
        juncs.append({"ref": ref, "p": n["p"], "poly": list(poly.exterior.coords)[:-1],
                      "signal": n["signal"], "edges": lst, "r": sb})
    return juncs


# ---------------------------------------------------------------- binolar
def classify_building(b, poly):
    t = b["tags"]
    bt = t.get("building")
    area = poly.area
    mrr = poly.minimum_rotated_rectangle
    xs = list(mrr.exterior.coords)
    s1 = math.dist(xs[0], xs[1]); s2 = math.dist(xs[1], xs[2])
    L, W = max(s1, s2), max(0.1, min(s1, s2))
    r = stable_rand(b["id"])
    levels = hval(t.get("building:levels"))
    height = hval(t.get("height"))
    am = t.get("amenity", "")
    if bt in ("mosque", "church", "cathedral", "temple", "synagogue") or am == "place_of_worship" or t.get("historic") in ("madrasa",):
        kind = "religious"
    elif bt in ("industrial", "warehouse", "garage", "garages", "hangar", "service", "shed", "factory"):
        kind = "industrial"
    elif bt in ("commercial", "office", "retail", "hotel", "supermarket", "mall") or t.get("shop"):
        kind = "commercial"
    elif bt in ("school", "university", "college", "hospital", "kindergarten", "public", "government", "civic", "train_station") or am in ("school", "hospital", "university", "college", "townhall"):
        kind = "public"
    elif bt in ("apartments", "residential", "dormitory") or (bt == "yes" and L > 40 and 9 < W < 16):
        kind = "panel"
    elif bt in ("house", "detached", "semidetached_house", "terrace", "bungalow") or (bt == "yes" and area < 260):
        kind = "mahalla"
    else:
        kind = "low"
    # Toshkentda 5+ qavatli "building=yes" binolarning aksariyati turar-joy (panel/g'isht ko'p qavatli uylar)
    if kind == "low" and bt in ("yes", None) and levels is not None and levels >= 5 and W >= 9:
        kind = "panel"
    if levels is None and height is None:
        if kind == "panel":
            # Chilonzor: 4-5 qavatli "xrushchyovka", 9 qavatli, kam hollarda 12-16
            levels = 4 if r < 0.3 else 5 if r < 0.55 else 9 if r < 0.92 else (12 if r < 0.97 else 16)
            if L < 30:
                levels = min(levels, 5)
        elif kind == "mahalla":
            levels = 1 if r < 0.7 else 2
        elif kind == "commercial":
            levels = 2 if area < 400 else (3 + int(r * 6))
        elif kind == "public":
            levels = 3 if r < 0.6 else 4
        elif kind == "industrial":
            levels = 1
        elif kind == "religious":
            levels = 2
        else:
            levels = 1 if area < 120 else 2 if area < 500 else 3 + int(r * 3)
    if height is None:
        fh = 2.8 if kind in ("panel", "mahalla") else 3.4 if kind in ("commercial", "public") else 4.5 if kind == "industrial" else 3.2
        height = levels * fh + (0.6 if kind != "mahalla" else 0.0)
    if levels is None:
        levels = max(1, int(height / 3.0))
    if height > 60:
        kind = "tower"
    roof = t.get("roof:shape") or ("gabled" if kind == "mahalla" else "dome" if kind == "religious" and area < 900 else "flat")
    return kind, float(height), int(levels), roof


def build_buildings(h, src=None):
    out = []
    for b in (h.buildings if src is None else src):
        try:
            poly = Polygon(b["pts"])
        except Exception:
            continue
        if not poly.is_valid:
            poly = make_valid(poly)
            if poly.geom_type == "MultiPolygon":
                poly = max(poly.geoms, key=lambda g: g.area)
            if poly.geom_type != "Polygon":
                continue
        if poly.area < 12:
            continue
        poly = poly.simplify(0.35, preserve_topology=True)
        if poly.is_empty or poly.geom_type != "Polygon":
            continue
        from shapely.geometry.polygon import orient
        poly = orient(poly, 1.0)          # CCW (X sharq, Z janub tekisligida)
        kind, height, levels, roof = classify_building(b, poly)
        c = poly.centroid
        mrr = list(poly.minimum_rotated_rectangle.exterior.coords)
        e1 = (mrr[1][0] - mrr[0][0], mrr[1][1] - mrr[0][1])
        e2 = (mrr[2][0] - mrr[1][0], mrr[2][1] - mrr[1][1])
        l1, l2 = math.hypot(*e1), math.hypot(*e2)
        ax = e1 if l1 >= l2 else e2
        obb = [round((mrr[0][0] + mrr[2][0]) / 2, 2), round((mrr[0][1] + mrr[2][1]) / 2, 2),
               round(math.atan2(ax[1], ax[0]), 4), round(max(l1, l2), 2), round(min(l1, l2), 2)]
        out.append({"obb": obb, "pts": list(poly.exterior.coords)[:-1], "kind": kind, "h": round(height, 1),
                    "lv": levels, "roof": roof, "c": (c.x, c.y), "name": nm(b["tags"]),
                    "seed": int(stable_rand(b["id"], 7) * 65535)})
    return out


# Shayxontohur tumani (o'yin koordinatalari): bu yerda to'qilgan uylar o'rniga faqat haqiqiy konturlar
SHX = (900.0, 500.0, 4700.0, 3700.0)
ML_FILE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "data", "overture_ml_shx.json.gz")


def in_shx(p):
    return SHX[0] <= p[0] <= SHX[2] and SHX[1] <= p[1] <= SHX[3]


def ml_buildings(blds):
    """Overture Maps (Microsoft ML Buildings, ODbL): OSM'da chizilmagan haqiqiy binolar konturi (havo
    suratidan mashina o'rganishda olingan). Faqat Shayxontohur ichida, OSM binosi bilan ustma-ust tushmaganlari."""
    if not os.path.exists(ML_FILE):
        print("ML konturlar fayli yo'q:", ML_FILE, file=sys.stderr)
        return []
    from shapely.strtree import STRtree
    data = json.load(gzip.open(ML_FILE, "rt"))
    osm = [Polygon(b["pts"]) for b in blds if in_shx(b["c"])]
    tree = STRtree(osm)
    src = []
    for i, f in enumerate(data["f"]):
        pts = [proj(lon, lat) for lon, lat in f["c"]][:-1]
        if len(pts) < 3:
            continue
        pg = Polygon(pts)
        if not pg.is_valid or pg.area < 12 or not in_shx((pg.centroid.x, pg.centroid.y)):
            continue
        ov = 0.0
        for j in tree.query(pg):
            ov += pg.intersection(osm[j]).area
        if ov > 0.15 * pg.area:
            continue
        tags = {"building": "yes"}
        if f.get("fl"):
            tags["building:levels"] = str(f["fl"])
        if f.get("h"):
            tags["height"] = str(f["h"])
        src.append({"id": 9_000_000_000 + i, "pts": pts, "tags": tags})
    out = build_buildings(None, src)
    for b in out:
        b["ml"] = 1
    print(f"ML binolar (Overture/Microsoft): {len(out)} qo'shildi", file=sys.stderr)
    return out



def fit_corridors(edges, blds):
    """Shayxontohurda OSM da qator soni yozilmagan ko'chalar sinf bo'yicha standart enda chiqardi va haqiqiy
    binolar orasiga sig'masdi (clean_buildings ularni o'chirib yuborardi). Har qirra bo'ylab 10 m da chap va
    o'ng tomondagi eng yaqin haqiqiy binogacha masofa o'lchanadi (25-foiz qiymati: bitta chiqib turgan uy butun
    ko'chani toraytirmaydi); yo'l + trotuar sig'masa avval trotuar 1 m gacha, keyin qator eni 2.75 m gacha, keyin
    qatorlar soni (bir tomonga kamida 1), oxirida trotuar 0 gacha kamayadi."""
    from shapely.strtree import STRtree
    import statistics
    # faqat OSM binolari: ML konturlari (Overture/Microsoft) ba'zan yo'l chetidagi soyabon/mashinani ham bino deb oladi
    real = [Polygon(b["pts"]) for b in blds if b.get("gen") is None and not b.get("ml") and in_shx(b["c"])]
    real = [p for p in real if p.is_valid and p.area > 12.0]
    bt = STRtree(real)
    changed = 0
    for e in edges:
        if e["lt"] or not in_shx(e["pts"][0]):
            continue
        # hovli/xizmat yo'li (rank 0): OSM chizig'i panel uy devoridan 2 m da o'tadi, 6 m asfalt fasadga kirardi
        # (defekt bino_yolda): qisqa bo'laklar ham, zichroq qadam bilan
        yard = e["rank"] < 1
        ln = LineString(e["pts"])
        if ln.length < (6.0 if yard else 30.0):
            continue
        stp = 3.0 if yard else 10.0
        sides = ([], [])
        for k in range(1, max(2, int(ln.length // stp))):
            d = min(k * stp, ln.length - 1.0)
            p0, p1 = ln.interpolate(d - 1.0), ln.interpolate(d + 1.0)
            tx, tz = p1.x - p0.x, p1.y - p0.y
            q = ln.interpolate(d)
            best = [40.0, 40.0]
            for j in bt.query(q.buffer(40.0)):
                pg = real[j]
                c = pg.centroid
                side = 0 if tx * (c.y - q.y) - tz * (c.x - q.x) > 0 else 1
                best[side] = min(best[side], pg.distance(q))
            sides[0].append(best[0]); sides[1].append(best[1])
        if not sides[0]:
            continue
        # yarim koridor: ikki tomon medianasining kichigi (bitta tomonda bino yo'q bo'lsa 40 m)
        q25 = lambda v: sorted(v)[len(v) // 4]
        avail = min(q25(sides[0]), q25(sides[1])) - 0.3
        if yard:
            avail = min(min(sides[0]), min(sides[1])) - 0.5    # devordan kamida 0.5 m
        if avail >= 39.0:
            continue
        f, bk, lw, sw, med = e["f"], e["bk"], e["lw"], e["sw"], e["med"]
        need = lambda: (f + bk) * lw / 2.0 + med / 2.0 + sw
        orig = (f, bk, lw, sw)
        # katta ko'chalar (secondary+) qatnovi saqlanadi: kamida 3.0 m qator va bir tomonga 2 qator
        big = e["rank"] >= 3
        lw_min = 3.0 if big else (1.75 if yard else 2.75)
        n_min = min(2, max(f, bk)) if big else (max(f, bk) if yard else 1)   # hovli yo'li ikki tomonlama qoladi
        while need() > avail:
            if sw > 1.0:
                sw = max(1.0, sw - 0.5)
            elif lw > lw_min:
                lw = max(lw_min, lw - 0.05)
            elif max(f, bk) > n_min:
                if f >= bk:
                    f -= 1
                else:
                    bk -= 1
            elif sw > 0.0 and not big:
                sw = 0.0     # eski mahalla: uy devori to'g'ri yo'l chetida
            else:
                break
        if (f, bk, lw, sw) != orig:
            e["f"], e["bk"], e["lw"], e["sw"] = f, bk, round(lw, 2), sw
            changed += 1
            print(f"  koridor {e['name'] or e['hw']} @{ln.interpolate(0.5, normalized=True).x:.0f},{ln.interpolate(0.5, normalized=True).y:.0f}"
                  f" {orig} -> {(f, bk, round(lw, 2), sw)} bo'sh {avail:.1f} m", file=sys.stderr)
    print(f"koridor: SHX da {changed} ko'cha binolar orasiga sig'diriladi", file=sys.stderr)

def clean_buildings(h, edges, blds):
    """Yo'l ustidagi va bir-birining ustidagi binolarni olib tashlaydi (xarita aylanishi topgan nuqsonlar).
    Qatnov qismi = bo'laklar + o'rta ajratgich (trotuarsiz). Bino maydonining 25% (yoki 30 m2) dan ko'pi
    qatnov qismida bo'lsa olib tashlanadi; boshqa binoning 60% idan ko'pi ustiga tushgani ham."""
    from shapely.strtree import STRtree
    roads = []
    for e in edges:
        if e["rank"] < 1:
            continue
        hw = (e["f"] + e["bk"]) * e["lw"] / 2.0 + e["med"] / 2.0
        try:
            roads.append(LineString(e["pts"]).buffer(hw, cap_style=2))
        except Exception:
            pass
    rt = STRtree(roads)
    polys = [Polygon(b["pts"]) for b in blds]
    keep = [True] * len(blds)
    on_road = 0
    on_road_shx = 0
    for i, pg in enumerate(polys):
        if not pg.is_valid or pg.area <= 0:
            keep[i] = False
            continue
        lim = 0.25 * pg.area if blds[i].get("gen") is None else 0.05 * pg.area   # 30 m2 floor kept small houses on roads (MR 343)
        inter = 0.0
        for j in rt.query(pg):
            inter += pg.intersection(roads[j]).area
            if inter > lim:
                break
        if inter > lim:
            keep[i] = False
            on_road += 1
            on_road_shx += 1 if in_shx(blds[i]["c"]) and blds[i].get("gen") is None else 0
    bt = STRtree(polys)
    dup = 0
    order = sorted(range(len(blds)), key=lambda i: -polys[i].area)
    for i in order:
        if not keep[i]:
            continue
        pg = polys[i]
        for j in bt.query(pg):
            if j == i or not keep[j] or polys[j].area > pg.area:
                continue
            if polys[j].area == pg.area and j < i:
                continue
            if pg.intersection(polys[j]).area > 0.6 * polys[j].area:
                keep[j] = False
                dup += 1
    trees = []
    tt = 0
    for p in h.trees:
        pt = Point(p)
        if any(roads[j].contains(pt) for j in rt.query(pt)):
            tt += 1
            continue
        trees.append(p)
    h.trees = trees
    print(f"tozalash: yo'ldagi bino {on_road} (SHX haqiqiy {on_road_shx}), ustma-ust {dup}, yo'ldagi daraxt {tt}", file=sys.stderr)
    return [b for b, k in zip(blds, keep) if k]


def add_walls(h, edges, blds):
    """Mahalla ko'chalari bo'yidagi devorlar (Toshkent mahallasi: hovli devori + darvoza ko'cha chizig'ida)
    va maktab/kasalxona/bog'cha hududlari atrofidagi panjara. OSM'dagi barrier chiziqlari bor joyga qo'yilmaydi."""
    import numpy as np
    import shapely
    from shapely.strtree import STRtree
    mah = [Polygon(b["pts"]) for b in blds if b["kind"] == "mahalla"]
    allb = [Polygon(b["pts"]) for b in blds]
    car = []
    for e in edges:
        hw = (e["f"] + e["bk"]) * e["lw"] / 2.0 + e["med"] / 2.0 + e["sw"] + 0.3
        try:
            car.append(LineString(e["pts"]).buffer(hw, cap_style=2))
        except Exception:
            pass
    osm_bar = [LineString(l["pts"]) for l in h.lines if l["kind"] in ("wall", "fence")]
    obst = car + [pg.buffer(0.4) for pg in allb]
    for l in h.lines:
        if l["kind"] in ("foot", "tram", "rail", "light_rail", "water", "priv"):
            try:
                obst.append(LineString(l["pts"]).buffer(max(l["w"], 1.5) / 2.0 + 0.3))
            except Exception:
                pass
    mt, ot = STRtree(mah), STRtree(obst)
    bt = STRtree(osm_bar) if osm_bar else None
    STEP = 3.0

    def emit(cands, kind, ht, near_mah):
        if not cands:
            return 0
        mids = shapely.points([c[1] for c in cands])
        bad = np.zeros(len(cands), dtype=bool)
        segs = shapely.linestrings([c[0] for c in cands])
        hit = ot.query(segs, predicate="intersects")
        bad[hit[0]] = True
        if bt is not None:
            hb = bt.query(mids, predicate="dwithin", distance=3.0)
            bad[hb[0]] = True
        if near_mah:
            ok = np.zeros(len(cands), dtype=bool)
            hm = mt.query(shapely.points([c[2] for c in cands]), predicate="dwithin", distance=9.0)
            ok[hm[0]] = True
            bad |= ~ok
        n = 0
        run = []
        last = None
        for i, c in enumerate(cands):
            key = c[3]
            # a run must stay continuous: offset curves of looping edges can jump, which drew km-long walls
            jump = bool(run) and math.dist(run[-1][0][1], c[0][0]) > 1.0
            if bad[i] or jump or (last is not None and (last[0] != key or last[1] != i - 1)):
                if len(run) >= 3:
                    h.lines.append({"kind": kind, "pts": [run[0][0][0]] + [r[0][1] for r in run], "w": ht, "name": "gen"})
                    n += 1
                run = []
            if not bad[i]:
                run.append(c)
            last = (key, i)
        if len(run) >= 3:
            h.lines.append({"kind": kind, "pts": [run[0][0][0]] + [r[0][1] for r in run], "w": ht, "name": "gen"})
            n += 1
        return n

    cands = []
    for ei, e in enumerate(edges):
        if e["rank"] > 2 or e["rank"] < 0:
            continue
        ls = LineString(e["pts"])
        if ls.length < 12:
            continue
        off = (e["f"] + e["bk"]) * e["lw"] / 2.0 + e["med"] / 2.0 + e["sw"] + 0.5
        for side in (1, -1):
            try:
                oc = ls.offset_curve(off * side, join_style=2, mitre_limit=2.0)
            except Exception:
                continue
            if oc.is_empty or oc.geom_type != "LineString" or oc.length < 9:
                continue
            k = int(oc.length // STEP)
            d0 = (oc.length - k * STEP) / 2.0
            for i in range(k):
                a = oc.interpolate(d0 + i * STEP)
                b = oc.interpolate(d0 + (i + 1) * STEP)
                m = oc.interpolate(d0 + (i + 0.5) * STEP)
                # binoga qarab 5 m ichkari nuqta
                dx, dz = b.x - a.x, b.y - a.y
                L = math.hypot(dx, dz) or 1.0
                nx, nz = -dz / L * side, dx / L * side
                probe = (m.x + nx * 5.0, m.y + nz * 5.0)
                cands.append(([(a.x, a.y), (b.x, b.y)], (m.x, m.y), probe, (ei, side)))
    nm_ = emit(cands, "mwall", 2.4, True)
    cands = []
    for ai, a in enumerate(h.areas):
        if a["kind"] != "campus" or len(a["pts"]) < 4:
            continue
        try:
            ring = Polygon(a["pts"]).buffer(-0.5).exterior
        except Exception:
            continue
        if ring.length < 30:
            continue
        k = int(ring.length // STEP)
        for i in range(k):
            pa = ring.interpolate(i * STEP)
            pb = ring.interpolate((i + 1) * STEP)
            pm = ring.interpolate((i + 0.5) * STEP)
            cands.append(([(pa.x, pa.y), (pb.x, pb.y)], (pm.x, pm.y), (pm.x, pm.y), (ai, 0)))
    nf = emit(cands, "fence", 1.8, False)
    print(f"devorlar: mahalla {nm_}, panjara {nf}, OSM {len(osm_bar)}", file=sys.stderr)


def fill_gaps(h, edges, blds):
    """OSM'da chizilmagan bo'sh turar-joy kvartallarini to'ldirish: panel uylar yoki mahalla hovlilari.
    Faqat landuse=residential ichida, yo'llar, binolar, parklar va suvdan uzoqda."""
    from shapely.strtree import STRtree
    from shapely.ops import unary_union
    from shapely import affinity
    obst = []
    for e in edges:
        half = e["lw"] * (e["f"] + e["bk"]) / 2.0 + e["med"] / 2.0 + e["sw"] + 6.0
        obst.append(LineString(e["pts"]).buffer(half, cap_style="flat"))
    for b in blds:
        pg = Polygon(b["pts"])
        obst.append(pg.buffer(9.0 if pg.area > 300 else 3.0))
    for a in h.areas:
        if a["kind"] in ("residential",) or len(a["pts"]) < 3:
            continue
        try:
            obst.append(Polygon(a["pts"]).buffer(3.0))
        except Exception:
            pass
    for ln in h.lines:
        if ln["kind"] in ("subway",) or len(ln["pts"]) < 2:
            continue
        pad = 1.0 if ln["kind"] == "foot" else 5.0
        obst.append(LineString(ln["pts"]).buffer(max(ln["w"], 2.0) / 2.0 + pad))
    obst = [o for o in obst if o.is_valid and not o.is_empty]
    tree = STRtree(obst)
    btree = STRtree([Point(b["c"]) for b in blds])
    out = []
    gid = 0
    placed = {}
    dbg = {"empty": 0, "free": 0.0}
    cands = []
    for a in h.areas:
        if a["kind"] != "residential" or len(a["pts"]) < 3:
            continue
        try:
            res = Polygon(a["pts"])
            if not res.is_valid:
                res = make_valid(res)
        except Exception:
            continue
        cands.append((res, None))
    # ko'chalar bilan o'ralgan kvartallar: atrofi panel uylar bo'lsa (Chilonzor), bo'sh joyga panel uylar
    from shapely.ops import polygonize
    blocks = list(polygonize(unary_union([LineString(e["pts"]) for e in edges if e["rank"] >= 1])))
    pidx = [i for i, b in enumerate(blds) if b["kind"] == "panel"]
    hidx = [i for i, b in enumerate(blds) if b["kind"] == "mahalla"]
    ptree = STRtree([Point(blds[i]["c"]) for i in pidx])
    htree = STRtree([Point(blds[i]["c"]) for i in hidx])
    for bk in blocks:
        if bk.area < 10000 or bk.area > 900000:
            continue
        zone = bk.centroid.buffer(450)
        npn = len(ptree.query(zone, predicate="contains"))
        nhs = len(htree.query(zone, predicate="contains"))
        if npn + nhs < 15:
            continue           # shahar chekkasi / dala
        cands.append((bk, npn * 4 >= nhs))
    print(f"kvartal nomzodlari: panel {sum(1 for c in cands if c[1] is True)}, mahalla {sum(1 for c in cands if c[1] is False)}", file=sys.stderr)
    cands.sort(key=lambda c: 0 if c[1] is True else 1)   # avval panel kvartallar
    for res, force in cands:
        if res.area < 6000 or res.area > 3_000_000:
            continue
        near = [obst[i] for i in tree.query(res)]
        free = res.difference(unary_union(near)) if near else res
        if free.is_empty or free.area < 1500:
            if force is not None:
                dbg["empty"] += 1
            continue
        if force is not None:
            dbg["free"] += free.area
        # uslub: atrofdagi mavjud binolarga qarab
        idx = btree.query(res)
        npanel = sum(1 for i in idx if blds[i]["kind"] == "panel")
        nhouse = sum(1 for i in idx if blds[i]["kind"] == "mahalla")
        panel = force if force is not None else npanel * 3 >= nhouse
        # yo'nalish: eng uzun yaqin yo'lning yo'nalishi
        mrr = list(res.minimum_rotated_rectangle.exterior.coords)
        e1 = (mrr[1][0] - mrr[0][0], mrr[1][1] - mrr[0][1])
        e2 = (mrr[2][0] - mrr[1][0], mrr[2][1] - mrr[1][1])
        ax = e1 if math.hypot(*e1) >= math.hypot(*e2) else e2
        ang = math.atan2(ax[1], ax[0])
        c = res.centroid
        fr = affinity.rotate(free, -ang, origin=c, use_radians=True)
        minx, miny, maxx, maxy = fr.bounds
        if panel:
            BL, BW, GX, GY = 60.0, 12.5, 16.0, 30.0
        else:
            BL, BW, GX, GY = 12.0, 10.0, 4.0, 9.0
        y = miny + 2.0
        row = 0
        while y + BW <= maxy and len(out) < 50000:
            x = minx + 2.0 + (row % 2) * (BL * 0.3 if panel else 3.0)
            short = False
            while x + BL <= maxx:
                hsh = (int(x * 7.3) * 92837111 ^ int(y * 3.1) * 689287499 ^ gid * 283923481) & 0x7fffffff
                rj = (hsh % 1000) / 1000.0
                rj2 = ((hsh // 1000) % 1000) / 1000.0
                if panel:
                    bl, bw, dy = (BL - (12.0 if rj < 0.3 else 0.0)) if not short else 36.0, BW, 0.0
                else:
                    bl, bw, dy = 9.0 + rj * 5.0, 8.0 + rj2 * 3.0, (rj2 - 0.5) * 1.6
                    if rj2 < 0.1:          # bo'sh hovli / bog'
                        x += bl + GX
                        continue
                rect = Polygon([(x, y + dy), (x + bl, y + dy), (x + bl, y + dy + bw), (x, y + dy + bw)])
                g = affinity.rotate(rect, ang, origin=c, use_radians=True) if fr.contains(rect) else None
                if g is not None:
                    gb = g.buffer(6.0)
                    gx, gy = int(g.centroid.x // 60), int(g.centroid.y // 60)
                    for ddx in (-1, 0, 1):
                        for ddy in (-1, 0, 1):
                            for o in placed.get((gx + ddx, gy + ddy), ()):
                                if gb.intersects(o):
                                    g = None
                                    break
                            if g is None:
                                break
                        if g is None:
                            break
                if g is not None:
                    placed.setdefault((gx, gy), []).append(g)
                    gid += 1
                    seed = (int(round(g.centroid.x)) * 73856093 ^ int(round(g.centroid.y)) * 19349663) & 0x7fffffff
                    r = (seed % 10000) / 10000.0
                    if panel:
                        lv = 4 if r < 0.3 else 5 if r < 0.6 else 9
                        kind, hgt, roof = "panel", lv * 2.8 + 0.6, "flat"
                    else:
                        lv = 1 if r < 0.75 else 2
                        kind, hgt, roof = "mahalla", lv * 2.8, "gabled"
                    from shapely.geometry.polygon import orient
                    g = orient(g, 1.0)
                    gc = g.centroid
                    out.append({"obb": [round(gc.x, 2), round(gc.y, 2), round(ang, 4), round(bl, 2), round(bw, 2)],
                                "pts": list(g.exterior.coords)[:-1], "kind": kind, "h": round(hgt, 1), "lv": lv,
                                "roof": roof, "c": (gc.x, gc.y), "name": "", "seed": seed & 0xffff})
                    x += bl + GX + (rj2 * 2.0 if not panel else 0.0)
                    short = False
                elif panel and not short:
                    short = True
                    continue
                else:
                    x += 6.0 if panel else 3.0
                    short = False
            y += BW + GY
            row += 1
    print(f"panel kvartallar: bo'sh joy yo'q {dbg['empty']}, bo'sh maydon {dbg['free'] / 1e4:.0f} ga", file=sys.stderr)
    print(f"bo'sh kvartallarga qo'shilgan binolar: {len(out)} "
          f"(panel {sum(1 for b in out if b['kind'] == 'panel')})", file=sys.stderr)
    return out


# ---------------------------------------------------------------- yozish
class Blob:
    def __init__(self):
        self.f = []

    def add(self, pts):
        s = len(self.f) // 2
        for x, z in pts:
            self.f.append(round(x, 2)); self.f.append(round(z, 2))
        return [s, len(pts)]


def add_islands(h, edges):
    """Aylanma chorrahalar (junction=roundabout) o'rtasidagi orolcha: yashil maydon."""
    from shapely.ops import polygonize, unary_union
    rings = [e for e in edges if e["ring"]]
    if not rings:
        return
    lines = unary_union([LineString(e["pts"]) for e in rings])
    n = 0
    for pg in polygonize(lines):
        if pg.area < 40 or pg.area > 60000:
            continue
        # yo'l qatnov qismining yarmi + bordyur ichkariga
        near = [e for e in rings if LineString(e["pts"]).distance(pg.exterior) < 1.0]
        half = max((e["lw"] * (e["f"] + e["bk"]) for e in near), default=7.0) / 2.0 + 0.6
        isl = pg.buffer(-half)
        for g in (list(isl.geoms) if isl.geom_type == "MultiPolygon" else [isl]):
            if g.is_empty or g.area < 12:
                continue
            g = g.simplify(0.5)
            h.areas.append({"kind": "island", "pts": list(g.exterior.coords)[:-1], "name": ""})
            n += 1
    print(f"aylanma orolchalar: {n}", file=sys.stderr)


def bus_routes(h, blob):
    """OSM avtobus yo'nalishlari Shayxontohur ichida: way lar ketma-ket ulanadi, SHX to'rtburchagidan
    chiqqan joyda bo'laklarga bo'linadi. Qaytaradi: [{ref, name, from, to, kind, parts: [blob], stops: [[x,z,nom]]}]."""
    x0, z0, x1, z1 = SHX
    pad = 60.0
    inside = lambda q: x0 - pad <= q[0] <= x1 + pad and z0 - pad <= q[1] <= z1 + pad
    out = []
    for r in h.routes:
        line = []
        for wid in r["ways"]:
            pts = h.way_pts.get(wid)
            if not pts:
                continue
            pts = list(pts)
            if line:
                end = line[-1]
                d = lambda q: (q[0] - end[0]) ** 2 + (q[1] - end[1]) ** 2
                if d(pts[-1]) < d(pts[0]):
                    pts.reverse()
                if d(pts[0]) > 30.0 ** 2:
                    line.append(None)          # uzilish (yetishmagan way)
            elif len(line) == 0 and len(r["ways"]) > 1:
                nxt = h.way_pts.get(r["ways"][1])
                if nxt:
                    e = lambda q: min((q[0] - a[0]) ** 2 + (q[1] - a[1]) ** 2 for a in (nxt[0], nxt[-1]))
                    if e(pts[0]) < e(pts[-1]):
                        pts.reverse()
            line.extend(pts if not line or line[-1] is None else pts[1:])
        parts, cur = [], []
        for q in line + [None]:
            if q is not None and inside(q):
                cur.append(q)
            else:
                if len(cur) >= 2 and LineString(cur).length > 150.0:
                    parts.append(blob.add(list(LineString(cur).simplify(0.4).coords)))
                cur = []
        if not parts:
            continue
        stops = []
        for sid in r["stops"]:
            sn = h.stop_nodes.get(sid)
            if sn and inside(sn[0]):
                stops.append([round(sn[0][0], 1), round(sn[0][1], 1), sn[1]])
        out.append({"ref": r["ref"], "name": r["name"], "from": r["from"], "to": r["to"], "kind": r["kind"],
                    "parts": parts, "stops": stops})
    print(f"avtobus yo'nalishlari SHX da: {len(out)} / {len(h.routes)}", file=sys.stderr)
    return out


def tile_of(p):
    return f"{int(math.floor(p[0] / TILE))},{int(math.floor(p[1] / TILE))}"


def main(src, dst):
    h = H()
    h.apply_file(src, locations=True, idx="flex_mem")
    print(f"yo'l {len(h.roads)}, bino {len(h.buildings)}, maydon {len(h.areas)}, chiziq {len(h.lines)}, "
          f"svetofor {len(h.signals)}, bekat {len(h.stations)}", file=sys.stderr)
    lots_to_asphalt(h)
    edges, nodes = build_roads(h)
    add_islands(h, edges)
    blds = build_buildings(h)
    blds += ml_buildings(blds)
    blds += [b for b in fill_gaps(h, edges, blds) if not in_shx(b["c"])]
    fit_corridors(edges, blds)
    juncs = junction_setbacks(edges, nodes)
    blds = clean_buildings(h, edges, blds)
    add_walls(h, edges, blds)
    blob = Blob()
    tiles = defaultdict(lambda: {"b": [], "e": [], "j": [], "a": [], "l": []})

    node_ids = {}
    for ref in nodes:
        node_ids[ref] = len(node_ids)
    j_out = []
    for j in juncs:
        rec = {"n": node_ids[j["ref"]], "p": [round(j["p"][0], 2), round(j["p"][1], 2)],
               "poly": blob.add(j["poly"]), "sig": j["signal"], "r": round(j["r"], 1)}
        tiles[tile_of(j["p"])]["j"].append(len(j_out))
        j_out.append(rec)
    e_out = []
    for e in edges:
        cut = e.get("cut", {})
        rec = {"a": node_ids[e["a"]], "b": node_ids[e["b"]], "pts": blob.add(e["pts"]),
               "len": round(e["len"], 1), "f": e["f"], "bk": e["bk"], "lw": e["lw"], "sw": e["sw"],
               "med": e["med"], "spd": e["spd"], "rk": e["rank"], "hw": e["hw"], "name": e["name"],
               "ca": round(cut.get(e["a"], 0.0), 2), "cb": round(cut.get(e["b"], 0.0), 2)}
        if e["ring"]: rec["ring"] = 1
        if e.get("sf"): rec["sf"] = e["sf"]
        if e.get("sm"): rec["sm"] = e["sm"]
        if e["bridge"]: rec["br"] = 1
        if e["tunnel"]: rec["tn"] = 1
        mid = LineString(e["pts"]).interpolate(0.5, normalized=True)
        for tk in {tile_of(p) for p in e["pts"]} | {tile_of((mid.x, mid.y))}:
            tiles[tk]["e"].append(len(e_out))
        e_out.append(rec)
    n_out = [None] * len(node_ids)
    for ref, i in node_ids.items():
        n = nodes[ref]
        n_out[i] = [round(n["p"][0], 2), round(n["p"][1], 2), 1 if n["signal"] else 0]
    b_out = []
    for b in blds:
        rec = [blob.add(b["pts"]), BUILDING_KINDS.index(b["kind"]), b["h"], b["lv"], b["roof"], b["seed"], b["obb"]]
        if b["name"]:
            rec.append(b["name"])
        tiles[tile_of(b["c"])]["b"].append(len(b_out))
        b_out.append(rec)
    a_out = []
    for a in h.areas:
        try:
            poly = Polygon(a["pts"])
            if not poly.is_valid:
                poly = make_valid(poly)
            polys = list(poly.geoms) if poly.geom_type == "MultiPolygon" else [poly] if poly.geom_type == "Polygon" else []
        except Exception:
            continue
        for pg in polys:
            if pg.area < 30:
                continue
            from shapely.geometry.polygon import orient
            pg = orient(pg.simplify(0.6, preserve_topology=True), 1.0)
            if pg.is_empty or pg.geom_type != "Polygon":
                continue
            rec = {"k": a["kind"], "pts": blob.add(list(pg.exterior.coords)[:-1]), "name": a["name"]}
            if a.get("s"):
                rec["s"] = a["s"]
            minx, miny, maxx, maxy = pg.bounds
            for tx in range(int(math.floor(minx / TILE)), int(math.floor(maxx / TILE)) + 1):
                for tz in range(int(math.floor(miny / TILE)), int(math.floor(maxy / TILE)) + 1):
                    tiles[f"{tx},{tz}"]["a"].append(len(a_out))
            a_out.append(rec)
    l_out = []
    for ln in h.lines:
        ls = LineString(ln["pts"]).simplify(0.5)
        rec = {"k": ln["kind"], "pts": blob.add(list(ls.coords)), "w": ln["w"], "name": ln["name"]}
        for tk in {tile_of(p) for p in ls.coords}:
            tiles[tk]["l"].append(len(l_out))
        l_out.append(rec)
    xs = [p for e in edges for p in e["pts"]]
    meta = {
        "version": 1, "tile": TILE, "origin_latlon": [LAT0, LON0], "k": [KX, KZ], "bbox": BBOX,
        "extent": [min(p[0] for p in xs), min(p[1] for p in xs), max(p[0] for p in xs), max(p[1] for p in xs)],
        "attribution": "© OpenStreetMap contributors (ODbL)",
        "kinds": BUILDING_KINDS,
    }
    doc = {"meta": meta, "nodes": n_out, "edges": e_out, "junctions": j_out, "buildings": b_out,
           "areas": a_out, "lines": l_out, "tiles": tiles,
           "pois": [{"name": p["name"], "kind": p["kind"], "p": [round(p["p"][0], 1), round(p["p"][1], 1)]} for p in h.pois],
           "stations": [{"name": s["name"], "kind": s["kind"], "p": [round(s["p"][0], 1), round(s["p"][1], 1)]} for s in h.stations],
           "trees": blob.add(h.trees),
           # piyoda o'tish joylari (OSM highway=crossing): [x, z, tur] tur 0 belgisiz, 1 zebra, 2 svetoforli
           "crossings": [[round(c[0][0], 1), round(c[0][1], 1), c[1]] for c in h.crossings],
           # OSM yo'l belgilari: [x, z, tur] 1 give_way, 2 stop, 3 notekislik (traffic_calming), 4 kamera
           "rsigns": [[round(c[0][0], 1), round(c[0][1], 1), c[1]] for c in h.rsigns],
           # OSM avtobus/trolleybus yo'nalishlari (faqat Shayxontohur ichidagi bo'laklari): bus_routes()
           "routes": bus_routes(h, blob)}
    js = json.dumps(doc, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    fl = struct.pack(f"<{len(blob.f)}f", *blob.f)
    raw = struct.pack("<I", len(js)) + js + fl
    with open(dst, "wb") as fh:
        fh.write(gzip.compress(raw, 9))
    print(f"qirra {len(e_out)}, chorraha {len(j_out)} (svetofor {sum(1 for j in j_out if j['sig'])}), "
          f"bino {len(b_out)}, maydon {len(a_out)}, chiziq {len(l_out)}, tile {len(tiles)}; "
          f"{len(raw)/1e6:.1f} MB -> {len(gzip.compress(raw, 9))/1e6:.1f} MB", file=sys.stderr)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
