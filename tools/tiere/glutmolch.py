"""Glutmolch: Salamander aus dem Vulkangebiet, unter der dunklen Haut glüht es."""
import numpy as np
from form import *

def bau():
    t = Tier("glutmolch"); K = t.knochen
    K("wurzel", None, (0, 0.20, 0)); K("huefte", "wurzel", (-0.24, 0.20, 0)); K("lende", "wurzel", (-0.08, 0.205, 0)); K("brust", "lende", (0.10, 0.21, 0))
    K("hals", "brust", (0.25, 0.225, 0)); K("kopf", "hals", (0.35, 0.245, 0)); K("kiefer", "kopf", (0.375, 0.222, 0))
    K("schw1", "huefte", (-0.36, 0.195, 0)); K("schw2", "schw1", (-0.54, 0.165, 0)); K("schw3", "schw2", (-0.72, 0.140, 0)); K("schw4", "schw3", (-0.90, 0.130, 0))
    B = {"v": ("brust", (0.17, 0.195, 0.085), (0.145, 0.205, 0.215), (0.195, 0.055, 0.250), (0.235, 0.018, 0.268)),
         "h": ("huefte", (-0.27, 0.190, 0.085), (-0.225, 0.205, 0.215), (-0.295, 0.055, 0.250), (-0.255, 0.018, 0.272))}
    for n, (e, a, b, c, d) in B.items():
        t.paar(n + "ob", e, a); t.paar(n + "un", n + "ob", b); t.paar(n + "fu", n + "un", c)
    for i, x in enumerate((0.27, 0.285, 0.30)):
        t.paar(f"kie{i}", "hals", (x, 0.262 - i * 0.022, 0.085))
    g = t.gruppe(0, 0.0042, 0.06, 16000, "haut"); g.gelenk = 0.026
    g.kegel((-0.28, 0.195, 0), (-0.08, 0.200, 0), 0.098, 0.106, "huefte", 1.18, 0.86); g.kegel((-0.10, 0.200, 0), (0.10, 0.205, 0), 0.106, 0.104, "lende", 1.18, 0.86)
    g.kegel((0.08, 0.205, 0), (0.22, 0.212, 0), 0.104, 0.088, "brust", 1.15, 0.88); g.kegel((0.20, 0.212, 0), (0.33, 0.235, 0), 0.086, 0.078, "hals", 1.15, 0.90)
    g.ball((0.385, 0.252, 0), (0.115, 0.062, 0.112), "kopf", (0, 0, -5), k=0.05); g.ball((0.462, 0.243, 0), (0.078, 0.040, 0.086), "kopf", (0, 0, -8), k=0.05)
    g.kette([(-0.30, 0.198, 0), (-0.45, 0.180, 0), (-0.63, 0.150, 0), (-0.81, 0.134, 0), (-1.02, 0.130, 0)], [0.092, 0.074, 0.054, 0.034, 0.007], ["schw1", "schw2", "schw3", "schw4"], 0.86, 1.08)
    n0 = len(g.P)
    g.ball((0.415, 0.292, 0.066), (0.044, 0.034, 0.036), "kopf", k=0.03); g.ball((0.532, 0.258, 0.026), (0.007, 0.006, 0.006), "kopf", k=0.006, ab=True)
    for n, dk in (("v", 1.0), ("h", 1.12)):
        a, b, c, d = [np.array(q) for q in B[n][1:]]
        g.kegel(a, b, 0.045 * dk, 0.031 * dk, n + "ob_r", k=0.05); g.kegel(b, c, 0.031 * dk, 0.0215, n + "un_r", k=0.018); g.ball(c + (0.012, -0.022, 0.004), (0.032, 0.018, 0.029), n + "fu_r", k=0.025)
        for w in (-52, -18, 16, 50):
            r = np.array([np.cos(np.radians(w + 18)), 0, np.sin(np.radians(w + 18))]); q = c + (0.014, -0.034, 0.004)
            g.kegel(q, q + r * 0.058, 0.0125, 0.0085, n + "fu_r", k=0.012); g.ball(q + r * 0.064 + (0, 0.001, 0), (0.0135, 0.0095, 0.0135), n + "fu_r", k=0.006)
    OF = (0.60, 0.90); AR = 0.0225
    AM, RR = auge_echt(t, g, (0.500, 0.3080, 0.17), AR, "kopf", 0.14, OF, kipp=2, raus=0.48, lid=0.13, k=0.012, hoch=0.10, achse=(-0.48, 0, -0.88))
    g.spiegel(n0)
    u = t.gruppe(0, 0.0048, 0.03, 1500, "kiefer"); u.ball((0.400, 0.216, 0), (0.105, 0.022, 0.098), "kiefer", (0, 0, 3)); u.ball((0.468, 0.217, 0), (0.066, 0.019, 0.076), "kiefer", (0, 0, 3))
    zu = t.gruppe(7, 0.006, 0.01, 200); zu.ball((0.43, 0.231, 0), (0.06, 0.007, 0.040), "kiefer")
    # Rückenkamm und Kiemenäste glühen
    k = t.gruppe(3, 0.0045, 0.012, 5000, "kamm")
    for x, y, lg, kn in [(0.15, 0.292, 0.075, "brust"), (0.075, 0.296, 0.098, "brust"), (-0.005, 0.293, 0.112, "lende"), (-0.09, 0.289, 0.115, "lende"), (-0.175, 0.284, 0.108, "huefte"), (-0.26, 0.276, 0.096, "huefte"), (-0.345, 0.263, 0.084, "schw1"), (-0.43, 0.248, 0.074, "schw1"),
                          (-0.515, 0.228, 0.064, "schw2"), (-0.60, 0.206, 0.055, "schw2"), (-0.69, 0.184, 0.046, "schw3"), (-0.78, 0.168, 0.038, "schw3")]:
        k.kegel((x + 0.012, y - 0.018, 0), (x - lg * 0.42, y + lg * 0.62, 0), 0.027, 0.013, kn, 0.42); k.kegel((x - lg * 0.42, y + lg * 0.62, 0), (x - lg * 0.95, y + lg * 0.92, 0), 0.013, 0.0022, kn, 0.5)
    ks = t.gruppe(3, 0.0042, 0.012, 5200, "kieme")
    for i, (x, lg, w) in enumerate(((0.272, 0.165, 52), (0.288, 0.180, 24), (0.302, 0.150, -4))):
        a = np.array([x, 0.262 - i * 0.022, 0.085]); r = np.array([-0.62, np.sin(np.radians(w)) * 0.9, 0.80]); r /= np.linalg.norm(r); m = a + r * lg * 0.55; e = a + r * lg + np.array([-0.035, 0.022, 0])
        ks.kegel(a - r * 0.015, m, 0.0165, 0.0105, f"kie{i}_r"); ks.kegel(m, e, 0.0105, 0.004, f"kie{i}_r")
        for u_ in np.linspace(0.30, 0.95, 6):
            q = a + (m - a) * min(1, u_ / 0.55) if u_ < 0.55 else m + (e - m) * ((u_ - 0.55) / 0.45)
            for sg in (1, -1): ks.kegel(q, q + np.array([-0.018, 0.026 * sg, 0.004]) * (1.25 - 0.5 * u_), 0.0055, 0.002, f"kie{i}_r")
    ks.spiegel()
    def farbe(T, g, v, n):
        x, y, z = v.T; az = np.abs(z)
        if g.mat == 3 and g.bem == "kamm": return smooth(0.0, 0.09, y - 0.235 + 0.02 * (x < -0.5) + np.clip(-0.35 - x, 0, 1) * 0.19), 0.0
        if g.mat == 3: return smooth(0.085, 0.20, az), 0.0
        if g.mat != 0: return 0.0, 0.0
        bauch = smooth(-0.05, -0.65, n[:, 1]) * (y < 0.23) * (az < 0.16)
        # Glutadern: Ränder gestörter Zellen
        q = v * 1.0 + 0.012 * np.stack([rausch(v, 30, 1), rausch(v, 30, 2), rausch(v, 30, 3)], 1)
        from scipy.spatial import cKDTree
        r = np.random.RandomState(4); P = r.uniform([-1.05, 0.0, -0.3], [0.56, 0.34, 0.3], (5200, 3)); d, _ = cKDTree(P).query(q, k=2); rand = d[:, 1] - d[:, 0]
        ader = smooth(0.0085, 0.002, rand) * smooth(0.05, 0.55, rausch(v, 9, 8) + 0.35) * (n[:, 1] > -0.35) * (y > 0.05)
        ader = np.where((x > 0.36) & (y > 0.24), ader * 0.6, ader)
        glut = np.maximum(ader, smooth(0.05, 0.02, np.abs(rausch(v, 14, 6) - 0.55)) * bauch * 0.0)
        lid = lidmaske(v, AM, RR, AR, OF, 0.9); kopf = x > 0.33
        lippe = 0.7 * kopf * smooth(0.246, 0.232, y) * smooth(0.36, 0.42, x)                                      # hellere Kehle und Lippen
        glut = np.where(kopf, glut * 0.4, glut)
        return np.maximum.reduce([bauch * 0.75, glut, lippe, lid * 0.8]), np.maximum(glut, 0.6 * smooth(0.3, 0.8, rausch(v, 17, 7)) * (n[:, 1] > 0) * (1 - lid))
    t.bauen(farbe); t.wachsen("kopf", 1.14); return t
