"""Forschung: Labor, Forschungspakete, Tempo-Modul, schnelles Förderband, Schloss-Symbol."""
import math

from PIL import Image

from gen_lib import *
import gen_buildings as gb

S = 64


def lab():
    W = 3 * S
    s, c = surface(W, W)
    col = (0.36, 0.38, 0.42)
    metal_box(c, 5, 5, W - 10, W - 10, col, r=20, chamfer=True)
    inset_box(c, 20, 20, W - 40, W - 40, darken(col, 0.35), r=10)
    # Beine / Ecken
    for (x, y) in ((8, 8), (W - 42, 8), (8, W - 42), (W - 42, W - 42)):
        metal_box(c, x, y, 34, 34, darken(col, 0.15), r=10, chamfer=True)
        metal_disc(c, x + 17, y + 17, 7, (0.6, 0.62, 0.66))
    # Glaskuppel
    c.arc(96, 96, 58, 0, 2 * math.pi)
    c.set_source_rgba(0, 0, 0, 0.5)
    c.fill()
    c.arc(96, 96, 54, 0, 2 * math.pi)
    g = cairo.RadialGradient(76, 74, 4, 96, 96, 56)
    g.add_color_stop_rgb(0, 0.55, 0.85, 1.0)
    g.add_color_stop_rgb(0.5, 0.12, 0.32, 0.55)
    g.add_color_stop_rgb(1, 0.03, 0.08, 0.16)
    c.set_source(g)
    c.fill()
    # Innenleben: Ringe
    for r, a in ((40, 0.35), (28, 0.5)):
        c.arc(96, 96, r, 0, 2 * math.pi)
        c.set_line_width(3)
        c.set_source_rgba(0.6, 0.9, 1.0, a)
        c.stroke()
    c.arc(96, 96, 54, 0, 2 * math.pi)
    c.set_line_width(5)
    c.set_source_rgb(0.62, 0.64, 0.68)
    c.stroke()
    for i in range(12):
        a = i * 2 * math.pi / 12
        rivet(c, 96 + math.cos(a) * 54, 96 + math.sin(a) * 54, 1.9)
    # Glanz
    ellipse_path(c, 78, 72, 22, 10, -0.6)
    c.set_source_rgba(1, 1, 1, 0.3)
    c.fill()
    # Anschlüsse mit Paket-Farben
    for i, colr in enumerate(((0.9, 0.2, 0.15), (0.25, 0.8, 0.3), (0.25, 0.5, 1.0))):
        x = 66 + i * 30
        metal_box(c, x, W - 26, 22, 14, (0.25, 0.25, 0.27), r=3, bevel=1)
        c.arc(x + 11, W - 19, 4, 0, 2 * math.pi)
        c.set_source_rgb(*colr)
        c.fill()
    save_surface(s, out_path("buildings", "lab.png"), grime=0.25, seed=60, ao=0.1)
    # Rotor / Hologramm
    s, c = surface(128, 128)
    for i in range(3):
        a = i * 2 * math.pi / 3
        c.save()
        c.translate(64, 64)
        c.rotate(a)
        ellipse_path(c, 0, -26, 9, 22, 0)
        g = cairo.LinearGradient(0, -48, 0, 0)
        g.add_color_stop_rgba(0, 0.6, 0.95, 1.0, 0.9)
        g.add_color_stop_rgba(1, 0.2, 0.6, 1.0, 0.2)
        c.set_source(g)
        c.fill()
        c.restore()
    c.arc(64, 64, 10, 0, 2 * math.pi)
    c.set_source_rgba(0.85, 1, 1, 1)
    c.fill()
    save_surface(s, out_path("buildings", "lab_core.png"))


def ellipse_path(c, cx, cy, rx, ry, rot):
    c.save()
    c.translate(cx, cy)
    c.rotate(rot)
    c.scale(rx, ry)
    c.arc(0, 0, 1, 0, 2 * math.pi)
    c.restore()


