"""Rollkäfer: gepanzerter Kugelkäfer, rollt sich ein und kullert davon."""
import numpy as np
from form import *

def bau():
    t = Tier("rollkaefer"); K = t.knochen; K("wurzel", None, (0, 0.105, 0)); S = 7; R = 0.150
    X = np.linspace(0.150, -0.180, S); K("s0", "wurzel", (X[0], 0.070, 0))
    # Ringe hängen ab der Mitte nach vorn und hinten aneinander
    t = Tier("rollkaefer"); K = t.knochen; K("wurzel", None, (0, 0.105, 0)); K("r3", "wurzel", (X[3], 0.07, 0))
    for i in (2, 1, 0): K(f"r{i}", f"r{i+1}", ((X[i] + X[i + 1]) / 2, 0.078, 0))
    for i in (4, 5, 6): K(f"r{i}", f"r{i-1}", ((X[i] + X[i - 1]) / 2, 0.078, 0))
    K("kopf", "r0", (0.195, 0.085, 0)); t.paar("fuehl", "kopf", (0.240, 0.110, 0.028))
    B = {}
    for j, (n, i, x) in enumerate((("v", 1, 0.095), ("m", 3, -0.015), ("h", 5, -0.125))):
        B[n] = (f"r{i}", (x, 0.070, 0.070), (x + 0.012, 0.085, 0.150), (x + 0.018, 0.018, 0.185), (x + 0.030, 0.006, 0.195))
    for n, (e, a, b, c, d) in B.items(): t.paar(n + "ob", e, a); t.paar(n + "un", n + "ob", b); t.paar(n + "fu", n + "un", c)
    H = [0.112, 0.136, 0.152, 0.162, 0.155, 0.137, 0.108]; W = [0.122, 0.146, 0.162, 0.172, 0.165, 0.147, 0.116]
    for i in range(S):
        p = t.gruppe(4, 0.0046, 0.008, 1500, "panzer"); dr = [20, 10, 4, 0, -5, -13, -26][i]
        p.ball((X[i], 0.055, 0), (0.084, H[i], W[i]), f"r{i}", (0, 0, dr)); p.ball((X[i] - 0.004, 0.044, 0), (0.090, H[i] * 0.93, W[i] * 0.93), f"r{i}", (0, 0, dr), k=0.008, ab=True); p.ball((X[i], -0.175, 0), (0.4, 0.21, 0.4), f"r{i}", k=0.012, ab=True)
    g = t.gruppe(0, 0.0046, 0.02, 4200, "bauch"); g.gelenk = 0.012
    for i in range(S - 1): g.kegel((X[i], 0.070, 0), (X[i + 1], 0.070, 0), 0.052, 0.052, f"r{i}", 1.7, 0.9)
    g.ball((0.205, 0.082, 0), (0.046, 0.040, 0.054), "kopf", k=0.02); n0 = len(g.P)
    for n in "vmh":
        a, b, c, d = [np.array(q) for q in B[n][1:]]; g.kegel(a, b, 0.0165, 0.0125, n + "ob_r", k=0.015); g.kegel(b, c, 0.0125, 0.0068, n + "un_r", k=0.008); g.kegel(c, d, 0.0068, 0.0060, n + "fu_r", k=0.005)
    g.spiegel(n0)
    f = t.gruppe(1, 0.0036, 0.004, 1200, "fuehler"); f.kegel((0.232, 0.105, 0.026), (0.275, 0.165, 0.055), 0.0058, 0.0042, "fuehl_r"); f.ball((0.279, 0.171, 0.058), (0.0105, 0.0085, 0.0085), "fuehl_r"); f.kegel((0.246, 0.070, 0.016), (0.268, 0.060, 0.010), 0.0065, 0.003, "kopf"); f.spiegel()
    k = t.gruppe(3, 0.0040, 0.0, 2600, "leucht")
    for i in range(1, S - 1):
        for s in (1, -1):
            a = np.radians(38); q = np.array([X[i] + 0.006, 0.055 + H[i] * np.cos(a), W[i] * np.sin(a) * s]); k.ball(q, (0.0135, 0.0060, 0.0100), f"r{i}", (38 * s, 0, 0))
    au = t.gruppe(2, 0.0030, 0.0, 700, "auge"); au.ball((0.2320, 0.0960, 0.0340), 0.0165, "kopf"); au.spiegel()
    def farbe(T, g, v, n):
        x, y, z = v.T; az = np.abs(z)
        if g.mat == 2:
            q = np.stack([x - 0.232, y - 0.096, az - 0.034], 1); q /= np.linalg.norm(q, axis=1, keepdims=True); b = np.array([0.72, 0.25, 0.65]); return np.clip(q @ (b / np.linalg.norm(b)), 0, 1), 0.0
        if g.mat == 3: return 1.0, 0.0
        if g.mat == 4: return 0.55 * smooth(0.055, 0.02, y) + 0.25 * (rausch(v, 60, 2) > 0.5), 0.0
        return 0.0, smooth(0.10, 0.16, az)
    t.bauen(farbe); return t
