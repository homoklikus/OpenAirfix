# OpenAirfix Rozszerzona — Etap 295 (E9) [rozszerzenie, zasób własny]
# Tekstury drugiego basenu („basen tropikalny” wg grafiki referencyjnej użytkownika): ciepła hala ze świetlikami
# w dachu, wieża do skoków, brodzik, wyspy z palmami i bunkrami, materace, koła ratunkowe, piłki, kaczka, chorągiewki.
# Generowane tym skryptem, bez cudzych obrazów.   python3 tekstury_basen2.py <katalog>
import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

OUT = Path(sys.argv[1] if len(sys.argv) > 1 else "tex_basen2")
OUT.mkdir(parents=True, exist_ok=True)
rng = random.Random(295)


def noise(img, amp):
    px = img.load()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            p = px[x, y]
            d = rng.randint(-amp, amp)
            px[x, y] = tuple(max(0, min(255, c + d)) for c in p[:3]) + tuple(p[3:])
    return img


def tiles(name, base, grout, cell=32, size=256, var=8, gw=2):
    img = Image.new("RGB", (size, size), grout)
    d = ImageDraw.Draw(img)
    for y in range(0, size, cell):
        for x in range(0, size, cell):
            k = rng.randint(-var, var)
            c = tuple(max(0, min(255, v + k)) for v in base)
            d.rectangle([x + gw, y + gw, x + cell - 1, y + cell - 1], fill=c)
            d.line([(x + gw, y + gw), (x + cell - 2, y + gw)], fill=tuple(min(255, v + 18) for v in c))
    noise(img, 3)
    img.save(OUT / f"{name}.png")


def plain(name, c, amp=4, size=64):
    img = Image.new("RGB", (size, size), c)
    noise(img, amp)
    img.save(OUT / f"{name}.png")


tiles("kafle_niecka", (52, 140, 200), (190, 215, 230), cell=16)        # niecka: błękitne drobne kafle
tiles("kafle_linia", (22, 46, 112), (170, 190, 210), cell=16)          # linie torów na dnie
tiles("kafle_posadzka", (232, 214, 190), (170, 150, 128), cell=32)     # plaża: ciepłe beżowe kafle
tiles("kafle_sciana", (232, 230, 220), (176, 172, 160), cell=32)       # dolny pas ściany
tiles("kafle_pas", (58, 104, 170), (170, 182, 196), cell=32)           # niebieski pas na ścianie
tiles("kafle_brodzik", (96, 176, 214), (200, 225, 235), cell=16)       # brodzik
# ściana malowana: ciepły krem
img = Image.new("RGB", (256, 256), (238, 228, 206))
noise(img, 4)
img.filter(ImageFilter.GaussianBlur(0.8)).save(OUT / "sciana.png")
# dach od spodu: deski
img = Image.new("RGB", (256, 256), (196, 160, 118))
d = ImageDraw.Draw(img)
for y in range(0, 256, 32):
    k = rng.randint(-14, 14)
    d.rectangle([0, y, 256, y + 30], fill=(196 + k, 160 + k, 118 + k))
    d.line([(0, y + 31), (256, y + 31)], fill=(130, 100, 70), width=2)
noise(img, 6)
img.filter(ImageFilter.GaussianBlur(0.6)).save(OUT / "strop.png")
# świetlik: niebo z obłokami w ramach
img = Image.new("RGB", (256, 256), (120, 170, 230))
d = ImageDraw.Draw(img)
for y in range(256):
    t = y / 255
    d.line([(0, y), (256, y)], fill=(int(110 + 50 * t), int(165 + 40 * t), int(228 + 20 * t)))
