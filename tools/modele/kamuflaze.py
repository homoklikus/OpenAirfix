# OpenAirfix Rozszerzona — Etap 292 (E8) [rozszerzenie, zasób własny]
# Kamuflaże śmigłowców Rozszerzonej — jak katalogi Graphics\Models\<typ>\<kamuflaż> gry: w katalogu kamuflażu leżą
# tekstury o nazwach tekstur modelu (bez przedrostka typu), które zastępują domyślne (OaSkins.apply_skin).
# Domyślny kamuflaż to tekstury modelu („Textures”). Wszystko generowane tym skryptem.
#   python3 kamuflaze.py <katalog_wyjściowy>     → <katalog>/<typ>/<kamuflaż>/<tekstura>.png
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

OUT = Path(sys.argv[1] if len(sys.argv) > 1 else "kamuflaze")
rng = random.Random(292)


def noise(img, amp):
    px = img.load()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            p = px[x, y]
            d = rng.randint(-amp, amp)
            px[x, y] = tuple(max(0, min(255, c + d)) for c in p[:3])
    return img


def panels(img, base, panel=64, rivets=True):
    """linie paneli i nity jak w tekstury.py (wytłoczenie: ciemna linia + jasny brzeg)"""
    size = img.size[0]
    d = ImageDraw.Draw(img)
    dark = tuple(int(c * 0.62) for c in base)
    light = tuple(min(255, int(c * 1.12)) for c in base)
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


def fabric(img, base):
    size = img.size[0]
    d = ImageDraw.Draw(img)
    light = tuple(min(255, int(c * 1.12)) for c in base)
    for y in range(0, size, 16):
        d.line([(0, y), (size, y)], fill=tuple(int(c * 0.85) for c in base), width=2)
        d.line([(0, y + 2), (size, y + 2)], fill=light, width=1)


def blotches(c1, c2, seed, n=6, size=256, soft=True):
    """plamy kamuflażu: zaokrąglone wielokąty drugiego koloru na pierwszym (RAF — miękkie brzegi malowane pędzlem)"""
    img = Image.new("RGB", (size, size), c1)
    d = ImageDraw.Draw(img)
    r = random.Random(seed)
    for _ in range(n):
        cx, cy = r.randint(-40, size + 40), r.randint(-40, size + 40)
        pts = []
        for k in range(9):
            a = k / 9 * 6.2832
            rr = r.randint(40, 95)
            pts.append((cx + rr * __import__("math").cos(a), cy + rr * 0.7 * __import__("math").sin(a)))
        d.polygon(pts, fill=c2)
    if soft:
        img = img.filter(ImageFilter.GaussianBlur(1.2))
    return img


def splinter(c1, c2, seed, size=256, n=7):
    img = Image.new("RGB", (size, size), c1)
    d = ImageDraw.Draw(img)
    r = random.Random(seed)
    for _ in range(n):
        x0, y0 = r.randint(-60, size), r.randint(-60, size)
        w, h = r.randint(60, 140), r.randint(60, 140)
        d.polygon([(x0, y0), (x0 + w, y0 + r.randint(-30, 30)), (x0 + w + r.randint(-40, 40), y0 + h),
                   (x0 + r.randint(-30, 30), y0 + h + r.randint(-20, 20))], fill=c2)
    return img


def finish(img, base, name, typ, skin, panel=64, rivets=True, fab=False):
    noise(img, 5)
    img = img.filter(ImageFilter.GaussianBlur(0.5))
    if fab:
        fabric(img, base)
    else:
        panels(img, base, panel, rivets)
    d = OUT / typ / skin
    d.mkdir(parents=True, exist_ok=True)
    img.save(d / f"{name}.png")


def plain(base, name, typ, skin, **kw):
    finish(Image.new("RGB", (256, 256), base), base, name, typ, skin, **kw)


