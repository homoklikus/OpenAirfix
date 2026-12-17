# OpenAirfix Rozszerzona — Etap 311 [rozszerzenie, zasób własny]: kamuflaże śmigłowców dla nowych modeli Astry
# (Referencje/Hoverfly_V2, Referencje/Kolibri). Nowe tekstury bazowe to drobne, kafelkowane faktury 512×512 bez linii
# paneli, więc kamuflaż = wzór kolorów z poprzednich kamuflaży (Etap 292, tools/modele/kamuflaze.py) bez linii paneli
# i nitów (filtr medianowy), powiększony do 512, pomnożony przez fakturę nowej tekstury (jasność / średnia jasność).
#   python3 kamuflaze_v2.py <glb typu> <katalog starych kamuflaży typu> <katalog wyjściowy typu>
import io, json, struct, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

glb, old_dir, out_dir = sys.argv[1:4]
b = open(glb, "rb").read()
n = struct.unpack("<I", b[12:16])[0]
j = json.loads(b[20:20 + n])
off = 20 + n
bl = struct.unpack("<I", b[off:off + 4])[0]
bin_ = b[off + 8:off + 8 + bl]
base = {}
for im in j.get("images", []):
    bv = j["bufferViews"][im["bufferView"]]
    o = bv.get("byteOffset", 0)
    base[im["name"]] = Image.open(io.BytesIO(bin_[o:o + bv["byteLength"]])).convert("RGB")
for skin in sorted(Path(old_dir).iterdir()):
    if not skin.is_dir():
        continue
    for f in sorted(skin.glob("*.png")):
        name = f.stem
        if name not in base:
            print("pominięto", skin.name, name, "(brak tekstury w nowym modelu)")
            continue
        bt = base[name]
        pat = Image.open(f).convert("RGB").filter(ImageFilter.MedianFilter(5)).resize(bt.size, Image.BICUBIC)
        pat = pat.filter(ImageFilter.GaussianBlur(1.5))
        g = np.asarray(bt, dtype=np.float32)
        lum = g.mean(axis=2, keepdims=True)
        grain = lum / max(1.0, float(lum.mean()))
        res = np.clip(np.asarray(pat, dtype=np.float32) * grain, 0, 255).astype(np.uint8)
        dst = Path(out_dir) / skin.name
        dst.mkdir(parents=True, exist_ok=True)
        Image.fromarray(res).save(dst / f.name)
        print("kamuflaż", skin.name, name, bt.size)
