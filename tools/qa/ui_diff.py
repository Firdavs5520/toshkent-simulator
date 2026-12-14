"""Ikki versiya UI suratlarini solishtiradi: o'zgargan piksel ulushi, diff rasm va HISOBOT.md.
argv: yangi_papka eski_papka(bo'sh bo'lishi mumkin) versiya"""
import sys, os
from PIL import Image, ImageChops

new_dir, old_dir, ver = sys.argv[1], sys.argv[2], sys.argv[3]
rows = []
os.makedirs(os.path.join(new_dir, "diff"), exist_ok=True)
for f in sorted(os.listdir(new_dir)):
    if not f.endswith(".png"):
        continue
    a = Image.open(os.path.join(new_dir, f)).convert("RGB")
    op = os.path.join(old_dir, f) if old_dir else ""
    if not op or not os.path.exists(op):
        rows.append((f, "yangi ekran", ""))
        continue
    b = Image.open(op).convert("RGB").resize(a.size)
    # kichik o'lchamda solishtirish: shovqin (daraxt, odamlar) emas, interfeys o'zgarishi ko'rinadi
    sa, sb = a.resize((480, 270)), b.resize((480, 270))
    d = ImageChops.difference(sa, sb).convert("L").point(lambda v: 255 if v > 40 else 0)
    pct = 100.0 * sum(d.histogram()[255:]) / (480 * 270)
    if pct > 1.0:
        side = Image.new("RGB", (960, 270))
        side.paste(sb, (0, 0))
        side.paste(sa, (480, 0))
        red = Image.new("RGB", (480, 270), (255, 40, 40))
        side.paste(red, (480, 0), d.point(lambda v: 110 if v else 0))
        side.save(os.path.join(new_dir, "diff", f.replace(".png", ".jpg")), quality=85)
    rows.append((f, "%.1f%%" % pct, "diff/" + f.replace(".png", ".jpg") if pct > 1.0 else ""))
with open(os.path.join(new_dir, "HISOBOT.md"), "w") as fh:
    fh.write("# UI ekranlari v%s\n\nSolishtirildi: %s\n\n| Ekran | O'zgarish | Diff |\n|---|---|---|\n" % (ver, old_dir or "(oldingi versiya yo'q)"))
    for r in rows:
        fh.write("| %s | %s | %s |\n" % r)
print("ekranlar:", len(rows), "o'zgargan:", sum(1 for r in rows if r[2]))