# --- AcHoverfly (domyślnie Olive Drab armii USA)
# „NavyBlue” — śmigłowce marynarki / straży wybrzeża (HNS-1): całość w ciemnym błękicie morskim
NAVY = (44, 56, 82)
plain(NAVY, "oliwka", "AcHoverfly", "NavyBlue")
plain(NAVY, "oliwka_plotno", "AcHoverfly", "NavyBlue", fab=True)
plain(NAVY, "szary", "AcHoverfly", "NavyBlue")
# „RafCamo” — Hoverfly I w RAF: dark green / dark earth na górze, sky na spodzie
DG, DE, SKY = (62, 74, 48), (102, 84, 56), (186, 192, 160)
finish(blotches(DG, DE, 1, n=10), DG, "oliwka", "AcHoverfly", "RafCamo")
finish(blotches(DG, DE, 2, n=10), DG, "oliwka_plotno", "AcHoverfly", "RafCamo", fab=True)
plain(SKY, "szary", "AcHoverfly", "RafCamo")

# --- AcKolibri (domyślnie splinter RLM 70/71 + RLM 65)
# „GreyRLM74” — szary kamuflaż RLM 74/75 z RLM 76 na spodzie
finish(splinter((76, 80, 86), (100, 102, 112), 74), (76, 80, 86), "rlm7071", "AcKolibri", "GreyRLM74")
plain((178, 188, 198), "rlm65", "AcKolibri", "GreyRLM74")
# „Winter” — zimowe malowanie: biała farba zmywalna na splinterze, prześwity zieleni
w = splinter((55, 62, 48), (76, 86, 60), 291)
wash = Image.new("RGB", w.size, (226, 228, 222))
m = Image.new("L", w.size, 0)
dm = ImageDraw.Draw(m)
r = random.Random(7)
for _ in range(500):
    x, y = r.randint(0, 255), r.randint(0, 255)
    dm.ellipse([x - 14, y - 9, x + 14, y + 9], fill=230)
m = m.filter(ImageFilter.GaussianBlur(3))
w = Image.composite(wash, w, m)
finish(w, (200, 202, 196), "rlm7071", "AcKolibri", "Winter")
plain((206, 210, 212), "rlm65", "AcKolibri", "Winter")

print("kamuflaże:", sorted(str(p.relative_to(OUT)) for p in OUT.rglob("*.png")))

# --- AcF16 (Etap 293; domyślnie dwa odcienie szarości z insygniami USAF)
# „PolishAF” — szare malowanie z szachownicą lotnictwa polskiego zamiast insygniów (kalkomania o tej samej nazwie)
S = 256
img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
white, red = (238, 238, 232, 255), (196, 28, 36, 255)
q = 30   # pół boku pola 2×2 → kwadrat 120 px w środku pasa (pas kalkomanii: v 0.25…0.75 = 128 px wysokości)
x0, y0 = S / 2 - 2 * q, S / 2 - 2 * q
d.rectangle([x0 - 4, y0 - 4, x0 + 4 * q + 4, y0 + 4 * q + 4], fill=white)   # biało-czerwona obwódka
d.rectangle([x0 - 1, y0 - 1, x0 + 4 * q + 1, y0 + 4 * q + 1], fill=red)
for i in range(4):
    for j in range(4):
        d.rectangle([x0 + i * q, y0 + j * q, x0 + (i + 1) * q - 1, y0 + (j + 1) * q - 1],
                    fill=white if (i + j) % 2 == 0 else red)
(OUT / "AcF16" / "PolishAF").mkdir(parents=True, exist_ok=True)
img.save(OUT / "AcF16" / "PolishAF" / "insygnia.png")
# „Aggressor” — niebieski kamuflaż jednostek szkolących walkę powietrzną (plamy dwóch błękitów), spód jasnoszary
AG1, AG2 = (92, 112, 140), (60, 78, 112)
finish(blotches(AG1, AG2, 16, n=9, soft=False), AG1, "f16_gora", "AcF16", "Aggressor", panel=48)
plain((168, 176, 186), "f16_spod", "AcF16", "Aggressor", panel=48)
print("kamuflaże F-16:", sorted(str(p.relative_to(OUT)) for p in (OUT / "AcF16").rglob("*.png")))
