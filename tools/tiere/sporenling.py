"""Sporenling: schwebendes Pilzwesen mit Hut, Gesicht und Tentakeln."""
import numpy as np
from form import *

FL = [(20, .17, .036), (75, .205, .028), (130, .15, .030), (185, .205, .038), (240, .165, .026), (295, .20, .034), (335, .245, .026), (100, .25, .026), (215, .25, .024), (160, .245, .022), (265, .25, .022), (50, .25, .022), (0, .06, .040)]
def hy(r): return .735 + .185 * np.sqrt(max(0, 1 - (r / .3) ** 2)) + .012 * (r < .1)

def bau():
    t = Tier("sporenling"); K = t.knochen
    K("wurzel", None, (0, 0.62, 0)); K("hut", "wurzel", (0, 0.70, 0)); K("koerper", "wurzel", (0, 0.60, 0))
    T = []
    for i in range(8):
        a = np.radians(i * 45 + 22.5); r = 0.085 if i % 2 else 0.060; L = 0.44 if i % 2 else 0.34; p = np.array([np.cos(a) * r, 0.50, np.sin(a) * r]); T.append((a, p, L))
        for k in range(4): K(f"te{i}{k}", f"te{i}{k-1}" if k else "koerper", p + np.array([np.cos(a) * 0.012 * k, -L * k / 4, np.sin(a) * 0.012 * k]))
    t.paar("arm0", "koerper", (0.045, 0.575, 0.105)); t.paar("arm1", "arm0", (0.075, 0.520, 0.150))
    g = t.gruppe(0, 0.0062, 0.03, 7000, "hut"); g.ball((0, 0.735, 0), (0.300, 0.185, 0.300), "hut"); g.ball((0, 0.610, 0), (0.305, 0.140, 0.305), "hut", k=0.045, ab=True); g.ball((0, 0.86, 0), (0.12, 0.07, 0.12), "hut", k=0.10)
    for a, r, s in FL:
        g.ball((np.cos(np.radians(a)) * r, hy(r) + s * 0.05, np.sin(np.radians(a)) * r), (s * 1.2, s * 0.55, s * 1.2), "hut", k=0.012)
    l = t.gruppe(3, 0.0050, 0.004, 6500, "lamelle")
    for i in range(26):
        a = i / 26 * 2 * np.pi; c, s = np.cos(a), np.sin(a); l.kegel((c * 0.07, 0.690, s * 0.07), (c * 0.225, 0.680, s * 0.225), 0.0052, 0.0040, "hut", 1, 4.2)
    k = t.gruppe(0, 0.0050, 0.05, 6500, "koerper"); k.gelenk = 0.02
    k.kegel((0, 0.70, 0), (0, 0.60, 0), 0.085, 0.118, "koerper"); k.ball((0.004, 0.585, 0), (0.128, 0.100, 0.128), "koerper"); n0 = len(k.P)
    k.kegel((0.045, 0.580, 0.100), (0.078, 0.518, 0.150), 0.026, 0.0165, "arm0_r", k=0.03); k.kegel((0.078, 0.518, 0.150), (0.112, 0.485, 0.158), 0.0165, 0.0195, "arm1_r", k=0.015); k.spiegel(n0)
    for i, (a, p, L) in enumerate(T):
        q = [p + np.array([np.cos(a) * 0.012 * j, -L * j / 4, np.sin(a) * 0.012 * j]) for j in range(5)]; r = [0.0265, 0.0205, 0.0160, 0.0115, 0.0055] if i % 2 else [0.022, 0.016, 0.012, 0.009, 0.005]
        k.kegel(q[0] + (0, 0.05, 0), q[0], 0.030, r[0], "koerper", k=0.03)
        for j in range(4): k.kegel(q[j], q[j + 1], r[j], r[j + 1], f"te{i}{j}", k=0.012)
    sp = t.gruppe(3, 0.0048, 0.0, 2600, "spitze")
    for i, (a, p, L) in enumerate(T):
        if i % 2: sp.ball(p + np.array([np.cos(a) * 0.048, -L - 0.008, np.sin(a) * 0.048]), (0.0165, 0.021, 0.0165), f"te{i}3")
    au = t.gruppe(2, 0.0034, 0.0, 1100, "auge"); au.ball((0.1040, 0.6100, 0.0520), (0.0290, 0.0330, 0.0290), "koerper"); au.spiegel()
    mu = t.gruppe(6, 0.0030, 0.0, 300, "mund"); mu.kegel((0.1290, 0.5660, -0.012), (0.1290, 0.5660, 0.012), 0.0038, 0.0038, "koerper")
    def farbe(T_, g, v, n):
        x, y, z = v.T; az = np.abs(z)
        if g.mat == 2:
            q = np.stack([x - 0.104, y - 0.610, az - 0.052], 1); q /= np.linalg.norm(q, axis=1, keepdims=True); b = np.array([0.90, 0.02, 0.42]); return np.clip(q @ (b / np.linalg.norm(b)), 0, 1), 0.0
        if g.mat == 3: return (smooth(0.26, 0.10, np.hypot(x, z)) if g.bem == "lamelle" else 1.0), 0.0
        if g.mat != 0: return 0.0, 0.0
        if g.bem == "hut":
            fl = np.zeros(len(x))
            for a, r, s in FL:
                fl = np.maximum(fl, smooth(s * 1.10, s * 0.92, np.hypot(x - np.cos(np.radians(a)) * r, z - np.sin(np.radians(a)) * r)))
            fl = np.where(n[:, 1] < 0.1, 0, fl); rand = smooth(0.245, 0.295, np.hypot(x, z)) * 0.55
            return np.maximum(fl, 0.0), np.maximum(fl, rand)
        return 1.0 - 0.75 * smooth(0.45, 0.15, y), 0.0
    t.bauen(farbe); return t
