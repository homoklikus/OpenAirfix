# OpenAirfix Rozszerzony — niebo z obłokami do tła menu (malowane proceduralnie, PIL + numpy) i złożenie z renderem
#   python3 niebo.py <render_z_przezroczystym_tlem.png> <wyjście.png>
import random, sys
import numpy as np
from PIL import Image, ImageFilter

src, out = sys.argv[1], sys.argv[2]
fg = Image.open(src).convert("RGBA")
W, H = fg.size
hz = int(H * 0.755)   # linia horyzontu (z renderu)
y = np.linspace(0, 1, H)[:, None]
top = np.array([0.20, 0.42, 0.74]); bot = np.array([0.78, 0.86, 0.92])
t = np.clip(y / (hz / H), 0, 1) ** 1.4
sky = (top * (1 - t) + bot * t)[:, None, :].repeat(W, 1)[:, :, :] if False else np.broadcast_to((top * (1 - t) + bot * t)[:, None, :], (H, W, 3)).copy()
rnd = random.Random(3)
cl = np.zeros((H, W), np.float32); sh = np.zeros((H, W), np.float32)
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
s = W / 1920
for k in range(34):
    cy = rnd.uniform(0.05, 0.68) * hz
    scale = (0.25 + 0.75 * (1 - cy / hz)) * 0.62 * s   # bliżej góry (bliżej widza) — większe
    cx = rnd.uniform(-0.1, 1.1) * W
    for j in range(rnd.randint(5, 11)):
        bx = cx + rnd.uniform(-170, 170) * scale
        by = cy + rnd.uniform(-30, 20) * scale
        r = rnd.uniform(40, 95) * scale
        d = ((xx - bx) / (r * 1.25)) ** 2 + ((yy - by) / r) ** 2
        blob = np.clip(1.15 - d, 0, 1)
        cl = np.maximum(cl, blob)
        sh = np.maximum(sh, np.clip(1.15 - (((xx - bx + 0.25 * r) / (r * 1.25)) ** 2 + ((yy - by - 0.35 * r) / r) ** 2), 0, 1))
noise = np.array(Image.effect_noise((W // 4, H // 4), 60).resize((W, H), Image.BICUBIC), np.float32) / 255.0
a = np.clip((cl * 1.6 - 0.35 + (noise - 0.5) * 0.5), 0, 1)
a[int(hz):] = 0
shade = np.clip(sh - cl * 0.55, 0, 1)    # cień od spodu
white = np.array([1.0, 0.98, 0.94]); grey = np.array([0.62, 0.67, 0.74])
ccol = white * (1 - shade[..., None]) + grey * shade[..., None]
img = sky * (1 - a[..., None] * 0.95) + ccol * a[..., None] * 0.95
# lekka mgiełka przy horyzoncie
haze = np.clip(1 - np.abs(y - hz / H) * 9, 0, 1)[:, :, None] * 0.25
img = img * (1 - haze) + np.array([0.86, 0.88, 0.9]) * haze
bg = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2 * s)).convert("RGBA")
bg.alpha_composite(fg)
bg.convert("RGB").save(out)
print("zapisano", out)
