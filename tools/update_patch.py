#!/usr/bin/env python3
"""Yamoq (patch) yangilanishi: yangi exe ni bo'laklarga ajratadi va eskisida yo'q bo'laklarni blobga yozadi.

Bo'laklash (scripts/updater.gd dagi _segments bilan bir xil bo'lishi shart):
  exe = dvijok qismi + ichiga qo'yilgan PCK (oxirida u64 pck_size + "GDPC").
  Har bir PCK fayli ma'lumoti alohida bo'lak; orasidagi bo'shliqlar (sarlavha, to'ldirish,
  katalog, oxirgi 12 bayt, dvijok) ham alohida bo'lak. Bo'lak nomi = sha256 ning 32 belgisi.
O'yin o'z exe sidan bo'laklarni xesh bo'yicha topib ko'chiradi, yo'qlarini blobdan oladi,
natijani exe_sha256 bilan tekshiradi. Eski versiyalardan biror bo'lak yetishmasa: to'liq zip.

Ishlatish: update_patch.py NEW_EXE OLD_EXE OUT_DIR BASE_URL
Natija: OUT_DIR/patch.json, OUT_DIR/blob_NN, stdout ga latest.json uchun JSON qismi.
"""
import hashlib, json, os, struct, sys

PART = 40 * 1024 * 1024
PIECE = 1024 * 1024   # katta bo'laklar 1 MB lik qismlarga: exe sarlavhasi (PE bo'limi hajmi) o'zgarsa faqat 1 MB tushadi


def _split(segs):
    out = []
    for o, s in segs:
        while s > PIECE:
            out.append((o, PIECE))
            o += PIECE
            s -= PIECE
        out.append((o, s))
    return out


def segments(path):
    """[(offset, length)] butun faylni qoplaydi, har biri <= PIECE."""
    return _split(_raw_segments(path))


def _raw_segments(path):
    n = os.path.getsize(path)
    with open(path, "rb") as f:
        f.seek(n - 12)
        size, magic = struct.unpack("<Q4s", f.read(12))
        if magic != b"GDPC":
            return [(0, n)]
        start = n - 12 - size
        f.seek(start)
        if f.read(4) != b"GDPC":
            return [(0, n)]
        f.seek(start + 20)
        flags, = struct.unpack("<I", f.read(4))
        base, dir_ofs = struct.unpack("<QQ", f.read(16))
        if flags & 1 or not flags & 2:   # shifrlangan yoki eski format: bo'laklamaymiz
            return [(0, n)]
        f.seek(start + dir_ofs)
        count, = struct.unpack("<I", f.read(4))
        regs = []
        for _ in range(count):
            ln, = struct.unpack("<I", f.read(4))
            f.seek(ln, 1)
            ofs, sz = struct.unpack("<QQ", f.read(16))
            f.seek(20, 1)
            if sz > 0:
                regs.append((start + base + ofs, sz))
    regs.sort()
    out, pos = [], 0
    for o, s in regs:
        if o < pos:          # ustma-ust (bo'lmasligi kerak): xavfsiz yo'l, butun fayl
            return [(0, n)]
        if o > pos:
            out.append((pos, o - pos))
        out.append((o, s))
        pos = o + s
    if pos < n:
        out.append((pos, n - pos))
    return out


def seg_hashes(path):
    res = []
    with open(path, "rb") as f:
        for o, s in segments(path):
            f.seek(o)
            h = hashlib.sha256()
            left = s
            while left:
                b = f.read(min(left, 4 << 20))
                h.update(b)
                left -= len(b)
            res.append((o, s, h.hexdigest()[:32]))
    return res


def main():
    new_exe, old_exe, out, base = sys.argv[1:5]
    if not os.path.exists(old_exe):
        print(json.dumps({"patch": ""}))
        sys.stderr.write("patch: oldingi exe yo'q, faqat to'liq zip\n")
        return
    new = seg_hashes(new_exe)
    old = {h for _, _, h in seg_hashes(old_exe)}
    blob_path = os.path.join(out, "blob.bin")
    segs, placed, boff = [], {}, 0
    with open(new_exe, "rb") as f, open(blob_path, "wb") as b:
        for o, s, h in new:
            if h in old:
                segs.append([h, s, -1])
            elif h in placed:
                segs.append([h, s, placed[h]])
            else:
                f.seek(o)
                b.write(f.read(s))
                placed[h] = boff
                segs.append([h, s, boff])
                boff += s
    bsha = hashlib.sha256(open(blob_path, "rb").read()).hexdigest()
    parts = []
    with open(blob_path, "rb") as b:
        i = 0
        while True:
            d = b.read(PART)
            if not d:
                break
            name = "blob_%02d" % i
            open(os.path.join(out, name), "wb").write(d)
            parts.append(base + "/" + name)
            i += 1
    os.remove(blob_path)
    patch = {"segs": segs, "blob_parts": parts, "blob_size": boff, "blob_sha256": bsha,
             "part_size": PART, "exe_size": os.path.getsize(new_exe)}
    with open(os.path.join(out, "patch.json"), "w") as p:
        json.dump(patch, p, separators=(",", ":"))
    psha = hashlib.sha256(open(os.path.join(out, "patch.json"), "rb").read()).hexdigest()
    print(json.dumps({"patch": base + "/patch.json", "patch_sha256": psha, "patch_size": boff}))
    sys.stderr.write("patch: %d bo'lak, %d blobda, blob %.1f MB\n" % (len(segs), len(placed), boff / 1e6))


if __name__ == "__main__":
    main()
