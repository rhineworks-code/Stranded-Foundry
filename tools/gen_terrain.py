"""Gelände-Texturen, Erz-Atlas, Bäume und Felsen."""
import math
import random

import numpy as np
from PIL import Image, ImageFilter

from gen_lib import *

N = 512  # Texturgröße (deckt 8x8 Kacheln ab)


def colorize(nz, c0, c1):
    c0 = np.array(c0, dtype=np.float32)
    c1 = np.array(c1, dtype=np.float32)
    return c0[None, None, :] * (1 - nz[:, :, None]) + c1[None, None, :] * nz[:, :, None]


def wrap_draw(ctx, fn, x, y, n=N):
    """Zeichnet fn an (x,y) und an den umgebrochenen Positionen (kachelbar)"""
    for dx in (-n, 0, n):
        for dy in (-n, 0, n):
            if -40 < x + dx < n + 40 and -40 < y + dy < n + 40:
                fn(x + dx, y + dy)


def blades_layer(seed, count, palette, length=(4, 9), width=1.3):
    s, ctx = surface(N, N)
    rng = random.Random(seed)
    ctx.set_line_cap(1)
    for _ in range(count):
        x, y = rng.uniform(0, N), rng.uniform(0, N)
        ang = -math.pi / 2 + rng.uniform(-0.7, 0.7)
        ln = rng.uniform(*length)
        col = palette[rng.randrange(len(palette))]
        a = rng.uniform(0.35, 0.8)
        jit = rng.uniform(-1, 1)

        def f(px, py):
            ctx.move_to(px, py)
            ctx.curve_to(px + math.cos(ang) * ln * 0.3, py + math.sin(ang) * ln * 0.5,
                         px + math.cos(ang) * ln * 0.8, py + math.sin(ang) * ln * 0.8,
                         px + math.cos(ang) * ln + jit, py + math.sin(ang) * ln)
            ctx.set_line_width(width)
            ctx.set_source_rgba(*col, a)
            ctx.stroke()

        wrap_draw(ctx, f, x, y)
    return surf_to_rgba(s)


def composite(base_rgb, layer_rgba):
    a = layer_rgba[:, :, 3:4]
    return base_rgb * (1 - a) + layer_rgba[:, :, :3] * a


def save_rgb(arr, path):
    Image.fromarray((np.clip(arr, 0, 1) * 255 + 0.5).astype(np.uint8), "RGB").save(path)


def grass(seed, c_dark, c_light, blade_pal, path):
    big = tile_noise(N, 2.6, seed)
    mid = tile_noise(N, 1.6, seed + 1)
    fine = tile_noise(N, 0.6, seed + 2)
    nz = np.clip(0.45 * big + 0.35 * mid + 0.2 * fine, 0, 1)
    nz = (nz - nz.min()) / (nz.max() - nz.min())
    base = colorize(nz, c_dark, c_light)
    # dunkle Flecken (Klee)
    clumps = band_noise(N, 40, 12, seed + 3)
    base *= (1 - 0.18 * np.clip((clumps - 0.6) * 4, 0, 1))[:, :, None]
    base = composite(base, blades_layer(seed + 10, 9000, blade_pal))
    base = composite(base, blades_layer(seed + 11, 2500, [lighten(c_light, 0.25)], (3, 6), 1.0))
    save_rgb(base, out_path("terrain", path))


def dirt(seed, path):
    big = tile_noise(N, 2.4, seed)
    fine = tile_noise(N, 0.5, seed + 1)
    nz = np.clip(0.7 * big + 0.3 * fine, 0, 1)
    base = colorize(nz, (0.24, 0.19, 0.13), (0.42, 0.34, 0.24))
    s, ctx = surface(N, N)
    rng = random.Random(seed)
    for _ in range(700):
        x, y, r = rng.uniform(0, N), rng.uniform(0, N), rng.uniform(1.2, 3.8)
        c = mix((0.35, 0.3, 0.24), (0.55, 0.5, 0.42), rng.random())
        sd = rng.random()
        wrap_draw(ctx, lambda px, py: draw_rock(ctx, random.Random(sd), px, py, r, c, shadow=True), x, y)
    base = composite(base, surf_to_rgba(s))
    base = composite(base, blades_layer(seed + 5, 1200, [(0.28, 0.33, 0.15), (0.36, 0.38, 0.18)], (3, 6), 1.0))
    save_rgb(base, out_path("terrain", path))


def sand(seed, path):
    big = tile_noise(N, 2.4, seed)
    fine = tile_noise(N, 0.4, seed + 1)
    rip = band_noise(N, 30, 6, seed + 2)
    nz = np.clip(0.5 * big + 0.25 * fine + 0.25 * rip, 0, 1)
    base = colorize(nz, (0.55, 0.48, 0.34), (0.76, 0.69, 0.52))
    s, ctx = surface(N, N)
    rng = random.Random(seed)
    for _ in range(140):
        x, y, r = rng.uniform(0, N), rng.uniform(0, N), rng.uniform(1.0, 2.5)
        sd = rng.random()
        wrap_draw(ctx, lambda px, py: draw_rock(ctx, random.Random(sd), px, py, r, (0.6, 0.56, 0.5)), x, y)
    base = composite(base, surf_to_rgba(s))
    save_rgb(base, out_path("terrain", path))


