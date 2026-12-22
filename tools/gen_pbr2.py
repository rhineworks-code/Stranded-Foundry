#!/usr/bin/env python3
"""PBR-Texturen 2.0 (1024², nahtlos): lackiertes Metall mit feinen Fugen, Naturfels, Chitin.
Erzeugt Albedo-, Normal- und Rauheitskarten in assets/tex3d/ samt .import (mit Mipmaps)."""
import os, numpy as np, cv2
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "tex3d")
N = 1024
rng = np.random.default_rng(7)

def noise(freq, seed):
    """nahtloses weiches Rauschen, mittlere Strukturgröße N/freq"""
    r = np.random.default_rng(seed)
    f = np.fft.fft2(r.standard_normal((N, N)).astype(np.float32))
    k = np.hypot(*np.meshgrid(np.fft.fftfreq(N) * N, np.fft.fftfreq(N) * N))
    x = np.real(np.fft.ifft2(f * np.exp(-((k - freq) / (0.45 * freq)) ** 2))).astype(np.float32)
    return x / (x.std() + 1e-6)

def fbm(f0, octs, gain, seed):
    s = np.zeros((N, N), np.float32); a = 1.0
    for i in range(octs):
        s += a * noise(f0 * 2 ** i, seed + i); a *= gain
    return s / s.std()

def normal(h, k):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
    n = np.dstack([-dx, dy, np.ones_like(h)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    return (n * 0.5 + 0.5) * 255

def save(name, a):
    if a.ndim == 3: a = a[:, :, ::-1]
    cv2.imwrite(os.path.join(OUT, name), np.clip(a, 0, 255).astype(np.uint8))

def steel():
    groove = np.zeros((N, N), np.uint8)
    # wenige, sehr feine Blechfugen
    for y in (0, 420, 700): cv2.line(groove, (0, y), (N, y), 255, 2)
    for x, y0, y1 in ((0, 0, 420), (610, 0, 420), (260, 420, 700), (820, 420, 700), (430, 700, N), (0, 700, N)):
        cv2.line(groove, (x, y0), (x, y1), 255, 2)
    groove = np.maximum(groove, np.roll(groove, 0))
    rivet = np.zeros((N, N), np.uint8)
    for y in (0, 420, 700):
        for x in range(32, N, 128):
            cv2.circle(rivet, (x, (y + 16) % N), 4, 255, -1, cv2.LINE_AA)
    g = cv2.GaussianBlur(groove.astype(np.float32) / 255, (0, 0), 0.8)
    rv = cv2.GaussianBlur(rivet.astype(np.float32) / 255, (0, 0), 1.2)
    big, mid, fine = fbm(3, 4, 0.55, 10), fbm(24, 3, 0.6, 30), noise(330, 50)
    brush = cv2.blur(rng.standard_normal((N, N)).astype(np.float32), (61, 1), borderType=cv2.BORDER_REFLECT); brush /= brush.std()
    dust = np.clip(cv2.GaussianBlur(g, (0, 0), 14) * 6, 0, 1)
    v = 232 + big * 3.5 + mid * 1.8 + fine * 0.8 + brush * 1.0 - dust * 14
    v = v * (1 - g * 0.42) + rv * 6
    warm = np.dstack([v + dust * 2, v, v - dust * 3])
    save("steel2.png", warm)
    save("steel2_n.png", normal(-g * 1.6 + rv * 1.6 + mid * 0.035 + fine * 0.02, 1.0))
    save("steel2_r.png", np.repeat((118 + big * 10 + mid * 7 + brush * 4 + dust * 45 + g * 60)[:, :, None], 3, 2))

def rock():
    b = fbm(3, 7, 0.62, 100); r1 = 1 - np.abs(fbm(5, 5, 0.55, 140)); r2 = 1 - np.abs(fbm(14, 4, 0.55, 180))
    crack = np.clip((r1 - 0.94) * 14, 0, 1) * 0.7 + np.clip((r2 - 0.95) * 14, 0, 1) * 0.35
    h = b * 0.55 + fbm(30, 3, 0.55, 220) * 0.10 - crack * 1.2
    g = noise(300, 260)
    v = 168 + b * 13 + fbm(20, 4, 0.6, 300) * 8 + g * 6 - crack * 52
    lich = np.clip(fbm(6, 5, 0.6, 330) - 1.1, 0, 1)[:, :, None]
    c = np.dstack([v * 1.02, v * 0.99, v * 0.94]) * (1 - lich * 0.35) + np.array([150, 152, 118]) * lich * 0.35
    save("rock2.png", c); save("rock2_n.png", normal(cv2.GaussianBlur(h, (0, 0), 1.1), 3.2))

def chitin():
    b = fbm(8, 5, 0.6, 400); cells = np.abs(fbm(22, 2, 0.4, 440)); e = np.clip(1 - cells * 3.2, 0, 1)
    v = 205 + b * 14 - e * 60
    save("chitin.png", np.dstack([v, v * 0.97, v * 0.98])); save("chitin_n.png", normal(b * 0.12 - e * 0.9 + noise(200, 470) * 0.05, 1.2))

steel(); rock(); chitin()
# Danach einmal `godot --headless --import` und tools/fix_mipmaps.py ausführen.
