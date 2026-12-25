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
# Haardichte: Höhe je Haar (Punkte mit Kuppe) und Tönung
M = 256; p = r.uniform(0, M, (5200, 2)); hh = r.uniform(.25, 1, 5200) ** .8; alle = np.concatenate([p + (a * M, b * M) for a in (-1, 0, 1) for b in (-1, 0, 1)])
y, x = np.mgrid[0:M, 0:M]; d, i = cKDTree(alle).query(np.stack([x, y], -1).reshape(-1, 2)); i = i % 5200
haar = np.clip(hh[i] * np.clip(1.25 - d / 2.4, 0, 1), 0, 1).reshape(M, M); ton = r.uniform(0, 1, 5200)[i].reshape(M, M)
cv2.imwrite(ziel + "/haar.png", (np.stack([np.zeros((M, M)), ton, haar], -1) * 255).astype(np.uint8))