def water_detail(seed, path):
    a = band_noise(N, 10, 4, seed)
    b = band_noise(N, 22, 6, seed + 1)
    caust = np.abs(a - 0.5) * 2
    caust = 1 - np.clip(caust * 3, 0, 1)
    v = np.clip(0.6 * caust ** 3 + 0.4 * b, 0, 1)
    save_rgb(np.repeat(v[:, :, None], 3, axis=2), out_path("terrain", path))


def macro_noise(seed, path):
    n = 256
    a = tile_noise(n, 2.8, seed)
    b = tile_noise(n, 2.0, seed + 1)
    c = tile_noise(n, 1.4, seed + 2)
    save_rgb(np.stack([a, b, c], axis=2), out_path("terrain", path))


# ------------------------------------------------------------------ Erze
ORE_STYLE = {
    1: dict(col=(0.42, 0.50, 0.58), alt=(0.55, 0.60, 0.66), speck=(0.80, 0.86, 0.92), gloss=0.12),
    2: dict(col=(0.70, 0.38, 0.20), alt=(0.80, 0.50, 0.28), speck=(0.30, 0.62, 0.55), gloss=0.10),
    3: dict(col=(0.10, 0.10, 0.11), alt=(0.16, 0.16, 0.17), speck=(0.35, 0.35, 0.38), gloss=0.22),
    4: dict(col=(0.60, 0.54, 0.43), alt=(0.70, 0.66, 0.58), speck=(0.45, 0.40, 0.32), gloss=0.05),
}


def ore_cluster(ctx, rng, ox, oy, size, kind, count):
    st = ORE_STYLE[kind]
    # Untergrund: dunkler Staub
    for _ in range(count * 2):
        x = ox + rng.uniform(size * 0.15, size * 0.85)
        y = oy + rng.uniform(size * 0.15, size * 0.85)
        ctx.arc(x, y, rng.uniform(size * 0.05, size * 0.12), 0, 2 * math.pi)
        ctx.set_source_rgba(*darken(st["col"], 0.3), 0.25)
        ctx.fill()
    pts = []
    for _ in range(count):
        for _try in range(20):
            r = rng.uniform(size * 0.10, size * 0.18)
            x = ox + rng.uniform(r + 2, size - r - 2)
            y = oy + rng.uniform(r + 2, size - r - 2)
            if all(math.hypot(x - px, y - py) > (r + pr) * 0.75 for px, py, pr in pts):
                pts.append((x, y, r))
                break
    pts.sort(key=lambda p: p[1])
    for x, y, r in pts:
        c = mix(st["col"], st["alt"], rng.random() * 0.6)
        draw_rock(ctx, rng, x, y, r, c, gloss=st["gloss"], speck=st["speck"])


def ore_atlas():
    cell = 128
    s, ctx = surface(cell * 4, cell * 4)
    rng = random.Random(42)
    for kind in range(1, 5):
        for v, cnt in enumerate([3, 5, 7, 10]):
            ore_cluster(ctx, rng, v * cell, (kind - 1) * cell, cell, kind, cnt)
    save_surface(s, out_path("terrain", "ore_atlas.png"))


