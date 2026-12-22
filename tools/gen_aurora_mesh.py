"""Rumpf der AURORA aus einem Guss: Rumpf, Flügel, Winglets, Leitwerk und Triebwerksgondeln werden als
Distanzfeld weich verschmolzen, vernetzt (Marching Cubes), vereinfacht und auf die exakte Fläche zurückgezogen.
Ausgabe: aurora_hull.bin (Godot-Koordinaten, Nase +X) -> tools/bake_aurora_mesh.gd macht daraus eine .res"""
import sys, struct
import numpy as np
from numba import njit, prange
from scipy.interpolate import PchipInterpolator, CubicSpline
from skimage.measure import marching_cubes
import fast_simplification

#        x     halbe Breite  oben   unten   Mitte y
SEC = np.array([
    [-2.60, 0.400, 0.400, 0.300, 0.000], [-2.20, 0.430, 0.425, 0.315, 0.000], [-1.20, 0.450, 0.440, 0.325, 0.000],
    [0.00, 0.455, 0.450, 0.325, 0.000], [0.80, 0.450, 0.462, 0.325, 0.000], [1.20, 0.435, 0.462, 0.318, 0.000],
    [1.55, 0.400, 0.430, 0.300, -0.005], [1.90, 0.340, 0.350, 0.270, -0.020], [2.25, 0.250, 0.238, 0.210, -0.050],
    [2.50, 0.165, 0.143, 0.145, -0.080], [2.68, 0.080, 0.066, 0.070, -0.098], [2.76, 0.004, 0.004, 0.004, -0.105]])
XT = np.linspace(-2.7, 2.8, 2200)
TAB = np.stack([PchipInterpolator(SEC[:, 0], SEC[:, k], extrapolate=False)(np.clip(XT, -2.6, 2.76)) for k in range(1, 5)], 1)
from scipy.ndimage import gaussian_filter1d
for k in range(4):
    s = gaussian_filter1d(TAB[:, k], 45, mode='nearest')
    w = np.clip((2.45 - XT) / 0.25, 0, 1)       # die Nasenspitze bleibt exakt
    TAB[:, k] = TAB[:, k] * (1 - w) + s * w
# Flügel: z -> Vorderkante x, Hinterkante x, halbe Dicke
ZS = [0.0, 0.35, 0.55, 0.8, 1.05, 1.35, 1.55, 1.72, 1.80]
LE = [1.55, 0.72, 0.05, -0.42, -0.78, -1.18, -1.47, -1.80, -2.02]
TE = [-2.12, -2.12, -2.11, -2.09, -2.07, -2.06, -2.09, -2.17, -2.22]
TH = [0.085, 0.080, 0.070, 0.056, 0.045, 0.034, 0.028, 0.021, 0.015]
ZT = np.linspace(0, 1.9, 800)
WT = np.stack([PchipInterpolator(ZS, a)(np.clip(ZT, 0, 1.8)) for a in (LE, TE, TH)], 1)
# Leitwerk: y -> Vorderkante x, Hinterkante x, halbe Dicke
YS = [0.2, 0.42, 0.6, 0.9, 1.25, 1.5, 1.58]
FL = [-0.55, -1.12, -1.42, -1.72, -2.03, -2.26, -2.42]
FT = [-2.45, -2.45, -2.47, -2.53, -2.61, -2.68, -2.70]
FH = [0.075, 0.066, 0.056, 0.046, 0.036, 0.027, 0.014]
YT = np.linspace(0.2, 1.7, 700)
FTAB = np.stack([PchipInterpolator(YS, a)(np.clip(YT, 0.2, 1.58)) for a in (FL, FT, FH)], 1)


@njit(cache=True, fastmath=True)
def lut(tab, x0, x1, x, k):
    n = tab.shape[0]
    f = (x - x0) / (x1 - x0) * (n - 1)
    if f < 0: f = 0.0
    if f > n - 1.001: f = n - 1.001
    i = int(f); t = f - i
    return tab[i, k] * (1 - t) + tab[i + 1, k] * t


@njit(cache=True, fastmath=True)
def smin(a, b, k):
    h = max(k - abs(a - b), 0.0) / k
    return min(a, b) - h * h * h * k / 6.0


