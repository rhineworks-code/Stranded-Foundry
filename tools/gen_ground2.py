"""Bodentexturen 2.0 (1024², nahtlos). Jeder Halm, Stein, Zweig und jedes Blatt wird einzeln mit Höhe
in einen Tiefenpuffer gezeichnet (2048²) und danach verkleinert. Ausgabe je Schicht:
  <n>_a.png  RGB Albedo + A Höhe      <n>_n.png  RG Normale, B Rauheit, A Verschattung (bei ore: Erzadern)
Aufruf: python3 tools/gen_ground2.py <ausgabeordner> [schicht ...]   danach tools/bake_ground.gd"""
import sys, os
import numpy as np, cv2
from numba import njit

N = 2048
OUT = 1024


def noise(freq, seed):
    r = np.random.default_rng(seed)
    f = np.fft.rfft2(r.standard_normal((N, N)).astype(np.float32))
    k = np.hypot(np.fft.fftfreq(N)[:, None] * N, np.fft.rfftfreq(N)[None, :] * N)
    x = np.fft.irfft2(f * np.exp(-((k - freq) / (0.45 * freq)) ** 2), s=(N, N)).astype(np.float32)
    return x / (x.std() + 1e-6)


def fbm(f0, octs, gain, seed):
    s = np.zeros((N, N), np.float32); a = 1.0
    for i in range(octs):
        s += a * noise(f0 * 2 ** i, seed + i); a *= gain
    return s / s.std()


def wblur(a, s):
    p = int(s * 3) + 2
    b = cv2.copyMakeBorder(a, p, p, p, p, cv2.BORDER_WRAP)
    return cv2.GaussianBlur(b, (0, 0), s)[p:-p, p:-p]


@njit(cache=True)
def blade(C, H, x, y, ang, ln, wid, bend, z0, z1, c0, c1, rib):
    """gebogener, spitz zulaufender Halm von z0 nach z1"""
    n = C.shape[0]
    steps = int(ln * 1.6) + 2
    for i in range(steps):
        t = i / (steps - 1)
        a = ang + bend * t
        w = wid * (1 - t ** 2.2) * (0.6 + 0.4 * min(1.0, t * 5))
        nx, ny = -np.sin(a), np.cos(a)
        zt = z0 + (z1 - z0) * np.sin(t * 1.9) / np.sin(min(1.9, 1.57)) if False else z0 + (z1 - z0) * (1 - (1 - t) ** 1.7)
        k = int(w * 1.6) + 1
        for j in range(-k, k + 1):
            s = j / (k + 0.001)
            px = int(np.floor(x + nx * s * w + 0.5)) % n
            py = int(np.floor(y + ny * s * w + 0.5)) % n
            z = zt - 0.045 * abs(s) * rib - 0.02 * s
            if z > H[py, px]:
                H[py, px] = z
                sh = 0.80 + 0.26 * (1 - abs(s)) + 0.10 * s
                for q in range(3):
                    C[py, px, q] = (c0[q] + (c1[q] - c0[q]) * t) * sh
        x += np.cos(a) * ln / steps
        y += np.sin(a) * ln / steps


@njit(cache=True)
def leaf(C, H, x, y, ang, ln, wid, z0, tilt, c0, c1, lobes):
    n = C.shape[0]
    R = int(ln * 0.62) + 2
    ca, sa = np.cos(ang), np.sin(ang)
    for dy in range(-R, R + 1):
        for dx in range(-R, R + 1):
            u = (dx * ca + dy * sa) / ln + 0.5
            v = (-dx * sa + dy * ca) / wid
            if u < 0 or u > 1: continue
            half = np.sin(np.pi * u ** 0.85) * (1 + 0.16 * np.sin(u * np.pi * lobes * 2))
            if abs(v) > half: continue
            vein = abs(np.sin((u * 7 - abs(v) * 1.6) * np.pi))
            r = 1 - min(1.0, abs(v) * 14)
            z = z0 + 0.05 * (1 - abs(v)) - 0.03 * r + tilt * v + 0.05 * (u - 0.5) ** 2
            py, px = (int(y) + dy) % n, (int(x) + dx) % n
            if z > H[py, px]:
                H[py, px] = z
                m = 0.86 + 0.14 * vein + 0.18 * r - 0.18 * abs(v) ** 3
                for q in range(3):
                    C[py, px, q] = (c0[q] * (1 - u) + c1[q] * u) * m


