"""Hüpfling: kleiner runder Springer mit Riesenohren."""
import numpy as np
from form import *

def bau():
    t = Tier("huepfling"); K = t.knochen
    K("wurzel", None, (0, 0.155, 0)); K("huefte", "wurzel", (-0.05, 0.15, 0)); K("brust", "wurzel", (0.035, 0.165, 0)); K("kopf", "brust", (0.085, 0.215, 0))
    t.paar("ohr", "kopf", (0.070, 0.270, 0.036)); t.paar("ohrs", "ohr", (0.035, 0.345, 0.062)); t.paar("pfote", "brust", (0.095, 0.150, 0.036))
    K("schw1", "huefte", (-0.115, 0.135, 0)); K("schw2", "schw1", (-0.185, 0.150, 0)); K("schw3", "schw2", (-0.250, 0.185, 0))
    B = {"h": ("huefte", (-0.035, 0.140, 0.058), (0.020, 0.095, 0.080), (-0.070, 0.045, 0.076), (0.005, 0.012, 0.076))}
    for n, (e, a, b, c, d) in B.items(): t.paar(n + "ob", e, a); t.paar(n + "un", n + "ob", b); t.paar(n + "fu", n + "un", c)
    g = t.gruppe(0, 0.0034, 0.04, 9000, "fell"); g.gelenk = 0.012
    g.ball((-0.045, 0.150, 0), (0.090, 0.082, 0.082), "huefte"); g.ball((0.035, 0.165, 0), (0.078, 0.074, 0.072), "brust"); g.ball((0.100, 0.222, 0), (0.064, 0.058, 0.060), "kopf", k=0.035); g.kegel((0.135, 0.212, 0), (0.166, 0.204, 0), 0.030, 0.014, "kopf", k=0.025)
    n0 = len(g.P); g.ball((0.115, 0.203, 0.030), (0.032, 0.024, 0.024), "kopf", k=0.02)
    g.kegel((0.072, 0.262, 0.032), (0.035, 0.345, 0.062), 0.020, 0.030, "ohr_r", 0.50, 1.0, k=0.02); g.kegel((0.035, 0.345, 0.062), (-0.020, 0.425, 0.095), 0.030, 0.007, "ohrs_r", 0.50, 1.0, k=0.02); g.ball((0.052, 0.352, 0.082), (0.024, 0.078, 0.017), "ohr_r", (0, 22, 30), k=0.01, ab=True)
    g.kegel((0.080, 0.155, 0.040), (0.120, 0.128, 0.040), 0.0165, 0.0095, "pfote_r", k=0.02); g.ball((0.127, 0.123, 0.040), (0.0125, 0.0095, 0.0105), "pfote_r", k=0.008)
    a, b, c, d = [np.array(q) for q in B["h"][1:]]; g.ball((-0.015, 0.120, 0.066), (0.062, 0.050, 0.030), "hob_r", (0, 0, -32), k=0.03); g.kegel(b, c, 0.0185, 0.0115, "hun_r", k=0.015); g.kegel(c, d + (0.012, -0.002, 0), 0.0115, 0.0130, "hfu_r", 1.0, 0.85, k=0.01)
    for q in (-0.011, 0.0, 0.011): g.ball(d + (0.026, -0.004, q), (0.0165, 0.0078, 0.0068), "hfu_r", k=0.006)
    g.spiegel(n0)
    g.kette([(-0.105, 0.135, 0), (-0.185, 0.150, 0), (-0.250, 0.185, 0)], [0.013, 0.0085, 0.0085], ["schw1", "schw2"], k=0.02); g.ball((-0.275, 0.205, 0), (0.044, 0.030, 0.027), "schw3", (0, 0, -35), k=0.015)
    na = t.gruppe(6, 0.0022, 0.0, 250, "nase"); na.ball((0.1790, 0.2070, 0), (0.0068, 0.0060, 0.0085), "kopf")
    au = t.gruppe(2, 0.0022, 0.0, 800, "auge"); au.ball((0.1230, 0.2360, 0.0435), 0.0195, "kopf"); au.spiegel()
    def farbe(T, g, v, n):
        x, y, z = v.T; az = np.abs(z)
        if g.mat == 2:
            q = np.stack([x - 0.123, y - 0.236, az - 0.0435], 1); q /= np.linalg.norm(q, axis=1, keepdims=True); b = np.array([0.60, 0.08, 0.80]); return np.clip(q @ (b / np.linalg.norm(b)), 0, 1), 0.0
        if g.mat != 0: return 0.0, 0.0
        ohr = (y > 0.275) & (x < 0.09); innen = smooth(0.2, 0.6, n[:, 2] * np.sign(z) * 0.8 + n[:, 0] * 0.6) * ohr
        m1 = np.maximum(smooth(0.05, -0.45, n[:, 1] - 0.35 * n[:, 0]) * (y < 0.21), smooth(0.212, 0.198, y) * (x > 0.12)); m1 = np.where(ohr, innen, m1)
        m2 = np.maximum.reduce([smooth(-0.265, -0.285, x), smooth(0.385, 0.410, y), 0.75 * smooth(0.014, 0.005, az) * smooth(0.215, 0.235, y) * (x < 0.10) * ~ohr])
        for px, py, r in ((-0.03, 0.205, 0.016), (-0.075, 0.185, 0.014), (0.012, 0.200, 0.011), (-0.055, 0.155, 0.010)): m2 = np.maximum(m2, 0.9 * smooth(r, r * 0.5, np.hypot(x - px, y - py)) * (az > 0.035) * ~ohr)
        kl = np.where(ohr, 0.35, 1.0); kl = np.where(np.hypot(x - 0.123, y - 0.236) < 0.034, 0.12, kl); kl = np.where(y < 0.05, 0.35, kl); kl = np.where(x < -0.235, 2.0, kl); kl = np.where(x > 0.14, 0.3, kl); return m1 * (1 - m2), m2, kl
    t.bauen(farbe); return t
