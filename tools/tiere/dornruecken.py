"""Dornrücken: gepanzerter, gutmütiger Pflanzenfresser der Rostwüste, gebaut wie ein Ankylosaurier. Zwischen den Platten und in den Dornen glüht es."""
import numpy as np
from form import *

def bau():
    t = Tier("dornruecken"); K = t.knochen
    K("wurzel", None, (0, 0.44, 0)); K("huefte", "wurzel", (-0.30, 0.44, 0)); K("lende", "wurzel", (-0.10, 0.45, 0)); K("brust", "lende", (0.14, 0.44, 0))
    K("hals", "brust", (0.34, 0.41, 0)); K("kopf", "hals", (0.47, 0.40, 0)); K("kiefer", "kopf", (0.545, 0.355, 0))
    K("schw1", "huefte", (-0.50, 0.38, 0)); K("schw2", "schw1", (-0.66, 0.32, 0)); K("schw3", "schw2", (-0.80, 0.28, 0)); K("schw4", "schw3", (-0.94, 0.27, 0))
    B = {"v": ("brust", (0.235, 0.36, 0.150), (0.215, 0.215, 0.205), (0.255, 0.085, 0.198), (0.285, 0.03, 0.198)),
         "m": ("lende", (-0.065, 0.36, 0.180), (-0.090, 0.215, 0.240), (-0.060, 0.085, 0.232), (-0.03, 0.03, 0.232)),
         "h": ("huefte", (-0.355, 0.36, 0.155), (-0.335, 0.225, 0.218), (-0.395, 0.09, 0.208), (-0.365, 0.03, 0.208))}
    for n, (e, a, b, c, d) in B.items():
        t.paar(n + "ob", e, a); t.paar(n + "un", n + "ob", b); t.paar(n + "fu", n + "un", c)
    g = t.gruppe(0, 0.0046, 0.07, 22000, "haut"); g.gelenk = 0.03
    g.rohr([(-0.50, 0.385, 0, 0.100, 0.105), (-0.42, 0.395, 0, 0.130, 0.150), (-0.30, 0.400, 0, 0.152, 0.185), (-0.15, 0.402, 0, 0.165, 0.206), (0.00, 0.402, 0, 0.165, 0.204), (0.13, 0.400, 0, 0.155, 0.182), (0.24, 0.402, 0, 0.130, 0.145), (0.33, 0.405, 0, 0.104, 0.108)],
           ["huefte", "huefte", "huefte", "lende", "lende", "brust", "brust"])
    g.rohr([(0.27, 0.402, 0, 0.112, 0.118), (0.36, 0.402, 0, 0.092, 0.094), (0.44, 0.402, 0, 0.077, 0.081), (0.49, 0.405, 0, 0.072, 0.080)], ["hals", "hals", "kopf"], k=0.05)
    # Kopf: breiter Keil mit kräftigen Wangen und hornigem Schnabel
    g.rohr([(0.455, 0.408, 0, 0.060, 0.072), (0.500, 0.412, 0, 0.071, 0.084), (0.545, 0.408, 0, 0.068, 0.079), (0.590, 0.396, 0, 0.056, 0.062), (0.635, 0.383, 0, 0.044, 0.048), (0.672, 0.373, 0, 0.034, 0.037), (0.695, 0.366, 0, 0.022, 0.025)], "kopf", k=0.04, teil=6)
    g.rohr([(-0.42, 0.395, 0, 0.118, 0.125), (-0.54, 0.370, 0, 0.086, 0.092), (-0.68, 0.320, 0, 0.058, 0.063), (-0.82, 0.282, 0, 0.040, 0.043), (-0.96, 0.270, 0, 0.032, 0.034)], ["schw1", "schw1", "schw2", "schw3"], k=0.05)
    n0 = len(g.P)
    g.ball((0.520, 0.376, 0.060), (0.050, 0.030, 0.026), "kopf", (0, -10, -8), k=0.03)                     # Wange
    g.ball((0.560, 0.447, 0.050), (0.036, 0.013, 0.022), "kopf", (0, -14, -14), k=0.022)                  # Brauenwulst
    g.ball((0.688, 0.383, 0.0150), (0.0075, 0.0050, 0.0060), "kopf", (0, 0, 30), k=0.005, ab=True)        # Nasenloch
    for n in "vmh":
        a, b, c, d = [np.array(q) for q in B[n][1:]]; m = (a + b) / 2
        g.rohr([(*(a + (0, 0.02, -0.05)), 0.092, 0.080), (*(m + (0, 0, 0.004)), 0.078, 0.066), (*b, 0.062, 0.056), (*((b + c) / 2), 0.051, 0.048), (*c, 0.048, 0.047), (*(d + (-0.012, 0.016, 0)), 0.054, 0.056)], [n + "ob_r", n + "ob_r", n + "un_r", n + "un_r", n + "fu_r"], k=0.05)
        g.ball(d + (0.004, -0.004, 0), (0.066, 0.030, 0.062), n + "fu_r", k=0.025)
        for f, u_ in ((0.30, 0.0), (0.62, 0.3)):                                                           # Hautfalten am Knie
            q = b + (c - b) * f; g.rohr([(q[0] - 0.050, q[1] + 0.004, q[2] - 0.03, 0.0035), (q[0] - 0.052, q[1] - 0.002, q[2] + 0.02, 0.0045), (q[0] - 0.010, q[1] - 0.004, q[2] + 0.052, 0.0035)], n + "un_r", k=0.010, teil=4, ab=True)
    OF = (0.62, 0.95); AR = 0.0180
    AM, RR = auge_echt(t, g, (0.625, 0.4240, 0.15), AR, "kopf", 0.10, OF, kipp=-5, raus=0.30, lid=0.16, k=0.010, fein=0.0018, achse=(-0.40, 0, -0.9))
    g.spiegel(n0)
    mund(t, [g], [(0.690, 0.3580, 0.06), (0.670, 0.3520, 0.08), (0.640, 0.3500, 0.09), (0.605, 0.3505, 0.10), (0.575, 0.3560, 0.12), (0.552, 0.3640, 0.13)], 0.0014, "kopf", 0.0012, fein=0.0014, ziel=420, achse=(0, 0, -1)); t.gr[-1].spiegel()
    u = t.gruppe(0, 0.005, 0.02, 1100, "kiefer"); u.rohr([(0.525, 0.3560, 0, 0.0260, 0.0540), (0.590, 0.3480, 0, 0.0180, 0.0450), (0.640, 0.3450, 0, 0.0130, 0.0330), (0.676, 0.3460, 0, 0.0080, 0.0200)], "kiefer")
    # Panzer: überlappende Bänder quer über den Rücken
    X = [(-0.455, 0.44, 0.115, 0.150, 0.165, "schw1", 16), (-0.345, 0.455, 0.105, 0.185, 0.215, "huefte", 10), (-0.225, 0.463, 0.105, 0.207, 0.243, "huefte", 5), (-0.105, 0.467, 0.105, 0.215, 0.252, "lende", 1),
         (0.015, 0.465, 0.105, 0.210, 0.246, "lende", -3), (0.130, 0.460, 0.105, 0.195, 0.226, "brust", -8), (0.240, 0.452, 0.100, 0.165, 0.190, "brust", -14)]
    for i, (x, y, rx, ry, rz, kn, dr) in enumerate(X):
        p = t.gruppe(4, 0.0060, 0.010, 1700, "panzer")
        p.ball((x, y - 0.02, 0), (rx * 0.94, ry, rz), kn, (0, 0, dr)); p.ball((x - 0.028, y - 0.045, 0), (rx * 1.02, ry * 0.97, rz * 0.965), kn, (0, 0, dr), k=0.010, ab=True)
        p.ball((x, y - 0.32, 0), (0.6, 0.27, 0.7), kn, k=0.02, ab=True)
        for w in np.arange(-75, 76, 15):                                                                    # Buckelschuppen am Vorderrand
            a = np.radians(w); p.ball((x + rx * 0.42, y - 0.022 + ry * np.cos(a) * 0.905, rz * np.sin(a) * 0.905), (0.018, 0.012, 0.018), kn, (np.degrees(a), 0, 0), k=0.014)
    ks = t.gruppe(4, 0.0045, 0.02, 1500, "panzer"); ks.ball((0.478, 0.436, 0), (0.080, 0.060, 0.082), "kopf", (0, 0, 10)); ks.ball((0.474, 0.402, 0), (0.100, 0.062, 0.088), "kopf", (0, 0, 10), k=0.010, ab=True)
    ks.rohr([(0.555, 0.464, 0, 0.012, 0.030), (0.600, 0.446, 0, 0.012, 0.026), (0.640, 0.421, 0, 0.009, 0.018)], "kopf", k=0.02)
    # Dornen auf jeder Platte: Mitte groß, zwei je Seite
    h = t.gruppe(1, 0.0042, 0.010, 10000, "dorn"); D = []
    def dorn(a, m, e, r0, r1, r2, kn): h.rohr([(*a, r0), (*((a * 2 + m) / 3), r0 * 0.80), (*m, r1), (*e, r2)], kn, k=0.006, teil=4); D.append((a, m, e))
    for i, (x, y, rx, ry, rz, kn, dr) in enumerate(X):
        for w, lg in ((0, 1.0), (30, 0.95), (62, 0.72)):
            for sg in ((1,) if w == 0 else (1, -1)):
                a = np.radians(w) * sg; ob = np.array([x + 0.010, y - 0.02 + ry * np.cos(a) * 0.985, rz * np.sin(a) * 0.985]); r = np.array([-0.38, np.cos(a), np.sin(a)]); r /= np.linalg.norm(r)
                L = (0.118 - 0.009 * abs(i - 3)) * lg; dorn(ob - r * 0.014, ob + r * L * 0.55 + (-0.004, 0, 0), ob + r * L + (-0.030, -0.004, 0), 0.0275 * lg ** 0.5, 0.0125, 0.0026, kn)
    for s in (1, -1):
        dorn(np.array([0.450, 0.446, 0.066 * s]), np.array([0.418, 0.482, 0.092 * s]), np.array([0.372, 0.512, 0.108 * s]), 0.0200, 0.0115, 0.0025, "kopf")
        for q, kn in (((-0.60, 0.350), "schw1"), ((-0.74, 0.305), "schw2"), ((-0.88, 0.283), "schw3")):
            a = np.array([q[0], q[1] + 0.03, 0.035 * s]); e = np.array([q[0] - 0.045, q[1] + 0.085, 0.085 * s]); dorn(a, (a + e) / 2 + (0.004, 0.004, 0), e, 0.016, 0.0085, 0.002, kn)
        for w in (0, 70, -70):
            a = np.array([-0.95, 0.27, 0.0]); e = np.array([-0.985 - 0.03 * (w == 0), 0.27 + 0.10 * np.sin(np.radians(90 - abs(w))) * 0.8, 0.095 * s * (0.25 + abs(np.sin(np.radians(w))))]); dorn(a, (a + e) / 2, e, 0.024, 0.013, 0.003, "schw4")
    kr = t.gruppe(1, 0.0038, 0.0, 2200, "kralle")
    for n in "vmh":
        d = np.array(B[n][4])
        for q in (-0.036, -0.012, 0.012, 0.036): kr.rohr([(*(d + (0.044 - abs(q) * 0.5, -0.002, q)), 0.0120, 0.0110), (*(d + (0.068 - abs(q) * 0.5, -0.010, q)), 0.0100, 0.0100), (*(d + (0.078 - abs(q) * 0.5, -0.020, q)), 0.0045, 0.0060)], n + "fu_r", teil=3)
    kr.spiegel()
    def farbe(T, g, v, n):
        x, y, z = v.T; az = np.abs(z)
        if g.bem == "dorn":                 # m1 = Glut, nimmt zur Spitze hin zu
            u = np.zeros(len(x)); bd = np.full(len(x), 1e9)
            for a, m, e in D:
                L1, L2 = np.linalg.norm(m - a), np.linalg.norm(e - m)
                for p, q, l0, l in ((a, m, 0.0, L1), (m, e, L1, L2)):
                    s = np.clip(((v - p) @ (q - p)) / (l * l), 0, 1); d = np.linalg.norm(v - (p + s[:, None] * (q - p)), axis=1); k = d < bd; bd[k] = d[k]; u[k] = (l0 + s[k] * l) / (L1 + L2)
            return smooth(0.30, 1.0, u), 0.0
        if g.mat == 4:
            r = smooth(0.25, 0.9, np.clip(1 - np.abs(n[:, 1]), 0, 1)) * 0.22 + 0.25 * smooth(0.2, 0.8, rausch(v, 40, 3)); return r, 0.0
        if g.mat != 0: return 0.0, 0.0
        m1 = np.maximum(smooth(0.0, -0.7, n[:, 1]) * (y > 0.16) * (az < 0.2), 0.75 * smooth(0.385, 0.350, y) * (x > 0.50))
        m2 = np.maximum(smooth(0.13, 0.04, y) * 0.75, 0.34 * smooth(0.0, 0.9, rausch(v, 18, 5)) * (y > 0.2) * smooth(-0.2, 0.6, n[:, 1]))
        m2 = np.maximum(m2, 0.80 * smooth(0.655, 0.690, x + 0.25 * np.clip(0.375 - y, 0, 1)))
        m2 = np.maximum(m2, 0.80 * lidmaske(v, AM, RR, AR, OF, 0.7)); return m1 * (1 - m2), m2
    t.bauen(farbe); t.wachsen("kopf", 1.16); return t
