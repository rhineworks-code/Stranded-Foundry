"""Rako: junger Fuchs des Graslands, gebaut nach den Maßen eines echten Rotfuchses. Auf dem Rücken trägt er eine leuchtende Zeichnung (Shader, muster 1)."""
import numpy as np
from form import *

def bau():
    t = Tier("rako"); K = t.knochen
    K("wurzel", None, (0, 0.335, 0)); K("huefte", "wurzel", (-0.200, 0.335, 0)); K("lende", "wurzel", (-0.06, 0.342, 0)); K("brust", "lende", (0.07, 0.342, 0))
    K("hals", "brust", (0.150, 0.372, 0)); K("kopf", "hals", (0.226, 0.472, 0)); K("kiefer", "kopf", (0.272, 0.462, 0))
    t.paar("ohr", "kopf", (0.222, 0.532, 0.040))
    K("schw1", "huefte", (-0.262, 0.352, 0)); K("schw2", "schw1", (-0.360, 0.330, 0)); K("schw3", "schw2", (-0.465, 0.290, 0)); K("schw4", "schw3", (-0.565, 0.268, 0))
    B = {"v": ("brust", (0.105, 0.300, 0.046), (0.070, 0.212, 0.050), (0.094, 0.082, 0.047), (0.106, 0.018, 0.047)),
         "h": ("huefte", (-0.205, 0.312, 0.046), (-0.150, 0.214, 0.056), (-0.236, 0.112, 0.050), (-0.212, 0.018, 0.050))}
    for n, (e, a, b, c, d) in B.items():
        t.paar(n + "ob", e, a); t.paar(n + "un", n + "ob", b); t.paar(n + "fu", n + "un", c)
    g = t.gruppe(0, 0.0028, 0.04, 26000, "fell"); g.gelenk = 0.020
    # Rumpf nach dem Seitenriss eines Fuchses: tiefe Brust, eingezogener Bauch, leicht aufgewölbte Lende, abfallende Kruppe
    g.rohr([(-0.292, 0.330, 0, 0.018, 0.016), (-0.262, 0.334, 0, 0.054, 0.042), (-0.215, 0.333, 0, 0.073, 0.057), (-0.150, 0.342, 0, 0.073, 0.058), (-0.085, 0.349, 0, 0.067, 0.055), (-0.020, 0.344, 0, 0.074, 0.060),
            (0.045, 0.334, 0, 0.088, 0.067), (0.100, 0.331, 0, 0.094, 0.067), (0.142, 0.344, 0, 0.082, 0.058), (0.170, 0.352, 0, 0.055, 0.042)],
           ["huefte", "huefte", "huefte", "lende", "lende", "lende", "brust", "brust", "brust"])
    # Hals: kräftig, vorn mit Kragen
    g.rohr([(0.098, 0.352, 0, 0.070, 0.056), (0.142, 0.384, 0, 0.068, 0.055), (0.180, 0.424, 0, 0.058, 0.050), (0.212, 0.468, 0, 0.049, 0.046), (0.226, 0.492, 0, 0.044, 0.044)], ["brust", "hals", "hals", "hals"], k=0.035)
    g.ball((0.168, 0.366, 0), (0.044, 0.062, 0.044), "hals", (0, 0, 35), k=0.045)
    # Kopf: flacher Schädel, sanfter Stirnabsatz, schmale Schnauze
    g.rohr([(0.196, 0.486, 0, 0.030, 0.034), (0.214, 0.492, 0, 0.044, 0.050), (0.242, 0.4945, 0, 0.0475, 0.0545), (0.268, 0.490, 0, 0.0415, 0.0470), (0.290, 0.4805, 0, 0.0315, 0.0330), (0.312, 0.4730, 0, 0.0235, 0.0235),
            (0.340, 0.4685, 0, 0.0185, 0.0178), (0.362, 0.4655, 0, 0.0155, 0.0150), (0.3745, 0.4640, 0, 0.0110, 0.0120)], "kopf", k=0.03, teil=6)
    n0 = len(g.P)
    g.ball((0.246, 0.472, 0.040), (0.036, 0.026, 0.021), "kopf", (0, -14, -10), k=0.028)                   # Jochbein
    g.ball((0.216, 0.462, 0.041), (0.034, 0.037, 0.022), "kopf", (0, -22, 26), k=0.03)                     # Backenbart
    g.ball((0.275, 0.5135, 0.0235), (0.021, 0.0065, 0.0140), "kopf", (0, -22, -18), k=0.016)               # Brauen
    g.ball((0.351, 0.4595, 0.0098), (0.0190, 0.0098, 0.0090), "kopf", k=0.010)                             # Lefzen
    # Ohren: aufrecht, dreieckig, mit tiefer Muschel
    g.rohr([(0.216, 0.520, 0.038, 0.0190, 0.0280), (0.215, 0.548, 0.044, 0.0165, 0.0285), (0.213, 0.578, 0.050, 0.0125, 0.0235), (0.211, 0.604, 0.055, 0.0085, 0.0150), (0.209, 0.628, 0.059, 0.0035, 0.0052)], "ohr_r", k=0.018)
    g.rohr([(0.2360, 0.530, 0.0450, 0.0105, 0.0165), (0.2330, 0.553, 0.0495, 0.0125, 0.0200), (0.2265, 0.580, 0.0545, 0.0098, 0.0155), (0.2190, 0.606, 0.0580, 0.0040, 0.0060)], "ohr_r", k=0.006, ab=True)      # Muschel
    # Vorderbein: Schulterblatt, Oberarm, schlanker Unterarm, Handgelenk
    g.ball((0.092, 0.325, 0.043), (0.042, 0.074, 0.024), "vob_r", (0, 0, 20), k=0.04)
    g.rohr([(0.098, 0.292, 0.044, 0.044, 0.026), (0.078, 0.246, 0.049, 0.034, 0.023), (0.072, 0.212, 0.050, 0.0255, 0.0195), (0.080, 0.165, 0.049, 0.0190, 0.0158), (0.089, 0.115, 0.048, 0.0140, 0.0128), (0.0935, 0.084, 0.047, 0.0148, 0.0140), (0.099, 0.052, 0.047, 0.0122, 0.0126), (0.104, 0.024, 0.047, 0.0135, 0.0150)],
           ["vob_r", "vob_r", "vun_r", "vun_r", "vun_r", "vfu_r", "vfu_r"], k=0.028)
    # Hinterbein: Keule, Knie, Sprunggelenk
    g.ball((-0.196, 0.306, 0.040), (0.062, 0.080, 0.028), "hob_r", (0, 0, -22), k=0.045)
    g.rohr([(-0.190, 0.292, 0.043, 0.060, 0.029), (-0.164, 0.244, 0.052, 0.046, 0.026), (-0.158, 0.208, 0.056, 0.0330, 0.0215), (-0.186, 0.164, 0.054, 0.0220, 0.0165), (-0.222, 0.126, 0.051, 0.0150, 0.0120), (-0.2370, 0.106, 0.050, 0.0142, 0.0118), (-0.230, 0.070, 0.050, 0.0118, 0.0118), (-0.219, 0.030, 0.050, 0.0125, 0.0140), (-0.215, 0.020, 0.050, 0.0125, 0.0145)],
           ["hob_r", "hob_r", "hun_r", "hun_r", "hun_r", "hfu_r", "hfu_r", "hfu_r"], k=0.03)
    for n in "vh":
        d = np.array(B[n][4]); g.ball(d + (0.007, 0.000, 0), (0.0235, 0.0140, 0.0170), n + "fu_r", k=0.012)
        for q, l in ((-0.0125, 0.017), (-0.0044, 0.024), (0.0044, 0.024), (0.0125, 0.017)): g.ball(d + (l, -0.0045, q), (0.0120, 0.0098, 0.0054), n + "fu_r", (0, -q * 900, 0), k=0.004)
    OF = (0.60, 0.92); AR = 0.0160
    AM, RR = auge_echt(t, g, (0.3500, 0.4950, 0.100), AR, "kopf", 0.10, OF, kipp=-7, raus=0.30, lid=0.10, achse=(-0.62, 0, -0.78), k=0.007, fein=0.0014)
    g.spiegel(n0)
    # Rute: schmaler Ansatz, buschig, spitz auslaufend, in einem ruhigen Bogen
    g.rohr([(-0.245, 0.348, 0, 0.026), (-0.290, 0.348, 0, 0.026), (-0.350, 0.332, 0, 0.034), (-0.420, 0.308, 0, 0.045), (-0.490, 0.285, 0, 0.051), (-0.555, 0.271, 0, 0.047), (-0.612, 0.270, 0, 0.031), (-0.655, 0.279, 0, 0.007)],
           ["schw1", "schw1", "schw2", "schw2", "schw3", "schw4", "schw4"], k=0.03, teil=7)
    u = t.gruppe(0, 0.0026, 0.012, 1100, "kiefer"); u.rohr([(0.262, 0.4590, 0, 0.0150, 0.0210), (0.300, 0.4545, 0, 0.0115, 0.0165), (0.335, 0.4530, 0, 0.0085, 0.0115), (0.357, 0.4530, 0, 0.0060, 0.0085)], "kiefer")
    na = t.gruppe(6, 0.0014, 0.005, 1100, "nase"); na.ball((0.3790, 0.4690, 0), (0.0078, 0.0072, 0.0104), "kopf"); na.ball((0.3780, 0.4625, 0), (0.0060, 0.0062, 0.0040), "kopf")
    na.ball((0.3862, 0.4680, 0.0052), (0.0040, 0.0021, 0.0026), "kopf", (0, 0, 20), k=0.0015, ab=True); na.ball((0.3862, 0.4680, -0.0052), (0.0040, 0.0021, 0.0026), "kopf", (0, 0, 20), k=0.0015, ab=True)
    mund(t, [g], [(0.3700, 0.4570, 0.06), (0.3580, 0.4548, 0.06), (0.3420, 0.4538, 0.06), (0.3240, 0.4545, 0.07), (0.3080, 0.4565, 0.08), (0.2950, 0.4600, 0.08), (0.2860, 0.4640, 0.08)], 0.0010, "kopf", 0.0001, fein=0.0010, ziel=360, achse=(0, 0, -1)); t.gr[-1].spiegel()
    kr = t.gruppe(1, 0.0018, 0.0, 1100, "kralle")
    for n in "vh":
        d = np.array(B[n][4])
        for q, l in ((-0.0125, 0.027), (-0.0044, 0.034), (0.0044, 0.034), (0.0125, 0.027)): kr.kegel(d + (l, -0.004, q), d + (l + 0.0085, -0.0115, q), 0.0026, 0.0008, n + "fu_r")
    kr.spiegel()

    def farbe(T, g, v, n):
        x, y, z = v.T; az = np.abs(z)
        if g.mat != 0: return 0.0, 0.0
        ohr = (y > 0.528) & (x > 0.15) & (az > 0.018); ohr |= (y > 0.546) & (x > 0.15); kopf = (x > 0.182) & (y > 0.430) & ~ohr; rute = x < -0.282
        bauch = smooth(-0.15, -0.80, n[:, 1]) * (y > 0.22) * (y < 0.40) * ~rute * (x < 0.10)
        kehle = smooth(-0.15, 0.45, n[:, 0] - 0.7 * n[:, 1]) * smooth(0.09, 0.15, x) * smooth(0.066, 0.030, az + 0.16 * np.clip(0.30 - y, 0, 1)) * (y < 0.468) * (y > 0.23) * ~(kopf & (y > 0.468))
        # Fuchsmaske: helle Lefzen, Kinn und Backen
        backe = kopf * smooth(0.4735, 0.4555, y - 0.20 * np.clip(az - 0.030, 0, 1) + 0.10 * np.clip(x - 0.30, 0, 1) + 0.10 * np.clip(0.225 - x, 0, 1))
        spitze = smooth(-0.560, -0.612, x)
        m1 = np.maximum.reduce([bauch * 0.95, kehle, backe, spitze])
        innen = smooth(0.05, 0.45, n[:, 0]) * ohr * smooth(0.612, 0.585, y) * smooth(0.522, 0.545, y); m1 = np.where(ohr, innen * 0.72, m1)
        lid = lidmaske(v, AM, RR, AR, OF, 0.42); q = np.stack([x, y, az], 1)
        def strecke(a, b, r0, r1):
            a = np.array(a); b = np.array(b); u = np.clip(((q - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1); return smooth(r1, r0, np.linalg.norm(q - (a + u[:, None] * (b - a)), axis=1))
        strich = kopf * strecke(AM + RR @ np.array([0.55, -0.12, -0.88]) * AR, (0.3260, 0.4760, 0.0190), 0.0008, 0.0075) * 0.62
        socke = smooth(0.170, 0.085, y - 0.02 * (x < 0)) * (x > -0.275)
        hinten = ohr * smooth(0.05, -0.35, n[:, 0]) * smooth(0.548, 0.592, y)
        ruecken = 0.30 * smooth(0.35, 0.95, n[:, 1]) * (y > 0.30) * ~kopf * ~ohr + 0.20 * kopf * smooth(0.5, 0.95, n[:, 1]) * (x < 0.30)
        rutdunkel = 0.32 * smooth(-0.30, -0.47, x) * (1 - spitze) * (0.55 + 0.45 * smooth(-0.3, 0.6, n[:, 1]))
        m2 = np.maximum.reduce([socke, hinten, ruecken, rutdunkel, lid, strich]); m1 = m1 * (1 - np.maximum.reduce([lid, strich * 0.8, socke, hinten]))
        lang = np.full(len(x), 0.95); lang = np.where(kopf, 0.34, lang); lang = np.where(kopf, np.maximum(0.10, lang * smooth(0.345, 0.285, x) + 0.10), lang); lang = np.where(kopf & (az > 0.036) & (y < 0.480) & (x < 0.245), 0.95, lang)
        d = am_auge(v, AM); lang = np.where(kopf, np.minimum(lang, 0.02 + 0.55 * smooth(AR * 1.10, AR * 2.3, d)), lang)
        lang = np.where(ohr, np.where(innen > 0.3, 0.55, 0.16), lang); bein = smooth(0.235, 0.165, y) * ~rute; lang = lang * (1 - bein) + 0.20 * bein; lang = np.where(rute, 0.85 + 1.05 * smooth(-0.282, -0.43, x) * smooth(-0.66, -0.60, x), lang)
        lang = np.where((x > 0.10) & (y > 0.27) & ~kopf & ~ohr, 1.25, lang)
        st = smooth(0.285, 0.215, y) * ~rute * (x > -0.29); st = np.where(ohr, -1.0, st); st = np.where((x > 0.10) & (n[:, 0] > 0.35) & (y < 0.45), 1.0, st)
        return m1, m2, lang, st
    t.bauen(farbe); t.wachsen("kopf", 1.12, (0.212, 0.468, 0)); return t
