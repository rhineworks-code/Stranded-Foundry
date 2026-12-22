"""Texturen fürs 3D-Intro: planet_albedo.jpg / planet_data.jpg (4096x2048, r = Höhe, g = Wolken, b = Wasser)
und puff.png (4x4 beleuchtete Rauch-/Feuerballen, 1024²).  python3 tools/gen_intro_tex.py assets/intro"""
import sys, os
import numpy as np, cv2
from numba import njit, prange

W, H = 4096, 2048


@njit(fastmath=True)
def h3(i, j, k):
    n = (i * 374761393 + j * 668265263 + k * 2147483647) & 0xffffffff
    n = ((n ^ (n >> 13)) * 1274126177) & 0xffffffff
    n = ((n ^ (n >> 16)) * 2246822519) & 0xffffffff
    return ((n ^ (n >> 13)) & 0xffffff) / 16777215.0 * 2 - 1


@njit(fastmath=True)
def vn(x, y, z):
    i, j, k = int(np.floor(x)), int(np.floor(y)), int(np.floor(z))
    fx, fy, fz = x - i, y - j, z - k
    u = fx * fx * fx * (fx * (fx * 6 - 15) + 10); v = fy * fy * fy * (fy * (fy * 6 - 15) + 10); w = fz * fz * fz * (fz * (fz * 6 - 15) + 10)
    a = h3(i, j, k) * (1 - u) + h3(i + 1, j, k) * u; b = h3(i, j + 1, k) * (1 - u) + h3(i + 1, j + 1, k) * u
    c = h3(i, j, k + 1) * (1 - u) + h3(i + 1, j, k + 1) * u; d = h3(i, j + 1, k + 1) * (1 - u) + h3(i + 1, j + 1, k + 1) * u
    return (a * (1 - v) + b * v) * (1 - w) + (c * (1 - v) + d * v) * w


@njit(fastmath=True)
def fbm(x, y, z, o, g):
    s = 0.0; a = 1.0; t = 0.0
    for _ in range(o):
        s += a * vn(x, y, z); t += a; a *= g
        x, y, z = (0.8 * x - 0.6 * z) * 2.03 + 17.3, y * 2.03 + 5.1, (0.6 * x + 0.8 * z) * 2.03 - 9.7
    return s / t


@njit(fastmath=True)
def ridge(x, y, z, o):
    s = 0.0; a = 1.0; t = 0.0; p = 1.0
    for _ in range(o):
        n = 1 - abs(vn(x, y, z)) * 1.6
        n = max(n, 0.0) ** 2 * p; p = min(n * 1.8, 1.0)
        s += a * n; t += a; a *= 0.55
        x, y, z = (0.8 * x - 0.6 * z) * 2.07 + 7.3, y * 2.07 - 3.1, (0.6 * x + 0.8 * z) * 2.07 + 4.7
    return s / t