@njit(cache=True)
def stone(C, H, T, x, y, r, asp, ang, z0, hgt, seed, col, facet, spk):
    """Stein als Schnitt zufälliger Ebenen mit Rundung (facet 0 = rund, 1 = kantig)"""
    n = C.shape[0]
    np.random.seed(seed)
    m = 7 + int(facet * 5)
    A = np.empty((m, 3))
    for i in range(m):
        a = (i + np.random.random() * 0.8) / m * 2 * np.pi
        A[i, 0] = np.cos(a); A[i, 1] = np.sin(a); A[i, 2] = 0.72 + 0.28 * np.random.random()
    F = np.empty((4, 4))
    for i in range(4):
        a = np.random.random() * 2 * np.pi; s = 0.2 + 0.75 * np.random.random()
        F[i, 0] = np.cos(a) * s; F[i, 1] = np.sin(a) * s; F[i, 2] = 0.72 + 0.3 * np.random.random(); F[i, 3] = 0.9 + 0.2 * np.random.random()
    R = int(r * 1.25) + 2
    ca, sa = np.cos(ang), np.sin(ang)
    ox, oy = np.random.randint(0, n), np.random.randint(0, n)
    for dy in range(-R, R + 1):
        for dx in range(-R, R + 1):
            u = (dx * ca + dy * sa) / r
            v = (-dx * sa + dy * ca) / (r * asp)
            py, px = (int(y) + dy) % n, (int(x) + dx) % n
            nz = T[(py + oy) % n, (px + ox) % n]
            d = 0.0                                   # weiche Umrissfunktion
            for i in range(m):
                e = (u * A[i, 0] + v * A[i, 1]) / A[i, 2]
                if e > d: d = e
            rr = np.sqrt(u * u + v * v)
            d = d * facet + rr * (1 - facet) + nz * 0.018
            if d >= 1: continue
            dome = np.sqrt(1 - d * d)
            top = 1.0; shade = 1.0
            for i in range(4):
                p = F[i, 2] - u * F[i, 0] - v * F[i, 1]
                if p < top: top = p; shade = F[i, 3]
            h = min(dome * 1.25, top) * facet + dome * (1 - facet)
            z = z0 + hgt * (h + nz * 0.02)
            if z > H[py, px]:
                H[py, px] = z
                b = (0.55 + 0.45 * min(1.0, dome * 1.5)) * (1 + (shade - 1) * facet) * (1 + nz * spk)
                for q in range(3):
                    C[py, px, q] = col[q] * b


def start(col, amp, seed, zamp=0.05, f=9):
    b = fbm(f, 7, 0.68, seed)
    g = noise(500, seed + 60)
    H = (b * zamp + g * 0.006).astype(np.float32)
    v = 1 + b * amp + g * amp * 0.5
    C = np.asarray(col, np.float32)[None, None, :] * v[:, :, None]
    return C, H


def pick(r, pal, var=0.10):
    c = np.array(pal[r.integers(len(pal))], np.float64)
    return c * (1 + r.normal() * var) * (1 + r.normal(size=3) * var * 0.10)


