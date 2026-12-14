"""Remove buildings that stand on a road carriageway from an already built assets/city/tashkent.city (MR 343),
without a full rebuild (the OSM pbf is not always at hand). Same rule as build_city.clean_buildings: more than
25% of the footprint on the carriageway (lanes + median, no sidewalk). A removed record becomes the same "dead"
record osm_city._prune_outside uses, so every building index (landmarks.city, Overture ids) stays valid.
Idempotent.

usage: python3 tools/osm/patch_buildings_on_roads.py [assets/city/tashkent.city] [--dry]
"""
import gzip
import json
import struct
import sys

import numpy as np
from shapely.geometry import LineString, Polygon
from shapely.strtree import STRtree

DEAD = [[0, 0], 0, 0.0, 0, "", 0, [1e9, 1e9, 0.0, 0.0, 0.0]]
LIMIT = 0.25


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    path = args[0] if args else "assets/city/tashkent.city"
    raw = gzip.open(path).read()
    jl = struct.unpack("<I", raw[:4])[0]
    doc = json.loads(raw[4:4 + jl])
    F = np.frombuffer(raw[4 + jl:], dtype="<f4")
    pts = lambda r: F[2 * int(r[0]):2 * int(r[0]) + 2 * int(r[1])].reshape(-1, 2)
    roads = []
    for e in doc["edges"]:
        if e["rk"] < 1:
            continue
        p = pts(e["pts"])
        if len(p) < 2:
            continue
        roads.append(LineString(p).buffer((e["f"] + e["bk"]) * e["lw"] / 2.0 + e["med"] / 2.0, cap_style=2))
    rt = STRtree(roads)
    dead = []
    for i, b in enumerate(doc["buildings"]):
        if b[6][0] > 1e8 or int(b[0][1]) < 3:
            continue
        pg = Polygon(pts(b[0])).buffer(0)
        if pg.area <= 0:
            continue
        inter = sum(pg.intersection(roads[j]).area for j in rt.query(pg))
        if inter > LIMIT * pg.area:
            dead.append((i, round(inter, 1), round(pg.area, 1), [round(v) for v in b[6][:2]]))
    print(f"buildings on carriageway: {len(dead)}")
    for d in dead[:20]:
        print("  ", d)
    if "--dry" in sys.argv or not dead:
        return
    for i, *_ in dead:
        doc["buildings"][i] = DEAD
    js = json.dumps(doc, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    with open(path, "wb") as fh:
        fh.write(gzip.compress(struct.pack("<I", len(js)) + js + raw[4 + jl:], 9))


if __name__ == "__main__":
    main()