def flask(name, col):
    s, c = surface(64, 64)
    # Kolben
    c.move_to(26, 6)
    c.line_to(38, 6)
    c.line_to(38, 22)
    c.line_to(54, 50)
    c.curve_to(57, 56, 54, 60, 48, 60)
    c.line_to(16, 60)
    c.curve_to(10, 60, 7, 56, 10, 50)
    c.line_to(26, 22)
    c.close_path()
    c.set_source_rgba(0.85, 0.92, 0.98, 0.35)
    c.fill_preserve()
    c.set_line_width(2)
    c.set_source_rgb(0.05, 0.05, 0.06)
    c.stroke()
    # Flüssigkeit
    c.move_to(19, 36)
    c.line_to(45, 36)
    c.line_to(54, 50)
    c.curve_to(57, 56, 54, 59, 48, 59)
    c.line_to(16, 59)
    c.curve_to(10, 59, 7, 56, 10, 50)
    c.close_path()
    g = cairo.LinearGradient(8, 36, 56, 60)
    g.add_color_stop_rgb(0, *lighten(col, 0.4))
    g.add_color_stop_rgb(1, *darken(col, 0.4))
    c.set_source(g)
    c.fill()
    for (x, y, r) in ((24, 48, 3), (36, 52, 2), (40, 44, 2.5)):
        c.arc(x, y, r, 0, 2 * math.pi)
        c.set_source_rgba(1, 1, 1, 0.45)
        c.fill()
    metal_box(c, 24, 3, 16, 7, (0.45, 0.32, 0.2), r=2, bevel=1)
    c.move_to(31, 14)
    c.line_to(31, 30)
    c.set_line_width(2.5)
    c.set_source_rgba(1, 1, 1, 0.5)
    c.stroke()
    save_surface(s, out_path("icons", name + ".png"))


def speed_module():
    s, c = surface(64, 64)
    metal_box(c, 8, 8, 48, 48, (0.15, 0.3, 0.6), r=6, bevel=2)
    inset_box(c, 15, 15, 34, 34, (0.05, 0.1, 0.22), r=3)
    for k in range(2):
        y = 22 + k * 12
        c.move_to(22, y + 8)
        c.line_to(32, y)
        c.line_to(42, y + 8)
        c.set_line_width(4)
        c.set_source_rgb(0.4, 0.8, 1.0)
        c.stroke()
    for x in (12, 52):
        for y in (12, 52):
            rivet(c, x, y, 1.6)
    save_surface(s, out_path("icons", "speed_module.png"), grime=0.1, seed=61)


def lock():
    s, c = surface(64, 64)
    c.arc(32, 26, 13, math.pi, 0)
    c.set_line_width(6)
    c.set_source_rgb(0.75, 0.75, 0.78)
    c.stroke()
    metal_box(c, 14, 26, 36, 30, (0.85, 0.65, 0.2), r=4, bevel=2)
    c.arc(32, 38, 4, 0, 2 * math.pi)
    c.set_source_rgb(0.1, 0.08, 0.05)
    c.fill()
    c.rectangle(30.5, 38, 3, 9)
    c.fill()
    save_surface(s, out_path("fx", "lock.png"))


def fast_belt():
    red = (0.85, 0.22, 0.15)
    old = gb.YELLOW
    gb.YELLOW = red
    s, c = surface(S * gb.BELT_FRAMES, S)
    for f in range(gb.BELT_FRAMES):
        c.save()
        c.translate(f * S, 0)
        c.rectangle(0, 0, S, S)
        c.clip()
        gb.belt_surface_straight(c, f * 32.0 / gb.BELT_FRAMES)
        gb.belt_rail(c, 2, 12)
        gb.belt_rail(c, 52, 62)
        c.restore()
    save_surface(s, out_path("buildings", "fast_belt_straight.png"), grime=0.15, seed=17)
    gb.YELLOW = red
    # Kurve: Code aus gen_buildings wiederverwenden
    gb.save_orig = gb.save
    gb.save = lambda s2, name, *a, **k: gb.save_orig(s2, "fast_" + name, *a, **k)
    gb.belt_curve()
    gb.save = gb.save_orig
    gb.YELLOW = old
    belt = Image.open(out_path("buildings", "fast_belt_straight.png")).convert("RGBA").crop((0, 0, 64, 64))
    belt = belt.rotate(35, expand=True, resample=Image.BICUBIC)
    f = 64 / belt.width
    belt = belt.resize((64, int(belt.height * f)), Image.LANCZOS)
    out = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    out.alpha_composite(belt, (0, (64 - belt.height) // 2))
    out.save(out_path("icons", "fast_belt.png"))


def lab_icon():
    base = Image.open(out_path("buildings", "lab.png")).convert("RGBA")
    core = Image.open(out_path("buildings", "lab_core.png")).convert("RGBA")
    base.alpha_composite(core, (32, 32))
    im = base.resize((58, 58), Image.LANCZOS)
    out = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    out.alpha_composite(im, (3, 3))
    out.save(out_path("icons", "lab.png"))


def generate():
    lab()
    lab_icon()
    flask("red_science", (0.85, 0.15, 0.12))
    flask("green_science", (0.2, 0.75, 0.25))
    flask("blue_science", (0.2, 0.45, 0.95))
    speed_module()
    lock()
    fast_belt()


if __name__ == "__main__":
    generate()
