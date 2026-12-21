"""Nahtlose PBR-Texturen: lackiertes Industriemetall, Beton (Albedo, Normal, Rauheit)."""
import numpy as np
from PIL import Image
from gen_lib import out_path

N = 512
rng = np.random.default_rng(7)


def pnoise(scale, seed):
    """periodisches, glattes Rauschen (FFT-Filter) in [0,1]"""
    r = np.random.default_rng(seed).standard_normal((N, N))
    f = np.fft.fft2(r)
    ky = np.fft.fftfreq(N)[:, None]
    kx = np.fft.fftfreq(N)[None, :]
    k = np.sqrt(kx * kx + ky * ky)
    filt = np.exp(-(k * N / scale) ** 2)
    out = np.real(np.fft.ifft2(f * filt))
    out -= out.min(); out /= out.max()
    return out


def fbm(seed, scales=(4, 12, 40, 120), w=(0.5, 0.25, 0.15, 0.1)):
    return sum(wi * pnoise(s, seed + i) for i, (s, wi) in enumerate(zip(scales, w)))


def normal_from_h(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    n = np.dstack([-dx, dy, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return (n * 0.5 + 0.5)


def save(arr, name, mode="RGB"):
    a = np.clip(arr, 0, 1)
    if a.ndim == 2:
        img = Image.fromarray((a * 255 + 0.5).astype(np.uint8), "L").convert("RGB")
    else:
        img = Image.fromarray((a * 255 + 0.5).astype(np.uint8), mode)
    img.save(out_path("tex3d", name + ".png"))


def streaks(seed, count, length, width):
    """senkrechte Schmutzläufer (periodisch)"""
    r = np.random.default_rng(seed)
    m = np.zeros((N, N))
    for _ in range(count):
        x = r.integers(0, N); y = r.integers(0, N); L = r.integers(length // 2, length)
        w = r.integers(1, width)
        ys = (np.arange(L) + y) % N
        fade = np.linspace(1, 0, L) ** 1.5 * r.uniform(0.3, 1.0)
        for dx in range(-w, w + 1):
            m[ys, (x + dx) % N] += fade * (1 - abs(dx) / (w + 1))
    return np.clip(m, 0, 1)


def scratches(seed, count):
    r = np.random.default_rng(seed)
    m = np.zeros((N, N))
    for _ in range(count):
        x0, y0 = r.uniform(0, N, 2); a = r.uniform(0, np.pi); L = r.uniform(8, 60)
        t = np.linspace(0, L, int(L * 2))
        xs = ((x0 + np.cos(a) * t) % N).astype(int); ys = ((y0 + np.sin(a) * t) % N).astype(int)
        m[ys, xs] = np.maximum(m[ys, xs], r.uniform(0.4, 1.0))
    return m


# --- lackiertes Metall (Farbe kommt aus dem Material und wird multipliziert)
mott = fbm(1)
grime = np.clip((fbm(2, (3, 9, 30), (0.6, 0.3, 0.1)) - 0.45) * 2.2, 0, 1)
st = streaks(3, 110, 160, 4)
st = np.real(np.fft.ifft2(np.fft.fft2(st) * np.exp(-(np.sqrt(np.fft.fftfreq(N)[:, None] ** 2 + np.fft.fftfreq(N)[None, :] ** 2) * N / 40) ** 2)))
st = np.clip(st / st.max() * 1.1, 0, 1)
sc = scratches(4, 140)
speck = (pnoise(200, 5) > 0.72) * 0.5
base = 0.86 + (mott - 0.5) * 0.12
dirt_col = np.array([0.42, 0.36, 0.28])
alb = np.dstack([base] * 3)
dirt = np.clip(grime * 0.45 + st * 0.28 + speck * 0.2, 0, 1)[:, :, None]
alb = alb * (1 - dirt) + dirt_col * dirt * base[:, :, None] * 1.1
alb = alb * (1 - sc[:, :, None] * 0.25) + sc[:, :, None] * 0.25 * np.array([0.7, 0.7, 0.72])
save(alb, "paint_metal")
h = pnoise(160, 8) * 0.25 + mott * 0.4 - sc * 0.25 + pnoise(30, 9) * 0.5
save(normal_from_h(h, 2.2), "paint_metal_n")
rough = 0.45 + dirt[:, :, 0] * 0.35 - sc * 0.2 + (pnoise(60, 10) - 0.5) * 0.12
save(rough, "paint_metal_r")

# --- Beton
c1 = fbm(20); c2 = fbm(21, (8, 30, 100), (0.5, 0.3, 0.2))
pores = (pnoise(220, 22) > 0.74).astype(float) * 0.6 + (pnoise(260, 23) > 0.8) * 0.4
stains = np.clip((pnoise(5, 24) - 0.55) * 3, 0, 1)
grain = pnoise(256, 26)
cb = 0.6 + (c1 - 0.5) * 0.08 + (c2 - 0.5) * 0.06 + (grain - 0.5) * 0.12 - pores * 0.1 - stains * 0.06
calb = np.dstack([cb * 1.0, cb * 0.98, cb * 0.94])
save(calb, "concrete")
save(normal_from_h(c2 * 0.6 - pores * 0.8 + pnoise(120, 25) * 0.4, 2.0), "concrete_n")

# --- Natursteinmauerwerk (Quader in Reihen, Fugen)
r = np.random.default_rng(30)
hgt = np.zeros((N, N)); alb_s = np.zeros((N, N, 3))
rows = 8
rh = N // rows
y = 0
mort = np.ones((N, N))
for ri in range(rows):
    x = r.integers(0, 60)
    while x < N + 60:
        w = r.integers(50, 120)
        tone = r.uniform(0.75, 1.15)
        hue = np.array([0.56, 0.53, 0.49]) * tone * np.array([r.uniform(0.95, 1.05), 1, r.uniform(0.9, 1.05)])
        ys = np.arange(y + 3, y + rh - 3) % N
        xs = np.arange(x + 3, x + w - 3) % N
        yy, xx = np.meshgrid(ys, xs, indexing="ij")
        # gewölbter Stein
        u = (np.arange(len(xs)) / max(1, len(xs) - 1))[None, :]
        v = (np.arange(len(ys)) / max(1, len(ys) - 1))[:, None]
        bulge = np.sqrt(np.clip(np.sin(u * np.pi) * np.sin(v * np.pi), 0, 1))
        hgt[yy, xx] = 0.5 + bulge * 0.5
        alb_s[yy, xx] = hue
        mort[yy, xx] = 0
        x += w
    y += rh
rough_n = fbm(31, (20, 60, 160), (0.5, 0.3, 0.2))
hgt = hgt * (0.8 + rough_n * 0.4)
alb_s[mort > 0] = np.array([0.42, 0.40, 0.37])
alb_s *= (0.85 + rough_n * 0.3)[:, :, None]
alb_s *= (1 - np.clip((fbm(32, (3, 8), (0.7, 0.3)) - 0.55) * 1.5, 0, 0.35))[:, :, None]
alb_s *= (0.84 + pnoise(230, 33) * 0.32)[:, :, None]
save(alb_s, "masonry")
save(normal_from_h(hgt + pnoise(200, 34) * 0.15, 3.0), "masonry_n")
