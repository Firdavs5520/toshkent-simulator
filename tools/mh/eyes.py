# MH brown eye -> o'zbekcha to'q jigarrang/qora ko'z variantlari (iris piksellari HSV bo'yicha)
import numpy as np, sys
from PIL import Image
src = np.asarray(Image.open("/home/claude/mh/sys/eyes/materials/brown_eye.png").convert("RGBA")).astype(np.float32) / 255
rgb = src[..., :3]; mx = rgb.max(-1); mn = rgb.min(-1); sat = (mx - mn) / np.maximum(mx, 1e-4)
iris = np.clip((sat - 0.18) / 0.15, 0, 1)[..., None]
for name, col, k in [("qora", (0.16, 0.10, 0.07), 0.55), ("jigar", (0.30, 0.18, 0.10), 0.8), ("yongoq", (0.42, 0.30, 0.16), 1.0)]:
    lum = rgb.mean(-1, keepdims=True) / 0.35
    tgt = np.clip(np.array(col)[None, None] * lum * k * 1.6, 0, 1)
    out = rgb * (1 - iris) + tgt * iris
    Image.fromarray((np.concatenate([out, src[..., 3:]], -1) * 255).astype(np.uint8)).save(f"/home/claude/toshkent-simulator/assets/people/hero_mh/eyes/{name}_eye.png")
    Image.fromarray((out * 255).astype(np.uint8)).resize((256, 256)).save(f"/tmp/sh/eye_{name}.png")
