#!/usr/bin/env python3
"""Xarita kamchiliklari hisoboti (skill map-defect-hunter).

defect_hunt.gd natijasini (defects.json + rasmlar) o'qiydi, har rasmda piksel tekshiruvlarini o'tkazadi
(ufqdagi oq qutilar, magenta tekstura, qora teshik, cho'zilgan silliq tekstura), hammasini bitta
raqamlangan ro'yxatga yig'adi: tur, egasi (thread), koordinata, rasm. Claude ko'zdan kechirishi
kerak bo'lgan rasmlar ro'yxati ham hisobot oxirida (checklist: .claude/skills/map-defect-hunter/vision-checklist.md).

Foydalanish: python3 -I tools/qa/defect_report.py <defects_dir> <out.md> [share_dir]
Self-test:   python3 -I tools/qa/defect_report.py --selftest
"""
import json
import os
import shutil
import sys

import numpy as np
from PIL import Image

OWNERS = {
    "map": "Xarita (yo'l, trotuar, ustun, o't, yer) — cmsg_016zweg7Z1x9gtLafjBEXuhmLokMeyP29NJcrLTGyqaTWM",
    "buildings": "Binolar 2-qism — cmsg_016zweg7Z1x9gtLafjBEXuhm7guYkmUzwtofuGViLG3mAi",
    "wow": "Birinchi daqiqa vauv (yorug'lik, osmon, kamera) — cmsg_016zweg7Z1x9gtLafjBEXuhm1vMdJprmmtCZ5CuWxwtGPM",
    "game": "O'yin/nashr (qatlamlar, sozlamalar) — cmsg_016zweg7Z1x9gtLafjBEXuhmBHw8ph4Frk1BwexbZqfNbR",
}
IMG_CATS = {
    "oq_quti": ("buildings", 3, "Oq/och quti (ufqda yoki bino o'rnida)"),
    "magenta": ("game", 3, "Magenta (yo'q tekstura/shader xatosi)"),
    "qora_teshik": ("wow", 2, "Qora teshik (yorug'lik/geometriya yo'q)"),
    "silliq_chiziq": ("map", 2, "Cho'zilgan silliq tekstura (surtilgan chiziq)"),
    "bosh_kadr": ("game", 3, "Kadr bo'sh/qora (sahna chizilmagan)"),
}
CELL = 16
# Qamrov kalitlari (defect_hunt.gd cov): 0 yoki yo'q = shu detektor TEKSHIRILMAGAN, toza emas
COVERAGE = [
    ("probe", "to'r nuqtalari (plitkalar qurildi)"),
    ("tugun", "yo'l tugunlari: trotuar uzilishi, eni"),
    ("chorraha", "chorrahalar: bordyur, rang, median"),
    ("bino", "OSM binolari: tomsiz, qiya, yo'lda, ustma-ust"),
    ("o't", "o't niqobi kataklari: asfalt/trotuar ustida"),
    ("narsa", "sahnadagi narsalar: yo'lda, materialsiz, takror"),
    ("havoda/komilgan", "havoda/ko'milgan tekshiruvi"),
    ("chiroq", "chiroq/ustun joylari: dalada, zich"),
    ("ustun", "alohida ustunlar: qiyshiqlik (ko'cha chiroqlari bitta meshda: faqat ko'z bilan)"),
]


def _cells(a):
    """Rasmni CELLxCELL kataklarga bo'ladi: o'rtacha rang, yorqinlik std, to'yinganlik."""
    h, w = a.shape[0] // CELL, a.shape[1] // CELL
    b = a[: h * CELL, : w * CELL].reshape(h, CELL, w, CELL, 3).astype(np.float32)
    mean = b.mean(axis=(1, 3))
    lum = b.mean(axis=4)
    std = lum.std(axis=(1, 3))
    mx = b.max(axis=4).mean(axis=(1, 3))
    mn = b.min(axis=4).mean(axis=(1, 3))
    sat = (mx - mn) / np.maximum(mx, 1.0)
    return mean, std, sat


