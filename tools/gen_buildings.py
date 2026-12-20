"""Gebäude-Sprites, Förderband-Animationen, Effekte."""
import math
import random

from gen_lib import *

S = 64  # Pixel pro Kachel

STEEL = (0.42, 0.43, 0.45)
DARK = (0.20, 0.20, 0.21)
RUST = (0.46, 0.32, 0.22)
BLUE = (0.33, 0.39, 0.46)
YELLOW = (0.88, 0.66, 0.12)
BRASS = (0.78, 0.62, 0.28)


def save(s, name, grime=0.28, seed=1, ao=0.0):
    return save_surface(s, out_path("buildings", name), grime=grime, seed=seed, ao=ao)


# ------------------------------------------------------------------ Kiste
def chest():
    s, c = surface(S, S)
    col = (0.40, 0.39, 0.38)
    metal_box(c, 5, 5, 54, 54, col, r=4)
    # Deckelfuge
    c.set_source_rgba(0, 0, 0, 0.6)
    c.set_line_width(1.5)
    c.move_to(8, 24)
    c.line_to(56, 24)
    c.stroke()
    c.set_source_rgba(1, 1, 1, 0.12)
    c.move_to(8, 25.5)
    c.line_to(56, 25.5)
    c.stroke()
    # Bänder
    for x in (14, 44):
        metal_box(c, x, 5, 7, 54, darken(col, 0.35), r=1, bevel=1, outline=1)
        rivet(c, x + 3.5, 11, 1.6)
        rivet(c, x + 3.5, 53, 1.6)
        rivet(c, x + 3.5, 32, 1.6)
    # Eckwinkel
    for (x, y) in ((5, 5), (47, 5), (5, 47), (47, 47)):
        metal_box(c, x, y, 12, 12, darken(col, 0.25), r=2, bevel=1, outline=1)
        rivet(c, x + 6, y + 6, 1.8)
    # Schloss
    metal_box(c, 27, 20, 10, 12, BRASS, r=2, bevel=1, outline=1)
    c.set_source_rgb(0.1, 0.08, 0.05)
    c.arc(32, 25, 1.6, 0, 2 * math.pi)
    c.fill()
    c.rectangle(31.3, 25, 1.4, 4)
    c.fill()
    save(s, "chest.png", 0.35, 2, ao=0.15)


# ------------------------------------------------------------------ Bohrer
def drill_rotor(name, size, blades, col):
    s, c = surface(size, size)
    cx = cy = size / 2
    R = size * 0.46
    for i in range(blades):
        a = i * 2 * math.pi / blades
        c.save()
        c.translate(cx, cy)
        c.rotate(a)
        c.move_to(0, -R * 0.14)
        c.curve_to(R * 0.4, -R * 0.35, R * 0.8, -R * 0.25, R, 0)
        c.curve_to(R * 0.75, R * 0.12, R * 0.35, R * 0.15, 0, R * 0.14)
        c.close_path()
        g = cairo.LinearGradient(0, -R * 0.3, 0, R * 0.2)
        g.add_color_stop_rgb(0, *lighten(col, 0.55))
        g.add_color_stop_rgb(0.5, *col)
        g.add_color_stop_rgb(1, *darken(col, 0.55))
        c.set_source(g)
        c.fill_preserve()
        c.set_line_width(1.3)
        c.set_source_rgba(0.04, 0.04, 0.04, 0.9)
        c.stroke()
        # Schneidkante
        c.move_to(R * 0.3, -R * 0.2)
        c.curve_to(R * 0.6, -R * 0.24, R * 0.85, -R * 0.15, R * 0.97, -R * 0.02)
        c.set_line_width(1.5)
        c.set_source_rgba(1, 1, 1, 0.35)
        c.stroke()
        c.restore()
    metal_disc(c, cx, cy, R * 0.3, darken(col, 0.15))
    gear(c, cx, cy, R * 0.22, 8, lighten(col, 0.1), hole=0.35)
    save(s, name, 0.15, 5)