def finish(name, C, H, rough, out, k=3.2, vein=None, ao_s=0.75):
    lo, hi = np.percentile(H, [0.5, 99.7])
    h = np.clip((H - lo) / (hi - lo), 0, 1).astype(np.float32)
    # Verschattung aus der Höhe in mehreren Radien
    ao = np.ones_like(h)
    for s, w in ((3, 0.9), (9, 0.9), (26, 0.8)):
        ao *= 1 - np.clip((wblur(h, s) - h) * w * 1.5, 0, 0.55)
    ao = np.clip(ao, 0.2, 1)
    C = C * (1 - ao_s + ao_s * ao)[:, :, None]
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)); dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0))
    m = np.hypot(dx, dy) + 1e-6; lim = np.minimum(1, 0.16 / m) ; dx *= lim; dy *= lim
    n = np.dstack([-dx * k * 2.2, dy * k * 2.2, np.ones_like(h)])
    ds = lambda a: cv2.resize(a.astype(np.float32), (OUT, OUT), interpolation=cv2.INTER_AREA)
    n = ds(n); n /= np.linalg.norm(n, axis=2, keepdims=True)
    c = np.clip(ds(np.clip(C, 0, 255)), 0, 255)
    hh = ds(h) * 255
    ro = ds(np.clip(rough, 0, 1)) * 255 if isinstance(rough, np.ndarray) else np.full((OUT, OUT), rough * 255, np.float32)
    al = ds(ao if vein is None else vein) * 255
    # Durchschnittston der Schicht großflächig angleichen, damit keine Kachel auffällt
    low = cv2.resize(cv2.resize(c, (8, 8), interpolation=cv2.INTER_AREA), (OUT, OUT), interpolation=cv2.INTER_CUBIC)
    c = np.clip(c * (0.45 + 0.55 * c.mean((0, 1))[None, None, :] / np.maximum(low, 1)), 0, 255)
    cv2.imwrite(os.path.join(out, name + '_a.png'), np.dstack([c[:, :, 2], c[:, :, 1], c[:, :, 0], hh]).astype(np.uint8))
    n8 = (n * 0.5 + 0.5) * 255
    cv2.imwrite(os.path.join(out, name + '_n.png'), np.dstack([ro, n8[:, :, 1], n8[:, :, 0], al]).clip(0, 255).astype(np.uint8))
    print(name, 'Mittel', c.mean((0, 1)).round(), flush=True)


T0 = None
def tex():
    global T0
    if T0 is None: T0 = (fbm(40, 5, 0.75, 900)).astype(np.float32)
    return T0


P = lambda r: r.random() * N