@njit(parallel=True, fastmath=True)
def planet(W, H, vort):
    ht = np.empty((H, W), np.float32); mo = np.empty((H, W), np.float32); mt = np.empty((H, W), np.float32); cl = np.empty((H, W), np.float32)
    for j in prange(H):
        th = np.pi * (j + 0.5) / H
        for i in range(W):
            ph = 2 * np.pi * i / W
            x, y, z = np.sin(th) * np.cos(ph), np.cos(th), np.sin(th) * np.sin(ph)
            wx, wy, wz = fbm(x * 2 + 9, y * 2, z * 2, 4, .5), fbm(x * 2, y * 2 + 31, z * 2, 4, .5), fbm(x * 2, y * 2, z * 2 + 57, 4, .5)
            h = fbm(x * 1.7 + wx * .7 + 3.1, y * 1.7 + wy * .7, z * 1.7 + wz * .7, 11, .56)
            m = ridge(x * 4 + wx, y * 4 + wy, z * 4 + wz, 9)
            det = 1 - abs(fbm(x * 26 + wx, y * 26, z * 26 + wz, 7, .62)) * 2.4
            ht[j, i] = h + det * 0.012; mt[j, i] = m * (0.62 + 0.42 * det) + det * 0.05
            mo[j, i] = fbm(x * 3 - 11, y * 3 + wx, z * 3, 8, .55)
            # Wolken: Bänder, von Wirbeln verdreht
            px, py, pz = x, y, z
            for q in range(vort.shape[0]):
                ax, ay, az, r, s = vort[q]
                d = 1 - (px * ax + py * ay + pz * az)
                a = s * np.exp(-d / r)
                if abs(a) > 0.01:
                    c, si = np.cos(a), np.sin(a); dt = px * ax + py * ay + pz * az
                    cx, cy, cz = ay * pz - az * py, az * px - ax * pz, ax * py - ay * px
                    px, py, pz = px * c + cx * si + ax * dt * (1 - c), py * c + cy * si + ay * dt * (1 - c), pz * c + cz * si + az * dt * (1 - c)
            ux, uy = fbm(px * 3, py * 3 + 80, pz * 3, 5, .55), fbm(px * 3 + 40, py * 3, pz * 3, 5, .55)
            c1 = fbm(px * 2.3 + ux * .9, py * 4.6 + uy * .7, pz * 2.3 + ux * .5, 10, .60)
            c2 = fbm(px * 9 + uy, py * 13 + ux, pz * 9 - uy, 8, .62)
            cl[j, i] = c1 * 0.75 + c2 * 0.35 + 0.05 * np.cos(th * 9)
    return ht, mo, mt, cl


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def mix(a, b, t): return a * (1 - t[..., None]) + np.asarray(b, np.float32) * t[..., None]


def make_planet(out):
    r = np.random.default_rng(8); v = []
    for _ in range(16):
        d = r.normal(size=3); d /= np.linalg.norm(d); v.append([*d, r.uniform(.004, .03), r.uniform(2, 6) * np.sign(d[1])])
    ht, mo, mt, cl = planet(W, H, np.array(v))
    lat = np.abs(np.linspace(-1, 1, H))[:, None] * np.ones((1, W), np.float32)
    sea = np.percentile(ht, 56); h = (ht - sea) / (np.percentile(ht, 99.5) - sea)
    land = ss(-0.004, 0.006, h); d = np.clip(-h * 1.5, 0, 1)
    c = mix(np.broadcast_to(np.float32([38, 118, 128]), (H, W, 3)), [10, 52, 88], ss(0, .12, d)); c = mix(c, [4, 20, 46], ss(.08, .6, d))
    g = mix(np.broadcast_to(np.float32([64, 88, 42]), (H, W, 3)), [38, 66, 32], ss(-.1, .35, mo)); g = mix(g, [150, 126, 82], ss(.0, -.35, mo + lat * .25))
    alt = np.clip(h, 0, 1) * .55 + mt * .8 * ss(.05, .4, h)
    g = mix(g, [104, 88, 70], ss(.30, .52, alt)); g = mix(g, [128, 120, 112], ss(.5, .68, alt)); g = mix(g, [196, 176, 134], ss(.03, 0.0, h) * .6)
    g = g * np.clip(0.62 + 0.75 * mt, 0.3, 1.5)[..., None]
    c = mix(c, g, land)
    ice = ss(.80, .90, lat + ht * .22 + alt * .12) ; ice = np.maximum(ice, ss(.72, .84, alt) * land * .9)
    c = mix(c, [226, 234, 240], ice)
    hh = np.clip(np.where(h > 0, .25 + alt * .75, .25), 0, 1)
    dx = np.roll(hh, -1, 1) - np.roll(hh, 1, 1); dy = np.roll(hh, -1, 0) - np.roll(hh, 1, 0)
    cloud = ss(.02, .42, cl) ** 1.25
    cv2.imwrite(out + '/planet_albedo.jpg', np.clip(c[..., ::-1], 0, 255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 92])
    cv2.imwrite(out + '/planet_data.jpg', (np.dstack([(1 - land) * (1 - ice), cloud, hh]) * 255).clip(0, 255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 92, cv2.IMWRITE_JPEG_SAMPLING_FACTOR, 0x111111])