def burner_drill():
    W = 2 * S
    s, c = surface(W, W)
    metal_box(c, 5, 5, W - 10, W - 10, RUST, r=8)
    # Füße
    for (x, y) in ((5, 5), (W - 27, 5), (5, W - 27), (W - 27, W - 27)):
        metal_box(c, x, y, 22, 22, darken(RUST, 0.3), r=3, bevel=2, outline=1.2)
        rivet(c, x + 11, y + 11, 2.6)
    # Feuerbox oben
    metal_box(c, 30, 10, 68, 30, (0.26, 0.24, 0.23), r=3)
    inset_box(c, 38, 17, 52, 14, (0.09, 0.07, 0.06), r=2)
    for i in range(6):
        c.set_source_rgba(0.3, 0.28, 0.27, 1)
        c.rectangle(41 + i * 8, 17, 2.5, 14)
        c.fill()
    # Schornstein
    metal_disc(c, 108, 50, 9, (0.24, 0.23, 0.22))
    c.arc(108, 50, 5, 0, 2 * math.pi)
    c.set_source_rgb(0.04, 0.04, 0.04)
    c.fill()
    # Rohr links
    cylinder(c, 12, 44, 10, 56, (0.38, 0.34, 0.30), vertical=True)
    for y in (52, 76, 92):
        c.rectangle(11, y, 12, 3)
        c.set_source_rgba(0.1, 0.1, 0.1, 0.8)
        c.fill()
    # Bohrschacht
    c.arc(64, 78, 38, 0, 2 * math.pi)
    c.set_source_rgba(0.05, 0.05, 0.05, 0.9)
    c.fill()
    recess_disc(c, 64, 78, 35, (0.13, 0.11, 0.10))
    c.arc(64, 78, 37, 0, 2 * math.pi)
    c.set_line_width(4)
    c.set_source_rgba(*lighten(RUST, 0.2), 1)
    c.stroke()
    for i in range(10):
        a = i * 2 * math.pi / 10
        rivet(c, 64 + math.cos(a) * 37, 78 + math.sin(a) * 37, 1.8)
    save(s, "burner_drill.png", 0.4, 3, ao=0.1)
    drill_rotor("burner_drill_rotor.png", 80, 3, (0.55, 0.55, 0.57))
    # Glühen der Feuerbox
    s, c = surface(W, W)
    g = cairo.RadialGradient(64, 24, 2, 64, 24, 34)
    g.add_color_stop_rgba(0, 1, 0.75, 0.3, 1)
    g.add_color_stop_rgba(0.4, 1, 0.45, 0.1, 0.6)
    g.add_color_stop_rgba(1, 1, 0.3, 0.0, 0)
    c.set_source(g)
    c.paint()
    save(s, "burner_drill_glow.png", 0)


def electric_drill():
    W = 3 * S
    s, c = surface(W, W)
    metal_box(c, 5, 5, W - 10, W - 10, BLUE, r=18, chamfer=True)
    inset_box(c, 22, 22, W - 44, W - 44, darken(BLUE, 0.35), r=6)
    # Eckpfeiler
    for (x, y) in ((8, 8), (W - 44, 8), (8, W - 44), (W - 44, W - 44)):
        metal_box(c, x, y, 36, 36, darken(BLUE, 0.15), r=10, chamfer=True)
        metal_disc(c, x + 18, y + 18, 8, STEEL)
        c.arc(x + 18, y + 18, 3, 0, 2 * math.pi)
        c.set_source_rgb(0.1, 0.1, 0.1)
        c.fill()
    # Motorgehäuse oben
    metal_box(c, 52, 12, 88, 34, (0.24, 0.27, 0.31), r=4)
    vents(c, 60, 18, 56, 22, 5, vertical=True)
    hazard(c, 120, 18, 14, 22, 4)
    # Kabel / Rohre
    cylinder(c, 14, 60, 10, 72, (0.25, 0.25, 0.27), vertical=True)
    cylinder(c, W - 24, 60, 10, 72, (0.25, 0.25, 0.27), vertical=True)
    cylinder(c, 60, W - 22, 72, 10, (0.55, 0.42, 0.18))
    # Bohrschacht
    c.arc(96, 104, 56, 0, 2 * math.pi)
    c.set_source_rgba(0.04, 0.04, 0.05, 0.95)
    c.fill()
    recess_disc(c, 96, 104, 52, (0.11, 0.12, 0.13))
    c.arc(96, 104, 55, 0, 2 * math.pi)
    c.set_line_width(6)
    c.set_source_rgb(*lighten(BLUE, 0.15))
    c.stroke()
    c.arc(96, 104, 58, 0, 2 * math.pi)
    c.set_line_width(1.5)
    c.set_source_rgba(0, 0, 0, 0.8)
    c.stroke()
    for i in range(14):
        a = i * 2 * math.pi / 14
        rivet(c, 96 + math.cos(a) * 55, 104 + math.sin(a) * 55, 2.0)
    save(s, "electric_drill.png", 0.3, 4, ao=0.1)
    drill_rotor("electric_drill_rotor.png", 128, 4, (0.62, 0.63, 0.66))


