# OpenAirfix Rozszerzona — Etap 294 (E9) [rozszerzenie, zasób własny]
# Tekstury krytego basenu (kafle niecki, posadzka, ściany, sufit, okna, woda, drobne elementy) — generowane tym
# skryptem, bez cudzych obrazów.   python3 tekstury_basen.py <katalog>
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

OUT = Path(sys.argv[1] if len(sys.argv) > 1 else "tex_basen")
OUT.mkdir(parents=True, exist_ok=True)
rng = random.Random(294)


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
            d.line([(x + gw, y + gw), (x + cell - 2, y + gw)], fill=tuple(min(255, v + 18) for v in c))   # połysk
    noise(img, 3)
    img.save(OUT / f"{name}.png")


tiles("kafle_niecka", (70, 150, 196), (210, 222, 228), cell=16)          # niecka: drobne błękitne kafle
tiles("kafle_pas", (24, 50, 110), (190, 205, 215), cell=16)              # pas toru na dnie
tiles("kafle_posadzka", (226, 222, 208), (150, 146, 136), cell=32)       # plaża: jasne kafle
tiles("kafle_sciana", (206, 228, 236), (160, 170, 176), cell=32)         # pas kafli na ścianie

# ściana malowana (górna część), sufit z paneli, okna (matowe szkło w szprosach)
img = Image.new("RGB", (256, 256), (232, 236, 226))
noise(img, 4)
img.filter(ImageFilter.GaussianBlur(0.8)).save(OUT / "sciana.png")
img = Image.new("RGB", (256, 256), (238, 240, 236))
d = ImageDraw.Draw(img)
for k in range(0, 256, 64):
    d.line([(k, 0), (k, 256)], fill=(170, 172, 168), width=3)
    d.line([(0, k), (256, k)], fill=(170, 172, 168), width=3)
noise(img, 3)
img.save(OUT / "sufit.png")
img = Image.new("RGB", (256, 256), (196, 222, 238))
d = ImageDraw.Draw(img)
for y in range(256):
    t = y / 255
    d.line([(0, y), (256, y)], fill=(int(214 - 40 * t), int(232 - 30 * t), int(244 - 16 * t)))
for k in range(0, 256, 64):
    d.rectangle([k, 0, k + 5, 256], fill=(92, 98, 104))
d.rectangle([0, 0, 256, 6], fill=(92, 98, 104))
d.rectangle([0, 250, 256, 256], fill=(92, 98, 104))
d.rectangle([0, 124, 256, 130], fill=(92, 98, 104))
noise(img, 2)
img.save(OUT / "okno.png")
# woda: półprzezroczysta, z jaśniejszymi zmarszczkami
img = Image.new("RGBA", (256, 256), (60, 150, 190, 150))
d = ImageDraw.Draw(img)
r2 = random.Random(5)
for _ in range(90):
    x, y = r2.randint(0, 255), r2.randint(0, 255)
    w = r2.randint(10, 40)
    d.arc([x - w, y - w // 4, x + w, y + w // 4], 200, 340, fill=(190, 230, 245, 190), width=2)
img.filter(ImageFilter.GaussianBlur(0.7)).save(OUT / "woda.png")


def plain(name, c, amp=4, size=64):
    img = Image.new("RGB", (size, size), c)
    noise(img, amp)
    img.save(OUT / f"{name}.png")


plain("metal_chrom", (186, 190, 196))
plain("drewno", (156, 112, 70), amp=10)
plain("plastik_bialy", (236, 236, 232))
plain("plastik_czerwony", (198, 40, 40))
plain("plastik_niebieski", (40, 90, 180))
plain("lampa", (255, 250, 232), amp=2)
plain("ramka", (90, 96, 102))
# lina torowa: na przemian czerwone i białe pływaki
img = Image.new("RGB", (64, 16), (236, 236, 232))
d = ImageDraw.Draw(img)
for k in range(0, 64, 16):
    d.rectangle([k, 0, k + 7, 16], fill=(200, 36, 36))
img.save(OUT / "lina.png")
print("tekstury basenu:", sorted(p.name for p in OUT.iterdir()))