@njit(parallel=True, fastmath=True)
def nebula(W, H):
    o = np.empty((H, W, 3), np.float32)
    for j in prange(H):
        th = np.pi * (j + 0.5) / H
        for i in range(W):
            ph = 2 * np.pi * i / W
            x, y, z = np.sin(th) * np.cos(ph), np.cos(th), np.sin(th) * np.sin(ph)
            a, b = fbm(x * 1.6 + 4, y * 1.6, z * 1.6, 6, .55), fbm(x * 1.6, y * 1.6 + 60, z * 1.6, 6, .55)
            n = fbm(x * 1.9 + a * 1.5, y * 1.9 + b * 1.5, z * 1.9 - a, 10, .56)
            f = 1 - abs(fbm(x * 3.2 + b * 1.9, y * 3.2 - a * 1.2, z * 3.2 + b, 9, .58)) * 2.6          # Filamente
            dk = fbm(x * 2.8 + b * 1.2 + 90, y * 2.8 + a, z * 2.8, 9, .60)                              # Staub
            band = np.exp(-((y * 0.86 + x * 0.34 - z * 0.20 + a * 0.22) / 0.30) ** 2)
            den = max(n * 1.5 + 0.30, 0.0) * (0.18 + 0.95 * band)
            fil = max(f, 0.0) ** 3 * den
            t = min(max(b * 1.8 + 0.5, 0.0), 1.0)
            dust = 1 - min(max((dk + 0.02) * 3.4, 0.0), 0.92) * band
            for q in range(3):
                c1 = (0.10, 0.34, 0.50)[q]; c2 = (0.62, 0.20, 0.34)[q]; c3 = (1.0, 0.72, 0.46)[q]
                o[j, i, q] = ((c1 * (1 - t) + c2 * t) * den * 0.55 + c3 * fil * 0.85 + c3 * band ** 4 * 0.10) * dust + (0.006, 0.009, 0.018)[q]
    return o


@njit(parallel=True, fastmath=True)
def puff(S, n):
    out = np.zeros((S * n, S * n, 2), np.float32)
    for q in prange(n * n):
        ox, oy = (q % n) * S, (q // n) * S
        for j in range(S):
            for i in range(S):
                x, y = (i + .5) / S * 2 - 1, 1 - (j + .5) / S * 2
                T = 1.0; L = 0.0
                for k in range(40):                         # kleiner Volumen-Strahl mit Eigenschatten
                    z = 1 - (k + .5) / 20
                    r = np.sqrt(x * x + y * y + z * z)
                    if r > 1: continue
                    def_ = 0.62 - r + 0.46 * fbm(x * 1.9 + q * 13.1, y * 1.9, z * 1.9, 6, .56)
                    if def_ <= 0: continue
                    lx, ly, lz = x + .13 , y + .22, z + .12
                    r2 = np.sqrt(lx * lx + ly * ly + lz * lz)
                    s1 = max(0.62 - r2 + 0.46 * fbm(lx * 1.9 + q * 13.1, ly * 1.9, lz * 1.9, 4, .56), 0.0)
                    a = 1 - np.exp(-def_ * 1.5)
                    L += T * a * (0.16 + 0.84 * np.exp(-s1 * 5.5)); T *= 1 - a
                al = 1 - T
                out[oy + j, ox + i, 0] = L / max(al, 1e-4); out[oy + j, ox + i, 1] = al * min(1.0, max(0.0, (1 - np.sqrt(x * x + y * y)) * 6))
    return out


o = sys.argv[1]
p = puff(256, 4); b = np.clip(p[..., 0], 0, 1) * 255
cv2.imwrite(o + '/puff.png', np.dstack([b, b, b, p[..., 1] * 255]).astype(np.uint8))
make_planet(o)
n = nebula(W, H); n = 1 - np.exp(-n * 1.5)
cv2.imwrite(o + '/nebula.jpg', (np.clip(n[..., ::-1], 0, 1) ** (1 / 2.2) * 255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 93])
