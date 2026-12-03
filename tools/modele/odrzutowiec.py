# OpenAirfix Rozszerzona — Etap 293 (E8) [rozszerzenie, zasób własny]
# Dźwięki silnika odrzutowego (syntezowane, bez nagrań): szum strumienia (filtrowany, z niskim pomrukiem) i gwizd
# turbiny (ton z harmonicznymi, częstotliwość rośnie z obrotami). Nazwy próbek jak w modelach gry
# (Sound\Ingame\Models\<typ>\…): engineon i engineidle (pętle), enginestart (rozruch 4 s), enginestop (wybieg 4 s).
#   python3 odrzutowiec.py <katalog_wyjściowy>
import sys
import wave
from pathlib import Path

import numpy as np

SR = 22050
OUT = Path(sys.argv[1] if len(sys.argv) > 1 else "dzwieki")
OUT.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(293)


def lowpass(x, a):
    y = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc += a * (v - acc)
        y[i] = acc
    return y


def jet(n, roar, whine_hz, whine):
    """roar, whine_hz, whine — tablice długości n (głośność szumu, częstotliwość i głośność gwizdu)"""
    noise = rng.standard_normal(n)
    low = lowpass(noise, 0.06) * 3.0           # pomruk strumienia
    mid = lowpass(noise, 0.35) - lowpass(noise, 0.08)   # syk
    ph = np.cumsum(whine_hz) / SR
    tone = sum(np.sin(2 * np.pi * h * ph) / h for h in (1, 2, 3)) * 0.35
    return roar * (low + mid * 0.6) + whine * tone


def save(name, x, loop=False):
    if loop:   # pętla bez trzasku: krótkie przenikanie końca z początkiem
        f = int(0.05 * SR)
        r = np.linspace(0, 1, f)
        x[:f] = x[:f] * r + x[-f:] * (1 - r)
        x = x[:-f]
    x = x / max(1e-6, np.max(np.abs(x))) * 0.85
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


n = 2 * SR
one = np.ones(n)
save("engineon", jet(n, one * 1.0, one * 1250.0, one * 0.35), loop=True)
save("engineidle", jet(n, one * 0.35, one * 620.0, one * 0.55), loop=True)
n = 4 * SR
t = np.arange(n) / SR
k = (t / 4.0) ** 1.4
save("enginestart", jet(n, 0.05 + 0.3 * k, 120.0 + 500.0 * k, 0.15 + 0.4 * k))
k = 1.0 - (t / 4.0) ** 0.6
save("enginestop", jet(n, 0.35 * k, 80.0 + 540.0 * k, 0.55 * k))
print("dźwięki:", sorted(p.name for p in OUT.iterdir()))