def spout():
    s, c = surface(S, S)
    # Rutsche zeigt nach rechts
    c.move_to(4, 14)
    c.line_to(52, 20)
    c.line_to(52, 44)
    c.line_to(4, 50)
    c.close_path()
    g = cairo.LinearGradient(0, 14, 0, 50)
    g.add_color_stop_rgb(0, *lighten(STEEL, 0.3))
    g.add_color_stop_rgb(0.5, *STEEL)
    g.add_color_stop_rgb(1, *darken(STEEL, 0.5))
    c.set_source(g)
    c.fill_preserve()
    c.set_line_width(1.5)
    c.set_source_rgba(0.04, 0.04, 0.04, 0.9)
    c.stroke()
    c.move_to(10, 22)
    c.line_to(50, 26)
    c.line_to(50, 38)
    c.line_to(10, 42)
    c.close_path()
    c.set_source_rgb(0.08, 0.08, 0.08)
    c.fill()
    for y in (18, 46):
        rivet(c, 10, y, 1.8)
    metal_box(c, 48, 17, 8, 30, darken(STEEL, 0.2), r=2, bevel=1, outline=1.2)
    save(s, "spout.png", 0.2, 6)


# ------------------------------------------------------------------ Ofen
def furnace():
    W = 2 * S
    s, c = surface(W, W)
    rng = random.Random(7)
    mortar = (0.22, 0.20, 0.18)
    chamfer_rect(c, 6, 6, W - 12, W - 12, 26)
    c.set_source_rgb(*mortar)
    c.fill()

    def stone(x, y, r, col):
        draw_rock(c, rng, x, y, r, col, speck=(0.4, 0.37, 0.33), shadow=False)

    rings = [(50, 18, 9.5), (33, 12, 9.0)]
    for R, n, sr in rings:
        for i in range(n):
            a = i * 2 * math.pi / n + rng.uniform(-0.05, 0.05)
            col = mix((0.52, 0.48, 0.42), (0.68, 0.63, 0.55), rng.random())
            stone(64 + math.cos(a) * R, 64 + math.sin(a) * R, sr + rng.uniform(-1, 2), col)
    for (x, y) in ((18, 18), (110, 18), (18, 110), (110, 110)):
        stone(x, y, 8, (0.5, 0.46, 0.4))
    # Innenraum
    recess_disc(c, 64, 62, 22, (0.10, 0.08, 0.07))
    for _ in range(14):
        c.arc(64 + rng.uniform(-12, 12), 64 + rng.uniform(-10, 12), rng.uniform(2, 4), 0, 2 * math.pi)
        c.set_source_rgba(0.25, 0.22, 0.2, 0.8)
        c.fill()
    # Öffnung vorne
    c.move_to(50, 122)
    c.line_to(50, 104)
    c.arc(64, 104, 14, math.pi, 0)
    c.line_to(78, 122)
    c.close_path()
    c.set_source_rgb(0.06, 0.05, 0.04)
    c.fill()
    save(s, "furnace.png", 0.3, 7, ao=0.2)
    # Feuer-Overlay
    s, c = surface(W, W)
    for (x, y, r, a) in ((64, 64, 30, 1.0), (64, 112, 22, 0.9)):
        g = cairo.RadialGradient(x, y, 1, x, y, r)
        g.add_color_stop_rgba(0, 1, 0.85, 0.45, a)
        g.add_color_stop_rgba(0.35, 1, 0.5, 0.12, a * 0.7)
        g.add_color_stop_rgba(1, 0.9, 0.2, 0.0, 0)
        c.set_source(g)
        c.arc(x, y, r, 0, 2 * math.pi)
        c.fill()
    rng = random.Random(3)
    for _ in range(12):
        x, y = 64 + rng.uniform(-12, 12), 64 + rng.uniform(-10, 12)
        c.arc(x, y, rng.uniform(1.5, 3), 0, 2 * math.pi)
        c.set_source_rgba(1, 0.9, 0.5, 0.9)
        c.fill()
    save(s, "furnace_fire.png", 0)