@njit(cache=True, fastmath=True)
def smax(a, b, k):
    return -smin(-a, -b, k)


@njit(cache=True, fastmath=True)
def foil(u):
    # NACA-Dickenverteilung, bei u = 0.3 gleich 1
    if u <= 0: return 0.0
    if u > 1: u = 1.0
    return 10.0 * (0.2969 * np.sqrt(u) - 0.126 * u - 0.3516 * u * u + 0.2843 * u ** 3 - 0.1015 * u ** 4)


@njit(cache=True, fastmath=True)
def blade(h, x, le, te, th):
    c = le - te
    u = (le - x) / c
    if u < 0: return np.sqrt(h * h + (u * c) ** 2)
    if u > 1: return np.sqrt(max(abs(h) - 0.005, 0.0) ** 2 + ((u - 1) * c) ** 2)
    t = th * foil(u) + 0.005 * u
    sl = th * 10 * 0.148 / max(np.sqrt(u), 0.08) / c      # Steigung an der Vorderkante
    return (abs(h) - t) / np.sqrt(1 + sl * sl)


@njit(cache=True, fastmath=True)
def sdf(x, y, z):
    z = abs(z)
    # Rumpf (Superellipse, unten flacher)
    w = lut(TAB_, -2.7, 2.8, x, 0); top = lut(TAB_, -2.7, 2.8, x, 1); bot = lut(TAB_, -2.7, 2.8, x, 2); cy = lut(TAB_, -2.7, 2.8, x, 3)
    yy = y - cy
    if yy >= 0:
        a = z / w; b = yy / top; n = 2.25
    else:
        a = z / w; b = -yy / bot; n = 2.25 + 1.1 * min(b, 1.0)
        n = 3.0 if n > 3.0 else n
    r = (a ** n + b ** n) ** (1.0 / n)
    d = (r - 1.0) * min(w, 0.5 * (top + bot))
    d = max(d, x - 2.76)
    # Flügel mit hochgezogener Spitze (Winglet)
    le = lut(WT_, 0.0, 1.9, z, 0); te = lut(WT_, 0.0, 1.9, z, 1); th = lut(WT_, 0.0, 1.9, z, 2)
    q = max(z - 1.30, 0.0)
    hy = np.sqrt(q * q + 0.0225)
    lift = -0.215 + 0.02 * z + 1.05 * (hy - 0.15)
    slope = 0.02 + 1.05 * q / hy
    g = np.sqrt(1 + slope * slope)
    dw = blade((y - lift) / g, x, le, te, th)
    dw = smax(dw, z - 1.795, 0.02)
    d = smin(d, dw, 0.30)
    # Leitwerk
    fl = lut(FT_, 0.2, 1.7, y, 0); ft = lut(FT_, 0.2, 1.7, y, 1); fh = lut(FT_, 0.2, 1.7, y, 2)
    df = blade(z, x, fl, ft, fh)
    df = smax(smax(df, y - 1.575, 0.03), 0.2 - y, 0.05)
    d = smin(d, df, 0.24)
    # Triebwerksgondeln beidseits des Leitwerks
    t = (x + 2.62) / 1.35
    t = min(max(t, 0.0), 1.0)
    rr = 0.150 * np.sqrt(max(1.0 - t ** 2.6, 0.0)) + 0.002
    dp = np.sqrt((y - 0.330) ** 2 + (z - 0.265) ** 2 + max(x + 1.27, 0.0) ** 2) - rr
    dp = max(dp, -(x + 2.62))
    d = smin(d, dp, 0.16)
    # Heck: glatte Triebwerkswand mit abgerundeter Kante, innen vertieft
    d = smax(d, -(x + 2.55 - 0.05 * max(y - 0.5, 0.0) * 0 ), 0.05) if y < 0.55 else d
    return d


TAB_ = TAB.astype(np.float64); WT_ = WT.astype(np.float64); FT_ = FTAB.astype(np.float64)


@njit(parallel=True, cache=False, fastmath=True)
def grid(xs, ys, zs):
    out = np.empty((xs.size, ys.size, zs.size), np.float32)
    for i in prange(xs.size):
        for j in range(ys.size):
            for k in range(zs.size):
                out[i, j, k] = sdf(xs[i], ys[j], zs[k])
    return out