def _clusters(mask):
    """4-qo'shnili bog'langan to'plamlar (scipy yo'q): [(r0, c0, r1, c1, soni)]."""
    seen = np.zeros_like(mask, dtype=bool)
    out = []
    H, W = mask.shape
    for r in range(H):
        for c in range(W):
            if not mask[r, c] or seen[r, c]:
                continue
            st = [(r, c)]
            seen[r, c] = True
            pts = []
            while st:
                y, x = st.pop()
                pts.append((y, x))
                for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    ny, nx = y + dy, x + dx
                    if 0 <= ny < H and 0 <= nx < W and mask[ny, nx] and not seen[ny, nx]:
                        seen[ny, nx] = True
                        st.append((ny, nx))
            ys = [p[0] for p in pts]
            xs = [p[1] for p in pts]
            out.append((min(ys), min(xs), max(ys), max(xs), len(pts)))
    return out


def image_checks(path):
    """Bitta kadr uchun piksel kamchiliklari: [(tur, izoh, (x0, y0, x1, y1) px)]."""
    a = np.asarray(Image.open(path).convert("RGB"))
    res = []
    H, W = a.shape[:2]
    lum_all = a.mean(axis=2)
    if lum_all.std() < 4.0 or (lum_all < 8).mean() > 0.9:
        return [("bosh_kadr", "kadr deyarli bir xil rang (std %.1f)" % lum_all.std(), (0, 0, W, H))]
    mag = (a[:, :, 0] > 215) & (a[:, :, 1] < 60) & (a[:, :, 2] > 215)
    if mag.mean() > 0.0008:
        ys, xs = np.nonzero(mag)
        res.append(("magenta", "%.2f%% piksel magenta" % (100 * mag.mean()), (int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max()))))
    mean, std, sat = _cells(a)
    lum = mean.mean(axis=2)
    rows = lum.shape[0]
    # oq quti: juda och, rangsiz, ichi tekis (yuzasida tafsilot yo'q), chetlari keskin; osmonning tepa qismi emas
    white = (lum > 232) & (sat < 0.06) & (std < 6.0)
    white[: max(1, rows // 8)] = False
    for r0, c0, r1, c1, n in _clusters(white):
        hh, ww = r1 - r0 + 1, c1 - c0 + 1
        if n < 3 or n / (hh * ww) < 0.7 or n > 0.25 * white.size:
            continue
        ring = []
        for y in range(max(0, r0 - 1), min(rows, r1 + 2)):
            for x in range(max(0, c0 - 1), min(lum.shape[1], c1 + 2)):
                if (y < r0 or y > r1 or x < c0 or x > c1):
                    ring.append(lum[y, x])
        if ring and np.median(ring) < 205:     # atrofi qorong'iroq: osmon emas, alohida quti
            res.append(("oq_quti", "%dx%d px och tekis to'rtburchak" % (ww * CELL, hh * CELL), (c0 * CELL, r0 * CELL, (c1 + 1) * CELL, (r1 + 1) * CELL)))
    # qora teshik: pastki 70% da qop-qora, tekis joy (soya emas: soyada ham tafsilot bor)
    black = (lum < 10) & (std < 2.0)
    black[: int(rows * 0.3)] = False
    for r0, c0, r1, c1, n in _clusters(black):
        if n >= 6:
            res.append(("qora_teshik", "%d katak qop-qora" % n, (c0 * CELL, r0 * CELL, (c1 + 1) * CELL, (r1 + 1) * CELL)))
    # surtilgan chiziq: pastki yarmida rangli (yashil/jigarrang), tafsilotsiz, cho'zinchoq uzun bo'lak
    smear = (std < 1.6) & (sat > 0.18) & (lum > 30) & (lum < 220)
    smear[: rows // 2] = False
    for r0, c0, r1, c1, n in _clusters(smear):
        hh, ww = r1 - r0 + 1, c1 - c0 + 1
        if n >= 12 and max(hh, ww) >= 4 * min(hh, ww):
            res.append(("silliq_chiziq", "%d katak tafsilotsiz rangli chiziq" % n, (c0 * CELL, r0 * CELL, (c1 + 1) * CELL, (r1 + 1) * CELL)))
    return res


def _mark(src, dst, boxes):
    """Rasmga topilgan joylarni qizil ramka bilan chizadi."""
    from PIL import ImageDraw
    im = Image.open(src).convert("RGB")
    d = ImageDraw.Draw(im)
    for b in boxes:
        d.rectangle(b, outline=(255, 30, 30), width=4)
    im.save(dst)


def build(ddir, out_md, share=None):
    with open(os.path.join(ddir, "defects.json"), encoding="utf-8") as f:
        doc = json.load(f)
    items = []
    for d in doc["defects"]:
        items.append(d)
    pngs = sorted(p for p in os.listdir(ddir) if p.endswith(".png"))
    marked = {}
    for p in pngs:
        for cat, info, box in image_checks(os.path.join(ddir, p)):
            owner, sev, title = IMG_CATS[cat]
            items.append({"cat": cat, "title": title, "owner": owner, "sev": sev, "score": 1.0, "pos": None,
                          "info": "%s; px %s" % (info, list(box)), "kind": "rasm", "n": 1, "shots": [p]})
            marked.setdefault(p, []).append(box)
    items.sort(key=lambda d: (-int(d["sev"]), -float(d["score"]) * int(d["n"])))
    if share:
        os.makedirs(share, exist_ok=True)
        for p in pngs:
            if p in marked:
                _mark(os.path.join(ddir, p), os.path.join(share, p), marked[p])
            else:
                shutil.copy(os.path.join(ddir, p), os.path.join(share, p))
    by_cat = {}
    for d in items:
        by_cat.setdefault(d["cat"], [0, 0, d["title"], d["owner"]])
        by_cat[d["cat"]][0] += 1
        by_cat[d["cat"]][1] += int(d["n"])
    shot_dir = share or ddir
    cov = doc.get("coverage", {})
    gaps = [name for k, name in COVERAGE if int(cov.get(k, 0)) == 0]
    if int(cov.get("probe_bo'sh", 0)):
        gaps.append("%d nuqtada plitka qurilmadi" % cov["probe_bo'sh"])
    want = sum(len(d.get("shots", [])) for d in doc["defects"])
    if want == 0 or not any(p.startswith("tur_") for p in pngs):
        gaps.append("kadrlar olinmadi (2-o'tish)")
    gaps.append("ko'z tekshiruvi (vision.json) hali qo'shilmagan")
    katta = sum(1 for d in items if int(d["sev"]) >= 3)
    verdict = "XATO BOR (%d ta KATTA)" % katta if katta else "TEKSHIRILMAGAN"
    L0 = ["**Hukm: %s**" % verdict, ""]
    if gaps:
        L0.append("Tekshirilmagan qismlar: " + "; ".join(gaps) + ".")
    L0 += ["", "## Qamrov", "", "| detektor | tekshirildi |", "|---|---|"]
    for k, name in COVERAGE:
        L0.append("| %s | %s |" % (name, cov.get(k, "0 = TEKSHIRILMAGAN")))
    L = ["# Xarita kamchiliklari hisoboti", "",
         "Versiya %s, qatlamlar %s (map-only %s). Grafika: eng yuqori (quality=3, 1600x900, GL)." % (doc.get("version"), doc.get("layers"), doc.get("map_layers")),
         "Rasmlar: `%s`" % shot_dir, ""] + L0 + ["",
         "## Turlar bo'yicha", "", "| tur | joylar | jami | egasi |", "|---|---|---|---|"]
    for k, v in sorted(by_cat.items(), key=lambda kv: -kv[1][0]):
        L.append("| %s (`%s`) | %d | %d | %s |" % (v[2], k, v[0], v[1], v[3]))
    for owner in ["map", "buildings", "wow", "game"]:
        mine = [d for d in items if d["owner"] == owner]
        if not mine:
            continue
        L += ["", "## %s" % OWNERS[owner], ""]
        for i, d in enumerate(mine[:150], 1):
            pos = "x=%.1f y=%.1f z=%.1f" % tuple(d["pos"]) if d.get("pos") else "-"
            shots = ", ".join("`%s`" % s for s in d.get("shots", [])) or "-"
            sev = {3: "KATTA", 2: "o'rta", 1: "mayda"}.get(int(d["sev"]), "?")
            L.append("%d. **%s** [%s] %s — %s%s; rasm: %s" % (i, d["title"], sev, pos, d["info"], " (x%d)" % d["n"] if d["n"] > 1 else "", shots))
        if len(mine) > 150:
            L.append("... yana %d ta (defects.json da)" % (len(mine) - 150))
    L += ["", "## Ko'zdan kechirish (Claude, har rasm)", "",
          "Har rasmni `.claude/skills/map-defect-hunter/vision-checklist.md` bo'yicha ko'rib chiqing va topilganini "
          "`vision.json` ga yozing, keyin `defect_report.py --merge-vision` bilan qo'shing.", ""]
    for p in pngs:
        L.append("- [ ] `%s`" % p)
    L += ["", "## Inventar (sahnadagi eng ko'p turlar)", ""]
    for k, n, ab in doc.get("inventory", [])[:40]:
        L.append("- %s: %d (%s m)" % (k, n, ab))
    os.makedirs(os.path.dirname(out_md) or ".", exist_ok=True)
    with open(out_md, "w", encoding="utf-8") as f:
        f.write("\n".join(L) + "\n")
    allj = {"version": doc.get("version"), "items": items}
    with open(os.path.join(share or ddir, "defects_all.json"), "w", encoding="utf-8") as f:
        json.dump(allj, f, ensure_ascii=False, indent=1)
    if share:
        shutil.copy(out_md, os.path.join(share, "HISOBOT.md"))
    print("items=%d cats=%d -> %s" % (len(items), len(by_cat), out_md))
    return items


def merge_vision(share, out_md):
    """vision.json ([{shot, title, owner, sev, where, info}]) ni defects_all.json va hisobotga qo'shadi."""
    with open(os.path.join(share, "vision.json"), encoding="utf-8") as f:
        vis = json.load(f)
    L = ["", "## Ko'z bilan topilganlar (vision review)", ""]
    for i, v in enumerate(sorted(vis, key=lambda v: -int(v.get("sev", 2))), 1):
        L.append("%d. **%s** [%s] egasi: %s — %s; joy: %s; rasm: `%s`" % (
            i, v["title"], {3: "KATTA", 2: "o'rta", 1: "mayda"}.get(int(v.get("sev", 2))), v["owner"], v.get("info", ""), v.get("where", "-"), v["shot"]))
    for path in (out_md, os.path.join(share, "HISOBOT.md")):
        with open(path, "a", encoding="utf-8") as f:
            f.write("\n".join(L) + "\n")
    katta = sum(1 for v in vis if int(v.get("sev", 2)) >= 3 and not v["title"].startswith("NOT ASSESSED"))
    na = sum(1 for v in vis if v["title"].startswith("NOT ASSESSED"))
    with open(os.path.join(share, "defects_all.json"), encoding="utf-8") as f:
        allj = json.load(f)
    det_katta = sum(1 for d in allj["items"] if int(d["sev"]) >= 3)
    v = "XATO BOR" if katta + det_katta else ("TEKSHIRILMAGAN (%d ta NOT ASSESSED)" % na if na else "TOZA (detektor qamrovini yuqorida tekshiring)")
    for path in (out_md, os.path.join(share, "HISOBOT.md")):
        with open(path, "a", encoding="utf-8") as f:
            f.write("\n**Yakuniy hukm (ko'z tekshiruvidan keyin): %s**\n" % v)
    allj["vision"] = vis
    with open(os.path.join(share, "defects_all.json"), "w", encoding="utf-8") as f:
        json.dump(allj, f, ensure_ascii=False, indent=1)
    print("vision items=%d verdict=%s" % (len(vis), v))


def selftest():
    import tempfile
    t = tempfile.mkdtemp()
    rng = np.random.default_rng(1)
    a = (rng.random((288, 512, 3)) * 60 + 60).astype(np.uint8)   # shovqinli "shahar"
    a[:60] = [120, 170, 230]                                       # osmon
    a[100:148, 200:280] = 250                                      # oq quti
    a[200:216, 10:30] = [255, 0, 255]                              # magenta
    a[230:288, 300:420] = 0                                        # qora teshik
    p = os.path.join(t, "x.png")
    Image.fromarray(a).save(p)
    cats = {c for c, _, _ in image_checks(p)}
    assert {"oq_quti", "magenta", "qora_teshik"} <= cats, cats
    b = (rng.random((288, 512, 3)) * 60 + 60).astype(np.uint8)
    b[:60] = [120, 170, 230]
    p2 = os.path.join(t, "ok.png")
    Image.fromarray(b).save(p2)
    assert image_checks(p2) == [], image_checks(p2)
    print("selftest ok")


if __name__ == "__main__":
    if sys.argv[1:] == ["--selftest"]:
        selftest()
    elif len(sys.argv) >= 2 and sys.argv[1] == "--merge-vision":
        merge_vision(sys.argv[2], sys.argv[3])
    else:
        build(sys.argv[1], sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else None)
