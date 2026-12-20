"""Texturen für die 3D-Darstellung (kachelbar) und Statussymbole."""
import math
import random

import numpy as np

from gen_lib import *

N = 512


def wrap(ctx, fn, x, y, n=N, m=60):
    for dx in (-n, 0, n):
        for dy in (-n, 0, n):
            if -m < x + dx < n + m and -m < y + dy < n + m:
                fn(x + dx, y + dy)


def save_rgb(arr, path):
    from PIL import Image
    Image.fromarray((np.clip(arr, 0, 1) * 255 + 0.5).astype(np.uint8), "RGB").save(path)


def leaves(seed, name, base, light):
    """Dichte Blattstruktur: viele kleine schattierte Blätter"""
    s, c = surface(N, N)
    rng = random.Random(seed)
    nz = tile_noise(N, 2.0, seed)
    bg = np.zeros((N, N, 4), np.float32)
    dark = np.array(darken(base, 0.55))
    bg[:, :, :3] = dark[None, None, :] * (0.7 + 0.6 * nz[:, :, None])
    bg[:, :, 3] = 1
    for layer in range(3):
        for _ in range(2600):
            x, y = rng.uniform(0, N), rng.uniform(0, N)
            a = rng.uniform(0, 2 * math.pi)
            ln = rng.uniform(7, 13)
            w = ln * rng.uniform(0.35, 0.5)
            t = layer / 2 * 0.6 + rng.random() * 0.4
            col = mix(darken(base, 0.3), lighten(light, 0.1), t)
            sd = rng.random()

            def f(px, py, a=a, ln=ln, w=w, col=col, sd=sd):
                c.save()
                c.translate(px, py)
                c.rotate(a)
                c.move_to(-ln / 2, 0)
                c.curve_to(-ln / 4, -w, ln / 4, -w, ln / 2, 0)
                c.curve_to(ln / 4, w, -ln / 4, w, -ln / 2, 0)
                c.close_path()
                g = cairo.LinearGradient(0, -w, 0, w)
                g.add_color_stop_rgb(0, *lighten(col, 0.15))
                g.add_color_stop_rgb(1, *darken(col, 0.25))
                c.set_source(g)
                c.fill()
                c.move_to(-ln / 2, 0)
                c.line_to(ln / 2, 0)
                c.set_line_width(0.6)
                c.set_source_rgba(*darken(col, 0.4), 0.6)
                c.stroke()
                c.restore()

            wrap(c, f, x, y)
    arr = surf_to_rgba(s)
    a = arr[:, :, 3:4]
    out = bg[:, :, :3] * (1 - a) + arr[:, :, :3] * a
    save_rgb(out, out_path("tex3d", name))


def needles(seed, name):
    s, c = surface(N, N)
    rng = random.Random(seed)
    nz = tile_noise(N, 2.0, seed)
    base = (0.12, 0.24, 0.12)
    bg = np.array(darken(base, 0.5))[None, None, :] * (0.7 + 0.6 * nz[:, :, None])
    c.set_line_cap(1)
    for _ in range(9000):
        x, y = rng.uniform(0, N), rng.uniform(0, N)
        a = rng.uniform(-0.5, 0.5) + math.pi / 2
        ln = rng.uniform(6, 14)
        col = mix(darken(base, 0.2), lighten(base, 0.35), rng.random())

        def f(px, py, a=a, ln=ln, col=col):
            c.move_to(px, py)
            c.line_to(px + math.cos(a) * ln, py + math.sin(a) * ln)
            c.set_line_width(1.3)
            c.set_source_rgba(*col, 0.9)
            c.stroke()

        wrap(c, f, x, y)
    arr = surf_to_rgba(s)
    a = arr[:, :, 3:4]
    save_rgb(bg * (1 - a) + arr[:, :, :3] * a, out_path("tex3d", name))


def bark():
    n = 256
    rng = np.random.default_rng(3)
    nz = tile_noise(n, 1.0, 5)
    streak = np.zeros((n, n), np.float32)
    for _ in range(60):
        x = rng.integers(0, n)
        w = rng.integers(1, 4)
        streak[:, x:x + w] += rng.uniform(0.3, 0.8)
    streak = np.clip(streak, 0, 1)
    v = 0.6 * nz + 0.4 * (1 - streak)
    col = np.array([0.20, 0.13, 0.08])[None, None, :] * (0.6 + 0.8 * v[:, :, None])
    save_rgb(col, out_path("tex3d", "bark.png"))


def rock():
    big = tile_noise(N, 2.4, 11)
    fine = tile_noise(N, 0.7, 12)
    cr = band_noise(N, 18, 4, 13)
    cracks = np.clip(1 - np.abs(cr - 0.5) * 18, 0, 1)
    v = 0.55 * big + 0.45 * fine
    v = v * (1 - 0.5 * cracks)
    col = np.stack([0.45 + 0.35 * v, 0.43 + 0.33 * v, 0.40 + 0.30 * v], axis=2)
    save_rgb(col, out_path("tex3d", "rock.png"))


