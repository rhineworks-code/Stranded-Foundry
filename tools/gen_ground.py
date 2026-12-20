"""Boden-Details: Geröll-Textur, Normalmaps für Gelände, Grasbüschel-Atlas."""
import math
import random

import numpy as np
from PIL import Image, ImageFilter

from gen_lib import *
from gen_terrain import N, colorize, wrap_draw, composite, save_rgb, blades_layer


def gravel(seed, path):
    big = tile_noise(N, 2.4, seed)
    fine = tile_noise(N, 0.5, seed + 1)
    nz = np.clip(0.6 * big + 0.4 * fine, 0, 1)
    base = colorize(nz, (0.25, 0.23, 0.21), (0.40, 0.37, 0.33))
    s, ctx = surface(N, N)
    rng = random.Random(seed)
    for layer, (cnt, rr) in enumerate([(2600, (1.5, 3.5)), (900, (3.0, 6.5)), (160, (6.0, 11.0))]):
        for _ in range(cnt):
            x, y, r = rng.uniform(0, N), rng.uniform(0, N), rng.uniform(*rr)
            t = rng.random()
            c = mix((0.36, 0.34, 0.32), (0.62, 0.59, 0.55), t)
            if rng.random() < 0.18:
                c = mix(c, (0.55, 0.42, 0.32), 0.5)
            sd = rng.random()
            wrap_draw(ctx, lambda px, py: draw_rock(ctx, random.Random(sd), px, py, r, c, shadow=True), x, y)
    base = composite(base, surf_to_rgba(s))
    base = composite(base, blades_layer(seed + 5, 500, [(0.28, 0.32, 0.14), (0.36, 0.37, 0.18)], (3, 6), 1.0))
    save_rgb(base, out_path("terrain", path))


def normal_from(path, out, strength):
    img = np.asarray(Image.open(out_path("terrain", path)).convert("RGB")).astype(np.float32) / 255.0
    h = img @ np.array([0.3, 0.55, 0.15], dtype=np.float32)
    h = np.asarray(Image.fromarray((h * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.8))).astype(np.float32) / 255.0
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    n = np.stack([-dx, -dy, np.ones_like(h)], axis=2)
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray(((n * 0.5 + 0.5) * 255 + 0.5).astype(np.uint8), "RGB").save(out_path("terrain", out))


def blade_atlas(path):
    """256x128: links Grasbüschel, rechts Büschel mit Blüten (Alpha, unten = Boden)."""
    W, H = 512, 256
    s, ctx = surface(W, H)
    ctx.set_line_cap(1)
    for cell in range(2):
        rng = random.Random(40 + cell)
        ox = cell * 256
        for i in range(70):
            x0 = ox + 128 + rng.gauss(0, 34)
            ln = rng.uniform(120, 235)
            bend = rng.uniform(-60, 60)
            w = rng.uniform(4.0, 8.0)
            t = rng.random()
            c0 = mix((0.12, 0.2, 0.05), (0.2, 0.3, 0.08), t)
            c1 = mix((0.42, 0.55, 0.18), (0.62, 0.68, 0.3), t)
            xe, ye = x0 + bend, H - ln
            # Halm als gefülltes, spitz zulaufendes Band
            ctx.move_to(x0 - w * 0.5, H)
            ctx.curve_to(x0 - w * 0.4, H - ln * 0.4, xe - bend * 0.3, H - ln * 0.8, xe, ye)
            ctx.curve_to(xe - bend * 0.3 + w * 0.3, H - ln * 0.8, x0 + w * 0.4, H - ln * 0.4, x0 + w * 0.5, H)
            ctx.close_path()
            import cairocffi as cairo
            g = cairo.LinearGradient(0, H, 0, ye)
            g.add_color_stop_rgba(0, *c0, 1)
            g.add_color_stop_rgba(1, *c1, 1)
            ctx.set_source(g)
            ctx.fill()
        if cell == 1:
            for i in range(14):
                x = ox + 128 + rng.gauss(0, 45)
                y = H - rng.uniform(110, 220)
                col = [(1.0, 0.95, 0.85), (1.0, 0.85, 0.25), (0.75, 0.6, 1.0)][i % 3]
                for k in range(5):
                    a = k * 2 * math.pi / 5 + rng.random()
                    ctx.arc(x + math.cos(a) * 7, y + math.sin(a) * 7, 6, 0, 2 * math.pi)
                    ctx.set_source_rgba(*col, 1)
                    ctx.fill()
                ctx.arc(x, y, 4.5, 0, 2 * math.pi)
                ctx.set_source_rgba(0.95, 0.7, 0.15, 1)
                ctx.fill()
    arr = surf_to_rgba(s)
    save_rgba(arr, out_path("tex3d", path))


def generate():
    gravel(31, "gravel.png")
    for f, st in [("grass_a", 3.0), ("grass_b", 3.0), ("dirt", 5.0), ("sand", 3.5), ("gravel", 7.0)]:
        normal_from(f + ".png", f + "_n.png", st)
    blade_atlas("grass_blades.png")


if __name__ == "__main__":
    generate()
