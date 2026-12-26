"""Feine Oberflächen für die Tiere: haut_n.png (RG = Fell, BA = Schuppen, Normalen) und haar.png (R = Haarhöhe, G = Ton je Haar, B = Büschel)."""
import numpy as np, cv2, sys
from numba import njit
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree
N = 512; r = np.random.RandomState(5); ziel = sys.argv[1]
def norm(h, k):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
    l = np.sqrt(gx * gx + gy * gy + 1); return np.clip(-gx / l * .5 + .5, 0, 1), np.clip(-gy / l * .5 + .5, 0, 1)

@njit(cache=True)
def legen(M, n, saat, L0, L1, B0, B1, krumm, hoch, ton, nr):
    """einzelne Haare längs x: an der Wurzel breit, zur Spitze dünn und niedriger; das obere gewinnt"""
    np.random.seed(saat)
    for i in range(n):
        L = np.random.uniform(L0, L1); x0 = np.random.uniform(0, M); y0 = np.random.uniform(0, M); hh = np.random.uniform(0.25, 1.0) ** 0.8; br = np.random.uniform(B0, B1); bg = np.random.normal() * krumm; wl = np.random.normal() * krumm * 0.3; tn = np.random.uniform(0, 1)
        for j in range(int(L)):
            u = j / L; yy = y0 + bg * u * u + wl * np.sin(u * 3.1); p = hh * min(1.0, u * 9) * (1 - u ** 2.6); b = br * (1.15 - 0.85 * u)
            for k in range(-4, 5):
                yi = int(np.floor(yy)) + k; q = p * min(1.0, max(0.0, 1.25 - abs(yi + 0.5 - yy) / b))
                a = yi % M; c = int(x0 + j) % M
                if q > hoch[a, c]: hoch[a, c] = q; ton[a, c] = tn

M = 1024; hoch = np.zeros((M, M), np.float32); ton = np.zeros((M, M), np.float32) + .5
legen(M, 26000, 1, 60, 190, 0.8, 1.5, 5.0, hoch, ton, None)
# Büschel: benachbarte Haare liegen zusammen
yb, xb = np.mgrid[0:M, 0:M]
b = gaussian_filter(r.randn(M, M), (7, 46), mode="wrap"); b2 = gaussian_filter(r.randn(M, M), (18, 80), mode="wrap"); b = np.clip((b / b.std() * .6 + b2 / b2.std() * .4) * .24 + .5, 0, 1)
cv2.imwrite(ziel + "/haar.png", (np.stack([b, ton, np.clip(hoch, 0, 1)], -1) * 255).astype(np.uint8))      # R = Höhe, G = Ton, B = Büschel
# Fellnormalen aus denselben Haaren, weich verkleinert
h = cv2.resize(hoch + b.astype(np.float32) * 1.2, (N, N), interpolation=cv2.INTER_AREA); fx, fy = norm(h, 1.1)
y, x = np.mgrid[0:N, 0:N]
# Schuppen: Voronoi auf gestörtem Raster
m = 26; p = np.stack(np.meshgrid(np.arange(m), np.arange(m)), -1).reshape(-1, 2).astype(float); p[:, 0] += (p[:, 1] % 2) * .5; p += r.uniform(-.22, .22, p.shape); p *= N / m
alle = np.concatenate([p + (a * N, b_ * N) for a in (-1, 0, 1) for b_ in (-1, 0, 1)])
d, _ = cKDTree(alle).query(np.stack([x, y], -1).reshape(-1, 2), k=2); e = ((d[:, 1] - d[:, 0]) / (N / m)).reshape(N, N)
s = np.minimum(e, .34) / .34; s = np.sqrt(np.clip(1 - (1 - s) ** 2, 0, 1)); s = gaussian_filter(s, 1.0, mode="wrap") + 0.05 * gaussian_filter(r.randn(N, N), 1.4, mode="wrap") * 4
sx, sy = norm(s, 2.6)
cv2.imwrite(ziel + "/haut_n.png", (np.stack([sx, fy, fx, sy], -1) * 255).astype(np.uint8))      # B=Schuppe x, G=Fell y, R=Fell x, A=Schuppe y
