#!/usr/bin/env python3
"""Springen und Jetpack aus den schon vorhandenen Aufnahmen in assets/sfx (Herkunft siehe CREDITS.txt):
loop_jet (Triebwerk der AURORA, höher gestimmt, mit Feuer), jet_start, jump_0..2, land_0..2.   python3 tools/build_jetpack.py"""
import os
import numpy as np, soundfile as sf
from scipy.signal import butter, resample, sosfilt

D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "sfx", "")
SR = 44100


def rd(n):
    x, r = sf.read(D + n + ".wav", dtype="float32", always_2d=True)
    assert r == SR, n
    return x.mean(1)


def flt(x, f, art, o=2): return sosfilt(butter(o, f, art, fs=SR, output="sos"), x)
def pit(x, k): return resample(x, int(len(x) / k)).astype(np.float32)
def db(x, z): return x * (10 ** (z / 20) / (np.sqrt((x ** 2).mean()) + 1e-9))


def ab(x, auf, tau):
    t = np.arange(len(x)) / SR
    return x * np.clip(t / auf, 0, 1) * np.exp(-np.maximum(t - auf, 0) / tau)


def schreib(n, x, spitze=0.8):
    m = np.abs(x).max()
    if m > spitze:
        x = np.tanh(x / m * 1.2) / np.tanh(1.2) * spitze
    e = min(int(0.01 * SR), len(x) // 4)
    if not n.startswith("loop"):
        x[-e:] *= np.linspace(1, 0, e)
    sf.write(D + n + ".wav", x, SR, subtype="PCM_16")
    print(n, round(len(x) / SR, 2), "s")


# Dauerton: gleichmäßiger Teil des Startgeräuschs, höher und ohne Bassgrollen, dazu knatterndes Feuer
a = pit(rd("launch")[int(3.2 * SR):int(10.0 * SR)], 1.42)
a = flt(flt(a, 110, "high"), 6500, "low")
h = np.sqrt(np.convolve(a ** 2, np.ones(SR // 3) / (SR // 3), "same") + 1e-9)
a = db(a / h, -17)
b = db(flt(rd("loop_fire")[:len(a)], 700, "high"), -26)
x = a + b
n, u = int(3.6 * SR), int(0.7 * SR)
y = x[:n + u].copy()
w = np.linspace(0, np.pi / 2, u)
y[:u] = y[:u] * np.sin(w) + y[n:n + u] * np.cos(w)
schreib("loop_jet", y[:n])
# Zünden: kurzer Stoß
s = flt(rd("loop_steam")[SR:int(1.5 * SR)], 250, "high")
k = pit(rd("launch")[int(4 * SR):int(5 * SR)], 1.8)[:len(s)]
schreib("jet_start", ab(db(s, -17)[:len(k)] + db(flt(k, 150, "high"), -15), 0.012, 0.10))
for i in range(3):
    # Absprung: Abdrücken und Stoff; Landung: beide Sohlen kurz nacheinander, darunter ein dumpfer Schlag
    r = rd("rascheln_%d" % i)
    r = ab(flt(flt(r, 350, "high"), 5200, "low")[:int(0.38 * SR)], 0.03, 0.09)
    g = pit(rd("step_gravel_%d" % i), 1.12)[:len(r)]
    g = np.pad(g, (0, len(r) - len(g)))
    schreib("jump_%d" % i, db(r, -25) + db(g, -29))
    l = np.zeros(int(0.5 * SR), np.float32)
    for q, (v, z, t) in enumerate([(0.86, -21, 0.0), (0.92, -23, 0.022 + 0.006 * i)]):
        c = pit(rd("step_gravel_%d" % ((i + 3 * q) % 6)), v)
        o = int(t * SR)
        c = db(c, z)[:len(l) - o]
        l[o:o + len(c)] += c
    p = flt(rd("place_%d" % i), 210, "low")[:len(l)]
    l[:len(p)] += db(ab(p, 0.002, 0.09), -24)
    schreib("land_%d" % i, l)
