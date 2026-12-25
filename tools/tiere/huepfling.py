"""Hüpfling: kleiner Springer zwischen Hase und Springmaus, Quastenschwanz."""
import numpy as np
from form import *

def bau():
    t = Tier("huepfling"); K = t.knochen
    K("wurzel", None, (0, 0.155, 0)); K("huefte", "wurzel", (-0.05, 0.15, 0)); K("brust", "wurzel", (0.035, 0.165, 0)); K("kopf", "brust", (0.080, 0.205, 0))
    t.paar("ohr", "kopf", (0.072, 0.262, 0.026)); t.paar("ohrs", "ohr", (0.040, 0.345, 0.050)); t.paar("pfote", "brust", (0.092, 0.150, 0.034))
    K("schw1", "huefte", (-0.115, 0.135, 0)); K("schw2", "schw1", (-0.185, 0.150, 0)); K("schw3", "schw2", (-0.250, 0.185, 0))
    B = {"h": ("huefte", (-0.035, 0.140, 0.052), (0.020, 0.095, 0.070), (-0.070, 0.045, 0.066), (0.005, 0.012, 0.066))}
    for n, (e, a, b, c, d) in B.items(): t.paar(n + "ob", e, a); t.paar(n + "un", n + "ob", b); t.paar(n + "fu", n + "un", c)
    g = t.gruppe(0, 0.0022, 0.035, 11000, "fell"); g.gelenk = 0.012
    g.ball((-0.045, 0.148, 0), (0.090, 0.078, 0.070), "huefte", (0, 0, 12)); g.ball((0.035, 0.162, 0), (0.070, 0.064, 0.056), "brust", (0, 0, 22)); g.ball((0.070, 0.190, 0), (0.040, 0.044, 0.040), "brust", (0, 0, 40))
    # Kopf: länglich, hohe Stirn, geteilte Oberlippe
    g.ball((0.100, 0.228, 0), (0.054, 0.043, 0.041), "kopf", (0, 0, -16), k=0.028); g.kegel((0.128, 0.217, 0), (0.158, 0.207, 0), 0.0295, 0.0185, "kopf", 0.92, 1.0, k=0.022)
    n0 = len(g.P)
    g.ball((0.105, 0.210, 0.022), (0.034, 0.024, 0.020), "kopf", k=0.02); g.ball((0.1620, 0.2020, 0.0075), (0.0120, 0.0100, 0.0085), "kopf", k=0.006)
    g.kegel((0.074, 0.252, 0.022), (0.042, 0.345, 0.050), 0.0135, 0.0250, "ohr_r", 0.42, 1.0, k=0.016); g.kegel((0.042, 0.345, 0.050), (0.002, 0.432, 0.074), 0.0250, 0.0060, "ohrs_r", 0.42, 1.0, k=0.02); g.ball((0.054, 0.350, 0.0635), (0.0190, 0.076, 0.0115), "ohr_r", (0, 20, 25), k=0.006, ab=True)
    g.kegel((0.078, 0.152, 0.034), (0.114, 0.124, 0.034), 0.0160, 0.0085, "pfote_r", k=0.02); g.ball((0.121, 0.119, 0.034), (0.0115, 0.0075, 0.0085), "pfote_r", k=0.006)
    a, b, c, d = [np.array(q) for q in B["h"][1:]]; g.ball((-0.016, 0.120, 0.056), (0.060, 0.050, 0.026), "hob_r", (0, 0, -32), k=0.03); g.kegel(b, c, 0.0175, 0.0100, "hun_r", k=0.015); g.kegel(c, d + (0.012, -0.002, 0), 0.0100, 0.0110, "hfu_r", 1.0, 0.85, k=0.01)
    for q in (-0.0095, 0.0, 0.0095): g.ball(d + (0.026, -0.004, q), (0.0160, 0.0070, 0.0056), "hfu_r", k=0.005)
    OF = (0.66, 0.90); AR = 0.0150
    AM, RR = auge_echt(t, g, (0.1160, 0.2370, 0.08), AR, "kopf", 0.10, OF, kipp=4, raus=0.40, k=0.007, fein=0.0014, ziel=1000)
    g.spiegel(n0)
    g.kette([(-0.105, 0.135, 0), (-0.185, 0.150, 0), (-0.250, 0.185, 0)], [0.011, 0.0065, 0.0065], ["schw1", "schw2"], k=0.02); g.ball((-0.275, 0.205, 0), (0.036, 0.017, 0.016), "schw3", (0, 0, -35), k=0.012)
    na = t.gruppe(7, 0.0014, 0.004, 260, "nase"); na.ball((0.1755, 0.2110, 0), (0.0040, 0.0038, 0.0068), "kopf"); na.ball((0.1750, 0.2070, 0), (0.0036, 0.0045, 0.0026), "kopf")
    def farbe(T, g, v, n):
        x, y, z = v.T; az = np.abs(z)
        if g.mat != 0: return 0.0, 0.0
        ohr = (y > 0.268) & (x < 0.090); innen = smooth(0.15, 0.55, n[:, 2] * np.sign(z) * 0.8 + n[:, 0] * 0.6) * ohr; kopf = (x > 0.075) & (y > 0.178) & ~ohr
        d = am_auge(v, AM); lid = lidmaske(v, AM, RR, AR, OF, 0.6)
        m1 = np.maximum(smooth(0.05, -0.55, n[:, 1] - 0.30 * n[:, 0]) * (y < 0.20), 0.9 * smooth(0.208, 0.196, y) * (x > 0.12))
        m1 = np.maximum(m1, 0.55 * kopf * smooth(AR * 1.75, AR * 1.25, d)); m1 = np.where(ohr, innen * 0.55, m1)                    # heller Augenring wie beim Wildkaninchen
        ruecken = 0.36 * smooth(0.15, 0.85, n[:, 1]) * ~ohr
        m2 = np.maximum.reduce([smooth(-0.262, -0.285, x), smooth(0.392, 0.418, y), ruecken, lid]); m1 = m1 * (1 - np.maximum(lid, smooth(0.392, 0.418, y)))
        kl = np.where(ohr, 0.16, 1.0); kl = np.where(kopf, np.minimum(0.50, 0.05 + 0.7 * smooth(AR * 1.05, AR * 2.1, d)), kl); kl = np.where(kopf & (x > 0.142), 0.20, kl); kl = np.where(y < 0.045, 0.35, kl); kl = np.where(x < -0.235, 2.4, kl); kl = np.where((x < -0.125) & (x > -0.235), 0.35, kl)
        st = np.where(ohr, -1.0, smooth(0.100, 0.055, y) * (x > -0.10)); st = np.where((n[:, 0] > 0.45) & (y < 0.20), 1.0, st); return m1, m2, kl, st
    t.bauen(farbe); t.wachsen("kopf", 1.12); return t
