"""Feuerwerk aus echten Aufnahmen (ESC-50, nur CC0-Clips von freesound). Aufruf: build_feuerwerk.py <Ordner audio von ESC-50>"""
import os, sys, wave
import numpy as np
from scipy.signal import butter, sosfiltfilt, fftconvolve

SFX = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "sfx")
R = 44100


def lesen(f):
    w = wave.open(os.path.join(sys.argv[1], f))
    return np.frombuffer(w.readframes(w.getnframes()), np.int16) / 32768.0


rng = np.random.default_rng(7)
n = int(R * 1.5)
hall = rng.standard_normal(n) * np.exp(-np.arange(n) / R * 4.2)
hall = sosfiltfilt(butter(2, 1500 / (R / 2), output="sos"), hall)
hall /= np.sqrt((hall ** 2).sum())
STUECKE = [("feuerwerk_0", "2-117615-D-48.wav", 1.86, 3.1, 0.62), ("feuerwerk_1", "2-117615-E-48.wav", 0.70, 1.9, 0.60), ("feuerwerk_2", "2-117615-D-48.wav", 3.52, 4.45, 0.62),
           ("feuerwerk_3", "2-117615-E-48.wav", 3.58, 4.9, 0.60), ("feuerwerk_knistern", "5-160614-B-48.wav", 2.20, 4.35, 0.30)]
for name, f, a, b, pegel in STUECKE:
    x = lesen(f)[int(a * R):int(b * R)].copy()
    k = int(0.004 * R)
    x[:k] *= np.linspace(0, 1, k)
    k = int(0.25 * R)
    x[-k:] *= np.linspace(1, 0, k) ** 2
    x = np.concatenate([x, np.zeros(n)])
    y = x + 0.55 * fftconvolve(x, hall)[:len(x)]
    y = y[:int((b - a + 0.9) * R)]
    y[-k:] *= np.linspace(1, 0, k) ** 2
    y = y / abs(y).max() * pegel
    w = wave.open(os.path.join(SFX, name + ".wav"), "wb")
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
    w.writeframes((y * 32767).astype(np.int16).tobytes()); w.close()
    print(name, round(len(y) / R, 2), "s", round(float(np.sqrt((y ** 2).mean())), 3))
