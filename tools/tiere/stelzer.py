"""Stelzer: sanfter Riese auf langen dünnen Beinen."""
import numpy as np
from form import *

def bau():
    t = Tier("stelzer"); K = t.knochen
    K("wurzel", None, (0, 1.42, 0)); K("huefte", "wurzel", (-0.20, 1.42, 0)); K("lende", "wurzel", (-0.05, 1.43, 0)); K("brust", "lende", (0.14, 1.44, 0))
    K("hals", "brust", (0.27, 1.52, 0)); K("hals2", "hals", (0.42, 1.74, 0)); K("kopf", "hals2", (0.50, 1.98, 0)); K("kiefer", "kopf", (0.545, 1.955, 0)); t.paar("ohr", "kopf", (0.475, 2.035, 0.045)); t.paar("fuehl", "kopf", (0.505, 2.055, 0.022)); t.paar("fuehls", "fuehl", (0.44, 2.18, 0.075))
    K("schw1", "huefte", (-0.36, 1.42, 0)); K("schw2", "schw1", (-0.46, 1.33, 0)); K("schw3", "schw2", (-0.52, 1.20, 0))
    B = {"v": ("brust", (0.17, 1.36, 0.095), (0.10, 0.80, 0.135), (0.165, 0.13, 0.130), (0.195, 0.03, 0.130)), "h": ("huefte", (-0.24, 1.37, 0.095), (-0.16, 0.86, 0.140), (-0.30, 0.15, 0.130), (-0.265, 0.03, 0.130))}
    for n, (e, a, b, c, d) in B.items(): t.paar(n + "ob", e, a); t.paar(n + "un", n + "ob", b); t.paar(n + "fu", n + "un", c)
    g = t.gruppe(0, 0.0058, 0.09, 18000, "haut"); g.gelenk = 0.035
    g.kegel((-0.24, 1.42, 0), (-0.04, 1.40, 0), 0.128, 0.145, "huefte", 0.95); g.kegel((-0.06, 1.40, 0), (0.15, 1.43, 0), 0.145, 0.135, "lende", 0.95); g.kegel((0.13, 1.43, 0), (0.28, 1.52, 0), 0.132, 0.086, "brust", 0.92)
    g.kegel((0.26, 1.50, 0), (0.42, 1.74, 0), 0.086, 0.054, "hals", 0.92); g.kegel((0.42, 1.74, 0), (0.50, 1.98, 0), 0.054, 0.042, "hals2", 0.95); g.ball((0.530, 1.998, 0), (0.078, 0.058, 0.056), "kopf", (0, 0, -14), k=0.04); g.kegel((0.57, 1.985, 0), (0.695, 1.925, 0), 0.040, 0.026, "kopf", 0.95, k=0.04)
    g.kette([(-0.32, 1.44, 0), (-0.42, 1.38, 0), (-0.49, 1.27, 0), (-0.53, 1.14, 0)], [0.055, 0.036, 0.024, 0.016], ["schw1", "schw1", "schw2"])
    n0 = len(g.P); g.kegel((0.485, 2.030, 0.040), (0.395, 2.075, 0.135), 0.024, 0.008, "ohr_r", 1.0, 0.45, k=0.02)
    for n, dk in (("v", 1.0), ("h", 1.18)):
        a, b, c, d = [np.array(q) for q in B[n][1:]]; m = a + (b - a) * 0.45
        g.kegel(a + (0, 0.02, -0.02), m, 0.082 * dk, 0.044 * dk, n + "ob_r", k=0.09); g.kegel(m, b, 0.044 * dk, 0.030, n + "ob_r", k=0.03); g.ball(b, (0.036, 0.040, 0.034), n + "un_r", k=0.03); g.kegel(b, b + (c - b) * 0.5, 0.030, 0.021, n + "un_r", k=0.03); g.kegel(b + (c - b) * 0.5, c, 0.021, 0.020, n + "un_r", k=0.02); g.kegel(c, d + (0, 0.02, 0), 0.022, 0.026, n + "fu_r", k=0.02)
        for w in (-32, 32):
            r = np.array([np.cos(np.radians(w)), 0, np.sin(np.radians(w))]); g.kegel(d + (0, 0.012, 0), d + r * 0.080 + (0, -0.008, 0), 0.028, 0.017, n + "fu_r", 1, 0.8, k=0.012)
        g.kegel(d + (0, 0.012, 0), d + (-0.055, -0.008, 0), 0.026, 0.015, n + "fu_r", 1, 0.8, k=0.012)
    OF = (0.60, 0.92); AR = 0.0225
    AM, RR = auge_echt(t, g, (0.5680, 2.0080, 0.14), AR, "kopf", 0.10, OF, kipp=-3, raus=0.42, lid=0.13, k=0.012)
    g.spiegel(n0)
    u = t.gruppe(0, 0.0065, 0.02, 600, "kiefer"); u.kegel((0.555, 1.952, 0), (0.678, 1.902, 0), 0.026, 0.017, "kiefer", 0.95, 0.7)
    f = t.gruppe(1, 0.0060, 0.01, 2200, "fuehler"); f.kegel((0.505, 2.045, 0.022), (0.44, 2.18, 0.075), 0.0095, 0.0070, "fuehl_r"); f.kegel((0.44, 2.18, 0.075), (0.33, 2.29, 0.115), 0.0070, 0.0050, "fuehls_r"); f.spiegel()
    k = t.gruppe(3, 0.0062, 0.0, 1600, "leucht"); k.ball((0.318, 2.302, 0.119), (0.026, 0.020, 0.018), "fuehls_r", (0, 20, -45)); k.spiegel()
    # Rückenfahne: weiche Lappen
    r_ = t.gruppe(5, 0.0070, 0.01, 4200, "fahne")
    for x, y, l, kn in [(0.355, 1.735, 0.10, "hals"), (0.285, 1.640, 0.13, "hals"), (0.20, 1.575, 0.16, "brust"), (0.105, 1.555, 0.185, "brust"), (0.005, 1.545, 0.19, "lende"), (-0.095, 1.545, 0.18, "lende"), (-0.19, 1.540, 0.155, "huefte"), (-0.275, 1.520, 0.12, "huefte")]:
        r_.kegel((x, y - 0.03, 0), (x - l * 0.45, y + l * 0.55, 0), 0.040, 0.030, kn, 0.20); r_.kegel((x - l * 0.45, y + l * 0.55, 0), (x - l * 1.02, y + l * 0.72, 0), 0.030, 0.006, kn, 0.20)
    def farbe(T, g, v, n):
        x, y, z = v.T; az = np.abs(z)
        if g.mat == 3: return 1.0, 0.0
        if g.mat == 5: return 0.0, smooth(0.55, 0.95, rausch(v, 11, 3) * 0.3 + 0.9 * smooth(0.0, 0.12, y - 1.58 + np.clip(0.0, 1, 0) - 0.9 * np.clip(x - 0.15, 0, 1)))
        if g.mat != 0: return 0.0, 0.0
        m1 = np.maximum(smooth(0.05, -0.6, n[:, 1]) * (y > 1.2) * (x < 0.32), smooth(0.1, 0.7, n[:, 0] - n[:, 1]) * (x > 0.28) * (y > 1.45) * 0.8)
        fl = smooth(0.32, 0.62, rausch(v, 24, 11)) * smooth(1.33, 1.45, y) * (y < 1.95) * (n[:, 1] > -0.35); band = np.maximum.reduce([smooth(0.035, 0.018, np.abs(y - q)) for q in (0.62, 0.50, 0.38)]) * 0.8
        m2 = np.maximum.reduce([fl * 0.85, smooth(0.26, 0.14, y) * 0.9, band, smooth(0.655, 0.70, x) * 0.6, 0.9 * lidmaske(v, AM, RR, AR, OF, 0.8)]); m1 = np.maximum(m1, 0.8 * (y > 1.9) * smooth(1.985, 1.955, y + 0.35 * np.clip(x - 0.53, 0, 1)) * (x > 0.49)); m1 = np.maximum(m1, 0.7 * (y > 1.9) * smooth(AR * 1.9, AR * 1.4, am_auge(v, AM))); return m1 * (1 - m2), m2
    t.bauen(farbe); t.wachsen("kopf", 1.18); return t
