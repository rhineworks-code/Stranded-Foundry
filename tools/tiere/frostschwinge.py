"""Frostschwinge: Greifvogel der Eisregion. Jede Schwungfeder hat einen eigenen Knochen."""
import numpy as np
from form import *
ARM = [(0.115, 0.415, 0.085), (0.150, 0.425, 0.335), (0.205, 0.425, 0.610), (0.160, 0.425, 0.800)]     # Schulter, Ellbogen, Handgelenk, Handspitze

def bau():
    t = Tier("frostschwinge"); K = t.knochen
    K("wurzel", None, (0, 0.33, 0)); K("rumpf", "wurzel", (-0.02, 0.35, 0)); K("hals", "rumpf", (0.145, 0.425, 0)); K("kopf", "hals", (0.215, 0.520, 0)); K("kiefer", "kopf", (0.255, 0.508, 0)); K("schw", "rumpf", (-0.215, 0.335, 0))
    t.paar("ober", "rumpf", ARM[0]); t.paar("unter", "ober", ARM[1]); t.paar("hand", "unter", ARM[2])
    B = {"b": ("rumpf", (-0.005, 0.290, 0.062), (0.045, 0.215, 0.080), (-0.035, 0.110, 0.080), (-0.005, 0.018, 0.080))}
    for n, (e, a, b, c, d) in B.items(): t.paar(n + "ob", e, a); t.paar(n + "un", n + "ob", b); t.paar(n + "fu", n + "un", c)
    A = [np.array(q) for q in ARM]
    F = []       # Schwungfedern: Knochen, Wurzel, Richtung, Länge, Breite
    for i in range(9):
        u = i / 8; w = np.array([A[2] + (A[3] - A[2]) * u])[0]; a = np.radians(8 + 74 * u ** 1.15); F.append((f"p{i}", "hand", w, np.array([-np.cos(a), 0, np.sin(a)]), 0.40 + 0.13 * np.sin(np.pi * min(1, 0.25 + 0.72 * u)), 0.070 - 0.010 * u))
    for i in range(8):
        u = (i + 0.3) / 8; w = A[1] + (A[2] - A[1]) * u; a = np.radians(-6 + 12 * u); F.append((f"s{i}", "unter", w, np.array([-np.cos(a), 0, np.sin(a)]), 0.315 + 0.05 * u, 0.074))
    for i in range(4):
        u = (i + 0.4) / 4; w = A[0] + (A[1] - A[0]) * u; F.append((f"t{i}", "ober", w, np.array([-0.99, 0, -0.10 + 0.08 * u]), 0.255 + 0.05 * u, 0.080))
    for n, e, w, *_ in F: t.paar(n, e, w)
    for i in range(5): t.paar(f"sf{i}", "schw", (-0.235, 0.335, 0.008 + 0.011 * i))
    g = t.gruppe(0, 0.0050, 0.05, 11000, "fell"); g.gelenk = 0.02
    g.kegel((-0.17, 0.335, 0), (-0.02, 0.350, 0), 0.066, 0.100, "rumpf", 0.98); g.kegel((-0.04, 0.350, 0), (0.105, 0.385, 0), 0.102, 0.094, "rumpf", 1.0); g.kegel((-0.25, 0.335, 0), (-0.15, 0.335, 0), 0.030, 0.062, "schw", 1.2, k=0.05)
    g.kegel((0.10, 0.395, 0), (0.205, 0.515, 0), 0.080, 0.056, "hals", 1.0); g.ball((0.225, 0.535, 0), (0.068, 0.058, 0.058), "kopf", k=0.04)
    n0 = len(g.P); g.ball((0.262, 0.553, 0.030), (0.034, 0.014, 0.020), "kopf", (0, -14, -10), k=0.02)
    g.kegel(A[0] + (-0.02, -0.005, -0.02), A[1], 0.050, 0.030, "ober_r", 1, 0.8, k=0.05); g.kegel(A[1], A[2], 0.030, 0.023, "unter_r", 1, 0.8, k=0.03); g.kegel(A[2], A[3], 0.023, 0.012, "hand_r", 1, 0.8, k=0.02)
    a, b, c, d = [np.array(q) for q in B["b"][1:]]; g.kegel(a + (0, 0.02, 0), b, 0.058, 0.034, "bob_r", k=0.045); g.kegel(b, b + (c - b) * 0.72, 0.033, 0.0155, "bun_r", k=0.02)
    g.spiegel(n0)
    s = t.gruppe(4, 0.0038, 0.012, 3200, "fuss"); s.kegel(b + (c - b) * 0.62, c, 0.0125, 0.0115, "bun_r"); s.kegel(c, d + (0, 0.010, 0), 0.0112, 0.0125, "bfu_r")
    kr = t.gruppe(1, 0.0030, 0.004, 3000, "kralle")
    for w, l in ((-28, 0.066), (0, 0.078), (28, 0.066), (180, 0.048)):
        r = np.array([np.cos(np.radians(w)), 0, np.sin(np.radians(w))]); m = d + (0, 0.008, 0); e = m + r * l + (0, -0.006, 0); s.kegel(m, e, 0.0115, 0.0085, "bfu_r"); kr.kegel(e, e + r * 0.020 + (0, 0.004, 0), 0.0078, 0.0050, "bfu_r"); kr.kegel(e + r * 0.020 + (0, 0.004, 0), e + r * 0.036 + (0, -0.012, 0), 0.0050, 0.001, "bfu_r")
    s.spiegel(); kr.spiegel()
    sn = t.gruppe(1, 0.0032, 0.010, 1600, "schnabel"); sn.kegel((0.262, 0.532, 0), (0.312, 0.528, 0), 0.026, 0.0165, "kopf", 0.80); sn.kegel((0.312, 0.528, 0), (0.336, 0.500, 0), 0.0155, 0.003, "kopf", 0.72)
    su = t.gruppe(1, 0.0032, 0.006, 500, "schnabel"); su.kegel((0.258, 0.512, 0), (0.312, 0.506, 0), 0.0155, 0.0075, "kiefer", 0.95, 0.6)
    au = t.gruppe(2, 0.0026, 0.0, 800, "auge"); au.ball((0.2555, 0.5400, 0.0395), 0.0175, "kopf"); au.spiegel()
    ks = t.gruppe(3, 0.0036, 0.003, 2400, "kristall")
    for x, y, z, l, dz in ((0.235, 0.585, 0, 0.115, 0), (0.200, 0.583, 0.022, 0.105, 0.16), (0.200, 0.583, -0.022, 0.105, -0.16), (0.172, 0.565, 0.036, 0.080, 0.34), (0.172, 0.565, -0.036, 0.080, -0.34), (0.190, 0.590, 0, 0.140, 0)):
        r = np.array([-0.80, 0.55, dz]); r /= np.linalg.norm(r); p = np.array([x, y, z]); ks.kegel(p - r * 0.015, p + r * l * 0.45, 0.0095, 0.0120, "kopf"); ks.kegel(p + r * l * 0.45, p + r * l, 0.0120, 0.0008, "kopf")
    def farbe(T, g, v, n):
        x, y, z = v.T; az = np.abs(z)
        if g.mat == 2:
            q = np.stack([x - 0.2555, y - 0.54, az - 0.0395], 1); q /= np.linalg.norm(q, axis=1, keepdims=True); b = np.array([0.62, 0.02, 0.78]); return np.clip(q @ (b / np.linalg.norm(b)), 0, 1), 0.0
        if g.mat == 3: return smooth(0.57, 0.68, y), 0.0
        if g.mat != 0: return 0.0, 0.0
        m1 = np.maximum(smooth(0.25, -0.35, n[:, 1] - 0.5 * n[:, 0]) * (az < 0.13), smooth(0.500, 0.525, y) * (az < 0.1))
        m2 = np.maximum(smooth(0.024, 0.010, np.abs(y - 0.540 + (x - 0.25) * 0.1)) * smooth(0.27, 0.20, x) * (x > 0.17) * (az > 0.03), 0.8 * smooth(0.30, 0.70, rausch(v * np.array([1, 1, 1]), 46, 2)) * (n[:, 1] > 0.15) * (y < 0.47))
        kl = np.where(y > 0.49, 0.45, 1.0); kl = np.where(np.hypot(x - 0.2555, y - 0.54) < 0.032, 0.08, kl); return m1 * (1 - m2), m2, kl
    t.bauen(farbe)
    def anhaengen(n, w, r, l, b, hoch, m2s, sg):
        v, nn, tt = feder(w, r, (0, 1, 0), l, b, 0.05, 8); v[:, 1] += hoch; u = np.linalg.norm(v - np.array(w), axis=1) / l
        band = smooth(0.80, 0.90, u) * m2s + 0.55 * m2s * smooth(0.10, 0.04, np.abs(u - 0.62)); m1 = smooth(0.40, 0.05, u)
        if sg < 0: v = v * [1, 1, -1]; nn = nn * [1, 1, -1]; tt = tt[:, ::-1]
        t.platte(5, v, nn, tt, n + ("_r" if sg > 0 else "_l"), m1, band, 1.0, "feder")
    for sg in (1, -1):
        for i, (n, e, w, r, l, b) in enumerate(F):
            anhaengen(n, w, r, l, b, -0.004 * (i % 2) - 0.002, 1.0 if n[0] == "p" else 0.75, sg)
            anhaengen(n, w + np.array([0.012, 0.012, 0]), r, l * 0.52, b * 1.02, 0.006 + 0.003 * (i % 2), 0.0, sg)           # Deckfedern
            anhaengen(n, w + np.array([0.020, 0.018, 0]), r, l * 0.30, b * 1.0, 0.012 + 0.003 * (i % 2), 0.0, sg)
            anhaengen(n, w + np.array([0.012, -0.016, 0]), r, l * 0.42, b * 1.0, -0.012, 0.0, sg)
        for i in range(5):
            a = np.radians(3 + 7.5 * i); anhaengen(f"sf{i}", np.array([-0.235, 0.335, 0.008 + 0.011 * i]), np.array([-np.cos(a), -0.05, np.sin(a)]), 0.36 - 0.022 * i, 0.062, 0.012 - 0.004 * i, 1.0, sg)
            anhaengen(f"sf{i}", np.array([-0.205, 0.345, 0.008 + 0.012 * i]), np.array([-np.cos(a), -0.05, np.sin(a)]), 0.17, 0.060, 0.020 - 0.004 * i, 0.0, sg)
    return t
