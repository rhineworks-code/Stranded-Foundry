"""Segler: gleitet wie ein Rochen durch die Luft."""
import numpy as np
from form import *

def bau():
    t = Tier("segler"); K = t.knochen; K("wurzel", None, (0, 0, 0)); K("kopf", "wurzel", (0.24, 0, 0)); K("schw1", "wurzel", (-0.30, 0, 0)); K("schw2", "schw1", (-0.55, 0, 0)); K("schw3", "schw2", (-0.85, 0, 0))
    t.paar("fl1", "wurzel", (0.02, 0, 0.14)); t.paar("fl2", "fl1", (-0.02, 0, 0.42)); t.paar("fl3", "fl2", (-0.10, 0, 0.70))
    g = t.gruppe(0, 0.0068, 0.10, 17000, "haut"); g.gelenk = 0.06
    g.ball((0.02, 0, 0), (0.33, 0.085, 0.17), "wurzel"); g.ball((0.24, 0.004, 0), (0.13, 0.062, 0.115), "kopf", k=0.08); n0 = len(g.P)
    g.ball((0.03, 0, 0.24), (0.27, 0.040, 0.20), "fl1_r", (0, -4, 0)); g.ball((-0.035, 0, 0.50), (0.185, 0.026, 0.20), "fl2_r", (0, -14, 0)); g.ball((-0.125, 0, 0.76), (0.105, 0.015, 0.19), "fl3_r", (0, -26, 0))
    g.kegel((0.30, -0.012, 0.075), (0.435, -0.030, 0.060), 0.022, 0.009, "kopf", 0.5, k=0.03); g.kegel((-0.22, 0.02, 0.05), (-0.36, 0.085, 0.11), 0.03, 0.006, "schw1", 0.35, k=0.03); g.spiegel(n0)
    g.kette([(-0.24, 0, 0), (-0.40, 0, 0), (-0.62, 0, 0), (-0.90, 0, 0), (-1.22, 0, 0)], [0.052, 0.026, 0.015, 0.0095, 0.006], ["schw1", "schw1", "schw2", "schw3"], k=0.07)
    e = t.gruppe(3, 0.0075, 0.0, 900, "leucht"); e.ball((-1.235, 0, 0), (0.040, 0.026, 0.026), "schw3")
    au = t.gruppe(2, 0.0045, 0.0, 700, "auge"); au.ball((0.270, 0.030, 0.088), 0.0215, "kopf"); au.spiegel()
    def farbe(T, g, v, n):
        x, y, z = v.T; az = np.abs(z)
        if g.mat == 2:
            q = np.stack([x - 0.27, y - 0.03, az - 0.088], 1); q /= np.linalg.norm(q, axis=1, keepdims=True); b = np.array([0.45, 0.10, 0.88]); return np.clip(q @ (b / np.linalg.norm(b)), 0, 1), 0.0
        if g.mat == 3: return 1.0, 0.0
        unten = smooth(0.15, -0.35, n[:, 1]); m2 = np.zeros(len(x))
        for i in range(7):
            az0 = 0.16 + i * 0.095; x0 = 0.10 - i * 0.045
            for dx, r in ((0.0, 0.026 - i * 0.002), (-0.11 + i * 0.008, 0.017 - i * 0.001)): m2 = np.maximum(m2, smooth(r * 1.1, r * 0.6, np.hypot(x - x0 - dx, az - az0)))
        m2 = np.maximum(m2, smooth(0.012, 0.005, az) * (x > -0.2) * (x < 0.12) * 0.0); m2 = np.where(n[:, 1] > 0.2, m2, m2 * 0.9)
        return np.maximum(unten, m2), np.maximum(m2, 0.7 * smooth(0.55, 0.95, az) * (1 - unten) * (1 - m2))
    t.bauen(farbe); return t
