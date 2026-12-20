"""Icons für Flüssigkeiten und die neuen Rohstoffe/Zwischenprodukte (Phase 2)."""
import math
import random

from gen_lib import *

I = 64


def save_icon(s, name):
    save_surface(s, out_path("icons", name + ".png"), grime=0.08, seed=hash(name) % 1000)


def glow(c, x, y, r, col, a=0.6):
    import cairocffi as cairo
    g = cairo.RadialGradient(x, y, 0, x, y, r)
    g.add_color_stop_rgba(0, *col, a)
    g.add_color_stop_rgba(1, *col, 0)
    c.set_source(g)
    c.arc(x, y, r, 0, 2 * math.pi)
    c.fill()


def ore(name, col, alt, speck, gloss, glow_col=None):
    s, c = surface(I, I)
    rng = random.Random(hash(name) % 100)
    if glow_col:
        glow(c, 32, 34, 30, glow_col, 0.45)
    for (x, y, r) in ((22, 26, 13), (42, 24, 12), (32, 40, 15), (16, 44, 10), (48, 44, 11)):
        draw_rock(c, rng, x, y, r, mix(col, alt, rng.random() * 0.6), gloss=gloss, speck=speck)
    save_icon(s, name)


def crystal(name):
    s, c = surface(I, I)
    glow(c, 32, 36, 30, (0.7, 0.35, 1.0), 0.5)
    rng = random.Random(7)
    shards = [(32, 56, 9, 46, 0.0), (20, 56, 7, 32, -0.35), (44, 56, 7, 34, 0.4), (27, 58, 5, 22, -0.7), (39, 58, 5, 20, 0.75)]
    for (x, y, w, h, ang) in shards:
        c.save()
        c.translate(x, y)
        c.rotate(ang)
        pts = [(-w / 2, 0), (-w / 2, -h * 0.75), (0, -h), (w / 2, -h * 0.75), (w / 2, 0)]
        c.move_to(*pts[0])
        for p in pts[1:]:
            c.line_to(*p)
        c.close_path()
        c.set_source_rgb(0.55, 0.25, 0.85)
        c.fill_preserve()
        c.set_source_rgba(0.15, 0.05, 0.25, 0.9)
        c.set_line_width(1.2)
        c.stroke()
        # helle Facette
        c.move_to(0, 0)
        c.line_to(0, -h)
        c.line_to(w / 2, -h * 0.75)
        c.line_to(w / 2, 0)
        c.close_path()
        c.set_source_rgba(0.85, 0.65, 1.0, 0.55)
        c.fill()
        c.move_to(-w / 4, -h * 0.2)
        c.line_to(-w / 4, -h * 0.7)
        c.set_source_rgba(1, 1, 1, 0.6)
        c.set_line_width(1.2)
        c.stroke()
        c.restore()
    save_icon(s, name)


def droplet(name, col, gas=False):
    s, c = surface(I, I)
    if gas:
        rng = random.Random(3)
        for (x, y, r) in ((24, 38, 14), (40, 36, 15), (32, 24, 14), (20, 26, 10), (44, 22, 10)):
            c.arc(x, y, r, 0, 2 * math.pi)
            c.set_source_rgba(*darken(col, 0.25), 0.95)
            c.fill()
        for (x, y, r) in ((24, 36, 11), (40, 34, 12), (32, 22, 11), (20, 24, 7), (44, 20, 7)):
            c.arc(x - 2, y - 2, r, 0, 2 * math.pi)
            c.set_source_rgba(*lighten(col, 0.15), 0.95)
            c.fill()
        save_icon(s, name)
        return
    c.move_to(32, 6)
    c.curve_to(32, 6, 52, 32, 52, 40)
    c.arc(32, 40, 20, 0, math.pi)
    c.curve_to(12, 32, 32, 6, 32, 6)
    c.close_path()
    import cairocffi as cairo
    g = cairo.LinearGradient(14, 10, 50, 60)
    g.add_color_stop_rgb(0, *lighten(col, 0.3))
    g.add_color_stop_rgb(1, *darken(col, 0.35))
    c.set_source(g)
    c.fill_preserve()
    c.set_source_rgba(0, 0, 0, 0.75)
    c.set_line_width(1.6)
    c.stroke()
    c.arc(26, 42, 6, math.pi * 0.8, math.pi * 1.4)
    c.set_source_rgba(1, 1, 1, 0.6)
    c.set_line_width(3)
    c.stroke()
    save_icon(s, name)


def plastic():
    s, c = surface(I, I)
    for i, (x, y) in enumerate(((10, 36), (14, 24), (18, 12))):
        metal_box(c, x, y, 38, 16, (0.9, 0.9, 0.93), r=4, bevel=2)
    save_icon(s, "plastic_bar")


def sulfur():
    s, c = surface(I, I)
    rng = random.Random(11)
    for _ in range(26):
        x, y = rng.uniform(12, 52), rng.uniform(22, 54)
        r = rng.uniform(4, 8)
        draw_rock(c, rng, x, y, r, mix((0.95, 0.82, 0.18), (1.0, 0.95, 0.45), rng.random()), gloss=0.05, speck=None, shadow=False)
    save_icon(s, "sulfur")


def solid_fuel():
    s, c = surface(I, I)
    for (x, y) in ((8, 34), (30, 34), (19, 18)):
        metal_box(c, x, y, 26, 16, (0.33, 0.28, 0.22), r=3, bevel=2)
    c.arc(32, 26, 4, 0, 2 * math.pi)
    c.set_source_rgba(1.0, 0.6, 0.2, 0.0)
    c.fill()
    save_icon(s, "solid_fuel")


def enriched():
    s, c = surface(I, I)
    glow(c, 32, 32, 30, (0.3, 1.0, 0.35), 0.55)
    for (x, y) in ((22, 26), (40, 24), (31, 40)):
        c.arc(x, y, 11, 0, 2 * math.pi)
        c.set_source_rgb(0.2, 0.75, 0.25)
        c.fill_preserve()
        c.set_source_rgba(0.05, 0.2, 0.05, 0.9)
        c.set_line_width(1.4)
        c.stroke()
        c.arc(x - 3, y - 3, 4, 0, 2 * math.pi)
        c.set_source_rgba(0.8, 1.0, 0.8, 0.7)
        c.fill()
    save_icon(s, "enriched_uranium")


def generate():
    ore("uranium_ore", (0.28, 0.38, 0.22), (0.38, 0.55, 0.25), (0.45, 1.0, 0.3), 0.15, (0.35, 1.0, 0.3))
    crystal("xeno_crystal")
    droplet("water", (0.25, 0.55, 0.95))
    droplet("crude_oil", (0.16, 0.13, 0.16))
    droplet("steam", (0.88, 0.9, 0.94), gas=True)
    droplet("petroleum", (0.72, 0.4, 0.78), gas=True)
    plastic()
    sulfur()
    solid_fuel()
    enriched()


if __name__ == "__main__":
    generate()
