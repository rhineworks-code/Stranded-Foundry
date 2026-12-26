"""Frostschwinge: Schneeeule der Eisregion. Am sitzenden Vogel liegt ein geformter Flügel an, im Flug öffnen sich einzelne Schwungfedern (je ein Knochen).
Auf Rücken und Flügeldecken leuchten die Federspitzen (Shader, muster 3)."""
import numpy as np
from form import *
ARM = [(0.115, 0.415, 0.085), (0.150, 0.425, 0.335), (0.205, 0.425, 0.610), (0.160, 0.425, 0.800)]     # Schulter, Ellbogen, Handgelenk, Handspitze

def bau():
    t = Tier("frostschwinge"); K = t.knochen
    K("wurzel", None, (0, 0.33, 0)); K("rumpf", "wurzel", (-0.02, 0.35, 0)); K("hals", "rumpf", (0.105, 0.410, 0)); K("kopf", "hals", (0.150, 0.470, 0)); K("kiefer", "kopf", (0.255, 0.500, 0)); K("schw", "rumpf", (-0.215, 0.335, 0))
    t.paar("ober", "rumpf", ARM[0]); t.paar("unter", "ober", ARM[1]); t.paar("hand", "unter", ARM[2]); t.paar("zu", "rumpf", (0.085, 0.385, 0.085))
    B = {"b": ("rumpf", (-0.005, 0.290, 0.058), (0.045, 0.215, 0.074), (-0.035, 0.110, 0.074), (-0.005, 0.018, 0.074))}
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
    g = t.gruppe(0, 0.0032, 0.045, 20000, "fell"); g.gelenk = 0.02
    # Rumpf: birnenförmig, volle Brust, schlank zum Schwanz
    g.rohr([(-0.250, 0.338, 0, 0.022, 0.034), (-0.200, 0.337, 0, 0.044, 0.052), (-0.130, 0.336, 0, 0.074, 0.078), (-0.050, 0.342, 0, 0.098, 0.100), (0.025, 0.358, 0, 0.108, 0.112), (0.085, 0.386, 0, 0.102, 0.110), (0.118, 0.425, 0, 0.088, 0.100), (0.135, 0.470, 0, 0.078, 0.092)],
           ["schw", "rumpf", "rumpf", "rumpf", "rumpf", "rumpf", "hals"])
    # Kopf: breit, oben flach, fast ohne Hals
    g.ball((0.150, 0.527, 0), (0.094, 0.080, 0.108), "kopf", k=0.045); g.ball((0.140, 0.500, 0), (0.090, 0.070, 0.104), "kopf", k=0.045); n0 = len(g.P)
    g.ball((0.204, 0.516, 0.043), (0.036, 0.062, 0.056), "kopf", (0, -24, 0), k=0.022)                    # Gesichtsschleier
    g.rohr([(0.246, 0.545, 0.006, 0.012), (0.246, 0.566, 0.022, 0.012), (0.232, 0.577, 0.046, 0.012), (0.205, 0.572, 0.072, 0.009)], "kopf", k=0.016)      # Brauenbogen
    g.rohr([(0.250, 0.548, 0.0, 0.010), (0.258, 0.520, 0.004, 0.012), (0.256, 0.496, 0.012, 0.010)], "kopf", k=0.012)                                   # Nasenrücken mit Borsten
    OF = (0.60, 0.92); AR = 0.0210
    AM, RR = auge_echt(t, g, (0.420, 0.5290, 0.0520), AR, "kopf", 0.18, OF, kipp=-8, raus=0.26, lid=0.12, k=0.010, fein=0.0018, achse=(-1, 0, -0.10))
    g.rohr([(*(A[0] + (-0.02, -0.005, -0.02)), 0.050, 0.050), (*A[1], 0.026), (*A[2], 0.021), (*A[3], 0.010)], ["ober_r", "unter_r", "hand_r"], k=0.05)
    a, b, c, d = [np.array(q) for q in B["b"][1:]]
    g.rohr([(*(a + (0, 0.025, 0)), 0.064, 0.056), (*((a + b) / 2), 0.056, 0.050), (*b, 0.043, 0.040), (*(b + (c - b) * 0.5), 0.031), (*c, 0.0225), (*(d + (0, 0.020, 0)), 0.0205)], ["bob_r", "bob_r", "bun_r", "bun_r", "bfu_r"], k=0.04)
    for w, l in ((-30, 0.044), (0, 0.052), (30, 0.044), (180, 0.028)):
        r = np.array([np.cos(np.radians(w)), 0, np.sin(np.radians(w))]); m = d + (0, 0.008, 0); g.rohr([(*m, 0.0165), (*(m + r * l * 0.6), 0.0145), (*(m + r * l + (0, -0.004, 0)), 0.0110)], "bfu_r", k=0.010, teil=3)
    g.spiegel(n0)
    # Angelegter Flügel: liegt vom Bug bis über den Schwanz am Körper, unten mit den Schwungfedern
    f = t.gruppe(8, 0.0036, 0.02, 6000, "fluegel")
    f.rohr([(0.112, 0.395, 0.090, 0.030, 0.020), (0.082, 0.390, 0.106, 0.066, 0.022), (0.020, 0.372, 0.112, 0.082, 0.021), (-0.060, 0.352, 0.103, 0.080, 0.019), (-0.140, 0.334, 0.083, 0.066, 0.016), (-0.215, 0.318, 0.060, 0.047, 0.012), (-0.290, 0.304, 0.040, 0.028, 0.008), (-0.355, 0.292, 0.026, 0.009, 0.004)], "zu_r", teil=6)
    f.spiegel()
    kr = t.gruppe(1, 0.0024, 0.004, 2600, "kralle")
    for w, l in ((-30, 0.048), (0, 0.056), (30, 0.048), (180, 0.032)):
        r = np.array([np.cos(np.radians(w)), 0, np.sin(np.radians(w))]); m = d + (0, 0.008, 0); e = m + r * l + (0, -0.002, 0); kr.rohr([(*e, 0.0070), (*(e + r * 0.014 + (0, 0.001, 0)), 0.0058), (*(e + r * 0.026 + (0, -0.010, 0)), 0.0014)], "bfu_r", teil=4)
    kr.spiegel()
    sn = t.gruppe(1, 0.0020, 0.006, 1100, "schnabel"); sn.rohr([(0.252, 0.522, 0, 0.0125, 0.0105), (0.269, 0.517, 0, 0.0115, 0.0092), (0.280, 0.503, 0, 0.0080, 0.0062), (0.2790, 0.487, 0, 0.0018, 0.0018)], "kopf", teil=5)
    su = t.gruppe(1, 0.0022, 0.006, 300, "schnabel"); su.kegel((0.252, 0.503, 0), (0.2700, 0.497, 0), 0.0085, 0.0040, "kiefer", 0.9, 0.6)
    ks = t.gruppe(3, 0.0030, 0.002, 2400, "kristall")
    for sg in (1, -1):
        for x, y, z, l, dz, dx in ((0.130, 0.590, 0.062, 0.060, 0.42, -0.85), (0.104, 0.578, 0.070, 0.044, 0.62, -1.05), (0.152, 0.594, 0.050, 0.036, 0.26, -0.65), (0.086, 0.560, 0.060, 0.030, 0.50, -1.3)):
            r = np.array([dx, 0.85, dz * sg]); r /= np.linalg.norm(r); p = np.array([x, y, z * sg]); ks.kegel(p - r * 0.018, p + r * l * 0.45, 0.0065, 0.0075, "kopf"); ks.kegel(p + r * l * 0.45, p + r * l, 0.0075, 0.0008, "kopf")
    def farbe(T, g, v, n):
        x, y, z = v.T; az = np.abs(z)
        if g.mat == 3: return smooth(0.570, 0.620, y), 0.0
        if g.mat == 8: return smooth(0.10, 0.0, y - 0.300), 0.0
        if g.mat != 0: return 0.0, 0.0
        d = am_auge(v, AM); kopf = (y > 0.445) & (x > 0.03); lid = lidmaske(v, AM, RR, AR, OF, 0.45)
        ro = np.sqrt((y - 0.520) ** 2 + (az - 0.046) ** 2); ges = kopf * smooth(0.072, 0.052, ro) * smooth(0.15, 0.19, x)
        m1 = np.maximum(smooth(0.25, -0.35, n[:, 1] - 0.6 * n[:, 0]) * (az < 0.13) * (y < 0.47), ges); m1 = np.maximum(m1, y < 0.22)
        # feine, versetzte Querbänder: am Rücken kräftiger, auf der Brust nur angedeutet
        rei = np.sin(y * 300 + 60 * az + 1.6 * rausch(v, 26, 2)); band = smooth(0.55, 0.95, rei) * smooth(-0.1, 0.5, np.sin(az * 260 + 40 * x + 2.0 * np.floor(y * 48)))
        m2 = np.maximum.reduce([0.46 * kopf * smooth(0.016, 0.003, np.abs(ro - 0.069)) * smooth(0.12, 0.16, x), 0.42 * band * (n[:, 1] > -0.2) * (y < 0.47) * smooth(0.10, -0.02, x), 0.38 * band * kopf * smooth(0.0, 0.6, n[:, 1]) * (1 - ges), 0.20 * band * (x > 0.0) * (y < 0.42) * (y > 0.24), lid])
        schatten = 0.42 * ges * smooth(AR * 2.4, AR * 1.0, d + 0.4 * np.clip(y - 0.529, 0, 1)); m2 = np.maximum(m2, schatten)
        kl = np.where(kopf, np.minimum(0.50, 0.03 + 0.6 * smooth(AR * 1.1, AR * 2.2, d)), 1.0); kl = np.where(ges > 0.2, np.minimum(kl, 0.30), kl); kl = np.where(y < 0.20, 0.55, kl); st = np.where((n[:, 0] > 0.30) & ~kopf, 1.0, 0.0); st = np.where(y < 0.29, 1.0, st); st = np.where(kopf & (y < 0.50) & (x > 0.12), 0.8, st)
        return m1 * (1 - m2), m2, kl, st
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
            a = np.radians(3 + 7.5 * i); anhaengen(f"sf{i}", np.array([-0.215, 0.335, 0.008 + 0.009 * i]), np.array([-np.cos(a), -0.05, np.sin(a)]), 0.26 - 0.016 * i, 0.056, 0.012 - 0.004 * i, 1.0, sg)
            anhaengen(f"sf{i}", np.array([-0.195, 0.345, 0.008 + 0.010 * i]), np.array([-np.cos(a), -0.05, np.sin(a)]), 0.14, 0.054, 0.020 - 0.004 * i, 0.0, sg)
    return t