# ------------------------------------------------------------------ Bäume & Felsen
def tree(seed, path, pine=False, hue=0.0):
    sz = 160
    s, ctx = surface(sz, sz)
    rng = random.Random(seed)
    cx = cy = sz / 2
    base = mix((0.16, 0.30, 0.10), (0.30, 0.34, 0.12), hue)
    if pine:
        R = 66
        # dunkler Kern
        g = cairo.RadialGradient(cx, cy, 2, cx, cy, R)
        g.add_color_stop_rgba(0, *darken(base, 0.6), 1)
        g.add_color_stop_rgba(0.75, *darken(base, 0.5), 0.9)
        g.add_color_stop_rgba(1, *darken(base, 0.5), 0)
        c2 = ctx
        c2.set_source(g)
        c2.arc(cx, cy, R, 0, 2 * math.pi)
        c2.fill()
        ctx.set_line_cap(1)
        for layer in range(5):
            rmax = R * (1.0 - layer * 0.16)
            for _ in range(160):
                a = rng.uniform(0, 2 * math.pi)
                ln = rng.uniform(0.45, 1.0) * rmax
                x0 = cx + math.cos(a) * ln * 0.25
                y0 = cy + math.sin(a) * ln * 0.25
                x1 = cx + math.cos(a + rng.uniform(-0.15, 0.15)) * ln
                y1 = cy + math.sin(a + rng.uniform(-0.15, 0.15)) * ln
                lit = -(math.cos(a) + math.sin(a)) * 0.5
                col = mix(darken(base, 0.45), lighten(base, 0.25), layer / 4 * 0.7 + 0.3 * max(0, lit))
                ctx.move_to(x0, y0)
                ctx.line_to(x1, y1)
                ctx.set_line_width(rng.uniform(1.5, 3.2))
                ctx.set_source_rgba(*col, 0.85)
                ctx.stroke()
        g = cairo.RadialGradient(cx - 14, cy - 14, 2, cx, cy, 40)
        g.add_color_stop_rgba(0, *lighten(base, 0.35), 0.35)
        g.add_color_stop_rgba(1, *lighten(base, 0.35), 0)
        ctx.set_source(g)
        ctx.arc(cx, cy, 40, 0, 2 * math.pi)
        ctx.fill()
    else:
        blobs = []
        for _ in range(11):
            a = rng.uniform(0, 2 * math.pi)
            d = rng.uniform(0, 34)
            blobs.append((cx + math.cos(a) * d, cy + math.sin(a) * d, rng.uniform(22, 34)))
        # dunkle Unterschicht
        for x, y, r in blobs:
            ctx.arc(x, y, r + 3, 0, 2 * math.pi)
            ctx.set_source_rgba(*darken(base, 0.55), 1)
            ctx.fill()
        blobs.sort(key=lambda b: -(b[0] + b[1]))
        for x, y, r in blobs:
            g = cairo.RadialGradient(x - r * 0.45, y - r * 0.45, r * 0.1, x, y, r)
            g.add_color_stop_rgb(0, *lighten(base, 0.35))
            g.add_color_stop_rgb(0.6, *base)
            g.add_color_stop_rgb(1, *darken(base, 0.45))
            ctx.arc(x, y, r, 0, 2 * math.pi)
            ctx.set_source(g)
            ctx.fill()
        # Blätter-Struktur (auf Krone begrenzt)
        ctx.save()
        for x, y, r in blobs:
            ctx.arc(x, y, r, 0, 2 * math.pi)
            ctx.close_path()
        ctx.clip()
        for _ in range(700):
            bx, by, br = blobs[rng.randrange(len(blobs))]
            a = rng.uniform(0, 2 * math.pi)
            d = br * math.sqrt(rng.random())
            x, y = bx + math.cos(a) * d, by + math.sin(a) * d
            lit = (-(x - bx) - (y - by)) / (br * 1.4)
            lit += (-(x - cx) - (y - cy)) / 140
            col = lighten(base, 0.28 * lit) if lit > 0 else darken(base, -0.45 * lit)
            rr = rng.uniform(3, 7)
            g = cairo.RadialGradient(x - rr * 0.3, y - rr * 0.3, 0.5, x, y, rr)
            g.add_color_stop_rgba(0, *lighten(col, 0.12), 0.7)
            g.add_color_stop_rgba(1, *darken(col, 0.15), 0.0)
            ctx.set_source(g)
            ctx.arc(x, y, rr, 0, 2 * math.pi)
            ctx.fill()
        ctx.restore()
    arr = surf_to_rgba(s)
    # weiche Kante: Blätter am Rand
    save_rgba(arr, out_path("nature", path))


def big_rock(seed, path):
    sz = 112
    s, ctx = surface(sz, sz)
    rng = random.Random(seed)
    col = mix((0.45, 0.42, 0.38), (0.55, 0.52, 0.47), rng.random())
    draw_rock(ctx, rng, sz * 0.42, sz * 0.5, 34, col, speck=(0.35, 0.33, 0.3))
    draw_rock(ctx, rng, sz * 0.62, sz * 0.58, 24, lighten(col, 0.1), speck=(0.38, 0.35, 0.3))
    draw_rock(ctx, rng, sz * 0.35, sz * 0.7, 14, darken(col, 0.1))
    save_surface(s, out_path("nature", path), grime=0.25, seed=seed)


def generate():
    grass(1, (0.17, 0.24, 0.09), (0.32, 0.40, 0.15),
          [(0.22, 0.32, 0.10), (0.30, 0.40, 0.14), (0.38, 0.45, 0.18), (0.18, 0.25, 0.08)], "grass_a.png")
    grass(2, (0.26, 0.27, 0.11), (0.45, 0.43, 0.20),
          [(0.40, 0.40, 0.16), (0.50, 0.46, 0.22), (0.33, 0.35, 0.13)], "grass_b.png")
    dirt(3, "dirt.png")
    sand(4, "sand.png")
    water_detail(5, "water_detail.png")
    macro_noise(6, "macro.png")
    ore_atlas()
    tree(10, "tree_0.png", hue=0.0)
    tree(11, "tree_1.png", hue=0.5)
    tree(12, "tree_2.png", hue=0.9)
    tree(13, "tree_3.png", pine=True, hue=0.2)
    big_rock(20, "rock_0.png")
    big_rock(21, "rock_1.png")


if __name__ == "__main__":
    generate()
