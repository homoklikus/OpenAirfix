# OpenAirfix Rozszerzona — Etap 290 (E8) [rozszerzenie, zasób własny]
# Dźwięki śmigłowca (syntezowane, bez nagrań): uderzenia łopat (szum filtrowany z szybkim zanikiem + niski „łomot”)
# w rytmie 3 łopaty × obroty wirnika, buczenie silnika tłokowego (harmoniczne 2. rzędu). Nazwy próbek jak w modelach
# gry (Sound\Ingame\Models\<typ>\…): engineon i engineidle (pętle), enginestart, enginestop.
#   python3 wirnik.py <katalog_wyjściowy> [hoverfly|kolibri]
# Etap 291: profil „kolibri” (Fl 282: 2 wirniki × 2 łopaty — 23 uderzenia / s, silnik gwiazdowy Bramo — wyżej, 110 Hz)
import sys
import wave
from pathlib import Path

import numpy as np

SR = 22050
OUT = Path(sys.argv[1] if len(sys.argv) > 1 else "dzwieki")
OUT.mkdir(parents=True, exist_ok=True)
PROFILE = sys.argv[2] if len(sys.argv) > 2 else "hoverfly"
# uderzenia / s (pełne, jałowe), silnik Hz (pełne, jałowe), częstotliwość „łomotu”
P = {"hoverfly": (18.0, 9.0, 95.0, 60.0, 55.0), "kolibri": (23.0, 11.0, 110.0, 70.0, 70.0)}[PROFILE]
rng = np.random.default_rng(290 if PROFILE == "hoverfly" else 291)


def lowpass(x, a):
    y = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc += a * (v - acc)
        y[i] = acc
    return y


def slaps(times, n, loud=1.0):
    """uderzenia łopat w chwilach `times` (s); głośność może być tablicą"""
    out = np.zeros(n)
    L = int(0.06 * SR)
    t = np.arange(L) / SR
    env = np.exp(-t / 0.012)
    thump = np.sin(2 * np.pi * P[4] * t) * np.exp(-t / 0.03)
    for k, tt in enumerate(times):
        i = int(tt * SR)
        if i >= n:
            break
        g = loud[k] if hasattr(loud, "__len__") else loud
        burst = lowpass(rng.standard_normal(L), 0.25) * env * 0.9 + thump * 0.8
        j = min(n, i + L)
        out[i:j] += g * burst[: j - i]
    return out


def engine(freq, n):
    """buczenie silnika: częstotliwość (tablica Hz) → piłokształtne harmoniczne, lekko filtrowane"""
    ph = np.cumsum(freq) / SR
    x = sum(np.sin(2 * np.pi * h * ph) / h for h in (1, 2, 3, 4, 6))
    return lowpass(x, 0.3) * 0.25


def save(name, x):
    x = x / max(1e-6, np.max(np.abs(x))) * 0.85
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def loop(name, slap_hz, eng_hz, secs, slap_gain):
    n = int(secs * SR)
    period = 1.0 / slap_hz
    times = np.arange(0, secs, period)
    x = slaps(times, n, slap_gain) + engine(np.full(n, eng_hz), n)
    # pętla: ogon ostatniego uderzenia dopisany na początek (bez trzasku na styku)
    save(name, x)


# pełne obroty: 18 uderzeń / s (3 łopaty × 6 obr./s), silnik 95 Hz; jałowy: 9 / s, 60 Hz, ciszej uderzenia
loop("engineon", P[0], P[2], 2.0, 1.0)
loop("engineidle", P[1], P[3], 2.0, 0.55)
# rozruch 4 s (rozruch silnika w grze trwa 4 s): uderzenia od 1 do 9 / s, silnik od 30 do 60 Hz, kaszlnięcia
n = int(4.0 * SR)
t = np.arange(n) / SR
rate = 1.0 + (P[1] - 1.0) * (t / 4.0) ** 1.5
ph = np.cumsum(rate) / SR
times = [t[i] for i in range(1, n) if int(ph[i]) != int(ph[i - 1])]
gain = [0.3 + 0.6 * tt / 4.0 for tt in times]
x = slaps(times, n, gain) + engine(P[3] * 0.5 + P[3] * 0.5 * t / 4.0, n) * (0.3 + 0.7 * t / 4.0)
for c in (0.4, 0.9, 1.5):
    i = int(c * SR)
    x[i:i + 2000] += rng.standard_normal(2000) * np.exp(-np.arange(2000) / 400) * 0.8
save("enginestart", x)
# zatrzymanie 4 s: uderzenia od 9 do 1 / s, wygaszanie
rate = P[1] - (P[1] - 1.0) * (t / 4.0) ** 0.7
ph = np.cumsum(rate) / SR
times = [t[i] for i in range(1, n) if int(ph[i]) != int(ph[i - 1])]
gain = [0.6 * (1.0 - tt / 4.0) + 0.05 for tt in times]
x = slaps(times, n, gain) + engine(P[3] - (P[3] - 20.0) * t / 4.0, n) * (1.0 - t / 4.0)
save("enginestop", x)
print("dźwięki:", sorted(p.name for p in OUT.iterdir()))
