# OpenAirfix Rozszerzona — Etap 289 (E8) [rozszerzenie, zasób własny]
# Tekstury modelu śmigłowca w stylu plastikowego modelu do sklejania (farba matowa / półmatowa, wytłoczone linie
# paneli, nity, kalkomanie). Wszystko generowane tym skryptem — bez cudzych obrazów.
#   python3 tekstury.py <katalog_wyjściowy>
import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

OUT = Path(sys.argv[1] if len(sys.argv) > 1 else "tekstury")
OUT.mkdir(parents=True, exist_ok=True)
rng = random.Random(289)


def noise(img, amp):
    px = img.load()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            p = px[x, y]
            d = rng.randint(-amp, amp)
            px[x, y] = tuple(max(0, min(255, c + d)) for c in p[:3]) + tuple(p[3:])
    return img


def paint(base, name, panel=64, rivets=True, fabric=False, size=256):
    """farba z linią paneli (wytłoczenie: ciemna linia + jasny brzeg), nitami i szumem pędzla"""
    img = Image.new("RGB", (size, size), base)
    noise(img, 5)
    img = img.filter(ImageFilter.GaussianBlur(0.6))
    d = ImageDraw.Draw(img)
    dark = tuple(int(c * 0.62) for c in base)
    light = tuple(min(255, int(c * 1.12)) for c in base)
    if fabric:
        # płótno na żebrach: delikatne pasy co 16 px (cień i światło żebra)
        for y in range(0, size, 16):
            d.line([(0, y), (size, y)], fill=tuple(int(c * 0.85) for c in base), width=2)
            d.line([(0, y + 2), (size, y + 2)], fill=light, width=1)
    else:
        for k in range(0, size, panel):
            d.line([(k, 0), (k, size)], fill=dark, width=1)
            d.line([(k + 1, 0), (k + 1, size)], fill=light, width=1)
            d.line([(0, k), (size, k)], fill=dark, width=1)
            d.line([(0, k + 1), (size, k + 1)], fill=light, width=1)
        if rivets:
            for k in range(0, size, panel):
                for t in range(4, size, 8):
                    d.point((k + 4, t), fill=dark)
                    d.point((t, k + 4), fill=dark)
    img.save(OUT / f"{name}.png")


# oliwkowa farba armii (Olive Drab w odcieniu farb do modeli), szara spodnia, ciemny metal, guma
paint((92, 92, 58), "oliwka")
paint((92, 92, 58), "oliwka_plotno", fabric=True)
paint((150, 152, 145), "szary", panel=64)
paint((58, 60, 62), "metal", panel=32, rivets=False)
paint((28, 28, 28), "guma", panel=256, rivets=False)

# łopata wirnika: ciemnoszara z żółtą końcówką (wzdłuż osi u: 0 = piasta, 1 = koniec)
img = Image.new("RGB", (128, 16), (55, 57, 58))
noise(img, 4)
d = ImageDraw.Draw(img)
d.rectangle([116, 0, 127, 15], fill=(214, 172, 40))
d.line([(0, 8), (127, 8)], fill=(45, 46, 47))
img.save(OUT / "lopata.png")

# tarcza rozmycia wirnika: przezroczysta, ciemniejsze pierścienie i żółty brzeg (rozmycie żółtych końcówek)
S = 256
img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
px = img.load()
for y in range(S):
    for x in range(S):
        r = math.hypot(x - S / 2 + 0.5, y - S / 2 + 0.5) / (S / 2)
        if r > 1.0:
            continue
        if r > 0.91:
            px[x, y] = (214, 172, 40, 120)
        elif r > 0.12:
            a = int(70 + 30 * math.sin(r * 40))
            px[x, y] = (50, 52, 54, a)
        else:
            px[x, y] = (60, 60, 62, 200)
img.save(OUT / "tarcza.png")

# kalkomania: gwiazda w kole z belkami (styl 1943–47), na przezroczystym tle, z cienkim białym brzegiem folii
S = 256
img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
blue = (22, 38, 92, 255)
white = (236, 236, 228, 255)
cx, cy, R = S / 2, S / 2, 58
# belki
d.rectangle([cx - 118, cy - 22, cx + 118, cy + 22], fill=blue)
d.rectangle([cx - 112, cy - 16, cx + 112, cy + 16], fill=white)
d.ellipse([cx - R - 6, cy - R - 6, cx + R + 6, cy + R + 6], fill=blue)
pts = []
for i in range(10):
    ang = -math.pi / 2 + i * math.pi / 5
    rr = R - 4 if i % 2 == 0 else (R - 4) * 0.382
    pts.append((cx + rr * math.cos(ang), cy + rr * math.sin(ang)))
d.polygon(pts, fill=white)
img.save(OUT / "gwiazda.png")

# szyba kabiny: lekko niebieskawa, półprzezroczysta, z odblaskiem
img = Image.new("RGBA", (64, 64), (150, 185, 195, 110))
d = ImageDraw.Draw(img)
d.line([(8, 54), (54, 8)], fill=(235, 245, 250, 170), width=4)
img.save(OUT / "szyba.png")

# pilot: kurtka i hełmofon
paint((96, 70, 44), "pilot", panel=256, rivets=False)
print("tekstury:", sorted(p.name for p in OUT.iterdir()))

# --- Etap 291: Flettner Fl 282 Kolibri — kamuflaż „splinter” RLM 70/71 na górze, RLM 65 na spodzie, krzyże
def splinter(name, c1, c2, size=256, n=7):
    img = Image.new("RGB", (size, size), c1)
    d = ImageDraw.Draw(img)
    r2 = random.Random(291)
    for _ in range(n):
        x0, y0 = r2.randint(-60, size), r2.randint(-60, size)
        w, h = r2.randint(60, 140), r2.randint(60, 140)
        pts = [(x0, y0), (x0 + w, y0 + r2.randint(-30, 30)), (x0 + w + r2.randint(-40, 40), y0 + h),
               (x0 + r2.randint(-30, 30), y0 + h + r2.randint(-20, 20))]
        d.polygon(pts, fill=c2)
    noise(img, 5)
    img = img.filter(ImageFilter.GaussianBlur(0.5))
    d = ImageDraw.Draw(img)
    for k in range(0, size, 64):
        for (a, b) in (((k, 0), (k, size)), ((0, k), (size, k))):
            d.line([a, b], fill=tuple(int(c * 0.62) for c in c1), width=1)
    img.save(OUT / f"{name}.png")


splinter("rlm7071", (55, 62, 48), (76, 86, 60))
paint((150, 176, 196), "rlm65", panel=64)
paint((60, 58, 52), "wnetrze", panel=256, rivets=False)

# krzyż belkowy (wersja z białymi obrzeżami), przezroczyste tło
S = 128
img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
c, a, b = S / 2, 40, 13
for (k, col_) in ((0, (236, 236, 228, 255)), (5, (18, 18, 18, 255))):
    d.rectangle([c - a + k, c - b + k, c + a - k, c + b - k], fill=col_)
    d.rectangle([c - b + k, c - a + k, c + b - k, c + a - k], fill=col_)
img.save(OUT / "krzyz.png")
print("tekstury Kolibri: rlm7071, rlm65, wnetrze, krzyz")
