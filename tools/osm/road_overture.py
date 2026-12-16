#!/usr/bin/env python3
"""Yo'l aniqligi, 8-band: o'yin yo'l grafigi (OSM) ikkinchi ochiq manba Overture Maps bilan solishtiriladi.
Overture transportation segmentlari (CDLA-Permissive-2.0 / ODbL, release 2026-11-18.0):
tools/osm/data/overture_roads_shx.parquet (yangilash: tools/osm/fetch_overture_roads.py).
O'yin proyeksiyasi build_city.proj bilan bir xil (LAT0/LON0, KX, KZ).

Natija OUT/overture.json, OUT/overture.png, OUT/overture_worst.txt:
  - o'yin qirrasi Overture dan qancha uzoq (medianasi, m); > 3 m = shubhali
  - Overture da bor, o'yinda 8 m ichida yo'l yo'q joylar (km)
Ishlatish: python3 tools/osm/road_overture.py /tmp/roaddiff/edges.json OUT
"""
import json, math, os, sys
import numpy as np
import pyarrow.parquet as pq
from shapely import wkb, STRtree, LineString, Point
from PIL import Image, ImageDraw

LAT0, LON0 = 41.31110, 69.27970
# WGS84 ellipsoidi bo'yicha 1 gradus = necha metr (avval shar formulasi: N-S 0.47%, E-W 0.15% qisqa edi)
_A, _E2 = 6378137.0, 0.0066943799901413165
_W = math.sqrt(1 - _E2 * math.sin(math.radians(LAT0)) ** 2)
KX = math.pi * _A * math.cos(math.radians(LAT0)) / (180 * _W)
KZ = math.pi * _A * (1 - _E2) / (180 * _W ** 3)
HERE = os.path.dirname(os.path.abspath(__file__))


def proj(lon, lat):
    return (-(lon - LON0) * KX, (lat - LAT0) * KZ)


def main():
    edges_path, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    meta = json.load(open(edges_path))
    rx, rz, sx, sz = meta["rect"]
    t = pq.read_table(os.path.join(HERE, "data", "overture_roads_shx.parquet"), columns=["id", "geometry", "class"]).to_pylist()
    ov = []
    for r in t:
        g = wkb.loads(r["geometry"])
        if g.geom_type != "LineString":
            continue
        if r["class"] in ("footway", "path", "steps", "cycleway", "pedestrian", "bridleway", "track"):
            continue
        ov.append((LineString([proj(x, y) for x, y in g.coords]), r["class"], r["id"]))
    otree = STRtree([o[0] for o in ov])
    glines = [LineString(e["pts"]) for e in meta["edges"]]
    gtree = STRtree(glines)
    rep = []
    for e, ln in zip(meta["edges"], glines):
        if ln.length < 10:
            continue
        ds = []
        for f in np.linspace(0.1, 0.9, 9):
            p = ln.interpolate(f, normalized=True)
            i = otree.nearest(p)
            ds.append(ov[i][0].distance(p))
        med = float(np.median(ds))
        rep.append({"id": e["id"], "rank": e["rank"], "len": round(ln.length, 1), "d_med": round(med, 2),
                    "mid": [round(ln.interpolate(0.5, normalized=True).x, 1), round(ln.interpolate(0.5, normalized=True).y, 1)]})
    # Overture da bor, o'yinda yo'q
    missing = []
    for o, cls, oid in ov:
        if o.length < 15:
            continue
        far = 0
        n = max(2, int(o.length // 10))
        for f in np.linspace(0, 1, n):
            p = o.interpolate(f, normalized=True)
            if not (rx <= p.x <= rx + sx and rz <= p.y <= rz + sz):
                continue
            if glines[gtree.nearest(p)].distance(p) > 8.0:
                far += 1
        if far >= max(2, n // 2):
            missing.append({"overture_id": oid, "class": cls, "len": round(o.length, 1),
                            "mid": [round(o.interpolate(0.5, normalized=True).x, 1), round(o.interpolate(0.5, normalized=True).y, 1)]})
    sus = [r for r in rep if r["d_med"] > 3.0]
    summ = {"game_edges": len(rep), "overture_segments": len(ov), "offset_median_m": round(float(np.median([r["d_med"] for r in rep])), 2),
            "edges_over_3m": len(sus), "edges_over_3m_km": round(sum(r["len"] for r in sus) / 1000, 2),
            "missing_in_game": len(missing), "missing_km": round(sum(m["len"] for m in missing) / 1000, 2),
            "note": "Overture yo'llari asosan OSM dan olingan: farq ko'pincha bizning OSM nusxamizdan keyingi tahrirlar."}
    json.dump({"summary": summ, "edges": rep, "missing": missing}, open(os.path.join(out, "overture.json"), "w"))
    with open(os.path.join(out, "overture_worst.txt"), "w") as f:
        f.write("# o'yin qirrasi Overture dan > 3 m\nid\trank\tlen\td_med\tmid_x,z\n")
        for r in sorted(sus, key=lambda r: -r["d_med"] * r["len"])[:200]:
            f.write("%d\t%d\t%.0f\t%.1f\t%.0f,%.0f\n" % (r["id"], r["rank"], r["len"], r["d_med"], r["mid"][0], r["mid"][1]))
        f.write("\n# Overture da bor, o'yinda yo'q\nclass\tlen\tmid_x,z\toverture_id\n")
        for m in sorted(missing, key=lambda m: -m["len"])[:200]:
            f.write("%s\t%.0f\t%.0f,%.0f\t%s\n" % (m["class"], m["len"], m["mid"][0], m["mid"][1], m["overture_id"]))
    k = 0.5
    im = Image.new("RGB", (int(sx * k), int(sz * k)), (18, 20, 24))
    d = ImageDraw.Draw(im)
    for o, cls, _ in ov:
        d.line([((x - rx) * k, (z - rz) * k) for x, z in o.coords], fill=(70, 110, 200), width=1)
    by = {r["id"]: r for r in rep}
    for e in meta["edges"]:
        r = by.get(e["id"])
        if r is None:
            continue
        col = (60, 200, 90) if r["d_med"] <= 1.5 else (230, 200, 60) if r["d_med"] <= 3 else (230, 60, 50)
        d.line([((x - rx) * k, (z - rz) * k) for x, z in e["pts"]], fill=col, width=2)
    for m in missing:
        mx, mz = m["mid"]
        d.ellipse(((mx - rx) * k - 4, (mz - rz) * k - 4, (mx - rx) * k + 4, (mz - rz) * k + 4), outline=(200, 80, 230), width=2)
    im = im.rotate(180)   # M karta kabi: shimol tepada, sharq o'ngda (o'yinda sharq = -x)
    d = ImageDraw.Draw(im)
    d.text((10, 10), "o'yin: yashil <=1.5 m  sariq <=3 m  qizil >3 m  ko'k = Overture  binafsha doira = o'yinda yo'q", fill=(230, 230, 230))
    im.save(os.path.join(out, "overture.png"))
    print(json.dumps(summ))


if __name__ == "__main__":
    main()