def turf(C, H, r, count, pal, ln, wid, z, clump, mask=None, lean=0.5):
    """Halme in Horsten: aus einem Mittelpunkt strahlenförmig, außen flacher"""
    left = count
    while left > 0:
        cx, cy = P(r), P(r)
        if mask is not None and r.random() > mask[int(cy), int(cx)]: left -= 3; continue
        m = int(r.integers(clump // 2, clump * 2)); left -= m
        base = pick(r, pal, 0.12)
        s = r.uniform(0.7, 1.25)
        for _ in range(m):
            a = r.random() * 2 * np.pi; d = abs(r.normal()) * 16 * s
            l = r.uniform(*ln) * s
            c1 = base * r.uniform(0.85, 1.2)
            if r.random() < 0.10: c1 = np.array([158, 140, 92.0]) * r.uniform(0.8, 1.1)
            blade(C, H, cx + np.cos(a) * d, cy + np.sin(a) * d, a + r.normal() * 0.7, l, r.uniform(*wid) , r.normal() * lean,
                  z[0] * r.uniform(0.3, 1), z[1] * r.uniform(0.55, 1.05), c1 * 0.42, c1 * 1.05, 1.0)


def litter(C, H, r, n_leaf, n_twig, z, pal):
    for _ in range(n_leaf):
        l = r.uniform(34, 74); c = pick(r, pal, 0.14)
        leaf(C, H, P(r), P(r), r.random() * 6.28, l, l * r.uniform(0.22, 0.36), z * r.uniform(0.6, 1.1), r.normal() * 0.03, c * 0.85, c, r.uniform(0, 3))
    for _ in range(n_twig):
        c = pick(r, [(92, 72, 52), (74, 60, 46), (116, 98, 76)], 0.1)
        x, y, a, l = P(r), P(r), r.random() * 6.28, r.uniform(70, 260)
        w = r.uniform(2.2, 5)
        blade(C, H, x, y, a, l, w, r.normal() * 0.35, z * 0.9, z * 1.05, c, c * 0.9, 2.0)
        for _ in range(int(r.integers(0, 3))):
            t = r.uniform(0.3, 0.8)
            blade(C, H, x + np.cos(a) * l * t, y + np.sin(a) * l * t, a + r.choice([-1, 1]) * r.uniform(0.4, 0.9), l * 0.3, w * 0.6, 0.1, z * 0.95, z, c, c, 2.0)


def stones(C, H, r, n, rad, pal, z0, hgt, facet, spk=0.05, power=2.2):
    t = tex()
    rs = rad[0] + (rad[1] - rad[0]) * r.random(n) ** power
    rs = np.sort(rs)[::-1] if z0 == 0 else rs
    for q in rs:
        stone(C, H, t, P(r), P(r), q, r.uniform(0.62, 1.0), r.random() * 6.28, z0 - 0.25 * hgt * q / rad[1], hgt * q / rad[1] * r.uniform(0.7, 1.1), int(r.integers(1 << 30)), pick(r, pal, 0.10), np.clip(r.normal(facet, 0.12), 0, 1), spk)


def gras(out):
    r = np.random.default_rng(1)
    C, H = start((62, 52, 34), 0.12, 11)
    G = [(112, 128, 60), (100, 120, 54), (128, 138, 70), (140, 142, 78), (94, 110, 58)]
    turf(C, H, r, 9000, [(134, 120, 78), (116, 106, 66)], (40, 90), (2.2, 4.0), (0.02, 0.22), 12, lean=0.9)
    turf(C, H, r, 30000, G, (46, 110), (2.4, 4.6), (0.05, 0.55), 26)
    turf(C, H, r, 15000, G, (60, 130), (2.6, 5.0), (0.15, 1.0), 22, np.clip(0.55 + fbm(7, 3, .5, 21) * 0.4, 0.08, 1))
    # Klee und Rosetten zwischen den Halmen
    for _ in range(170):
        x, y = P(r), P(r); c = pick(r, [(82, 108, 50), (72, 98, 46)], 0.1); z = r.uniform(0.6, 0.95)
        for k in range(3):
            a = k * 2.094 + r.random(); s = r.uniform(17, 25)
            leaf(C, H, x + np.cos(a) * s * .55, y + np.sin(a) * s * .55, a, s, s * 0.48, z, 0.02, c * 0.8, c * 1.12, 0)
    litter(C, H, r, 40, 14, 0.75, [(140, 108, 62), (120, 92, 56)])
    finish('gras', C, H, 0.80 + 0.05 * noise(60, 5), out, 3.4)


def trocken(out):
    r = np.random.default_rng(2)
    C, H = start((104, 84, 58), 0.10, 31)
    D = [(208, 184, 126), (194, 170, 114), (220, 198, 142), (178, 156, 104), (164, 154, 94)]
    turf(C, H, r, 15000, [(136, 116, 78), (120, 102, 70)], (50, 120), (1.8, 3.4), (0.02, 0.22), 14, lean=1.2)
    turf(C, H, r, 22000, D, (50, 130), (1.8, 3.6), (0.05, 0.6), 24, lean=0.8)
    turf(C, H, r, 12000, D + [(116, 118, 62)], (70, 150), (2.0, 3.8), (0.2, 1.0), 20, np.clip(0.5 + fbm(6, 3, .5, 41) * 0.45, 0.05, 1), lean=0.7)
    stones(C, H, r, 90, (6, 22), [(142, 130, 112), (120, 110, 96)], 0.25, 0.35, 0.4)
    litter(C, H, r, 30, 24, 0.6, [(150, 118, 70), (128, 100, 62)])
    finish('trocken', C, H, 0.86, out, 3.2)


def erde(out):
    r = np.random.default_rng(3)
    C, H = start((96, 74, 52), 0.13, 51, 0.10, 6)
    crumbs = [(104, 80, 56), (88, 68, 48), (116, 92, 66), (76, 58, 42)]
    stones(C, H, r, 26000, (3, 13), crumbs, 0.06, 0.20, 0.35, 0.07, 1.7)      # Erdkrümel
    stones(C, H, r, 900, (12, 30), crumbs, 0.10, 0.30, 0.35, 0.08, 1.5)
    stones(C, H, r, 420, (8, 30), [(136, 126, 112), (118, 108, 96), (148, 134, 114)], 0.16, 0.34, 0.45, 0.05)
    turf(C, H, r, 900, [(96, 104, 52), (140, 124, 78)], (40, 100), (2, 3.6), (0.2, 0.6), 12)
    litter(C, H, r, 170, 60, 0.42, [(128, 92, 54), (106, 78, 48), (146, 112, 68), (92, 70, 46)])
    finish('erde', C, H, 0.90, out, 3.4)


def sand(out):
    r = np.random.default_rng(4)
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32) / N
    wob = fbm(3, 3, 0.5, 71) * 0.16 + fbm(12, 2, .5, 74) * 0.035
    ph = (yy * 26 + xx * 5 + wob * 6) % 1.0
    rip = np.where(ph < 0.7, ph / 0.7, (1 - ph) / 0.3)          # Windrippel: flache Luv-, steile Leeseite
    rip = wblur((rip ** 1.3).astype(np.float32), 4) * np.clip(0.6 + fbm(4, 2, .5, 81) * 0.4, 0.15, 1.1)
    b = fbm(8, 6, 0.6, 85); g = noise(620, 88); g2 = noise(360, 89)
    H = rip * 0.22 + b * 0.05 + g * 0.012
    v = 1 + b * 0.035 + g * 0.06 + g2 * 0.035 + (rip - 0.5) * 0.07
    C = np.array([186, 160, 120], np.float32)[None, None, :] * v[:, :, None]
    dark = noise(640, 90) > 2.5
    C[dark] *= 0.62
    C[noise(640, 91) > 2.7] *= 1.22
    stones(C, H, r, 520, (5, 24), [(168, 150, 124), (142, 128, 108), (190, 176, 150), (120, 108, 94)], 0.20, 0.30, 0.2, 0.05, 2.6)
    for _ in range(26):
        l = r.uniform(16, 30); c = np.array([214, 200, 176.0])
        leaf(C, H, P(r), P(r), r.random() * 6.28, l, l * 0.42, 0.42, 0.05, c * 0.85, c, 5)
    litter(C, H, r, 5, 14, 0.34, [(130, 104, 70)])
    finish('sand', C, H, 0.88, out, 2.6, ao_s=0.6)


def geroell(out):
    r = np.random.default_rng(5)
    C, H = start((86, 78, 66), 0.12, 101, 0.05)
    pal = [(136, 130, 120), (118, 113, 106), (152, 144, 130), (104, 100, 96), (140, 126, 106), (126, 124, 124)]
    stones(C, H, r, 15000, (4, 15), pal, 0.05, 0.16, 0.5, 0.06, 1.6)
    stones(C, H, r, 2600, (14, 46), pal, 0.12, 0.42, 0.55, 0.06, 1.8)
    stones(C, H, r, 230, (44, 100), pal, 0.16, 0.95, 0.6, 0.06, 1.6)
    stones(C, H, r, 900, (5, 14), pal, 0.45, 0.14, 0.5, 0.06, 1.6)
    turf(C, H, r, 500, [(98, 104, 56), (134, 122, 80)], (30, 80), (2, 3.4), (0.2, 0.55), 12)
    finish('geroell', C, H, 0.82 + 0.05 * noise(30, 111), out, 3.4)


def erz(out):
    """gebrochenes, anstehendes Gestein mit Erzadern (Maske im Alphakanal der _n-Datei), grau – Farbe kommt im Shader"""
    r = np.random.default_rng(6)
    C, H = start((70, 66, 61), 0.14, 121, 0.05)
    pal = [(132, 127, 120), (116, 111, 106), (146, 140, 130), (104, 100, 96), (128, 119, 108)]
    stones(C, H, r, 12000, (4, 16), pal, 0.05, 0.16, 0.9, 0.07, 1.5)
    stones(C, H, r, 420, (70, 150), pal, 0.04, 0.80, 0.98, 0.05, 1.3)           # Felsplatten
    stones(C, H, r, 1500, (16, 52), pal, 0.10, 0.52, 0.95, 0.06, 1.7)
    stones(C, H, r, 900, (6, 22), pal, 0.30, 0.20, 0.95, 0.07, 1.8)
    ridge = 1 - np.abs(fbm(6, 5, 0.55, 140)) ; ridge2 = 1 - np.abs(fbm(15, 4, 0.55, 150))
    blot = fbm(16, 4, 0.6, 160)
    vein = np.clip((ridge - 0.86) * 8, 0, 1) * 0.95 + np.clip((ridge2 - 0.90) * 9, 0, 1) * 0.6 + np.clip((blot - 1.15) * 2.6, 0, 1)
    grain = 0.75 + 0.35 * noise(260, 170)
    vein = np.clip(vein * grain, 0, 1).astype(np.float32)
    H = H + vein * 0.05 * (1 + 0.25 * noise(90, 171))
    finish('erz', C, H, 0.80 + 0.06 * noise(40, 172), out, 3.4, vein)


ALL = dict(gras=gras, trocken=trocken, erde=erde, sand=sand, geroell=geroell, erz=erz)
if __name__ == '__main__':
    o = sys.argv[1]; os.makedirs(o, exist_ok=True)
    for k in (sys.argv[2:] or ALL): ALL[k](o)
