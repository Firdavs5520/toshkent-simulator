"""Builds production/master-list.json and .md from tools/masterlist/items_*.txt.

Source syntax (one item per line):
  ## <KOD> | <guruh nomi> | <egasi> | <navbat>     group header (default owner, queue stage)
  <TUR> [@EGA] [~|+] <matn>                       item
  %% <TUR> [@EGA] [~|+] <a1; a2; ...> || <b1; b2; ...>   matrix: every a x b -> "a: b"
TUR: T tuzatish, Q qo'shish, O o'chirish, Z o'zgartirish, K tekshirish.
~ = qisman qilingan, + = bor, lekin sodda. Lines starting with # are comments.
Items are numbered group by group (groups in order of first header). A repeated
header continues its group. Once numbers are approved, add new items ONLY under a new
group header at the end of the last file, so approved numbers never move. Item status lives in production/master-status.tsv
(number<TAB>status<TAB>note), which threads edit; build.py merges it in.
Run: python3 tools/masterlist/build.py
"""
import json, os, re, glob

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
TYPES = {"T": "Tuzatish", "Q": "Qo'shish", "O": "O'chirish", "Z": "O'zgartirish", "K": "Tekshirish"}
OWNERS = {
    "XAR": "Shayxontohur yo'llari (xarita)", "BIN": "Binolar", "OYN": "O'yin (UI, hikoya, ichki joylar, reliz)",
    "HAY": "Haydash, mashinalar, radarlar", "ANI": "Animatsiyalar", "QAH": "Qahramon yaratish",
    "ODM": "Odamlar xilma-xilligi (pauzada)", "YANGI": "Yangi oqim (egasi yo'q)",
}
STAGES = {
    1: "Hozir: qotish, mashinalar, uning fikrlari", 2: "Shayxontohur ideal bo'lguncha",
    3: "Avtobuslar", 4: "Metro", 5: "Shayxontohur ichidagi joylar va hikoya",
    6: "Kundalik hayot, telefon, militsiya, HUD, ovoz", 7: "Fasllar, bayramlar, mayda detallar",
    8: "Boshqa tumanlar (Shayxontohurdan keyin)", 9: "Mobil va do'konlar (eng oxiri)",
}
APPROVED = "2026-12-14 13:49 Firdavs: \"hammasini qil\" (1-2025 hammasi, navbat tartibida)"
ST_MARK = {"~": "qisman", "+": "sodda"}


def parse_head(rest):
    toks = rest.split()
    own, st = None, "yangi"
    while toks and (toks[0].startswith("@") or toks[0] in ST_MARK):
        t = toks.pop(0)
        if t.startswith("@"):
            own = t[1:]
        else:
            st = ST_MARK[t]
    return own, st, " ".join(toks)


def load():
    items, groups, g = [], [], None
    files = sorted(glob.glob(os.path.join(ROOT, "tools/masterlist/items_*.txt")),
                   key=lambda p: int(re.search(r"items_(\d+)", p).group(1)))
    for path in files:
        for ln, raw in enumerate(open(path, encoding="utf-8"), 1):
            line = raw.strip()
            if not line or (line.startswith("#") and not line.startswith("##")):
                continue
            if line.startswith("##"):
                code, name, own, stage = [x.strip() for x in line[2:].split("|")]
                g = next((x for x in groups if x["code"] == code), None)
                if not g:  # a repeated header continues the same group
                    g = {"code": code, "name": name, "owner": own, "stage": int(stage)}
                    groups.append(g)
                continue
            assert g, f"{path}:{ln} item before group"
            matrix = line.startswith("%%")
            if matrix:
                line = line[2:].strip()
            typ = line[0]
            assert typ in TYPES and line[1] == " ", f"{path}:{ln} bad type: {line[:20]}"
            own, st, text = parse_head(line[2:])
            own = own or g["owner"]
            assert own in OWNERS, f"{path}:{ln} bad owner {own}"
            texts = [text]
            if matrix:
                a, b = text.split("||")
                texts = [f"{x.strip()}: {y.strip()}" for x in a.split(";") if x.strip() for y in b.split(";") if y.strip()]
            for t in texts:
                items.append({"n": 0, "g": g["code"], "t": typ, "o": own, "s": st,
                              "q": g["stage"], "x": t})
    order = {g["code"]: k for k, g in enumerate(groups)}
    items.sort(key=lambda i: order[i["g"]])  # stable: file order inside a group
    for k, i in enumerate(items, 1):
        i["n"] = k
    return groups, items


def merge_status(items):
    p = os.path.join(ROOT, "production/master-status.tsv")
    if not os.path.exists(p):
        return
    by = {i["n"]: i for i in items}
    for raw in open(p, encoding="utf-8"):
        if raw.startswith("#") or not raw.strip():
            continue
        parts = raw.rstrip("\n").split("\t")
        n = int(parts[0])
        if n in by:
            by[n]["s"] = parts[1]
            if len(parts) > 2 and parts[2]:
                by[n]["note"] = parts[2]


def main():
    groups, items = load()
    merge_status(items)
    texts = [i["x"].lower() for i in items]
    dup = {t for t in texts if texts.count(t) > 1}
    assert not dup, f"duplicate items: {list(dup)[:5]}"
    out = {"version": 1, "approved": APPROVED, "types": TYPES, "owners": OWNERS, "stages": STAGES,
           "groups": [{"code": g["code"], "name": g["name"]} for g in groups], "items": items}
    with open(os.path.join(ROOT, "production/master-list.json"), "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, separators=(",", ":"))
    md = ["# Master ishlar ro'yxati", "",
          f"TASDIQLANGAN: {APPROVED}.", "",
          f"Jami {len(items)} ta ish. Manba: tools/masterlist/items_*.txt, holat: production/master-status.tsv.",
          "Tur: T tuzatish, Q qo'shish, O o'chirish, Z o'zgartirish, K tekshirish. Navbat = bosqich (1 birinchi).", ""]
    for g in groups:
        gi = [i for i in items if i["g"] == g["code"]]
        md += [f"## {g['code']}. {g['name']} ({gi[0]['n']}-{gi[-1]['n']}, navbat {g['stage']})", ""]
        md += [f"{i['n']}. [{i['t']}] {i['x']} — {i['o']}" + ("" if i["s"] == "yangi" else f" ({i['s']})") for i in gi]
        md.append("")
    open(os.path.join(ROOT, "production/master-list.md"), "w", encoding="utf-8").write("\n".join(md))
    print(len(items), "items,", len(groups), "groups")


if __name__ == "__main__":
    main()
