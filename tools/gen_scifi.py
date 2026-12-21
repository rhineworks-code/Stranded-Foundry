"""Sci-Fi-2100-Texturen: Panzerplatten (Albedo/Normal/Rauheit), Warnstreifen, Holo-Display."""
import numpy as np, math, random
from PIL import Image
from gen_lib import out_path
from gen_pbr import pnoise, fbm, normal_from_h, save, scratches, N

rng = random.Random(11)
# --- Plattenaufteilung (periodisch, rekursiv)
h = np.zeros((N, N)); edge = np.zeros((N, N)); tone = np.zeros((N, N)); bolt = np.zeros((N, N))
rects = []
def split(x, y, w, hh, d):
    if d > 3 or (d > 1 and rng.random() < 0.3) or w < 60 or hh < 60:
        rects.append((x, y, w, hh)); return
    if (w > hh and rng.random() < 0.8) or rng.random() < 0.3:
        c = rng.choice([0.5, 0.33, 0.67]); s = int(w * c)
        split(x, y, s, hh, d + 1); split(x + s, y, w - s, hh, d + 1)
    else:
        c = rng.choice([0.5, 0.33, 0.67]); s = int(hh * c)
        split(x, y, w, s, d + 1); split(x, y + s, w, hh - s, d + 1)
split(0, 0, N, N, 0)
yy, xx = np.mgrid[0:N, 0:N]
for (x, y, w, hh_) in rects:
    m = (xx >= x) & (xx < x + w) & (yy >= y) & (yy < y + hh_)
    dx = np.minimum(xx - x, x + w - 1 - xx); dy = np.minimum(yy - y, y + hh_ - 1 - yy)
    dd = np.minimum(dx, dy).astype(float)
    bev = np.clip(dd / 4.0, 0, 1)
    raise_ = rng.choice([0.0, 0.0, 0.15, -0.1])
    h[m] = (bev * (0.85 + raise_))[m]
    edge[m] = np.clip(1 - dd / 3.0, 0, 1)[m]
    tone[m] = rng.uniform(-0.06, 0.06)
    # Bolzen in den Ecken
    for bx, by in [(x + 8, y + 8), (x + w - 9, y + 8), (x + 8, y + hh_ - 9), (x + w - 9, y + hh_ - 9)]:
        if w > 70 and hh_ > 70:
            r2 = (xx - bx) ** 2 + (yy - by) ** 2
            bm = r2 < 10
            bolt[bm] = 1; h[bm] = 1.0 + (1 - r2[bm] / 10.0) * 0.3
    # Lüftungsschlitze in manchen Platten
    if rng.random() < 0.18 and w > 80 and hh_ > 50:
        for k in range(5):
            sy = y + 14 + k * 8
            if sy + 4 < y + hh_ - 10:
                sm = (xx > x + 14) & (xx < x + w - 14) & (yy >= sy) & (yy < sy + 4)
                h[sm] = 0.3; edge[sm] = 0.7
noise = fbm(40)
sc = scratches(41, 120)
base = 0.62 + tone + (noise - 0.5) * 0.08
wear = edge * (pnoise(120, 42) > 0.45) * 0.35
alb = base + wear * 0.45 - (h < 0.4) * 0.25 + sc * 0.07
grime = np.clip((fbm(43, (4, 12), (0.7, 0.3)) - 0.5) * 0.6, 0, 0.1)
alb = np.clip(alb - grime, 0, 1)
save(np.dstack([alb * 0.98, alb, alb * 1.04]), "scifi_panel")
save(normal_from_h(h * 1.2 + noise * 0.15 - sc * 0.2, 3.0), "scifi_panel_n")
save(np.clip(0.55 - wear * 0.5 + grime * 0.6 - bolt * 0.2 + (noise - 0.5) * 0.1, 0, 1), "scifi_panel_r")

# --- Warnstreifen mit Abnutzung
S = 256
st = (((np.arange(S)[None, :] + np.arange(S)[:, None]) // 32) % 2 == 0)
yel = np.array([0.95, 0.68, 0.1]); blk = np.array([0.07, 0.07, 0.075])
img = np.where(st[:, :, None], yel, blk).astype(float)
wn = np.array(Image.fromarray((pnoise(60, 44) * 255).astype(np.uint8)).resize((S, S)))/255.0
img = img * (0.85 + wn[:, :, None] * 0.25)
chip = (np.array(Image.fromarray((pnoise(150, 45) * 255).astype(np.uint8)).resize((S, S))) / 255.0) > 0.78
img[chip] = img[chip] * 0.4 + 0.25
Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)).save(out_path("tex3d", "hazard.png"))

# --- Holo-Display (für Bildschirme, emissiv)
W, H = 256, 160
d = np.zeros((H, W, 3)); d[:] = [0.01, 0.05, 0.08]
r = np.random.default_rng(3)
cy = np.array([0.3, 0.9, 1.0])
for i in range(6):  # Textbalken
    y = 14 + i * 10; L = r.integers(40, 110)
    d[y:y + 4, 12:12 + L] = cy * 0.8
for i in range(10):  # Balkendiagramm
    hh = r.integers(10, 60)
    d[H - 12 - hh:H - 12, 140 + i * 10:146 + i * 10] = cy if i % 3 else np.array([1.0, 0.6, 0.2])
xs = np.arange(12, 130)
ys = (H - 40 + np.sin(xs * 0.15) * 14 + r.normal(0, 2, len(xs))).astype(int)
for x, y in zip(xs, ys):
    d[y - 1:y + 1, x] = cy
d[2:4, :] = cy * 0.6; d[-4:-2, :] = cy * 0.6; d[:, 2:4] = cy * 0.6; d[:, -4:-2] = cy * 0.6
scan = (np.arange(H) % 3 == 0)[:, None, None] * 0.15
d = np.clip(d - scan, 0, 1)
Image.fromarray((d * 255).astype(np.uint8)).save(out_path("tex3d", "holo_screen.png"))