# ------------------------------------------------------------------ Montagemaschine
def assembler():
    W = 3 * S
    s, c = surface(W, W)
    col = (0.44, 0.46, 0.48)
    metal_box(c, 5, 5, W - 10, W - 10, col, r=10)
    inset_box(c, 24, 24, W - 48, W - 48, darken(col, 0.3), r=6)
    # Seitliche Rohre
    cylinder(c, 44, 10, 104, 12, (0.30, 0.31, 0.33))
    cylinder(c, 44, W - 22, 104, 12, (0.30, 0.31, 0.33))
    cylinder(c, 10, 44, 12, 104, (0.30, 0.31, 0.33), vertical=True)
    cylinder(c, W - 22, 44, 12, 104, (0.30, 0.31, 0.33), vertical=True)
    # Ecken
    for i, (x, y) in enumerate(((8, 8), (W - 46, 8), (8, W - 46), (W - 46, W - 46))):
        metal_box(c, x, y, 38, 38, darken(col, 0.1), r=4)
        if i in (0, 3):
            hazard(c, x + 6, y + 6, 26, 26, 5)
        else:
            vents(c, x + 7, y + 8, 24, 22, 4)
        rivets_rect(c, x, y, 38, 38, 4, r=1.8)
    # Kammer
    c.arc(96, 96, 62, 0, 2 * math.pi)
    c.set_source_rgba(0, 0, 0, 0.5)
    c.fill()
    c.arc(96, 96, 58, 0, 2 * math.pi)
    g = cairo.LinearGradient(40, 40, 150, 150)
    g.add_color_stop_rgb(0, 0.75, 0.76, 0.78)
    g.add_color_stop_rgb(1, 0.30, 0.31, 0.33)
    c.set_source(g)
    c.fill()
    recess_disc(c, 96, 96, 50, (0.12, 0.13, 0.14))
    for i in range(12):
        a = i * 2 * math.pi / 12
        rivet(c, 96 + math.cos(a) * 54, 96 + math.sin(a) * 54, 2.0)
    save(s, "assembler.png", 0.3, 8, ao=0.1)
    # Rotierender Mechanismus
    s, c = surface(128, 128)
    for a in (0, math.pi / 2):
        c.save()
        c.translate(64, 64)
        c.rotate(a)
        metal_box(c, -50, -7, 100, 14, (0.55, 0.56, 0.58), r=6, bevel=2)
        for x in (-44, 44):
            metal_disc(c, x, 0, 9, YELLOW)
            c.arc(x, 0, 3, 0, 2 * math.pi)
            c.set_source_rgb(0.1, 0.1, 0.1)
            c.fill()
        c.restore()
    gear(c, 64, 64, 22, 12, (0.62, 0.63, 0.66), hole=0.0)
    metal_disc(c, 64, 64, 11, DARK)
    save(s, "assembler_arm.png", 0.15, 9)


