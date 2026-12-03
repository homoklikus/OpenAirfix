# OpenAirfix Rozszerzony — tekstury własnego Spitfire'a (menu, później model gry) [zasób własny, PIL]
#   python3 tekstury_spit.py <katalog>
import math, random, sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont
OUT = Path(sys.argv[1]); OUT.mkdir(parents=True, exist_ok=True)
r = random.Random(1940)

def noise(img, amp):
    px = img.load(); w, h = img.size
    for y in range(h):
        for x in range(w):
            p = px[x, y]; d = r.randint(-amp, amp)
            px[x, y] = tuple(max(0, min(255, c + d)) for c in p[:3]) + tuple(p[3:])
    return img

# kamuflaż górny: dark green / dark earth, łagodne plamy, linie paneli i nity
G, E = (62, 74, 44), (112, 92, 58)
img = Image.new("RGB", (512, 512), G)
m = Image.new("L", (512, 512), 0); d = ImageDraw.Draw(m)
for _ in range(9):
    pts = [(r.randint(-60, 572), r.randint(-60, 572)) for _ in range(7)]
    d.polygon(pts, fill=255)
m = m.filter(ImageFilter.GaussianBlur(10)).point(lambda v: 255 if v > 120 else 0).filter(ImageFilter.GaussianBlur(1.5))
img = Image.composite(Image.new("RGB", (512, 512), E), img, m)
d = ImageDraw.Draw(img)
for k in range(0, 512, 64):
    d.line([(k, 0), (k, 512)], fill=(40, 44, 30), width=1)
    d.line([(0, k + 20), (512, k + 20)], fill=(40, 44, 30), width=1)
    for j in range(0, 512, 10):
        d.point((k + 3, j), fill=(150, 150, 120))
noise(img, 6); img.save(OUT / "spit_gora.png")
# spód: sky (duck egg)
img = Image.new("RGB", (256, 256), (186, 196, 168)); d = ImageDraw.Draw(img)
for k in range(0, 256, 64):
    d.line([(k, 0), (k, 256)], fill=(150, 158, 136))
noise(img, 4); img.save(OUT / "spit_spod.png")
# pas tylny kadłuba (sky band)
Image.new("RGB", (32, 32), (186, 196, 168)).save(OUT / "spit_pas.png")
# kokarda typu A1 (żółta obwódka) i B (skrzydła górne)
def roundel(name, rings):
    S = 256; im = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    for f, c in rings:
        rr = S / 2 * f; d.ellipse([S / 2 - rr, S / 2 - rr, S / 2 + rr, S / 2 + rr], fill=c)
    im.save(OUT / f"{name}.png")
Y, B, W, R = (230, 190, 40, 255), (34, 52, 120, 255), (236, 234, 222, 255), (178, 30, 38, 255)
roundel("kokarda_a1", [(1.0, Y), (0.85, B), (0.55, W), (0.3, R)])
roundel("kokarda_b", [(1.0, B), (0.45, R)])
# flaga na stateczniku (fin flash): czerwony, biały, niebieski
im = Image.new("RGBA", (96, 128), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
for i, c in enumerate((R, W, B)):
    d.rectangle([i * 32, 0, i * 32 + 31, 128], fill=c)
im.save(OUT / "flaga_ster.png")
# litery kodu (własne, fikcyjne „OA” i „F”), jasnoszare
def letters(name, txt):
    im = Image.new("RGBA", (256, 128), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    try:
        f = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 110)
    except Exception:
        f = ImageFont.load_default()
    d.text((128, 64), txt, font=f, fill=(196, 198, 190, 255), anchor="mm")
    im.save(OUT / f"{name}.png")
letters("kod_oa", "OA"); letters("kod_f", "F")
for nm, c in (("spinner", (30, 30, 30)), ("smiglo", (22, 22, 22)), ("metal", (120, 118, 110)), ("guma", (24, 24, 24)),
              ("pilot", (90, 70, 50)), ("wydech", (60, 46, 36))):
    noise(Image.new("RGB", (32, 32), c), 4).save(OUT / f"{nm}.png")
Image.new("RGBA", (64, 64), (200, 220, 235, 70)).save(OUT / "szyba.png")
# tarcza śmigła (rozmycie): półprzezroczyste pierścienie
S = 256; im = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
for k in range(10, 128, 6):
    a = 26 + int(20 * math.sin(k * 0.3))
    d.ellipse([128 - k, 128 - k, 128 + k, 128 + k], outline=(30, 30, 30, a), width=4)
d.ellipse([128 - 126, 128 - 126, 128 + 126, 128 + 126], outline=(220, 190, 40, 90), width=5)
im.save(OUT / "tarcza.png")
print("tekstury Spitfire:", len(list(OUT.iterdir())))
