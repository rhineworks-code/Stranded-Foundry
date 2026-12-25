"""Glimmkäfer: winzig, leuchtender Hinterleib, vier Flügel."""
import numpy as np
from form import *

def bau():
    t = Tier("glimmkaefer"); t.knochen("wurzel", None, (0, 0, 0))
    g = t.gruppe(0, 0.0030, 0.008, 700, "k"); g.kegel((0.012, 0.004, 0), (-0.004, 0.004, 0), 0.0105, 0.0125, "wurzel"); g.ball((0.027, 0.004, 0), (0.0095, 0.0085, 0.010), "wurzel")
    l = t.gruppe(3, 0.0032, 0.004, 700, "l"); l.kegel((-0.014, 0.001, 0), (-0.042, -0.006, 0), 0.0145, 0.0085, "wurzel")
    t.bauen(lambda T, g, v, n: (1.0 if g.mat == 3 else 0.0, 0.0))
    for sg in (1, -1):
        for a, L in ((20, 0.058), (-18, 0.046)):
            r = np.array([-np.sin(np.radians(a)) * 0.6, 0.25, np.cos(np.radians(a)) * sg]); v, n, tt = feder((0.002, 0.012, 0.004 * sg), r, (0, 1, 0), L, 0.020, 0.0, 4)
            t.platte(5, v, n, tt, "wurzel", 0.4, 0.0, 1.0, "fl")
    return t