# ------------------------------------------------------------------ Generator
def generator():
    Wd, H = 2 * S, 3 * S
    s, c = surface(Wd, H)
    col = (0.32, 0.32, 0.34)
    metal_box(c, 4, 4, Wd - 8, H - 8, col, r=6)
    # Kessel
    cylinder(c, 12, 14, 58, 136, (0.50, 0.30, 0.20), vertical=True, r=26)
    for y in (40, 76, 112):
        c.rectangle(12, y, 58, 5)
        g = cairo.LinearGradient(12, 0, 70, 0)
        g.add_color_stop_rgb(0, 0.15, 0.15, 0.15)
        g.add_color_stop_rgb(0.35, 0.6, 0.6, 0.62)
        g.add_color_stop_rgb(1, 0.1, 0.1, 0.1)
        c.set_source(g)
        c.fill()
        for x in (18, 30, 41, 52, 64):
            rivet(c, x, y + 2.5, 1.5)
    # Feuerbox
    metal_box(c, 10, 152, 62, 30, (0.22, 0.22, 0.23), r=3)
    inset_box(c, 18, 158, 46, 16, (0.08, 0.06, 0.05), r=2)
    for i in range(5):
        c.rectangle(22 + i * 9, 158, 2.5, 16)
        c.set_source_rgb(0.28, 0.27, 0.26)
        c.fill()
    # Kolben & Leitung
    cylinder(c, 66, 74, 20, 12, STEEL)
    metal_box(c, 80, 58, 40, 40, (0.28, 0.29, 0.31), r=4)
    vents(c, 86, 64, 28, 28, 4)
    # Schwungrad-Gehäuse
    recess_disc(c, 98, 136, 26, (0.10, 0.10, 0.11))
    c.arc(98, 136, 27, 0, 2 * math.pi)
    c.set_line_width(3)
    c.set_source_rgb(0.5, 0.5, 0.52)
    c.stroke()
    # Schornstein
    metal_disc(c, 100, 28, 15, (0.25, 0.25, 0.26))
    c.arc(100, 28, 9, 0, 2 * math.pi)
    c.set_source_rgb(0.03, 0.03, 0.03)
    c.fill()
    c.arc(100, 28, 12, 0, 2 * math.pi)
    c.set_line_width(2)
    c.set_source_rgba(0.6, 0.6, 0.6, 0.6)
    c.stroke()
    rivets_rect(c, 4, 4, Wd - 8, H - 8, 7, r=2)
    save(s, "generator.png", 0.35, 10, ao=0.1)
    # Schwungrad
    s, c = surface(64, 64)
    c.arc(32, 32, 26, 0, 2 * math.pi)
    c.set_line_width(7)
    c.set_source_rgb(0.25, 0.25, 0.27)
    c.stroke()
    c.arc(32, 32, 26, 0, 2 * math.pi)
    c.set_line_width(2)
    c.set_source_rgba(0.7, 0.7, 0.72, 0.6)
    c.stroke()
    for i in range(6):
        a = i * math.pi / 3
        c.move_to(32, 32)
        c.line_to(32 + math.cos(a) * 24, 32 + math.sin(a) * 24)
        c.set_line_width(4)
        c.set_source_rgb(0.45, 0.45, 0.48)
        c.stroke()
    metal_disc(c, 32, 32, 7, YELLOW)
    rivet(c, 56, 32, 3, (0.85, 0.2, 0.15))
    save(s, "generator_wheel.png", 0.1, 11)
    # Glühen
    s, c = surface(Wd, H)
    g = cairo.RadialGradient(41, 166, 2, 41, 166, 34)
    g.add_color_stop_rgba(0, 1, 0.8, 0.35, 1)
    g.add_color_stop_rgba(0.4, 1, 0.45, 0.1, 0.6)
    g.add_color_stop_rgba(1, 1, 0.3, 0, 0)
    c.set_source(g)
    c.paint()
    save(s, "generator_glow.png", 0)


