"""Realistische Laub- und Nadel-Karten (Alpha) für Bäume."""
import math, random
from gen_lib import *


def leaf(c, x, y, ang, L, W, col):
    c.save(); c.translate(x, y); c.rotate(ang)
    c.move_to(0, 0)
    c.curve_to(L * 0.25, -W, L * 0.75, -W * 0.8, L, 0)
    c.curve_to(L * 0.75, W * 0.8, L * 0.25, W, 0, 0)
    c.close_path()
    g = cairo.LinearGradient(0, -W, 0, W)
    g.add_color_stop_rgb(0, *lighten(col, 0.18))
    g.add_color_stop_rgb(0.5, *col)
    g.add_color_stop_rgb(1, *darken(col, 0.3))
    c.set_source(g); c.fill()
    c.set_line_width(max(0.6, W * 0.08)); c.set_source_rgba(*darken(col, 0.45), 0.6)
    c.move_to(0, 0); c.line_to(L * 0.92, 0); c.stroke()
    c.restore()


def broadleaf(name, base, seed, leaf_len=34):
    rnd = random.Random(seed)
    S = 512
    s, c = surface(S, S)
    # Zweige
    twigs = []
    for i in range(9):
        a0 = i * math.tau / 9 + rnd.uniform(-0.3, 0.3)
        x, y = S / 2, S / 2
        pts = [(x, y)]
        ang = a0
        for k in range(6):
            ang += rnd.uniform(-0.2, 0.2)
            x += math.cos(ang) * 34; y += math.sin(ang) * 34
            pts.append((x, y))
        twigs.append(pts)
    c.set_source_rgb(0.25, 0.18, 0.12)
    for pts in twigs:
        c.set_line_width(4)
        c.move_to(*pts[0])
        for p in pts[1:]:
            c.line_to(*p)
        c.stroke()
    # Blätter dicht in einer Scheibe, hinten dunkler
    for layer in range(3):
        shade = 0.62 + layer * 0.2
        for j in range(150):
            r = (S * 0.44) * math.sqrt(rnd.random())
            a = rnd.uniform(0, math.tau)
            px, py = S / 2 + math.cos(a) * r, S / 2 + math.sin(a) * r
            ang = a + rnd.uniform(-0.9, 0.9)
            col = tuple(min(1, ch * shade * rnd.uniform(0.85, 1.12)) for ch in base)
            col = (min(1, col[0] * rnd.uniform(0.9, 1.2)), col[1], col[2])
            L = leaf_len * rnd.uniform(0.7, 1.2)
            leaf(c, px, py, ang, L, L * 0.36, col)
    arr = surf_to_rgba(s)
    # Rand ausdünnen: kreisförmige Maske
    yy, xx = np.mgrid[0:S, 0:S]
    d = np.sqrt((xx - S / 2) ** 2 + (yy - S * 0.5) ** 2) / (S * 0.5)
    arr[:, :, 3] *= np.clip((1.05 - d) * 4, 0, 1)
    save_rgba(arr, out_path("tex3d", name + ".png"))


def needles(name, seed):
    rnd = random.Random(seed)
    W, H = 512, 256
    s, c = surface(W, H)
    # Ast von links nach rechts mit herabhängenden Nadeln
    c.set_source_rgb(0.28, 0.2, 0.13)
    c.set_line_width(5)
    c.move_to(4, H * 0.45); c.curve_to(W * 0.4, H * 0.38, W * 0.7, H * 0.45, W - 10, H * 0.58); c.stroke()
    for side in range(2):
        for k in range(26):
            t = k / 26.0
            bx = 10 + t * (W - 30)
            by = H * 0.45 + (t ** 2) * H * 0.12 - 4 * math.sin(t * 3)
            sl = 1.0 - t * 0.6
            c.set_line_width(2.4 * sl)
            sub = [(bx, by)]
            ang = (math.pi * 0.3 + rnd.uniform(-0.3, 0.3)) * (1 if side else -1) + 0.4
            for n in range(10):
                nx = bx + n * 4
                ny = by + (n * 2 if side else -n * 1.2)
                for m in range(2):
                    a = ang + rnd.uniform(-0.4, 0.4) + (0.5 if m else -0.5)
                    L = rnd.uniform(30, 48) * sl
                    g = rnd.uniform(0.75, 1.15)
                    c.set_source_rgb(0.12 * g, 0.26 * g, 0.14 * g)
                    c.move_to(nx, ny); c.line_to(nx + math.cos(a) * L, ny + math.sin(a) * L); c.stroke()
    save_rgba(surf_to_rgba(s), out_path("tex3d", name + ".png"))


broadleaf("leafcard_a", (0.26, 0.42, 0.16), 3)
broadleaf("leafcard_b", (0.36, 0.42, 0.16), 7, 28)
needles("needlecard", 5)
