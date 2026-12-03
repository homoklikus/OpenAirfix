#!/usr/bin/env python3
"""OpenAirfix - konwersja tekstur GtIm (*.gti) do PNG.
Plik zawiera kilka chunków 'Imag' (ta sama grafika w różnych formatach):
  typ 3: 8 bpp indeks + paleta 256xRGBX     typ 4: 8 bpp indeks + 8 bpp alfa (hipoteza)
  typ 7: 24 bpp, bajty R,G,B               typ 8: 32 bpp, bajty B,G,R,A
  typ 6: tylko czcionki (do zbadania)
Każdy blok pikseli zawiera łańcuch mipmap (pole 'mips'). Eksportujemy poziom 0
z wersji truecolor (7/8). Kolejność kanałów potwierdzona w Etapie 1 (docs/FILE_FORMATS.md).
Użycie: gti2png.py WEJ.gti WYJ.png  |  gti2png.py --info WEJ.gti"""
import struct, sys
from PIL import Image

def read_images(path):
    b = open(path, 'rb').read()
    if b[:4] != b'GtIm':
        raise ValueError('brak sygnatury GtIm')
    o, imgs = 8, []
    while o + 8 <= len(b):
        tag = b[o:o + 4]; size = struct.unpack_from('<I', b, o + 4)[0]
        if tag == b'Imag':
            typ, w, h, palcount, mips = struct.unpack_from('<5I', b, o + 8)
            imgs.append(dict(type=typ, w=w, h=h, pal=palcount, mips=mips,
                             data=b[o + 28:o + 8 + size]))
        o += 8 + size
    return imgs

def to_image(img, swap_rb=None):
    # Airfix: typ 8 (argb8888) = B,G,R,A; typ 7 (rgb888) = R,G,B (korekta Etapu 1)
    if swap_rb is None:
        swap_rb = img['type'] == 8
    w, h, t, d = img['w'], img['h'], img['type'], img['data']
    if t == 8:
        im = Image.frombytes('RGBA', (w, h), d[:w * h * 4])
        if swap_rb:
            b_, g, r, a = im.split(); im = Image.merge('RGBA', (r, g, b_, a))
    elif t == 7:
        im = Image.frombytes('RGB', (w, h), d[:w * h * 3])
        if swap_rb:
            b_, g, r = im.split(); im = Image.merge('RGB', (r, g, b_))
    else:
        raise ValueError(f'typ {t} nieobsługiwany')
    return im

if __name__ == '__main__':
    if sys.argv[1] == '--info':
        for i in read_images(sys.argv[2]):
            print({k: v for k, v in i.items() if k != 'data'}, len(i['data']))
    else:
        imgs = [i for i in read_images(sys.argv[1]) if i['type'] in (7, 8)]
        to_image(imgs[0]).save(sys.argv[2]); print('zapisano', sys.argv[2])