# ------------------------------------------------------------------ Solar
def solar():
    W = 3 * S
    s, c = surface(W, W)
    metal_box(c, 3, 3, W - 6, W - 6, (0.62, 0.64, 0.66), r=4, bevel=2)
    cell = (W - 16) / 3
    for i in range(3):
        for j in range(3):
            x, y = 8 + i * cell, 8 + j * cell
            w = cell - 4
            g = cairo.LinearGradient(x, y, x + w, y + w)
            g.add_color_stop_rgb(0, 0.16, 0.24, 0.46)
            g.add_color_stop_rgb(0.5, 0.07, 0.11, 0.26)
            g.add_color_stop_rgb(1, 0.10, 0.15, 0.32)
            c.rectangle(x, y, w, w)
            c.set_source(g)
            c.fill()
            c.set_line_width(0.8)
            c.set_source_rgba(0.45, 0.55, 0.75, 0.45)
            for k in range(1, 4):
                c.move_to(x + k * w / 4, y)
                c.line_to(x + k * w / 4, y + w)
                c.move_to(x, y + k * w / 4)
                c.line_to(x + w, y + k * w / 4)
            c.stroke()
            c.set_line_width(1.2)
            c.set_source_rgba(0.8, 0.82, 0.85, 0.5)
            c.move_to(x + w / 2, y)
            c.line_to(x + w / 2, y + w)
            c.stroke()
            c.rectangle(x, y, w, w)
            c.set_line_width(1.2)
            c.set_source_rgba(0, 0, 0, 0.8)
            c.stroke()
    # Spiegelung
    c.save()
    c.rectangle(8, 8, W - 16, W - 16)
    c.clip()
    for off, a in ((20, 0.10), (60, 0.06)):
        c.move_to(off, 0)
        c.line_to(off + 40, 0)
        c.line_to(off + 40 - W, W)
        c.line_to(off - W, W)
        c.close_path()
        c.set_source_rgba(1, 1, 1, a)
        c.fill()
    c.restore()
    save(s, "solar_panel.png", 0.1, 12)


# ------------------------------------------------------------------ Strommast
def pole():
    s, c = surface(S, 2 * S)
    wood = (0.42, 0.29, 0.17)
    metal_box(c, 20, 100, 24, 22, (0.5, 0.5, 0.48), r=2, bevel=2)
    cylinder(c, 27, 22, 10, 92, wood, vertical=True, r=3)
    c.set_line_width(0.8)
    rng = random.Random(4)
    for _ in range(10):
        y = rng.uniform(30, 105)
        c.move_to(29, y)
        c.line_to(35, y + rng.uniform(2, 6))
        c.set_source_rgba(0.15, 0.08, 0.03, 0.5)
        c.stroke()
    metal_box(c, 6, 16, 52, 9, darken(wood, 0.1), r=2, bevel=1.5)
    for x in (12, 52):
        c.arc(x, 15, 5, 0, 2 * math.pi)
        g = cairo.RadialGradient(x - 2, 13, 0.5, x, 15, 5)
        g.add_color_stop_rgb(0, 0.95, 0.97, 1.0)
        g.add_color_stop_rgb(1, 0.45, 0.6, 0.6)
        c.set_source(g)
        c.fill_preserve()
        c.set_line_width(1)
        c.set_source_rgba(0, 0, 0, 0.8)
        c.stroke()
    save(s, "pole.png", 0.2, 13)


