"""Glutmolch: Salamander aus dem Vulkangebiet. Auf dem Rücken reißt die dunkle Haut auf, darunter glüht es (Shader, muster 4)."""
import numpy as np
from form import *

def bau():
    t = Tier("glutmolch"); K = t.knochen
    K("wurzel", None, (0, 0.20, 0)); K("huefte", "wurzel", (-0.24, 0.20, 0)); K("lende", "wurzel", (-0.08, 0.205, 0)); K("brust", "lende", (0.10, 0.21, 0))
    K("hals", "brust", (0.25, 0.225, 0)); K("kopf", "hals", (0.35, 0.245, 0)); K("kiefer", "kopf", (0.375, 0.222, 0))
    K("schw1", "huefte", (-0.36, 0.195, 0)); K("schw2", "schw1", (-0.54, 0.165, 0)); K("schw3", "schw2", (-0.72, 0.140, 0)); K("schw4", "schw3", (-0.90, 0.130, 0))
    B = {"v": ("brust", (0.17, 0.195, 0.085), (0.145, 0.205, 0.210), (0.195, 0.055, 0.245), (0.235, 0.018, 0.262)),
         "h": ("huefte", (-0.27, 0.190, 0.085), (-0.225, 0.205, 0.210), (-0.295, 0.055, 0.245), (-0.255, 0.018, 0.266))}
    for n, (e, a, b, c, d) in B.items():
        t.paar(n + "ob", e, a); t.paar(n + "un", n + "ob", b); t.paar(n + "fu", n + "un", c)
    for i, x in enumerate((0.27, 0.285, 0.30)):
        t.paar(f"kie{i}", "hals", (x, 0.262 - i * 0.022, 0.085))
    g = t.gruppe(0, 0.0038, 0.05, 22000, "haut"); g.gelenk = 0.026
    # Rumpf: flach, an Schultern und Becken breiter, dazwischen leicht tailliert
    g.rohr([(-0.36, 0.190, 0, 0.072, 0.074), (-0.28, 0.194, 0, 0.084, 0.104), (-0.18, 0.198, 0, 0.088, 0.110), (-0.06, 0.200, 0, 0.090, 0.114), (0.06, 0.203, 0, 0.090, 0.112), (0.16, 0.207, 0, 0.084, 0.108), (0.24, 0.216, 0, 0.072, 0.092), (0.31, 0.230, 0, 0.062, 0.084)],
           ["huefte", "huefte", "huefte", "lende", "lende", "brust", "hals"])
    # Kopf: breit und flach, runde Schnauze
    g.rohr([(0.27, 0.228, 0, 0.060, 0.080), (0.33, 0.244, 0, 0.058, 0.098), (0.39, 0.250, 0, 0.055, 0.108), (0.45, 0.247, 0, 0.046, 0.098), (0.50, 0.241, 0, 0.035, 0.076), (0.535, 0.236, 0, 0.022, 0.046), (0.548, 0.234, 0, 0.012, 0.024)], ["hals", "kopf", "kopf", "kopf", "kopf", "kopf"], k=0.03, teil=6)
    # Ruderschwanz: seitlich abgeflacht
    g.rohr([(-0.30, 0.194, 0, 0.082, 0.088), (-0.42, 0.184, 0, 0.074, 0.064), (-0.56, 0.164, 0, 0.064, 0.044), (-0.70, 0.146, 0, 0.050, 0.030), (-0.85, 0.134, 0, 0.033, 0.018), (-0.98, 0.130, 0, 0.016, 0.008), (-1.04, 0.130, 0, 0.004, 0.003)], ["schw1", "schw1", "schw2", "schw3", "schw4", "schw4"], k=0.04)
    n0 = len(g.P)
    g.ball((0.425, 0.286, 0.062), (0.036, 0.024, 0.029), "kopf", (0, -16, -8), k=0.026); g.ball((0.532, 0.254, 0.024), (0.0060, 0.0050, 0.0050), "kopf", k=0.004, ab=True)
    for q in range(5):                                                                                      # Rippenfurchen
        x = 0.10 - q * 0.062; g.rohr([(x, 0.262, 0.074, 0.0035), (x - 0.004, 0.215, 0.120, 0.0050), (x + 0.002, 0.165, 0.112, 0.0035)], "lende" if q > 1 else "brust", k=0.012, teil=5, ab=True)
    for n, dk in (("v", 1.0), ("h", 1.12)):
        a, b, c, d = [np.array(q) for q in B[n][1:]]; m = (b + c) / 2 + (0.004, 0.008, 0.010)
        g.rohr([(*(a + (0, 0, -0.02)), 0.050 * dk), (*((a + b) / 2), 0.040 * dk), (*b, 0.0315 * dk), (*m, 0.0265 * dk), (*(c + (0, 0.004, 0)), 0.0205)], [n + "ob_r", n + "ob_r", n + "un_r", n + "un_r"], k=0.035)
        g.ball(c + (0.012, -0.024, 0.004), (0.030, 0.015, 0.027), n + "fu_r", k=0.022)
        for w, l in ((-54, 0.050), (-20, 0.062), (14, 0.064), (48, 0.052)):
            r = np.array([np.cos(np.radians(w + 18)), 0, np.sin(np.radians(w + 18))]); q = c + (0.014, -0.036, 0.004)
            g.rohr([(*q, 0.0125), (*(q + r * l * 0.55 + (0, 0.004, 0)), 0.0085), (*(q + r * l), 0.0072)], n + "fu_r", k=0.010, teil=3); g.ball(q + r * (l + 0.004), (0.0110, 0.0070, 0.0110), n + "fu_r", k=0.006)
    OF = (0.62, 0.95); AR = 0.0190
    AM, RR = auge_echt(t, g, (0.520, 0.2990, 0.16), AR, "kopf", 0.10, OF, kipp=0, raus=0.42, lid=0.16, k=0.010, hoch=0.10, fein=0.0018, achse=(-0.50, 0, -0.86))
    g.spiegel(n0)
    mund(t, [g], [(0.546, 0.2270, 0.05), (0.530, 0.2240, 0.10), (0.500, 0.2210, 0.13), (0.460, 0.2190, 0.16), (0.420, 0.2200, 0.18), (0.385, 0.2250, 0.18), (0.360, 0.2330, 0.18)], 0.0013, "kopf", 0.0000, fein=0.0014, ziel=460, achse=(0, 0, -1)); t.gr[-1].spiegel()
    u = t.gruppe(0, 0.0042, 0.02, 1700, "kiefer"); u.rohr([(0.340, 0.219, 0, 0.0200, 0.0760), (0.400, 0.216, 0, 0.0195, 0.0920), (0.455, 0.2145, 0, 0.0160, 0.0820), (0.505, 0.2165, 0, 0.0105, 0.0560), (0.534, 0.2215, 0, 0.0050, 0.0250)], "kiefer")
    zu = t.gruppe(7, 0.006, 0.01, 200); zu.ball((0.43, 0.226, 0), (0.06, 0.006, 0.040), "kiefer")
    # Rückenkamm und Kiemenäste glühen
    k = t.gruppe(3, 0.0040, 0.010, 7000, "kamm")
    for x, y, lg, kn in [(0.15, 0.286, 0.070, "brust"), (0.075, 0.289, 0.092, "brust"), (-0.005, 0.288, 0.108, "lende"), (-0.09, 0.286, 0.114, "lende"), (-0.175, 0.282, 0.108, "huefte"), (-0.26, 0.275, 0.098, "huefte"), (-0.345, 0.262, 0.088, "schw1"), (-0.43, 0.250, 0.080, "schw1"),
                          (-0.515, 0.232, 0.070, "schw2"), (-0.60, 0.212, 0.060, "schw2"), (-0.69, 0.190, 0.050, "schw3"), (-0.78, 0.172, 0.040, "schw3")]:
        k.rohr([(x + 0.020, y - 0.022, 0, 0.032, 0.0100), (x - lg * 0.18, y + lg * 0.32, 0, 0.022, 0.0060), (x - lg * 0.52, y + lg * 0.66, 0, 0.0125, 0.0036), (x - lg * 1.0, y + lg * 0.92, 0, 0.0022, 0.0012)], kn, teil=4)
    ks = t.gruppe(3, 0.0036, 0.008, 7000, "kieme")
    for i, (x, lg, w) in enumerate(((0.272, 0.165, 52), (0.288, 0.180, 24), (0.302, 0.150, -4))):
        a = np.array([x, 0.262 - i * 0.022, 0.085]); r = np.array([-0.62, np.sin(np.radians(w)) * 0.9, 0.80]); r /= np.linalg.norm(r); m = a + r * lg * 0.55; e = a + r * lg + np.array([-0.050, 0.030, 0])
        ks.rohr([(*(a - r * 0.015), 0.0150), (*(a + r * lg * 0.25), 0.0125), (*m, 0.0095), (*e, 0.0026)], f"kie{i}_r")
        for u_ in np.linspace(0.22, 0.95, 9):
            q = a + (m - a) * min(1, u_ / 0.55) if u_ < 0.55 else m + (e - m) * ((u_ - 0.55) / 0.45)
            for sg in (1, -1): ks.kegel(q, q + np.array([-0.022, 0.030 * sg, 0.004]) * (1.25 - 0.6 * u_), 0.0042, 0.0014, f"kie{i}_r")
    ks.spiegel()
    def farbe(T, g, v, n):
        x, y, z = v.T; az = np.abs(z)
        if g.mat == 3 and g.bem == "kamm": return smooth(0.0, 0.09, y - 0.225 + 0.02 * (x < -0.5) + np.clip(-0.35 - x, 0, 1) * 0.19), 0.0
        if g.mat == 3: return smooth(0.075, 0.19, az), 0.0
        if g.mat != 0: return 0.0, 0.0
        bauch = smooth(-0.05, -0.75, n[:, 1]) * (y < 0.23) * (az < 0.16); kopf = x > 0.33
        lippe = 0.55 * kopf * smooth(0.240, 0.222, y) * smooth(0.34, 0.42, x)
        fleck = 0.55 * smooth(0.10, 0.85, rausch(v, 17, 7)) * (n[:, 1] > -0.2)
        lid = lidmaske(v, AM, RR, AR, OF, 0.9); return np.maximum.reduce([bauch * 0.70, lippe]) * (1 - lid), np.maximum(fleck * (1 - lippe), 0.5 * lid)
    t.bauen(farbe); t.wachsen("kopf", 1.10); return t