def stone_wall():
    s, c = surface(N, N)
    rng = random.Random(21)
    c.set_source_rgb(0.18, 0.16, 0.14)
    c.paint()
    rows = 8
    h = N / rows
    for r in range(rows):
        off = (r % 2) * 0.5
        cols = 5
        w = N / cols
        for k in range(-1, cols + 1):
            x = (k + off) * w
            y = r * h
            col = mix((0.48, 0.44, 0.38), (0.66, 0.61, 0.53), rng.random())
            rrect(c, x + 3, y + 3, w - 6, h - 6, 8)
            g = cairo.LinearGradient(x, y, x + w, y + h)
            g.add_color_stop_rgb(0, *lighten(col, 0.2))
            g.add_color_stop_rgb(1, *darken(col, 0.35))
            c.set_source(g)
            c.fill()
    arr = surf_to_rgba(s)
    arr = apply_grime(arr, 0.4, 22)
    save_rgb(arr[:, :, :3], out_path("tex3d", "stone_wall.png"))


def metal():
    n = 256
    nz = tile_noise(n, 1.8, 31)
    fine = tile_noise(n, 0.4, 32)
    v = 0.75 + 0.15 * nz + 0.1 * fine
    arr = np.repeat(v[:, :, None], 3, axis=2)
    # Panelfugen
    for k in (0, 128):
        arr[k:k + 2, :, :] *= 0.55
        arr[:, k:k + 2, :] *= 0.55
    # Nieten
    for y in (10, 118, 138, 246):
        for x in (10, 118, 138, 246):
            arr[y - 2:y + 2, x - 2:x + 2, :] *= 1.25
    save_rgb(np.clip(arr, 0, 1), out_path("tex3d", "metal.png"))


def status_icons():
    s, c = surface(64, 64)
    c.arc(32, 32, 28, 0, 2 * math.pi)
    c.set_source_rgb(0.85, 0.15, 0.1)
    c.fill_preserve()
    c.set_line_width(3)
    c.set_source_rgb(0.1, 0.02, 0.02)
    c.stroke()
    pts = [(36, 10), (20, 36), (31, 36), (26, 54), (44, 28), (33, 28)]
    c.move_to(*pts[0])
    for p in pts[1:]:
        c.line_to(*p)
    c.close_path()
    c.set_source_rgb(1, 0.95, 0.35)
    c.fill()
    save_surface(s, out_path("fx", "warn_power.png"))
    s, c = surface(64, 64)
    c.arc(32, 32, 28, 0, 2 * math.pi)
    c.set_source_rgb(0.95, 0.55, 0.1)
    c.fill_preserve()
    c.set_line_width(3)
    c.set_source_rgb(0.15, 0.08, 0)
    c.stroke()
    c.move_to(32, 12)
    c.curve_to(46, 28, 46, 52, 32, 52)
    c.curve_to(18, 52, 18, 28, 32, 12)
    c.set_source_rgb(1, 0.95, 0.85)
    c.fill()
    save_surface(s, out_path("fx", "warn_fuel.png"))
    # Ring für Reichweiten
    s, c = surface(256, 256)
    c.arc(128, 128, 120, 0, 2 * math.pi)
    c.set_line_width(6)
    c.set_source_rgba(1, 1, 1, 1)
    c.stroke()
    save_surface(s, out_path("fx", "ring.png"))


def generate():
    leaves(1, "leaves_a.png", (0.20, 0.38, 0.12), (0.42, 0.55, 0.20))
    leaves(2, "leaves_b.png", (0.30, 0.36, 0.12), (0.55, 0.55, 0.22))
    needles(3, "needles.png")
    bark()
    rock()
    stone_wall()
    metal()
    status_icons()
    fabric()
    shuttle_tiles()
    aurora_logo()


def fabric():
    """Raumanzug-Stoff: Albedo und Normal-Map (kachelbar)"""
    n = 256
    rng = np.random.default_rng(7)
    yy, xx = np.mgrid[0:n, 0:n]
    weave = 0.5 + 0.25 * np.sin(xx * 2 * np.pi / 4) * np.sin(yy * 2 * np.pi / 4)
    nz = tile_noise(n, 2.2, 71)
    fine = tile_noise(n, 0.5, 72)
    folds = band_noise(n, 6, 3, 73)
    h = 0.35 * weave + 0.25 * fine + 0.4 * folds
    v = 0.86 + 0.06 * (nz - 0.5) + 0.04 * (weave - 0.5)
    alb = np.stack([v * 0.97, v * 0.97, v * 0.95], axis=2)
    # Nähte
    for k in (0, 128):
        alb[k:k + 2, :, :] *= 0.8
        h[k:k + 2, :] -= 0.3
    save_rgb(np.clip(alb, 0, 1), out_path("tex3d", "fabric.png"))
    # Normal-Map aus Höhenfeld (kachelbar)
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 2.5
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 2.5
    nzv = np.ones_like(h)
    l = np.sqrt(dx * dx + dy * dy + nzv * nzv)
    nm = np.stack([-dx / l, -dy / l, nzv / l], axis=2) * 0.5 + 0.5
    save_rgb(nm, out_path("tex3d", "fabric_n.png"))


