"""Rako: sechsbeiniger Wüstenfuchs des Graslands."""
import numpy as np
from form import *

def bau():
    t = Tier("rako"); K = t.knochen
    K("wurzel", None, (0, 0.40, 0)); K("huefte", "wurzel", (-0.27, 0.405, 0)); K("lende", "wurzel", (-0.10, 0.42, 0)); K("brust", "lende", (0.09, 0.425, 0))
    K("hals", "brust", (0.235, 0.465, 0)); K("kopf", "hals", (0.345, 0.60, 0)); K("kiefer", "kopf", (0.375, 0.582, 0))
    t.paar("ohr", "kopf", (0.325, 0.675, 0.052))
    K("schw1", "huefte", (-0.345, 0.43, 0)); K("schw2", "schw1", (-0.46, 0.47, 0)); K("schw3", "schw2", (-0.58, 0.54, 0)); K("schw4", "schw3", (-0.68, 0.64, 0))
    B = {"v": ("brust", (0.175, 0.385, 0.070), (0.135, 0.255, 0.082), (0.172, 0.095, 0.080), (0.205, 0.020, 0.080)),
         "m": ("lende", (-0.045, 0.385, 0.072), (-0.085, 0.255, 0.086), (-0.050, 0.095, 0.084), (-0.018, 0.020, 0.084)),
         "h": ("huefte", (-0.275, 0.400, 0.066), (-0.225, 0.265, 0.092), (-0.325, 0.130, 0.084), (-0.285, 0.020, 0.084))}
    for n, (e, a, b, c, d) in B.items():
        t.paar(n + "ob", e, a); t.paar(n + "un", n + "ob", b); t.paar(n + "fu", n + "un", c)
    g = t.gruppe(0, 0.0052, 0.06, 15000, "fell"); g.gelenk = 0.020
    # Rumpf: schmale Taille, tiefe Brust
    g.kegel((-0.27, 0.402, 0), (-0.10, 0.415, 0), 0.088, 0.077, "huefte", 0.92)
    g.kegel((-0.12, 0.412, 0), (0.08, 0.405, 0), 0.077, 0.094, "lende", 0.92)
    g.kegel((0.06, 0.402, 0), (0.17, 0.412, 0), 0.096, 0.089, "brust", 0.92)
    g.ball((0.205, 0.385, 0), (0.075, 0.080, 0.062), "brust")                     # Brustbein
    g.kegel((0.19, 0.435, 0), (0.335, 0.585, 0), 0.080, 0.058, "hals", 0.95)
    g.ball((0.262, 0.475, 0), (0.070, 0.085, 0.068), "hals", (0, 0, 40))                # Halskrause
    # Kopf
    g.ball((0.355, 0.622, 0), (0.078, 0.066, 0.074), "kopf", k=0.05)
    g.kegel((0.40, 0.612, 0), (0.505, 0.588, 0), 0.043, 0.0185, "kopf", 1.02, 0.86, k=0.045)
    g.ball((0.392, 0.655, 0), (0.05, 0.026, 0.05), "kopf", (0, 0, -18), k=0.04)            # Stirn
    n0 = len(g.P)
    g.ball((0.352, 0.592, 0.050), (0.052, 0.036, 0.026), "kopf", (0, -14, -22), k=0.035)      # Wangenfell
    g.kegel((0.335, 0.655, 0.040), (0.262, 0.835, 0.108), 0.034, 0.007, "ohr_r", 0.62, 1.0, k=0.03)
    g.kegel((0.322, 0.70, 0.058), (0.285, 0.775, 0.085), 0.040, 0.030, "ohr_r", 0.55, 1.0, k=0.02)
    g.ball((0.352, 0.762, 0.098), (0.036, 0.088, 0.030), "ohr_r", (0, 28, 20), k=0.016, ab=True) # Ohrmuschel
    g.ball((0.462, 0.645, 0.060), (0.020, 0.014, 0.012), "kopf", (0, 20, -10), k=0.02, ab=True)
    # Beine
    for n, dick in (("v", 1.0), ("m", 0.92), ("h", 1.12)):
        a, b, c, d = [np.array(q) for q in B[n][1:]]
        g.kegel(a + (0, 0.015, -0.012), b, 0.052 * dick, 0.029 * dick, n + "ob_r", 0.85, k=0.055)
        if n == "h": g.ball(a + (0.012, -0.045, 0.0), (0.066, 0.088, 0.040), "hob_r", (0, 0, -18), k=0.05)
        g.kegel(b, c, 0.0285 * dick, 0.0165, n + "un_r", k=0.025)
        g.kegel(c, d + (-0.012, 0.012, 0), 0.0165, 0.0175, n + "fu_r", k=0.02)
        g.ball(d + (0.012, 0.004, 0), (0.036, 0.0185, 0.026), n + "fu_r", k=0.018)
        for q in (-0.0145, 0.0, 0.0145):
            g.ball(d + (0.034 - abs(q) * 0.35, -0.001, q), (0.0145, 0.0135, 0.0082), n + "fu_r", k=0.007)
    g.spiegel(n0)
    # Schwanz: buschig
    g.kette([(-0.33, 0.425, 0), (-0.455, 0.468, 0), (-0.575, 0.535, 0), (-0.675, 0.635, 0), (-0.725, 0.755, 0)], [0.036, 0.062, 0.084, 0.080, 0.016], ["schw1", "schw2", "schw3", "schw4"], k=0.05)
    # Unterkiefer
    u = t.gruppe(0, 0.0042, 0.02, 700, "kiefer")
    u.kegel((0.385, 0.578, 0), (0.485, 0.566, 0), 0.026, 0.0125, "kiefer", 1.0, 0.62)
    # Nase, Augen, Krallen
    na = t.gruppe(6, 0.0030, 0.008, 400); na.ball((0.522, 0.590, 0), (0.0125, 0.0105, 0.0145), "kopf"); na.ball((0.514, 0.581, 0), (0.008, 0.008, 0.006), "kopf")
    au = t.gruppe(2, 0.0028, 0.0, 900, "auge"); au.ball((0.4155, 0.6330, 0.0525), 0.0230, "kopf"); au.spiegel()
    kr = t.gruppe(1, 0.0026, 0.0, 2600, "kralle")
    for n in "vmh":
        d = np.array(B[n][4])
        for q in (-0.0145, 0.0, 0.0145):
            kr.kegel(d + (0.044 - abs(q) * 0.35, 0.000, q), d + (0.062 - abs(q) * 0.35, -0.010, q), 0.0048, 0.0012, n + "fu_r")
    kr.spiegel()

    def farbe(T, g, v, n):
        x, y, z = v.T; az = np.abs(z)
        if g.mat == 2:
            m = np.array([0.4155, 0.6330, 0.0525]); d = np.stack([x - m[0], y - m[1], az - m[2]], 1); d /= np.linalg.norm(d, axis=1, keepdims=True)
            b = np.array([0.70, 0.06, 0.71]); b /= np.linalg.norm(b)
            return np.clip(d @ b, 0, 1), 0.0
        if g.mat != 0: return 0.0, 0.0
        # m1: helles Fell unten (Bauch, Kehle, Wangen, Schwanzspitze); m2: dunkle Zeichnung (Socken, Ohrspitzen, Streifen)
        bauch = smooth(0.25, -0.55, n[:, 1] - 0.4 * n[:, 0] * (x > 0.15)) * (y > 0.27)
        bauch = np.maximum(bauch, smooth(0.40, 0.28, y + 0.0 * x) * (az < 0.055) * (y > 0.30))
        kehle = smooth(0.10, -0.35, n[:, 1]) * (x > 0.24)
        backe = smooth(0.612, 0.590, y - 0.25 * (x - 0.42)) * (x > 0.31)
        spitze = smooth(0.66, 0.70, y) * (x < -0.45)
        m1 = np.maximum.reduce([bauch, kehle, backe, spitze])
        beine = smooth(0.205, 0.135, y) * (x > -0.45)
        ohr = smooth(0.775, 0.815, y) * (x > 0.1)
        streif = np.zeros(len(x))
        for i, q in enumerate([-0.31, -0.225, -0.14, -0.055, 0.03, 0.115]):
            br = 0.018 - 0.0012 * i
            streif = np.maximum(streif, smooth(br * 0.8, br * 0.35, np.abs(x - q - (0.50 - y) * 0.35)) * smooth(0.385, 0.425, y) * (n[:, 1] > -0.1))
        ring = np.maximum(smooth(0.018, 0.010, np.abs(np.hypot(x + 0.62, y - 0.58) - 0.0)), 0) * 0
        maske = smooth(0.026, 0.012, np.hypot((x - 0.452) * 0.8, y - 0.622) ) * (az > 0.02)            # Augenstrich
        innen = smooth(0.35, 0.75, n[:, 0]) * (y > 0.70) * (x > 0.1)
        m2 = np.maximum.reduce([beine, ohr, streif * 0.85, maske * 0.9, ring])
        m1 = np.where((y > 0.70) & (x > 0.1), innen * 0.9, m1)
        # leuchtende Streifen: beide Masken voll
        m2 = np.maximum.reduce([beine, ohr, maske * 0.9]) * (1 - innen); m1 = np.maximum(m1 * (1 - m2), streif); m2 = np.maximum(m2, streif)
        auge = np.hypot(x - 0.4155, y - 0.633)
        lang = np.clip(smooth(0.022, 0.060, auge), 0.12, 1) * np.where((x > 0.36) & (y > 0.55), 0.45 - 0.25 * smooth(0.42, 0.50, x), 1.0)
        lang = np.where(y < 0.15, 0.45, lang); lang = np.where((y > 0.69) & (x > 0.2), 0.40, lang); lang = np.where(x < -0.4, 1.7, lang)
        return m1, m2, lang
    t.bauen(farbe)
    return t
