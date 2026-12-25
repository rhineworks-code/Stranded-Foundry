"""Rako: junger Fuchs des Graslands, gebaut wie ein echtes Tier. Alien ist nur die Reihe schwach leuchtender Tupfen am Rücken."""
import numpy as np
from form import *

def bau():
    t = Tier("rako"); K = t.knochen
    K("wurzel", None, (0, 0.335, 0)); K("huefte", "wurzel", (-0.200, 0.335, 0)); K("lende", "wurzel", (-0.06, 0.342, 0)); K("brust", "lende", (0.07, 0.342, 0))
    K("hals", "brust", (0.165, 0.385, 0)); K("kopf", "hals", (0.240, 0.480, 0)); K("kiefer", "kopf", (0.285, 0.470, 0))
    t.paar("ohr", "kopf", (0.238, 0.548, 0.046))
    K("schw1", "huefte", (-0.262, 0.350, 0)); K("schw2", "schw1", (-0.360, 0.330, 0)); K("schw3", "schw2", (-0.465, 0.296, 0)); K("schw4", "schw3", (-0.565, 0.278, 0))
    B = {"v": ("brust", (0.105, 0.300, 0.046), (0.076, 0.212, 0.054), (0.092, 0.082, 0.052), (0.112, 0.018, 0.052)),
         "h": ("huefte", (-0.205, 0.312, 0.046), (-0.152, 0.212, 0.060), (-0.226, 0.108, 0.054), (-0.200, 0.018, 0.054))}
    for n, (e, a, b, c, d) in B.items():
        t.paar(n + "ob", e, a); t.paar(n + "un", n + "ob", b); t.paar(n + "fu", n + "un", c)
    g = t.gruppe(0, 0.0030, 0.05, 18000, "fell"); g.gelenk = 0.018
    # Rumpf: schmal, tiefe Brust, eingezogener Bauch
    g.kegel((-0.205, 0.336, 0), (-0.08, 0.346, 0), 0.075, 0.068, "huefte", 0.86); g.kegel((-0.09, 0.346, 0), (0.05, 0.336, 0), 0.068, 0.084, "lende", 0.84, 1.03)
    g.ball((0.080, 0.330, 0), (0.105, 0.092, 0.070), "brust"); g.ball((0.142, 0.330, 0), (0.052, 0.076, 0.052), "brust", (0, 0, 18), k=0.05)
    g.kegel((0.130, 0.372, 0), (0.222, 0.468, 0), 0.068, 0.050, "hals", 0.90); g.ball((0.178, 0.402, 0), (0.060, 0.076, 0.058), "hals", (0, 0, 42), k=0.05)
    # Kopf: flacher Schädel, Stirnabsatz, schmale Schnauze (Jungtier: etwas kürzer)
    g.ball((0.262, 0.507, 0), (0.070, 0.055, 0.060), "kopf", k=0.04)
    g.kegel((0.298, 0.489, 0), (0.374, 0.4715, 0), 0.0335, 0.0165, "kopf", 1.04, 0.86, k=0.035)
    n0 = len(g.P)
    g.ball((0.274, 0.488, 0.034), (0.046, 0.034, 0.028), "kopf", (0, -16, -10), k=0.03)                    # Jochbein
    g.ball((0.236, 0.472, 0.050), (0.046, 0.046, 0.024), "kopf", (0, -22, 24), k=0.035)                    # Backenbart
    g.ball((0.300, 0.524, 0.024), (0.024, 0.011, 0.019), "kopf", (0, -18, -20), k=0.018)                   # Brauen
    g.ball((0.366, 0.4680, 0.0105), (0.020, 0.012, 0.0105), "kopf", k=0.012)                               # Lefzen
    # Ohren: dreieckig, nach vorn außen offen
    g.ball((0.236, 0.594, 0.063), (0.0130, 0.072, 0.040), "ohr_r", (17, -28, 5), k=0.022); g.kegel((0.234, 0.632, 0.076), (0.230, 0.678, 0.090), 0.0085, 0.0035, "ohr_r", 2.0, k=0.022)
    g.ball((0.2525, 0.596, 0.0690), (0.0125, 0.063, 0.029), "ohr_r", (17, -28, 5), k=0.008, ab=True)
    a, b, c, d = [np.array(q) for q in B["v"][1:]]
    g.ball((0.100, 0.322, 0.042), (0.048, 0.078, 0.030), "vob_r", (0, 0, 14), k=0.045); g.kegel(a, b, 0.036, 0.0225, "vob_r", 0.85, k=0.04)
    g.kegel(b, c, 0.0220, 0.0140, "vun_r", 0.92, k=0.02); g.ball(c, (0.0155, 0.018, 0.0150), "vfu_r", k=0.012); g.kegel(c, d + (-0.008, 0.010, 0), 0.0140, 0.0150, "vfu_r", k=0.012)
    a, b, c, d = [np.array(q) for q in B["h"][1:]]
    g.ball((-0.198, 0.300, 0.044), (0.068, 0.086, 0.034), "hob_r", (0, 0, -24), k=0.05); g.kegel(a, b, 0.052, 0.0290, "hob_r", 0.72, k=0.045)
    g.kegel(b, c, 0.0275, 0.0135, "hun_r", 0.88, k=0.025); g.ball(c + (-0.004, 0.002, 0), (0.0145, 0.018, 0.0125), "hfu_r", k=0.012); g.kegel(c, d + (-0.010, 0.010, 0), 0.0130, 0.0145, "hfu_r", k=0.012)
    for n in "vh":
        d = np.array(B[n][4]); g.ball(d + (0.006, 0.000, 0), (0.027, 0.0155, 0.0195), n + "fu_r", k=0.012)
        for q, l in ((-0.0135, 0.020), (-0.0047, 0.026), (0.0047, 0.026), (0.0135, 0.020)): g.ball(d + (l, -0.004, q), (0.0125, 0.0108, 0.0058), n + "fu_r", k=0.005)
    OF = (0.54, 0.90); AR = 0.0215
    AM, RR = auge_echt(t, g, (0.3800, 0.5080, 0.115), AR, "kopf", 0.12, OF, kipp=8, raus=0.33, achse=(-0.66, 0, -0.75))
    g.spiegel(n0)
    # Buschige Rute, ruhig nach hinten getragen
    g.kette([(-0.250, 0.352, 0), (-0.350, 0.334, 0), (-0.455, 0.298, 0), (-0.560, 0.278, 0), (-0.650, 0.292, 0)], [0.026, 0.043, 0.060, 0.052, 0.010], ["schw1", "schw2", "schw3", "schw4"], k=0.04)
    u = t.gruppe(0, 0.0032, 0.014, 900, "kiefer"); u.kegel((0.288, 0.4700, 0), (0.358, 0.4625, 0), 0.0220, 0.0130, "kiefer", 1.08, 0.60)
    na = t.gruppe(6, 0.0022, 0.006, 600, "nase"); na.ball((0.3915, 0.4765, 0), (0.0095, 0.0080, 0.0125), "kopf"); na.ball((0.3890, 0.4700, 0), (0.0080, 0.0080, 0.0060), "kopf")
    mund(t, [g], [(0.3790, 0.4650, 0.06), (0.3660, 0.4625, 0.06), (0.3500, 0.4605, 0.06), (0.3330, 0.4615, 0.07), (0.3170, 0.4655, 0.08), (0.3040, 0.4715, 0.08), (0.2960, 0.4775, 0.08)], 0.0015, "kopf", 0.0002, fein=0.0013, ziel=360, achse=(0, 0, -1)); t.gr[-1].spiegel()
    kr = t.gruppe(1, 0.0022, 0.0, 1100, "kralle")
    for n in "vh":
        d = np.array(B[n][4])
        for q, l in ((-0.0135, 0.031), (-0.0047, 0.037), (0.0047, 0.037), (0.0135, 0.031)): kr.kegel(d + (l, -0.004, q), d + (l + 0.011, -0.012, q), 0.0032, 0.0010, n + "fu_r")
    kr.spiegel()

    def farbe(T, g, v, n):
        x, y, z = v.T; az = np.abs(z)
        if g.mat != 0: return 0.0, 0.0
        ohr = (y > 0.556) & (x > 0.15) & ((y > 0.575) | (az > 0.040)); kopf = (x > 0.195) & (y > 0.432) & ~ohr; rute = x < -0.275
        bauch = smooth(0.05, -0.70, n[:, 1]) * (y > 0.22) * (y < 0.40) * ~rute * 0.9
        kehle = smooth(-0.10, 0.50, n[:, 0] - 0.6 * n[:, 1]) * smooth(0.10, 0.16, x) * smooth(0.075, 0.045, az) * (y < 0.475) * (y > 0.24) * ~(kopf & (y > 0.48))
        # Fuchsmaske: helle Lefzen, Kinn und Backen, dunkler Strich vom Auge zur Nase
        backe = kopf * smooth(0.486, 0.468, y - 0.16 * np.clip(az - 0.03, 0, 1) + 0.10 * np.clip(x - 0.32, 0, 1))
        spitze = smooth(-0.560, -0.600, x + 0.006 * rausch(v, 50, 1))
        m1 = np.maximum.reduce([bauch, kehle, backe, spitze])
        innen = smooth(0.10, 0.45, n[:, 0]) * ohr * smooth(0.672, 0.650, y); m1 = np.where(ohr, innen * 0.80, m1)
        lid = lidmaske(v, AM, RR, AR, OF, 0.55); q = np.stack([x, y, az], 1)
        def strecke(a, b, r0, r1):
            a = np.array(a); b = np.array(b); u = np.clip(((q - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1); return smooth(r1, r0, np.linalg.norm(q - (a + u[:, None] * (b - a)), axis=1))
        strich = kopf * strecke(AM + RR @ np.array([0.55, -0.1, -0.88]) * AR, (0.3360, 0.4940, 0.0280), 0.0015, 0.0070) * 0.55
        socke = smooth(0.175, 0.095, y + 0.10 * np.clip(-x, 0, 1) * 0.4) * (x > -0.27)
        hinten = ohr * smooth(0.10, -0.30, n[:, 0]) * smooth(0.575, 0.620, y)
        ruecken = 0.34 * smooth(0.45, 0.95, n[:, 1]) * (y > 0.30) * ~kopf * ~ohr + 0.22 * kopf * smooth(0.5, 0.95, n[:, 1])
        rutdunkel = 0.30 * smooth(-0.30, -0.45, x) * (1 - spitze) * (0.6 + 0.4 * smooth(-0.3, 0.6, n[:, 1]))
        m2 = np.maximum.reduce([socke, hinten, ruecken, rutdunkel, lid, strich]); m1 = m1 * (1 - np.maximum.reduce([lid, strich, socke, hinten]))
        tupf = np.zeros(len(x))
        for i, qx in enumerate(np.linspace(-0.215, 0.085, 7)): tupf = np.maximum(tupf, smooth(0.0085, 0.0040, np.hypot(x - qx, az - 0.030 - 0.004 * (i % 2))) * (n[:, 1] > 0.5) * (y > 0.36))
        m1 = np.maximum(m1, tupf); m2 = np.maximum(m2, tupf)
        lang = np.ones(len(x)); lang = np.where(kopf, 0.40, lang); lang = np.where(kopf & (x > 0.315), 0.14, lang); lang = np.where(kopf & (az > 0.050) & (y < 0.50) & (x < 0.265), 1.0, lang)
        d = am_auge(v, AM); lang = np.where(kopf, np.minimum(lang, 0.04 + 0.6 * smooth(AR * 1.05, AR * 1.9, d)), lang)
        lang = np.where(ohr, np.where(innen > 0.3, 0.55, 0.22), lang); lang = np.where((y < 0.20) & ~rute, 0.32, lang); lang = np.where(rute, 0.9 + 1.0 * smooth(-0.27, -0.42, x), lang)
        lang = np.where((x > 0.08) & (x < 0.235) & (y > 0.25) & (y < 0.44), 1.35, lang)
        st = smooth(0.285, 0.215, y) * ~rute * (x > -0.29); st = np.where(ohr, -1.0, st); st = np.where((x > 0.10) & (n[:, 0] > 0.35) & (y < 0.45), 1.0, st)
        return m1, m2, lang, st
    t.bauen(farbe); t.wachsen("kopf", 1.17, (0.225, 0.478, 0)); return t