r2 = random.Random(7)
cl = Image.new("L", (256, 256), 0)
dc = ImageDraw.Draw(cl)
for _ in range(14):
    x, y, w = r2.randint(0, 255), r2.randint(0, 255), r2.randint(14, 34)
    for k in range(4):
        dc.ellipse([x + k * w // 2 - w, y - w // 2, x + k * w // 2 + w, y + w // 2], fill=230)
cl = cl.filter(ImageFilter.GaussianBlur(6))
img = Image.composite(Image.new("RGB", (256, 256), (250, 250, 252)), img, cl)
d = ImageDraw.Draw(img)
for k in range(0, 256, 64):
    d.rectangle([k, 0, k + 5, 256], fill=(110, 116, 122))
    d.rectangle([0, k, 256, k + 5], fill=(110, 116, 122))
img.save(OUT / "swietlik.png")
# okna boczne: niebo z szprosami
img = Image.new("RGB", (256, 256), (150, 195, 240))
d = ImageDraw.Draw(img)
for y in range(256):
    t = y / 255
    d.line([(0, y), (256, y)], fill=(int(140 + 70 * t), int(190 + 45 * t), int(240 + 10 * t)))
for k in range(0, 256, 64):
    d.rectangle([k, 0, k + 6, 256], fill=(70, 80, 96))
d.rectangle([0, 0, 256, 7], fill=(70, 80, 96))
d.rectangle([0, 249, 256, 256], fill=(70, 80, 96))
d.rectangle([0, 124, 256, 130], fill=(70, 80, 96))
noise(img, 2)
img.save(OUT / "okno.png")
# woda: turkusowa, półprzezroczysta, z refleksami
img = Image.new("RGBA", (256, 256), (40, 160, 210, 140))
d = ImageDraw.Draw(img)
for _ in range(120):
    x, y = r2.randint(0, 255), r2.randint(0, 255)
    w = r2.randint(8, 34)
    d.arc([x - w, y - w // 3, x + w, y + w // 3], 200, 340, fill=(200, 240, 250, 200), width=2)
img.filter(ImageFilter.GaussianBlur(0.7)).save(OUT / "woda.png")
plain("stal", (98, 112, 128), amp=5)                 # kratownice dachu
plain("beton", (226, 218, 196), amp=8)               # wieża do skoków, bunkry
plain("bunkier", (128, 126, 112), amp=12)
plain("metal_chrom", (190, 194, 200))
plain("drewno", (160, 108, 62), amp=10)
plain("lampa_klosz", (60, 66, 72), amp=3)
plain("lampa", (255, 244, 214), amp=2)
plain("ramka", (60, 76, 110))
plain("doniczka", (196, 112, 60), amp=8)
plain("trawa", (92, 160, 64), amp=14)
plain("kaczka", (250, 210, 40), amp=4)
plain("dziob", (240, 130, 30), amp=4)
plain("biel", (240, 240, 236))
plain("kratka", (150, 156, 160))
# kratka wentylacyjna
img = Image.new("RGB", (64, 64), (176, 180, 182))
d = ImageDraw.Draw(img)
for y in range(4, 64, 8):
    d.rectangle([3, y, 60, y + 3], fill=(70, 74, 78))
img.save(OUT / "wentylacja.png")
# kora palmy: pierścienie
img = Image.new("RGB", (64, 128), (128, 92, 56))
d = ImageDraw.Draw(img)
for y in range(0, 128, 10):
    d.line([(0, y), (64, y + 3)], fill=(88, 60, 34), width=3)
noise(img, 8)
img.save(OUT / "kora.png")
# liść palmy (alfa): pierzasty liść wzdłuż v
img = Image.new("RGBA", (64, 256), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
for y in range(8, 250, 6):
    t = y / 256
    w = int(30 * math.sin(math.pi * min(1.0, t * 1.05)))
    g = (60 + int(40 * t), 140 + int(30 * t), 50, 255)
    d.line([(32, y), (32 - w, y + 10)], fill=g, width=3)
    d.line([(32, y), (32 + w, y + 10)], fill=g, width=3)
d.line([(32, 0), (32, 256)], fill=(110, 130, 60, 255), width=3)
img.save(OUT / "lisc.png")
# obręcz wyspy (dmuchana): piaskowa z jaśniejszym pasem
img = Image.new("RGB", (128, 64), (214, 176, 106))
d = ImageDraw.Draw(img)
d.rectangle([0, 26, 128, 38], fill=(236, 206, 140))
noise(img, 5)
img.save(OUT / "obrecz.png")
# materace dmuchane: żeberka
for nm, c in (("materac_czerwony", (214, 40, 44)), ("materac_zolty", (244, 200, 40)), ("materac_niebieski", (44, 80, 200))):
    img = Image.new("RGB", (64, 128), c)
    d = ImageDraw.Draw(img)
    for x in range(0, 64, 13):
        d.rectangle([x, 0, x + 2, 128], fill=tuple(int(v * 0.72) for v in c))
        d.rectangle([x + 4, 0, x + 6, 128], fill=tuple(min(255, int(v * 1.15) + 20) for v in c))
    img.save(OUT / f"{nm}.png")
# koło ratunkowe: 4 czerwone i 4 białe odcinki (u dookoła)
img = Image.new("RGB", (128, 32), (240, 240, 236))
d = ImageDraw.Draw(img)
for k in range(4):
    d.rectangle([k * 32, 0, k * 32 + 15, 32], fill=(220, 40, 40))
img.save(OUT / "kolo.png")
# piłka plażowa: kolorowe kliny (u dookoła)
img = Image.new("RGB", (192, 64), (255, 255, 255))
d = ImageDraw.Draw(img)
for k, c in enumerate([(230, 40, 40), (255, 255, 255), (250, 200, 30), (255, 255, 255), (40, 110, 220), (255, 255, 255)]):
    d.rectangle([k * 32, 0, k * 32 + 31, 64], fill=c)
d.rectangle([0, 0, 192, 4], fill=(250, 250, 250))
d.rectangle([0, 59, 192, 64], fill=(250, 250, 250))
img.save(OUT / "pilka.png")
# chorągiewki: czerwona, biała, niebieska (pasy w u)
img = Image.new("RGB", (96, 16), (250, 250, 250))
d = ImageDraw.Draw(img)
d.rectangle([0, 0, 31, 16], fill=(214, 40, 44))
d.rectangle([64, 0, 96, 16], fill=(40, 80, 180))
img.save(OUT / "choragiewki.png")
# flaga wyspy 1: uproszczona flaga brytyjska; wyspy 2: biała z czerwonym kołem
img = Image.new("RGB", (128, 64), (20, 40, 120))
d = ImageDraw.Draw(img)
for w, c in ((14, (250, 250, 250)), (6, (200, 20, 40))):
    d.line([(0, 0), (128, 64)], fill=c, width=w)
    d.line([(0, 64), (128, 0)], fill=c, width=w)
d.rectangle([52, 0, 76, 64], fill=(250, 250, 250))
d.rectangle([0, 22, 128, 42], fill=(250, 250, 250))
d.rectangle([57, 0, 71, 64], fill=(200, 20, 40))
d.rectangle([0, 26, 128, 38], fill=(200, 20, 40))
img.save(OUT / "flaga_1.png")
img = Image.new("RGB", (128, 64), (250, 250, 250))
d = ImageDraw.Draw(img)
d.ellipse([45, 13, 83, 51], fill=(200, 20, 40))
img.save(OUT / "flaga_2.png")
# zegar
img = Image.new("RGB", (128, 128), (60, 60, 64))
d = ImageDraw.Draw(img)
d.ellipse([4, 4, 124, 124], fill=(246, 246, 242))
for k in range(12):
    a = k * math.pi / 6
    d.line([(64 + 50 * math.sin(a), 64 - 50 * math.cos(a)), (64 + 58 * math.sin(a), 64 - 58 * math.cos(a))], fill=(30, 30, 30), width=4)
d.line([(64, 64), (64 + 28, 64 - 20)], fill=(20, 20, 20), width=5)
d.line([(64, 64), (64 - 8, 64 - 48)], fill=(20, 20, 20), width=3)
img.save(OUT / "zegar.png")
# kinkiet
img = Image.new("RGB", (64, 64), (255, 236, 196))
d = ImageDraw.Draw(img)
d.rectangle([0, 0, 64, 6], fill=(120, 100, 70))
d.rectangle([0, 58, 64, 64], fill=(120, 100, 70))
img.save(OUT / "kinkiet.png")
print("tekstury basenu 2:", len(list(OUT.iterdir())))

# --- Etap 295b: bliżej grafiki referencyjnej — refleksy świetlne (kaustyki) na dnie, nasycona woda, ciepłe kafle ścian
import numpy as np


def caustics(size, n, seed, width):
    """sieć jasnych linii (krawędzie komórek Woronoja, kafelkowalna) — wartości 0…1"""
    r = np.random.default_rng(seed)
    pts = r.random((n, 2)) * size
    pts = np.concatenate([pts + np.array([dx, dy]) * size for dx in (-1, 0, 1) for dy in (-1, 0, 1)])
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    d = np.sqrt((xx[..., None] - pts[:, 0]) ** 2 + (yy[..., None] - pts[:, 1]) ** 2)
    d.sort(axis=2)
    e = d[..., 1] - d[..., 0]
    return np.clip(1.0 - e / width, 0.0, 1.0) ** 1.5


c = caustics(256, 70, 11, 4.0)
base = np.array(Image.open(OUT / "kafle_niecka.png").convert("RGB"), dtype=np.float32)
base = base * np.array([0.78, 0.92, 1.0]) + c[..., None] * np.array([120, 110, 70])
Image.fromarray(np.clip(base, 0, 255).astype(np.uint8)).save(OUT / "kafle_niecka.png")
base = np.array(Image.open(OUT / "kafle_brodzik.png").convert("RGB"), dtype=np.float32)
base = base + c[..., None] * np.array([90, 80, 50])
Image.fromarray(np.clip(base, 0, 255).astype(np.uint8)).save(OUT / "kafle_brodzik.png")
# woda: turkus, przezroczystość ~45 %, jaśniejsza sieć refleksów na powierzchni
c2 = caustics(256, 50, 23, 3.5)
w = np.zeros((256, 256, 4), dtype=np.float32)
w[..., 0], w[..., 1], w[..., 2], w[..., 3] = 26, 168, 214, 118
w[..., :3] += c2[..., None] * np.array([200, 80, 40])
w[..., 3] += c2 * 110
Image.fromarray(np.clip(w, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.6)).save(OUT / "woda.png")
# ściana: górna część też w kaflach (kremowe, większe), jak na grafice
tiles("sciana", (238, 228, 204), (196, 184, 160), cell=32)
tiles("kafle_sciana", (226, 214, 190), (176, 162, 138), cell=32)
tiles("obrzeze", (40, 92, 168), (150, 170, 190), cell=16)          # niebieska krawędź niecki na plaży
img = Image.new("RGB", (64, 64), (150, 156, 160))
d = ImageDraw.Draw(img)
for x in range(2, 64, 6):
    d.rectangle([x, 0, x + 2, 64], fill=(70, 76, 80))
img.save(OUT / "kratka.png")
print("Etap 295b: kaustyki, woda, kafle ścian, obrzeże")