def shuttle_tiles():
    """Hitzeschutz-Kacheln der Raumfähre: graue Fugen, leicht unterschiedliche Kacheln (kachelbar)"""
    n = 512
    rng = np.random.default_rng(11)
    t = 32
    cells = rng.uniform(0.9, 1.0, (n // t, n // t))
    v = np.kron(cells, np.ones((t, t)))
    v *= 0.97 + 0.03 * tile_noise(n, 1.0, 81)
    yy, xx = np.mgrid[0:n, 0:n]
    seam = ((xx % t) < 2) | ((yy % t) < 2)
    v = np.where(seam, v * 0.84, v)
    # gröbere Paneelkanten
    big = ((xx % 256) < 3) | ((yy % 128) < 3)
    v = np.where(big, v * 0.72, v)
    save_rgb(np.stack([v, v, v * 0.99], axis=2), out_path("tex3d", "shuttle_tiles.png"))


def aurora_logo():
    """Eigenes Emblem der Raumfähre AURORA (rund, transparent)"""
    import cairocffi as cairo
    S = 256
    s, c = surface(S, S)
    cx = cy = S / 2
    c.arc(cx, cy, 122, 0, 2 * math.pi)
    c.set_source_rgb(0.95, 0.95, 0.96)
    c.fill()
    c.arc(cx, cy, 114, 0, 2 * math.pi)
    g = cairo.RadialGradient(cx - 30, cy - 40, 10, cx, cy, 120)
    g.add_color_stop_rgb(0, 0.12, 0.3, 0.62)
    g.add_color_stop_rgb(1, 0.03, 0.08, 0.25)
    c.set_source(g)
    c.fill()
    # Planetenbogen (Polarlicht-Farben)
    c.save()
    c.arc(cx, cy, 114, 0, 2 * math.pi)
    c.clip()
    for i, col in enumerate([(0.1, 0.85, 0.55), (0.2, 0.95, 0.8), (0.6, 0.4, 0.95)]):
        c.arc(cx, cy + 210, 180 - i * 14, math.pi * 1.15, math.pi * 1.85)
        c.set_line_width(9)
        c.set_source_rgba(*col, 0.85)
        c.stroke()
    c.arc(cx, cy + 230, 175, 0, 2 * math.pi)
    c.set_source_rgb(0.02, 0.05, 0.14)
    c.fill()
    c.restore()
    # Umlaufbahn
    c.save()
    c.translate(cx, cy - 8)
    c.rotate(-0.35)
    c.scale(1.0, 0.36)
    c.arc(0, 0, 86, 0, 2 * math.pi)
    c.restore()
    c.set_line_width(5)
    c.set_source_rgb(1, 0.55, 0.15)
    c.stroke()
    # Stern
    def star(x, y, r1, r2, n=4):
        for k in range(n * 2):
            a = k * math.pi / n - math.pi / 2
            r = r1 if k % 2 == 0 else r2
            (c.move_to if k == 0 else c.line_to)(x + math.cos(a) * r, y + math.sin(a) * r)
        c.close_path()
    star(cx, cy - 18, 44, 9)
    c.set_source_rgb(1, 1, 1)
    c.fill()
    for (x, y, r) in [(70, 70, 3), (190, 62, 2.5), (60, 140, 2), (200, 130, 2.5), (150, 50, 2)]:
        c.arc(x, y, r, 0, 2 * math.pi)
        c.fill()
    # Schriftzug
    c.select_font_face("DejaVu Sans", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD)
    c.set_font_size(34)
    txt = "AURORA"
    ext = c.text_extents(txt)
    c.move_to(cx - ext[4] / 2, cy + 62)
    c.set_source_rgb(1, 1, 1)
    c.show_text(txt)
    c.set_font_size(14)
    t2 = "AX-07"
    e2 = c.text_extents(t2)
    c.move_to(cx - e2[4] / 2, cy + 84)
    c.set_source_rgb(1, 0.7, 0.35)
    c.show_text(t2)
    save_surface(s, out_path("tex3d", "aurora_logo.png"))


if __name__ == "__main__":
    generate()
