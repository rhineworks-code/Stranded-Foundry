"""Dornrücken: gepanzerter, freundlicher Brocken der Rostwüste."""
import numpy as np
from form import *

def bau():
    t = Tier("dornruecken"); K = t.knochen
    K("wurzel", None, (0, 0.44, 0)); K("huefte", "wurzel", (-0.30, 0.44, 0)); K("lende", "wurzel", (-0.10, 0.45, 0)); K("brust", "lende", (0.14, 0.44, 0))
    K("hals", "brust", (0.38, 0.42, 0)); K("kopf", "hals", (0.50, 0.41, 0)); K("kiefer", "kopf", (0.56, 0.355, 0))
    K("schw1", "huefte", (-0.52, 0.38, 0)); K("schw2", "schw1", (-0.66, 0.32, 0)); K("schw3", "schw2", (-0.80, 0.28, 0)); K("schw4", "schw3", (-0.94, 0.27, 0))
    B = {"v": ("brust", (0.235, 0.36, 0.155), (0.225, 0.215, 0.215), (0.255, 0.085, 0.205), (0.29, 0.03, 0.205)),
         "m": ("lende", (-0.065, 0.36, 0.185), (-0.085, 0.215, 0.250), (-0.065, 0.085, 0.240), (-0.03, 0.03, 0.240)),
         "h": ("huefte", (-0.355, 0.36, 0.160), (-0.345, 0.225, 0.225), (-0.395, 0.09, 0.215), (-0.36, 0.03, 0.215))}
    for n, (e, a, b, c, d) in B.items():
        t.paar(n + "ob", e, a); t.paar(n + "un", n + "ob", b); t.paar(n + "fu", n + "un", c)
    g = t.gruppe(0, 0.0075, 0.08, 9000, "haut"); g.gelenk = 0.03
    g.kegel((-0.34, 0.405, 0), (-0.10, 0.41, 0), 0.160, 0.185, "huefte", 1.12, 0.92); g.kegel((-0.12, 0.41, 0), (0.12, 0.41, 0), 0.185, 0.175, "lende", 1.12, 0.92)
    g.kegel((0.10, 0.41, 0), (0.26, 0.41, 0), 0.175, 0.135, "brust", 1.10, 0.95)
    g.kegel((0.24, 0.41, 0), (0.44, 0.40, 0), 0.125, 0.092, "hals", 1.08)
    g.ball((0.535, 0.412, 0), (0.105, 0.080, 0.094), "kopf", k=0.05); g.kegel((0.58, 0.395, 0), (0.685, 0.365, 0), 0.066, 0.046, "kopf", 1.12, 0.85, k=0.05)
    g.kette([(-0.42, 0.40, 0), (-0.54, 0.375, 0), (-0.68, 0.32, 0), (-0.82, 0.28, 0), (-0.95, 0.27, 0)], [0.125, 0.092, 0.062, 0.043, 0.034], ["schw1", "schw1", "schw2", "schw3"])
    n0 = len(g.P)
    g.ball((0.575, 0.435, 0.060), (0.040, 0.034, 0.030), "kopf", k=0.03); g.ball((0.592, 0.432, 0.090), 0.024, "kopf", k=0.012, ab=True)
    g.ball((0.700, 0.383, 0.024), (0.010, 0.007, 0.008), "kopf", k=0.008, ab=True)
    for n in "vmh":
        a, b, c, d = [np.array(q) for q in B[n][1:]]
        g.kegel(a + (0, 0.01, -0.03), b, 0.098, 0.068, n + "ob_r", k=0.06); g.kegel(b, c, 0.066, 0.052, n + "un_r", k=0.03); g.kegel(c, d + (-0.02, 0.012, 0), 0.054, 0.060, n + "fu_r", k=0.03)
        g.ball(d + (0.0, -0.004, 0), (0.072, 0.034, 0.066), n + "fu_r", k=0.025)
    g.spiegel(n0)
    u = t.gruppe(0, 0.006, 0.03, 900, "kiefer"); u.kegel((0.555, 0.352, 0), (0.668, 0.333, 0), 0.050, 0.034, "kiefer", 1.15, 0.55)
    # Panzer: überlappende Bänder quer über den Rücken
    X = [(-0.455, 0.44, 0.115, 0.150, 0.165, "schw1", 16), (-0.345, 0.455, 0.105, 0.185, 0.215, "huefte", 10), (-0.225, 0.463, 0.105, 0.207, 0.243, "huefte", 5), (-0.105, 0.467, 0.105, 0.215, 0.252, "lende", 1),
         (0.015, 0.465, 0.105, 0.210, 0.246, "lende", -3), (0.130, 0.460, 0.105, 0.195, 0.226, "brust", -8), (0.240, 0.452, 0.100, 0.165, 0.190, "brust", -14)]
    for i, (x, y, rx, ry, rz, kn, dr) in enumerate(X):
        p = t.gruppe(4, 0.0065, 0.012, 1300, "panzer")
        p.ball((x, y - 0.02, 0), (rx, ry, rz), kn, (0, 0, dr)); p.ball((x - 0.028, y - 0.045, 0), (rx * 1.02, ry * 0.97, rz * 0.965), kn, (0, 0, dr), k=0.014, ab=True)
        p.ball((x, y - 0.32, 0), (0.6, 0.27, 0.7), kn, k=0.02, ab=True)
    ks = t.gruppe(4, 0.0055, 0.02, 1100, "panzer"); ks.ball((0.515, 0.450, 0), (0.105, 0.060, 0.092), "kopf", (0, 0, 8)); ks.ball((0.505, 0.418, 0), (0.12, 0.060, 0.093), "kopf", (0, 0, 8), k=0.012, ab=True)
    ks.kegel((0.60, 0.448, 0), (0.665, 0.412, 0), 0.024, 0.016, "kopf", 1.5, k=0.02)
    # Dornen auf jeder Platte: Mitte groß, zwei je Seite
    h = t.gruppe(1, 0.0048, 0.012, 7000, "dorn")
    for i, (x, y, rx, ry, rz, kn, dr) in enumerate(X):
        for w, lg in ((0, 1.0), (30, 0.95), (62, 0.72)):
            for sg in ((1,) if w == 0 else (1, -1)):
                a = np.radians(w) * sg; ob = np.array([x + 0.018, y - 0.02 + ry * np.cos(a) * 0.985, rz * np.sin(a) * 0.985]); r = np.array([-0.45, np.cos(a), np.sin(a)]); r /= np.linalg.norm(r)
                L = (0.135 - 0.010 * abs(i - 3)) * lg
                h.kegel(ob - r * 0.012, ob + r * L * 0.55, 0.026 * lg ** 0.5, 0.0145, kn); h.kegel(ob + r * L * 0.55, ob + r * L + np.array([-0.022, 0, 0]), 0.0145, 0.0022, kn)
    h.kegel((0.625, 0.420, 0), (0.690, 0.505, 0), 0.021, 0.003, "kopf")                    # Nasenhorn
    for s in (1, -1):
        h.kegel((0.475, 0.462, 0.070 * s), (0.400, 0.535, 0.125 * s), 0.022, 0.003, "kopf")
        for q, kn in (((-0.60, 0.350), "schw1"), ((-0.74, 0.305), "schw2"), ((-0.88, 0.283), "schw3")):
            h.kegel((q[0], q[1] + 0.03, 0.035 * s), (q[0] - 0.035, q[1] + 0.085, 0.085 * s), 0.017, 0.002, kn)
        for a in (0, 70, -70):
            h.kegel((-0.95, 0.27, 0.0), (-0.985 - 0.03 * (a == 0), 0.27 + 0.10 * np.sin(np.radians(90 - abs(a))) * 0.8, 0.095 * s * (0.25 + abs(np.sin(np.radians(a))))), 0.024, 0.003, "schw4")
    kr = t.gruppe(1, 0.0042, 0.0, 2200, "kralle")
    for n in "vmh":
        d = np.array(B[n][4])
        for q in (-0.034, 0.0, 0.034): kr.kegel(d + (0.050 - abs(q) * 0.4, -0.004, q), d + (0.092 - abs(q) * 0.4, -0.018, q), 0.0145, 0.004, n + "fu_r")
    kr.spiegel()
    au = t.gruppe(2, 0.0035, 0.0, 900, "auge"); au.ball((0.5875, 0.4345, 0.0735), 0.0225, "kopf"); au.spiegel()
    na = t.gruppe(6, 0.004, 0.008, 300); na.ball((0.722, 0.374, 0), (0.012, 0.012, 0.022), "kopf")
    def farbe(T, g, v, n):
        x, y, z = v.T; az = np.abs(z)
        if g.mat == 2:
            d = np.stack([x - 0.5875, y - 0.4345, az - 0.0735], 1); d /= np.linalg.norm(d, axis=1, keepdims=True); b = np.array([0.62, 0.10, 0.78]); b /= np.linalg.norm(b); return np.clip(d @ b, 0, 1), 0.0
        if g.mat == 4:
            # Plattenränder heller abgewetzt
            r = smooth(0.25, 0.9, np.clip(1 - np.abs(n[:, 1]), 0, 1)) * 0.25 + 0.35 * (rausch(v, 26, 3) > 0.45); return r, 0.0
        if g.mat != 0: return 0.0, 0.0
        m1 = np.maximum(smooth(0.1, -0.6, n[:, 1]) * (y > 0.16) * (az < 0.2), 0.9 * smooth(0.385, 0.355, y) * (x > 0.52))
        m2 = np.maximum(smooth(0.12, 0.05, y) * 0.8, 0.55 * smooth(0.35, 0.8, rausch(v, 22, 5)) * (y > 0.2))
        return m1 * (1 - m2), m2
    t.bauen(farbe); return t
