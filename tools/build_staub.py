"""Kachelbares 3D-Rauschen für Staubschwaden (Sandsturm): R = große Ballen, G = feine Wirbel.
Schreibt assets/terrain/staub.png: 8 x 8 Scheiben zu 64 x 64; sandsturm.gd setzt sie beim Start zur 3D-Textur zusammen."""
import os
import numpy as np
from PIL import Image

N = 64
rng = np.random.default_rng(12)
f = np.fft.fftfreq(N) * N
k = np.sqrt(f[:, None, None] ** 2 + f[None, :, None] ** 2 + f[None, None, :] ** 2)


def feld(lo, hi, beta):
    """Rauschen mit Wellenzahlen lo..hi, kachelt in allen Richtungen"""
    amp = np.where((k >= lo) & (k <= hi), np.maximum(k, 1.0) ** (-beta), 0.0)
    x = np.real(np.fft.ifftn(np.fft.fftn(rng.standard_normal((N, N, N))) * amp))
    return x / x.std()


def eben(x):
    """auf 0..1 mit gleichmäßiger Verteilung (Rang), dadurch lassen sich Schwellen im Shader gut einstellen"""
    r = np.empty(x.size)
    r[np.argsort(x, axis=None)] = np.linspace(0, 1, x.size)
    return r.reshape(x.shape)


# Ballen: gefalteter Verlauf (|x|) ergibt runde Köpfe mit scharfen Kehlen, dazu ein weicher Grund
ballen = 1.0 - np.abs(feld(2, 7, 1.6)) * 0.62
klein = 1.0 - np.abs(feld(5, 16, 1.5)) * 0.62
r = eben(feld(1, 4, 1.5) * 0.55 + ballen * 0.9 + klein * 0.35)
g = eben((1.0 - np.abs(feld(3, 8, 1.5))) + 0.35 * (1.0 - np.abs(feld(7, 14, 1.4))))
out = (np.stack([r, g, np.zeros_like(r)], axis=-1) * 255 + 0.5).astype(np.uint8)
bild = np.concatenate([np.concatenate(list(out[z * 8:z * 8 + 8]), axis=1) for z in range(8)], axis=0)
Image.fromarray(bild).save(os.path.join(os.path.dirname(__file__), "..", "assets", "terrain", "staub.png"))
