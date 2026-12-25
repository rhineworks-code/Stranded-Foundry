"""Frostschwinge: Schneeeule der Eisregion, am Kopf kleine Eiskristalle. Jede Schwungfeder hat einen eigenen Knochen."""
import numpy as np
from form import *
ARM = [(0.115, 0.415, 0.085), (0.150, 0.425, 0.335), (0.205, 0.425, 0.610), (0.160, 0.425, 0.800)]     # Schulter, Ellbogen, Handgelenk, Handspitze

def bau():
    t = Tier("frostschwinge"); K = t.knochen
    K("wurzel", None, (0, 0.33, 0)); K("rumpf", "wurzel", (-0.02, 0.35, 0)); K("hals", "rumpf", (0.105, 0.425, 0)); K("kopf", "hals", (0.150, 0.490, 0)); K("kiefer", "kopf", (0.255, 0.500, 0)); K("schw", "rumpf", (-0.215, 0.335, 0))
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
    g = t.gruppe(0, 0.0036, 0.05, 14000, "fell"); g.gelenk = 0.02
    g.kegel((-0.17, 0.335, 0), (-0.03, 0.345, 0), 0.074, 0.110, "rumpf", 1.0); g.kegel((-0.04, 0.345, 0), (0.080, 0.380, 0), 0.112, 0.100, "rumpf", 1.0); g.kegel((-0.25, 0.335, 0), (-0.15, 0.335, 0), 0.030, 0.070, "schw", 1.2, k=0.05)
    g.kegel((0.080, 0.395, 0), (0.145, 0.490, 0), 0.094, 0.086, "hals", 1.0)
    HM, HR = (0.172, 0.540, 0), (0.104, 0.092, 0.106); g.ball(HM, HR, "kopf", k=0.04); n0 = len(g.P)
    g.ball((0.226, 0.528, 0.042), (0.046, 0.062, 0.056), "kopf", (0, -26, 0), k=0.03)                      # Gesichtsschleier
    g.ball((0.262, 0.566, 0.030), (0.030, 0.011, 0.026), "kopf", (0, -22, -14), k=0.018)                    # Brauen
    OF = (0.72, 0.92); AR = 0.0265
    AM, RR = auge_echt(t, g, (0.420, 0.5420, 0.0560), AR, "kopf", 0.20, OF, kipp=0, raus=0.30, lid=0.08, k=0.012, achse=(-1, 0, -0.06))
    g.kegel(A[0] + (-0.02, -0.005, -0.02), A[1], 0.050, 0.030, "ober_r", 1, 0.8, k=0.05); g.kegel(A[1], A[2], 0.030, 0.023, "unter_r", 1, 0.8, k=0.03); g.kegel(A[2], A[3], 0.023, 0.012, "hand_r", 1, 0.8, k=0.02)
    a, b, c, d = [np.array(q) for q in B["b"][1:]]; g.kegel(a + (0, 0.02, 0), b, 0.066, 0.044, "bob_r", k=0.045); g.kegel(b, b + (c - b) * 0.85, 0.043, 0.0250, "bun_r", k=0.02)
    g.spiegel(n0)
    s = t.gruppe(4, 0.0038, 0.012, 3200, "fuss"); s.kegel(b + (c - b) * 0.70, c, 0.0165, 0.0155, "bun_r"); s.kegel(c, d + (0, 0.010, 0), 0.0155, 0.0165, "bfu_r")
    kr = t.gruppe(1, 0.0030, 0.004, 3000, "kralle")
    for w, l in ((-30, 0.052), (0, 0.062), (30, 0.052), (180, 0.036)):
        r = np.array([np.cos(np.radians(w)), 0, np.sin(np.radians(w))]); m = d + (0, 0.008, 0); e = m + r * l + (0, -0.006, 0); s.kegel(m, e, 0.0150, 0.0125, "bfu_r"); kr.kegel(e, e + r * 0.016 + (0, -0.002, 0), 0.0098, 0.0055, "bfu_r")
    s.spiegel(); kr.spiegel()
    sn = t.gruppe(1, 0.0030, 0.008, 900, "schnabel"); sn.kegel((0.262, 0.532, 0), (0.290, 0.524, 0), 0.0165, 0.0115, "kopf", 0.80); sn.kegel((0.290, 0.524, 0), (0.300, 0.500, 0), 0.0110, 0.0020, "kopf", 0.75)
    su = t.gruppe(1, 0.0030, 0.006, 300, "schnabel"); su.kegel((0.258, 0.512, 0), (0.284, 0.506, 0), 0.0110, 0.0060, "kiefer", 0.9, 0.6)
    ks = t.gruppe(3, 0.0036, 0.003, 1800, "kristall")
    for sg in (1, -1):
        for x, y, z, l, dz, dx in ((0.150, 0.622, 0.052, 0.050, 0.45, -0.75), (0.124, 0.610, 0.062, 0.036, 0.70, -0.95), (0.172, 0.626, 0.042, 0.030, 0.30, -0.55)):
            r = np.array([dx, 0.85, dz * sg]); r /= np.linalg.norm(r); p = np.array([x, y, z * sg]); ks.kegel(p - r * 0.018, p + r * l * 0.45, 0.0075, 0.0085, "kopf"); ks.kegel(p + r * l * 0.45, p + r * l, 0.0085, 0.0010, "kopf")
    def farbe(T, g, v, n):
        x, y, z = v.T; az = np.abs(z)
        if g.mat == 3: return smooth(0.610, 0.660, y), 0.0
        if g.mat != 0: return 0.0, 0.0
        d = am_auge(v, AM); kopf = (y > 0.445) & (x > 0.03); lid = lidmaske(v, AM, RR, AR, OF, 0.28)
        ro = np.sqrt((y - 0.532) ** 2 + (az - 0.048) ** 2); ges = kopf * smooth(0.074, 0.056, ro) * smooth(0.17, 0.21, x)
        m1 = np.maximum(smooth(0.25, -0.35, n[:, 1] - 0.5 * n[:, 0]) * (az < 0.13) * (y < 0.47), ges)
        # feine Querbänderung wie bei jungen Schneeeulen
        band = smooth(0.35, 0.85, np.sin(y * 330 + 3.0 * rausch(v, 24, 2)) * 0.5 + 0.5 * rausch(v, 50, 4))
        m2 = np.maximum.reduce([0.40 * kopf * smooth(0.014, 0.004, np.abs(ro - 0.075)) * smooth(0.13, 0.17, x), 0.55 * band * (n[:, 1] > -0.2) * (y < 0.47) * smooth(0.10, 0.0, x), 0.50 * band * kopf * smooth(0.2, 0.7, n[:, 1]) * (1 - ges), 0.30 * band * (x > 0.0) * (y < 0.40), lid])
        kl = np.where(kopf, np.minimum(0.55, 0.05 + 0.7 * smooth(AR * 1.05, AR * 1.8, d)), 1.0); st = np.where(ges > 0.3, 0.0, 0.0); st = np.where((n[:, 0] > 0.35) & ~kopf, 1.0, st); st = np.where(y < 0.29, 1.0, st)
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
            a = np.radians(3 + 7.5 * i); anhaengen(f"sf{i}", np.array([-0.235, 0.335, 0.008 + 0.011 * i]), np.array([-np.cos(a), -0.05, np.sin(a)]), 0.36 - 0.022 * i, 0.062, 0.012 - 0.004 * i, 1.0, sg)
            anhaengen(f"sf{i}", np.array([-0.205, 0.345, 0.008 + 0.012 * i]), np.array([-np.cos(a), -0.05, np.sin(a)]), 0.17, 0.060, 0.020 - 0.004 * i, 0.0, sg)
    return t