# ------------------------------------------------------------------ Greifarm
def inserter():
    s, c = surface(S, S)
    metal_box(c, 9, 9, 46, 46, (0.30, 0.30, 0.32), r=8, chamfer=True)
    rivets_rect(c, 9, 9, 46, 46, 7, r=1.8)
    metal_disc(c, 32, 32, 14, YELLOW)
    c.arc(32, 32, 10, 0, 2 * math.pi)
    c.set_line_width(1.5)
    c.set_source_rgba(0, 0, 0, 0.5)
    c.stroke()
    save(s, "inserter_base.png", 0.25, 14)
    s, c = surface(64, 16)
    metal_box(c, 2, 3, 60, 10, YELLOW, r=5, bevel=1.5)
    for x in (8, 56):
        metal_disc(c, x, 8, 4.5, (0.35, 0.35, 0.37))
    save(s, "inserter_arm.png", 0.15, 15)
    s, c = surface(32, 32)
    for sgn in (-1, 1):
        c.move_to(8, 16 + sgn * 3)
        c.line_to(26, 16 + sgn * 9)
        c.line_to(28, 16 + sgn * 6)
        c.line_to(14, 16 + sgn * 1)
        c.close_path()
        c.set_source_rgb(0.5, 0.5, 0.53)
        c.fill_preserve()
        c.set_line_width(1)
        c.set_source_rgba(0, 0, 0, 0.9)
        c.stroke()
    metal_disc(c, 10, 16, 6, (0.35, 0.35, 0.37))
    save(s, "inserter_hand.png", 0.1, 16)


# ------------------------------------------------------------------ Förderband
BELT_FRAMES = 16


def belt_rail(c, y0, y1):
    g = cairo.LinearGradient(0, y0, 0, y1)
    g.add_color_stop_rgb(0, *lighten(YELLOW, 0.35))
    g.add_color_stop_rgb(0.4, *YELLOW)
    g.add_color_stop_rgb(1, *darken(YELLOW, 0.55))
    c.rectangle(0, y0, S, y1 - y0)
    c.set_source(g)
    c.fill()
    c.move_to(0, y0)
    c.line_to(S, y0)
    c.move_to(0, y1)
    c.line_to(S, y1)
    c.set_line_width(1.2)
    c.set_source_rgba(0.1, 0.07, 0.0, 0.9)
    c.stroke()
    for x in (8, 40):
        rivet(c, x, (y0 + y1) / 2, 1.6, (0.55, 0.45, 0.2))


def belt_surface_straight(c, off):
    g = cairo.LinearGradient(0, 12, 0, 52)
    g.add_color_stop_rgb(0, 0.08, 0.08, 0.09)
    g.add_color_stop_rgb(0.5, 0.20, 0.20, 0.21)
    g.add_color_stop_rgb(1, 0.07, 0.07, 0.08)
    c.rectangle(0, 12, S, 40)
    c.set_source(g)
    c.fill()
    for k in range(-1, 9):
        x = k * 8 + off
        c.move_to(x, 13)
        c.line_to(x, 51)
        c.set_line_width(2.2)
        c.set_source_rgba(0, 0, 0, 0.55)
        c.stroke()
        c.move_to(x + 2, 13)
        c.line_to(x + 2, 51)
        c.set_line_width(1)
        c.set_source_rgba(1, 1, 1, 0.09)
        c.stroke()
    # Richtungs-Chevrons
    for k in range(-1, 3):
        x = k * 32 + off
        c.move_to(x - 4, 22)
        c.line_to(x + 4, 32)
        c.line_to(x - 4, 42)
        c.set_line_width(2.5)
        c.set_source_rgba(0.55, 0.5, 0.35, 0.35)
        c.stroke()


def belt_straight():
    s, c = surface(S * BELT_FRAMES, S)
    for f in range(BELT_FRAMES):
        c.save()
        c.translate(f * S, 0)
        c.rectangle(0, 0, S, S)
        c.clip()
        belt_surface_straight(c, f * 32.0 / BELT_FRAMES)
        belt_rail(c, 2, 12)
        belt_rail(c, 52, 62)
        c.restore()
    save(s, "belt_straight.png", 0.15, 17)


