# OpenAirfix Rozszerzona — Etap 293 (E8) [rozszerzenie, zasób własny]
# Tekstury modelu AcF16 (wzór: General Dynamics F-16 Fighting Falcon) w stylu plastikowego modelu: dwa odcienie
# szarości (góra ciemniejsza, spód jasny), linie paneli i nity, złocista szyba kabiny, kalkomania insygniów.
# Wszystko generowane tym skryptem.   python3 tekstury_f16.py <katalog_tekstur>
import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

OUT = Path(sys.argv[1] if len(sys.argv) > 1 else "tex")
OUT.mkdir(parents=True, exist_ok=True)
rng = random.Random(293)


def paint(base, name, panel=48, size=256):
    img = Image.new("RGB", (size, size), base)
    px = img.load()
    for y in range(size):
        for x in range(size):
            d = rng.randint(-4, 4)
            px[x, y] = tuple(max(0, min(255, c + d)) for c in base)
    img = img.filter(ImageFilter.GaussianBlur(0.6))
    d = ImageDraw.Draw(img)
    dark = tuple(int(c * 0.7) for c in base)
    light = tuple(min(255, int(c * 1.1)) for c in base)
    for k in range(0, size, panel):
        d.line([(k, 0), (k, size)], fill=dark, width=1)
        d.line([(k + 1, 0), (k + 1, size)], fill=light, width=1)
        d.line([(0, k), (size, k)], fill=dark, width=1)
        d.line([(0, k + 1), (size, k + 1)], fill=light, width=1)
    for k in range(0, size, panel):
        for t in range(6, size, 12):
            d.point((k + 4, t), fill=dark)
    img.save(OUT / f"{name}.png")


paint((104, 110, 116), "f16_gora")     # szary średni (góra)
paint((152, 157, 162), "f16_spod")     # szary jasny (spód)
paint((70, 72, 74), "f16_dysza", panel=32)   # dysza i wlot — ciemny metal

# szyba: złocista powłoka (półprzezroczysta) z odblaskiem
img = Image.new("RGBA", (64, 64), (176, 150, 70, 120))
d = ImageDraw.Draw(img)
d.line([(8, 54), (54, 8)], fill=(250, 236, 190, 180), width=4)
img.save(OUT / "szyba_f16.png")

# insygnia: biała gwiazda w niebieskim kole z belkami (czerwony pasek), na przezroczystym tle
S = 256
img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
blue, white, red = (24, 40, 96, 255), (236, 236, 228, 255), (176, 30, 34, 255)
cx, cy, R = S / 2, S / 2, 58
d.rectangle([cx - 120, cy - 24, cx + 120, cy + 24], fill=blue)
d.rectangle([cx - 114, cy - 18, cx + 114, cy + 18], fill=white)
d.rectangle([cx - 114, cy - 5, cx + 114, cy + 5], fill=red)
d.ellipse([cx - R - 6, cy - R - 6, cx + R + 6, cy + R + 6], fill=blue)
pts = []
for i in range(10):
    ang = -math.pi / 2 + i * math.pi / 5
    rr = R - 4 if i % 2 == 0 else (R - 4) * 0.382
    pts.append((cx + rr * math.cos(ang), cy + rr * math.sin(ang)))
d.polygon(pts, fill=white)
img.save(OUT / "insygnia.png")
print("tekstury F-16: f16_gora, f16_spod, f16_dysza, szyba_f16, insygnia")