@njit(parallel=True, fastmath=True)
def grad(P, e):
    G = np.empty((P.shape[0], 4))
    for i in prange(P.shape[0]):
        x, y, z = P[i]
        G[i, 0] = (sdf(x + e, y, z) - sdf(x - e, y, z)) / (2 * e)
        G[i, 1] = (sdf(x, y + e, z) - sdf(x, y - e, z)) / (2 * e)
        G[i, 2] = (sdf(x, y, z + e) - sdf(x, y, z - e)) / (2 * e)
        G[i, 3] = sdf(x, y, z)
    return G


H = 0.0115
xs = np.arange(-2.80, 2.80, H); ys = np.arange(-0.40, 1.62, H); zs = np.arange(-H * 1.5, 1.84, H)
V = grid(xs, ys, zs)
v, f, _, _ = marching_cubes(V, 0.0, spacing=(H, H, H))
v += np.array([xs[0], ys[0], zs[0]])
del V
# nur die halbe Fähre vernetzen, an z = 0 abschneiden und spiegeln -> exakt symmetrisch
c = v[f].mean(1)
f = f[c[:, 2] > 0]
use, inv = np.unique(f, return_inverse=True); v = v[use]; f = inv.reshape(-1, 3)
edge = v[:, 2] < H * 0.75
v[edge, 2] = 0.0
f = f[(np.ptp(v[f][:, :, 2], axis=1) > 0) | (v[f][:, :, 2].max(1) > 0)]
print('roh', len(v), len(f))
v2 = np.concatenate([v, v * [1, 1, -1]]); f2 = np.concatenate([f, f[:, ::-1] + len(v)])
key = np.round(v2 / 1e-5).astype(np.int64)
_, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
v2 = v2[first]; f2 = inv.reshape(-1)[f2]
f2 = f2[(f2[:, 0] != f2[:, 1]) & (f2[:, 1] != f2[:, 2]) & (f2[:, 0] != f2[:, 2])]
target = int(sys.argv[2]) if len(sys.argv) > 2 else 46000
v3, f3 = fast_simplification.simplify(v2.astype(np.float32), f2.astype(np.int32), target_count=target, agg=4)
v3 = v3.astype(np.float64)
for _ in range(3):
    g = grad(v3, 0.002)
    gg = (g[:, :3] ** 2).sum(1)
    step = np.clip(g[:, 3] / np.maximum(gg, 0.2), -0.006, 0.006)
    v3 -= g[:, :3] * step[:, None]
g = grad(v3, 0.004)
n = g[:, :3] / np.maximum(np.linalg.norm(g[:, :3], axis=1, keepdims=True), 1e-6)
# Umlaufsinn: Godot zeichnet Vorderseiten im Uhrzeigersinn
a, b, cc = v3[f3[:, 0]], v3[f3[:, 1]], v3[f3[:, 2]]
fn = np.cross(b - a, cc - a); mn = n[f3].sum(1)
flip = (fn * mn).sum(1) > 0
f3[flip] = f3[flip][:, ::-1]
# Farbe: r = Abstand zur Flügelvorderkante, g = Abstand zur Leitwerksvorderkante (0..0.25 -> 0..1)
az = np.abs(v3[:, 2])
wl = np.interp(az, ZT, WT[:, 0]) - v3[:, 0]
fl = np.interp(v3[:, 1], YT, FTAB[:, 0]) - v3[:, 0]
near = np.clip((az - 0.46) / 0.08, 0, 1)
cr = np.where(v3[:, 1] < 0.62, np.clip(wl / 0.25, 0, 1) * near + (1 - near), 1.0)
cg = np.where((v3[:, 1] > 0.5) & (az < 0.12), np.clip(fl / 0.25, 0, 1), 1.0)
C = np.stack([cr, cg, np.ones_like(cr), np.ones_like(cr)], 1)
print('fertig', len(v3), len(f3), v3.min(0), v3.max(0))
with open(sys.argv[1], 'wb') as fh:
    fh.write(struct.pack('<ii', len(v3), len(f3)))
    fh.write(v3.astype('<f4').tobytes()); fh.write(n.astype('<f4').tobytes()); fh.write(C.astype('<f4').tobytes()); fh.write(f3.astype('<i4').tobytes())