def belt_curve():
    # Eingang unten (Süden), Ausgang rechts (Osten); Kurvenmittelpunkt (64,64)
    s, c = surface(S * BELT_FRAMES, S)
    step = (math.pi / 2) / 6.0
    for f in range(BELT_FRAMES):
        c.save()
        c.translate(f * S, 0)
        c.rectangle(0, 0, S, S)
        c.clip()
        cx, cy = 64, 64
        # Bandfläche
        g = cairo.RadialGradient(cx, cy, 12, cx, cy, 52)
        g.add_color_stop_rgb(0, 0.07, 0.07, 0.08)
        g.add_color_stop_rgb(0.5, 0.20, 0.20, 0.21)
        g.add_color_stop_rgb(1, 0.07, 0.07, 0.08)
        c.arc(cx, cy, 52, math.pi, 1.5 * math.pi)
        c.arc_negative(cx, cy, 12, 1.5 * math.pi, math.pi)
        c.close_path()
        c.set_source(g)
        c.fill()
        off = f / BELT_FRAMES * 4 * step
        for k in range(-1, 9):
            a = math.pi + k * step + off
            if a < math.pi - 0.3 or a > 1.5 * math.pi + 0.3:
                continue
            c.move_to(cx + math.cos(a) * 13, cy + math.sin(a) * 13)
            c.line_to(cx + math.cos(a) * 51, cy + math.sin(a) * 51)
            c.set_line_width(2.2)
            c.set_source_rgba(0, 0, 0, 0.55)
            c.stroke()
        for k in range(-1, 3):
            a = math.pi + k * step * 4 + off
            p = lambda rr, aa: (cx + math.cos(aa) * rr, cy + math.sin(aa) * rr)
            c.move_to(*p(42, a - 0.12))
            c.line_to(*p(32, a + 0.1))
            c.line_to(*p(22, a - 0.12))
            c.set_line_width(2.5)
            c.set_source_rgba(0.55, 0.5, 0.35, 0.35)
            c.stroke()
        # Schienen
        for r0, r1 in ((2, 12), (52, 62)):
            gg = cairo.RadialGradient(cx, cy, r0, cx, cy, r1)
            if r0 < 20:
                gg.add_color_stop_rgb(0, *darken(YELLOW, 0.55))
                gg.add_color_stop_rgb(0.6, *YELLOW)
                gg.add_color_stop_rgb(1, *lighten(YELLOW, 0.3))
            else:
                gg.add_color_stop_rgb(0, *lighten(YELLOW, 0.35))
                gg.add_color_stop_rgb(0.4, *YELLOW)
                gg.add_color_stop_rgb(1, *darken(YELLOW, 0.55))
            c.arc(cx, cy, r1, math.pi, 1.5 * math.pi)
            c.arc_negative(cx, cy, r0, 1.5 * math.pi, math.pi)
            c.close_path()
            c.set_source(gg)
            c.fill()
            for rr in (r0, r1):
                c.arc(cx, cy, rr, math.pi, 1.5 * math.pi)
                c.set_line_width(1.2)
                c.set_source_rgba(0.1, 0.07, 0, 0.9)
                c.stroke()
        for a in (math.pi + 0.3, math.pi + 1.0):
            rivet(c, cx + math.cos(a) * 57, cy + math.sin(a) * 57, 1.6, (0.55, 0.45, 0.2))
        c.restore()
    save(s, "belt_curve.png", 0.15, 18)


# ------------------------------------------------------------------ Effekte
def effects():
    s, c = surface(64, 64)
    g = cairo.RadialGradient(32, 32, 0, 32, 32, 32)
    g.add_color_stop_rgba(0, 1, 1, 1, 0.8)
    g.add_color_stop_rgba(0.5, 1, 1, 1, 0.35)
    g.add_color_stop_rgba(1, 1, 1, 1, 0)
    c.set_source(g)
    c.paint()
    save_surface(s, out_path("fx", "soft.png"))
    s, c = surface(128, 128)
    g = cairo.RadialGradient(64, 64, 0, 64, 64, 64)
    g.add_color_stop_rgba(0, 1, 1, 1, 1)
    g.add_color_stop_rgba(0.25, 1, 1, 1, 0.5)
    g.add_color_stop_rgba(1, 1, 1, 1, 0)
    c.set_source(g)
    c.paint()
    save_surface(s, out_path("fx", "glow.png"))


def generate():
    chest()
    burner_drill()
    electric_drill()
    spout()
    furnace()
    assembler()
    generator()
    solar()
    pole()
    inserter()
    belt_straight()
    belt_curve()
    effects()


if __name__ == "__main__":
    generate()
