"""Feine Oberflächen für die Tiere: RG = Fell, BA = Schuppen (Normalen), dazu eine Dichtekarte für Fellhaare."""
import numpy as np, cv2, sys
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree
N = 512; r = np.random.RandomState(5); ziel = sys.argv[1]
def norm(h, k):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
    l = np.sqrt(gx * gx + gy * gy + 1); return np.clip(-gx / l * .5 + .5, 0, 1), np.clip(-gy / l * .5 + .5, 0, 1)
# Fell: Strähnen längs x, leicht wellig
h = np.zeros((N, N))
for s, sx, sy, g in ((1, 26, 1.0, 1.0), (2, 14, 0.7, 0.6), (3, 40, 2.4, 1.5)):
    q = gaussian_filter(r.randn(N, N), (sy, sx), mode="wrap"); h += q / q.std() * g
y, x = np.mgrid[0:N, 0:N]; w = 5 * np.sin(x / N * 2 * np.pi * 2) + 3 * np.sin(x / N * 2 * np.pi * 5 + 1)
h = cv2.remap(np.tile(h, (3, 3)).astype(np.float32), (x + N).astype(np.float32), (y + N + w).astype(np.float32), cv2.INTER_CUBIC)
fx, fy = norm(h, 0.22)
# Schuppen: Voronoi auf gestörtem Raster
m = 26; p = np.stack(np.meshgrid(np.arange(m), np.arange(m)), -1).reshape(-1, 2).astype(float); p[:, 0] += (p[:, 1] % 2) * .5; p += r.uniform(-.22, .22, p.shape); p *= N / m
alle = np.concatenate([p + (a * N, b * N) for a in (-1, 0, 1) for b in (-1, 0, 1)])
d, _ = cKDTree(alle).query(np.stack([x, y], -1).reshape(-1, 2), k=2); e = ((d[:, 1] - d[:, 0]) / (N / m)).reshape(N, N)
s = np.minimum(e, .34) / .34; s = np.sqrt(np.clip(1 - (1 - s) ** 2, 0, 1)); s = gaussian_filter(s, 1.0, mode="wrap") + 0.05 * gaussian_filter(r.randn(N, N), 1.4, mode="wrap") * 4
sx, sy = norm(s, 2.6)
cv2.imwrite(ziel + "/haut_n.png", (np.stack([sx, fy, fx, sy], -1) * 255).astype(np.uint8))      # B=Schuppe x, G=Fell y, R=Fell x, A=Schuppe y
# Haare: einzelne Strähnen längs x, zu den Spitzen dünner. R = Höhe, G = Tönung je Haar, B = Büschel
M = 512; hoch = np.zeros((M, M), np.float32); ton = np.zeros((M, M), np.float32) + .5
for i in range(5200):
    L = int(r.uniform(50, 150)); x0, y0 = r.uniform(0, M, 2); hh = r.uniform(.30, 1.0) ** .7; br = r.uniform(1.0, 1.9); bg = r.uniform(-7, 7); wl = r.uniform(-2, 2); tn = r.uniform(0, 1)
    u = np.linspace(0, 1, L); yy = y0 + bg * u * u + wl * np.sin(u * 3.1); xx = (x0 + u * L).astype(int) % M
    p = hh * np.minimum(1, u * 7) * (1 - u ** 3.0)
    for k in range(-2, 3):
        yi = np.floor(yy).astype(int) + k; q = p * np.clip(1.15 - np.abs(yi + .5 - yy) / (br * (1.1 - .6 * u)), 0, 1); yi %= M
        m = q > hoch[yi, xx]; hoch[yi[m], xx[m]] = q[m]; ton[yi[m], xx[m]] = tn
b = gaussian_filter(r.randn(M, M), (9, 34), mode="wrap"); b = np.clip(b / b.std() * .22 + .5, 0, 1)
cv2.imwrite(ziel + "/haar.png", (np.stack([b, ton, np.clip(hoch, 0, 1)], -1) * 255).astype(np.uint8))
