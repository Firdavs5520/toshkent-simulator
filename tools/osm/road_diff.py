#!/usr/bin/env python3
"""Yo'l aniqligi tekshiruvi, 2-qadam: 3D yo'l niqobi (road_diff.gd suratlari) va M karta ma'lumoti
(yo'l grafigi qirralari, 3D eni) solishtiriladi.

Har qirra bo'ylab 3 m da bir ko'ndalang kesim olinadi (chorraha uchlari tashlab ketiladi):
3D asfalt chetlari topiladi -> o'lchangan o'rta chiziq siljishi va eni.
Natija: OUT/report.json (har qirra), OUT/summary.json, OUT/heatmap.png, OUT/worst.txt
Chegaralar: siljish yoki en farqi > 0.5 m = xato.

Ishlatish: python3 tools/osm/road_diff.py /tmp/roaddiff /mnt/project-files/status/road-diff
"""
import json, math, os, sys
import numpy as np
from PIL import Image, ImageDraw

LIMIT = 0.5
STEP = 3.0


def load(src):
    meta = json.load(open(os.path.join(src, "edges.json")))
    return meta


class Masks:
    def __init__(self, src, meta):
        self.src, self.span, self.px = src, meta["span"], meta["px"]
        self.rx, self.rz = meta["rect"][0], meta["rect"][1]
        self.res = self.span / self.px
        self.cache = {}

    def tile(self, x, z):
        i = int((x - self.rx) // self.span)
        j = int((z - self.rz) // self.span)
        return i, j

    def get(self, i, j):
        if (i, j) not in self.cache:
            p = os.path.join(self.src, "shot_%d_%d.png" % (i, j))
            if not os.path.exists(p):
                self.cache[(i, j)] = None
            else:
                a = np.asarray(Image.open(p).convert("RGB"))
                self.cache[(i, j)] = (a[:, :, 0] > 190) & (a[:, :, 1] < 90) & (a[:, :, 2] > 190)
        return self.cache[(i, j)]

    def at(self, x, z):
        i, j = self.tile(x, z)
        m = self.get(i, j)
        if m is None:
            return None
        u = int((x - (self.rx + i * self.span)) / self.res)
        v = int((z - (self.rz + j * self.span)) / self.res)
        if 0 <= u < self.px and 0 <= v < self.px:
            return bool(m[v, u])
        return None


def resample(pts, step):
    """[(s, p, dir)] har step metrda."""
    out = []
    acc = 0.0
    for a, b in zip(pts, pts[1:]):
        d = b - a
        L = float(np.hypot(*d))
        if L < 1e-6:
            continue
        t = d / L
        s = 0.0
        while s < L:
            out.append((acc + s, a + t * s, t))
            s += step
        acc += L
    return out, acc


def profile(masks, p, t, half, res):
    n = np.array([-t[1], t[0]])
    xs = np.arange(-half, half + res, res)
    q = p[None, :] + n[None, :] * xs[:, None]
    ii = np.floor((q[:, 0] - masks.rx) / masks.span).astype(int)
    jj = np.floor((q[:, 1] - masks.rz) / masks.span).astype(int)
    vals = np.zeros(len(xs), dtype=bool)
    for i, j in set(zip(ii.tolist(), jj.tolist())):
        m = masks.get(i, j)
        if m is None:
            return None, None
        sel = (ii == i) & (jj == j)
        u = ((q[sel, 0] - (masks.rx + i * masks.span)) / res).astype(int).clip(0, masks.px - 1)
        v = ((q[sel, 1] - (masks.rz + j * masks.span)) / res).astype(int).clip(0, masks.px - 1)
        vals[sel] = m[v, u]
    return xs, vals


def runs(xs, vals, merge_gap):
    out = []
    i = 0
    while i < len(vals):
        if vals[i]:
            j = i
            while j + 1 < len(vals) and vals[j + 1]:
                j += 1
            out.append([xs[i], xs[j], i == 0, j == len(vals) - 1])
            i = j + 1
        else:
            i += 1
    merged = []
    for r in out:
        if merged and r[0] - merged[-1][1] <= merge_gap:
            merged[-1][1] = r[1]
            merged[-1][3] = r[3]
        else:
            merged.append(r)
    return merged


def main():
    src, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    meta = load(src)
    masks = Masks(src, meta)
    res = masks.res
    rep = []
    for e in meta["edges"]:
        pts = np.array(e["pts"], dtype=float)
        w = float(e["w"])
        samples, L = resample(pts, STEP)
        c0, c1 = e["cut"]
        skip0 = max(c0, w * 0.5) + 3.0
        skip1 = max(c1, w * 0.5) + 3.0
        offs, wids, miss = [], [], 0
        for s, p, t in samples:
            if s < skip0 or s > L - skip1:
                continue
            half = w * 0.5 + 6.0
            xs, vals = profile(masks, p, t, half, res)
            if xs is None:
                continue
            rr = runs(xs, vals, merge_gap=1.2)
            near = [r for r in rr if r[0] - 3.0 <= 0.0 <= r[1] + 3.0]
            if not near:
                miss += 1
                continue
            r = min(near, key=lambda r: 0.0 if r[0] <= 0 <= r[1] else min(abs(r[0]), abs(r[1])))
            if r[2] or r[3]:   # profil chetiga tegdi: boshqa yo'l bilan qo'shilgan, o'lchab bo'lmaydi
                continue
            offs.append((r[0] + r[1]) * 0.5)
            wids.append(r[1] - r[0] + res)
        item = {"id": e["id"], "rank": e["rank"], "cls": e["cls"], "len": round(L, 1), "w_exp": round(w, 2),
                "n": len(offs), "miss": miss}
        if offs:
            ao = np.abs(np.array(offs))
            item.update({"off_mean": round(float(ao.mean()), 2), "off_max": round(float(np.percentile(ao, 95)), 2),
                         "w_meas": round(float(np.median(wids)), 2)})
            item["w_diff"] = round(item["w_meas"] - w, 2)
            item["bad"] = item["off_max"] > LIMIT or abs(item["w_diff"]) > LIMIT or miss > max(1, len(offs) // 4)
        else:
            item["bad"] = miss > 0
        item["mid"] = [round(float(pts[len(pts) // 2][0]), 1), round(float(pts[len(pts) // 2][1]), 1)]
        rep.append(item)
    meas = [r for r in rep if r["n"] > 0]
    bad = [r for r in rep if r["bad"]]
    summ = {"edges": len(rep), "measured": len(meas), "bad": len(bad),
            "bad_km": round(sum(r["len"] for r in bad) / 1000.0, 2),
            "measured_km": round(sum(r["len"] for r in meas) / 1000.0, 2),
            "off_mean_m": round(float(np.mean([r["off_mean"] for r in meas])), 3) if meas else None,
            "w_diff_mean_m": round(float(np.mean([abs(r["w_diff"]) for r in meas])), 3) if meas else None,
            "missing_samples": sum(r["miss"] for r in rep), "limit_m": LIMIT}
    json.dump(rep, open(os.path.join(out, "report.json"), "w"), indent=0)
    json.dump(summ, open(os.path.join(out, "summary.json"), "w"), indent=1)
    with open(os.path.join(out, "worst.txt"), "w") as f:
        f.write("id\trank\tcls\tlen\tw_exp\tw_meas\toff_mean\toff_max95\tmiss\tmid_x,z\n")
        def key(r):
            return -(r.get("off_max", 0) + abs(r.get("w_diff", 0)) + r["miss"]) * r["len"]
        for r in sorted(bad, key=key)[:300]:
            f.write("%d\t%d\t%d\t%.0f\t%.2f\t%s\t%s\t%s\t%d\t%.0f,%.0f\n" % (r["id"], r["rank"], r["cls"], r["len"], r["w_exp"],
                    r.get("w_meas", "-"), r.get("off_mean", "-"), r.get("off_max", "-"), r["miss"], r["mid"][0], r["mid"][1]))
    heat(meta, rep, os.path.join(out, "heatmap.png"))
    print(json.dumps(summ))


def heat(meta, rep, path):
    rx, rz, sx, sz = meta["rect"]
    k = 0.5   # px / m
    im = Image.new("RGB", (int(sx * k), int(sz * k)), (18, 20, 24))
    d = ImageDraw.Draw(im)
    by = {r["id"]: r for r in rep}
    for e in meta["edges"]:
        r = by.get(e["id"])
        if r is None:
            continue
        if r["n"] == 0:
            col = (120, 40, 200) if r["miss"] else (70, 70, 80)
        else:
            v = max(r["off_max"], abs(r["w_diff"]))
            col = (60, 200, 90) if v <= 0.25 else (230, 200, 60) if v <= LIMIT else (230, 60, 50)
            if r["miss"]:
                col = (120, 40, 200)
        pts = [((x - rx) * k, (z - rz) * k) for x, z in e["pts"]]
        d.line(pts, fill=col, width=max(1, int(e["w"] * k)))
    im = im.rotate(180)   # M karta kabi: shimol tepada, sharq o'ngda (o'yinda sharq = -x)
    d = ImageDraw.Draw(im)
    d.text((10, 10), "yashil <=0.25 m  sariq <=0.5 m  qizil >0.5 m  binafsha = 3D da yo'q  kulrang = o'lchanmadi", fill=(230, 230, 230))
    im.save(path)


if __name__ == "__main__":
    main()
