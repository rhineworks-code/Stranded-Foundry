"""Story-Grafiken: Spielfigur, Raumfähre AURORA (heil & Wrack), Asteroiden, Planet, neue Icons."""
import math
import random

import numpy as np
from PIL import Image, ImageFilter

from gen_lib import *

S = 64


# ------------------------------------------------------------------ Spielfigur
SUIT = (0.86, 0.87, 0.89)
ORANGE = (0.95, 0.50, 0.12)
PACK = (0.26, 0.27, 0.29)
FR = 96          # Bildgröße pro Frame
WALK = 8
MINE = 4


def ellipse(c, cx, cy, rx, ry, rot=0.0):
    c.save()
    c.translate(cx, cy)
    c.rotate(rot)
    c.scale(rx, ry)
    c.arc(0, 0, 1, 0, 2 * math.pi)
    c.restore()


def shaded_ellipse(c, cx, cy, rx, ry, col, rot=0.0, outline=1.4):
    ellipse(c, cx, cy, rx, ry, rot)
    g = cairo.RadialGradient(cx - rx * 0.35, cy - ry * 0.35, 0.5, cx, cy, max(rx, ry))
    g.add_color_stop_rgb(0, *lighten(col, 0.4))
    g.add_color_stop_rgb(0.6, *col)
    g.add_color_stop_rgb(1, *darken(col, 0.45))
    c.set_source(g)
    c.fill_preserve()
    c.set_line_width(outline)
    c.set_source_rgba(0.05, 0.05, 0.06, 0.95)
    c.stroke()


def character(c, ox, leg, arm, tool_ang=None):
    """Draufsicht, Blick nach rechts (+x). ox = Frame-Versatz"""
    cx, cy = ox + FR / 2, FR / 2
    # Beine (unter dem Körper)
    for sgn, ph in ((-1, leg), (1, -leg)):
        shaded_ellipse(c, cx + ph * 11, cy + sgn * 8, 9, 5.5, darken(SUIT, 0.25))
        shaded_ellipse(c, cx + ph * 11 + 6, cy + sgn * 8, 4, 4.5, (0.25, 0.25, 0.27))  # Stiefel
    # Rucksack hinten
    metal_box(c, cx - 22, cy - 13, 14, 26, PACK, r=4, bevel=1.5)
    c.rectangle(cx - 20, cy - 2, 10, 4)
    c.set_source_rgb(*ORANGE)
    c.fill()
    c.arc(cx - 18, cy - 8, 1.6, 0, 2 * math.pi)
    c.set_source_rgb(0.3, 1.0, 0.4)
    c.fill()
    # Arme
    if tool_ang is None:
        for sgn, ph in ((-1, arm), (1, -arm)):
            shaded_ellipse(c, cx + 2 + ph * 9, cy + sgn * 16, 8, 4.5, SUIT)
            shaded_ellipse(c, cx + 9 + ph * 11, cy + sgn * 16, 3.5, 3.5, ORANGE)
    else:
        # beide Hände vorne, Werkzeug schwingt
        hx, hy = cx + 18, cy
        for sgn in (-1, 1):
            c.move_to(cx, cy + sgn * 15)
            c.line_to(hx - 2, hy + sgn * 4)
            c.set_line_width(8)
            c.set_line_cap(1)
            c.set_source_rgb(0.05, 0.05, 0.06)
            c.stroke()
            c.move_to(cx, cy + sgn * 15)
            c.line_to(hx - 2, hy + sgn * 4)
            c.set_line_width(6)
            c.set_source_rgb(*SUIT)
            c.stroke()
        c.save()
        c.translate(hx, hy)
        c.rotate(tool_ang)
        metal_box(c, 0, -2, 26, 4, (0.45, 0.32, 0.18), r=1.5, bevel=1)
        # Spitzhacke
        c.move_to(24, -12)
        c.curve_to(30, -6, 30, 6, 24, 12)
        c.line_to(22, 10)
        c.curve_to(26, 4, 26, -4, 22, -10)
        c.close_path()
        c.set_source_rgb(0.6, 0.62, 0.66)
        c.fill_preserve()
        c.set_line_width(1)
        c.set_source_rgb(0.05, 0.05, 0.05)
        c.stroke()
        c.restore()
        for sgn in (-1, 1):
            shaded_ellipse(c, hx, hy + sgn * 4, 3.5, 3.5, ORANGE)
    # Oberkörper / Schultern
    shaded_ellipse(c, cx - 1, cy, 10, 17, SUIT)
    for sgn in (-1, 1):
        shaded_ellipse(c, cx, cy + sgn * 12, 5, 4, ORANGE, outline=1.0)
    # Helm
    shaded_ellipse(c, cx + 3, cy, 10.5, 10.5, (0.93, 0.93, 0.95))
    # Visier
    c.save()
    c.translate(cx + 3, cy)
    c.arc(0, 0, 9, -1.1, 1.1)
    c.arc_negative(1.5, 0, 5, 1.0, -1.0)
    c.close_path()
    g = cairo.LinearGradient(0, -9, 9, 9)
    g.add_color_stop_rgb(0, 0.95, 0.75, 0.3)
    g.add_color_stop_rgb(0.5, 0.25, 0.3, 0.45)
    g.add_color_stop_rgb(1, 0.08, 0.1, 0.18)
    c.set_source(g)
    c.fill()
    c.arc(5, -3, 1.8, 0, 2 * math.pi)
    c.set_source_rgba(1, 1, 1, 0.8)
    c.fill()
    c.restore()


def player_sheet():
    n = WALK + MINE
    s, c = surface(FR * n, FR)
    for f in range(WALK):
        ph = math.sin(f / WALK * 2 * math.pi)
        character(c, f * FR, ph, ph * 0.8)
    for f in range(MINE):
        ang = [-0.9, -0.3, 0.35, -0.2][f]
        character(c, (WALK + f) * FR, 0, 0, tool_ang=ang)
    save_surface(s, out_path("story", "player.png"), grime=0.08, seed=30)


# ------------------------------------------------------------------ Raumschiff
HULL = (0.80, 0.81, 0.83)
SW, SH = 6 * S, 4 * S


def ship_shapes(c):
    """Raumfähre AURORA von oben (Bug zeigt nach rechts), im Stil eines Space-Shuttle-Orbiters."""
    W_ = (0.93, 0.93, 0.92)
    BK = (0.08, 0.08, 0.09)
    y0 = SH / 2

    def poly(pts):
        c.move_to(*pts[0])
        for p in pts[1:]:
            c.line_to(*p)
        c.close_path()

    # Deltaflügel
    for sgn in (-1, 1):
        pts = [(300, y0 + sgn * 30), (226, y0 + sgn * 40), (128, y0 + sgn * 118), (104, y0 + sgn * 122),
               (92, y0 + sgn * 118), (78, y0 + sgn * 30)]
        poly(pts)
        g = cairo.LinearGradient(0, y0, 0, y0 + sgn * 122)
        g.add_color_stop_rgb(0, *darken(W_, 0.12))
        g.add_color_stop_rgb(1, *darken(W_, 0.02))
        c.set_source(g)
        c.fill_preserve()
        c.set_line_width(1.6)
        c.set_source_rgb(0.25, 0.25, 0.27)
        c.stroke()
        # schwarze Vorderkante
        c.move_to(300, y0 + sgn * 30)
        c.line_to(226, y0 + sgn * 40)
        c.line_to(128, y0 + sgn * 118)
        c.line_to(110, y0 + sgn * 121)
        c.set_line_width(5)
        c.set_source_rgb(*BK)
        c.stroke()
        # Höhenruder
        poly([(104, y0 + sgn * 34), (104, y0 + sgn * 114), (90, y0 + sgn * 114), (82, y0 + sgn * 34)])
        c.set_source_rgb(*darken(W_, 0.3))
        c.fill()
        c.move_to(97, y0 + sgn * 74)
        c.line_to(87, y0 + sgn * 74)
        c.set_source_rgba(0, 0, 0, 0.5)
        c.set_line_width(1)
        c.stroke()
        # Positionslicht
        c.arc(106, y0 + sgn * 121, 3, 0, 2 * math.pi)
        c.set_source_rgb(*((0.2, 1, 0.3) if sgn < 0 else (1, 0.2, 0.2)))
        c.fill()
    # Logo auf dem linken (oberen) Flügel
    try:
        logo = cairo.ImageSurface.create_from_png(out_path("tex3d", "aurora_logo.png"))
        c.save()
        c.translate(140, y0 - 80)
        sc = 46 / logo.get_width()
        c.scale(sc, sc)
        c.set_source_surface(logo, -logo.get_width() / 2, -logo.get_height() / 2)
        c.paint()
        c.restore()
    except Exception:
        pass
    # Schriftzug auf dem rechten Flügel
    c.save()
    c.select_font_face("DejaVu Sans", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD)
    c.set_font_size(15)
    c.translate(134, y0 + 70)
    c.set_source_rgb(*BK)
    c.move_to(-34, 6)
    c.show_text("AURORA")
    c.restore()
    # Haupttriebwerke (hinten)
    for (yy, r) in ((y0 - 15, 13), (y0 + 15, 13), (y0, 11)):
        poly([(34, yy - r), (12, yy - r - 4), (12, yy + r + 4), (34, yy + r)])
        g = cairo.LinearGradient(0, yy - r, 0, yy + r)
        g.add_color_stop_rgb(0, 0.2, 0.2, 0.21)
        g.add_color_stop_rgb(0.5, 0.48, 0.47, 0.46)
        g.add_color_stop_rgb(1, 0.15, 0.15, 0.16)
        c.set_source(g)
        c.fill()
    # Rumpf
    pts = [(30, y0 - 34), (290, y0 - 36), (330, y0 - 30), (356, y0 - 20), (372, y0 - 7), (376, y0),
           (372, y0 + 7), (356, y0 + 20), (330, y0 + 30), (290, y0 + 36), (30, y0 + 34)]
    poly(pts)
    g = cairo.LinearGradient(0, y0 - 36, 0, y0 + 36)
    g.add_color_stop_rgb(0, *darken(W_, 0.35))
    g.add_color_stop_rgb(0.25, *lighten(W_, 0.3))
    g.add_color_stop_rgb(0.5, *W_)
    g.add_color_stop_rgb(1, *darken(W_, 0.45))
    c.set_source(g)
    c.fill_preserve()
    c.set_line_width(1.8)
    c.set_source_rgb(0.2, 0.2, 0.22)
    c.stroke()
    # schwarze Nase
    c.save()
    poly(pts)
    c.clip()
    c.rectangle(352, 0, 40, SH)
    c.set_source_rgb(*BK)
    c.fill()
    c.restore()
    # Cockpitfenster
    for (x, y, w, h) in ((322, y0 - 17, 12, 9), (322, y0 - 5, 13, 10), (322, y0 + 8, 12, 9), (308, y0 - 24, 10, 6), (308, y0 + 18, 10, 6)):
        c.rectangle(x, y, w, h)
        c.set_source_rgb(0.05, 0.06, 0.08)
        c.fill()
    # Ladebuchttore
    c.set_line_width(1.2)
    c.set_source_rgba(0, 0, 0, 0.45)
    c.move_to(78, y0)
    c.line_to(290, y0)
    for yy in (y0 - 26, y0 + 26):
        c.move_to(78, yy)
        c.line_to(290, yy)
    for x in (78, 130, 182, 234, 290):
        c.move_to(x, y0 - 26)
        c.line_to(x, y0 + 26)
    c.stroke()
    # OMS-Gondeln
    for sgn in (-1, 1):
        ellipse(c, 62, y0 + sgn * 24, 34, 9)
        c.set_source_rgb(*darken(W_, 0.08))
        c.fill_preserve()
        c.set_source_rgba(0, 0, 0, 0.4)
        c.set_line_width(1)
        c.stroke()
        c.rectangle(22, y0 + sgn * 24 - 5, 8, 10)
        c.set_source_rgb(0.2, 0.2, 0.21)
        c.fill()
    # Seitenleitwerk (von oben: schmaler Grat)
    poly([(98, y0 - 3), (38, y0 - 4), (28, y0 - 3), (28, y0 + 3), (38, y0 + 4), (98, y0 + 3)])
    c.set_source_rgb(*lighten(W_, 0.2))
    c.fill()
    c.move_to(98, y0)
    c.line_to(60, y0)
    c.set_line_width(3)
    c.set_source_rgb(*BK)
    c.stroke()
    # Kennung
    c.select_font_face("DejaVu Sans", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD)
    c.set_font_size(9)
    c.set_source_rgba(0, 0, 0, 0.7)
    c.move_to(260, y0 - 29)
    c.show_text("AX-07")


def ship_intact():
    s, c = surface(SW, SH)
    ship_shapes(c)
    return save_surface(s, out_path("story", "ship.png"), grime=0.06, seed=31)


def ship_wreck():
    s, c = surface(SW, SH)
    rng = random.Random(9)
    ship_shapes(c)
    # abgebrochener unterer Flügel
    c.save()
    c.set_operator(cairo.OPERATOR_CLEAR)
    c.move_to(130, SH)
    c.line_to(150, 214)
    c.line_to(166, 222)
    c.line_to(176, 206)
    c.line_to(200, 216)
    c.line_to(210, SH)
    c.close_path()
    c.fill()
    c.restore()
    # Brandspuren
    for (x, y, r) in ((120, 110, 40), (250, 150, 34), (60, 140, 24), (210, 70, 26), (330, 150, 20)):
        g = cairo.RadialGradient(x, y, 2, x, y, r)
        g.add_color_stop_rgba(0, 0.02, 0.02, 0.02, 0.9)
        g.add_color_stop_rgba(0.5, 0.08, 0.06, 0.05, 0.6)
        g.add_color_stop_rgba(1, 0.1, 0.08, 0.06, 0)
        c.set_source(g)
        c.arc(x, y, r, 0, 2 * math.pi)
        c.fill()
    # Löcher mit freiliegenden Streben
    for (x, y, r) in ((118, 116, 18), (246, 148, 14), (205, 98, 10)):
        pts = rock_poly(rng, x, y, r, 9)
        c.move_to(*pts[0])
        for p in pts[1:]:
            c.line_to(*p)
        c.close_path()
        c.set_source_rgb(0.03, 0.03, 0.03)
        c.fill_preserve()
        c.set_line_width(2.5)
        c.set_source_rgba(1.0, 0.45, 0.1, 0.8)
        c.stroke()
        for k in range(3):
            c.move_to(x - r * 0.8, y - r * 0.6 + k * r * 0.6)
            c.line_to(x + r * 0.8, y - r * 0.5 + k * r * 0.6)
            c.set_line_width(2)
            c.set_source_rgb(0.4, 0.4, 0.42)
            c.stroke()
    # Kratzer
    for _ in range(25):
        x, y = rng.uniform(60, 340), rng.uniform(90, 166)
        c.move_to(x, y)
        c.line_to(x + rng.uniform(-30, 30), y + rng.uniform(-6, 6))
        c.set_line_width(rng.uniform(0.6, 1.4))
        c.set_source_rgba(0.15, 0.15, 0.15, 0.6)
        c.stroke()
    # Riss im Cockpit
    c.set_line_width(1.2)
    c.set_source_rgba(0.85, 0.9, 1.0, 0.8)
    x, y = 318, 128
    for _ in range(6):
        a = rng.uniform(0, 2 * math.pi)
        c.move_to(x, y)
        px, py = x, y
        for _ in range(3):
            px += math.cos(a) * rng.uniform(5, 12)
            py += math.sin(a) * rng.uniform(3, 7)
            a += rng.uniform(-0.6, 0.6)
            c.line_to(px, py)
        c.stroke()
    # verrußtes Triebwerk
    g = cairo.RadialGradient(24, SH / 2 + 15, 2, 24, SH / 2 + 15, 26)
    g.add_color_stop_rgba(0, 0.03, 0.03, 0.03, 0.8)
    g.add_color_stop_rgba(1, 0.05, 0.04, 0.03, 0)
    c.set_source(g)
    c.arc(24, SH / 2 + 15, 26, 0, 2 * math.pi)
    c.fill()
    save_surface(s, out_path("story", "ship_wreck.png"), grime=0.35, seed=32)


def scorch():
    n = 256
    nz = tile_noise(n, 2.0, 33)
    yy, xx = np.mgrid[0:n, 0:n]
    d = np.sqrt((xx - n / 2) ** 2 + (yy - n / 2) ** 2) / (n / 2)
    a = np.clip((1.0 - d + (nz - 0.5) * 0.6) * 1.6, 0, 1) * 0.85
    rgba = np.zeros((n, n, 4), np.float32)
    rgba[:, :, 0] = 0.08 + nz * 0.08
    rgba[:, :, 1] = 0.06 + nz * 0.05
    rgba[:, :, 2] = 0.04 + nz * 0.03
    rgba[:, :, 3] = a
    save_rgba(rgba, out_path("story", "scorch.png"))


def debris():
    s, c = surface(256, 64)
    rng = random.Random(4)
    for i in range(4):
        cx = i * 64 + 32
        pts = rock_poly(rng, cx, 32, 22, 5)
        c.move_to(*pts[0])
        for p in pts[1:]:
            c.line_to(*p)
        c.close_path()
        col = HULL if i % 2 == 0 else (0.42, 0.43, 0.46)
        g = cairo.LinearGradient(cx - 20, 10, cx + 20, 54)
        g.add_color_stop_rgb(0, *lighten(col, 0.2))
        g.add_color_stop_rgb(1, *darken(col, 0.55))
        c.set_source(g)
        c.fill_preserve()
        c.set_line_width(1.5)
        c.set_source_rgb(0.05, 0.05, 0.05)
        c.stroke()
        if i == 1:
            c.rectangle(cx - 14, 28, 28, 5)
            c.set_source_rgb(*ORANGE)
            c.fill()
    save_surface(s, out_path("story", "debris.png"), grime=0.4, seed=34)


# ------------------------------------------------------------------ Weltraum
def asteroid(seed, name):
    n = 128
    s, c = surface(n, n)
    rng = random.Random(seed)
    pts = rock_poly(rng, 64, 64, 56, 13)
    c.move_to(*pts[0])
    for p in pts[1:]:
        c.line_to(*p)
    c.close_path()
    g = cairo.RadialGradient(44, 40, 4, 64, 64, 64)
    g.add_color_stop_rgb(0, 0.62, 0.56, 0.5)
    g.add_color_stop_rgb(0.6, 0.38, 0.34, 0.31)
    g.add_color_stop_rgb(1, 0.12, 0.11, 0.1)
    c.set_source(g)
    c.fill()
    c.save()
    c.move_to(*pts[0])
    for p in pts[1:]:
        c.line_to(*p)
    c.close_path()
    c.clip()
    for _ in range(9):
        x, y, r = rng.uniform(25, 103), rng.uniform(25, 103), rng.uniform(4, 13)
        g = cairo.RadialGradient(x + r * 0.3, y + r * 0.3, 0.5, x, y, r)
        g.add_color_stop_rgba(0, 0.1, 0.09, 0.08, 0.8)
        g.add_color_stop_rgba(0.85, 0.2, 0.18, 0.16, 0.5)
        g.add_color_stop_rgba(1, 0.75, 0.7, 0.62, 0.5)
        c.set_source(g)
        c.arc(x, y, r, 0, 2 * math.pi)
        c.fill()
    c.restore()
    save_surface(s, out_path("story", name), grime=0.45, seed=seed)


def planet():
    n = 512
    def up(a, m=2048):
        im = Image.fromarray((a * 65535).astype(np.uint16).astype(np.int32), "I").convert("F")
        return np.asarray(im.resize((m, m), Image.BICUBIC), dtype=np.float32) / 65535.0
    tn = up(tile_noise(512, 2.6, 40))
    tn2 = up(tile_noise(1024, 1.4, 41))
    cln = up(tile_noise(512, 2.2, 42))
    yy, xx = np.mgrid[0:n, 0:n]
    x = (xx - n / 2 + 0.5) / (n / 2 - 8)
    y = (yy - n / 2 + 0.5) / (n / 2 - 8)
    r2 = x * x + y * y
    inside = r2 <= 1
    z = np.sqrt(np.clip(1 - r2, 0, 1))
    # Kugelkoordinaten -> Texturkoordinaten
    lon = (np.arctan2(x, z) / np.pi * 0.5 + 0.5) * 2047
    lat = (np.arcsin(np.clip(y, -1, 1)) / np.pi + 0.5) * 2047
    li, la = lon.astype(int) % 2048, lat.astype(int) % 2048
    h = 0.7 * tn[la, li] + 0.3 * tn2[la, li]
    land = h > 0.52
    col = np.zeros((n, n, 3), np.float32)
    ocean = np.array([0.08, 0.22, 0.30])
    shallow = np.array([0.12, 0.38, 0.42])
    low = np.array([0.38, 0.42, 0.20])
    high = np.array([0.55, 0.42, 0.28])
    t = np.clip((h - 0.52) / 0.3, 0, 1)[:, :, None]
    landc = low * (1 - t) + high * t
    oc = ocean + (shallow - ocean) * np.clip((h - 0.38) / 0.14, 0, 1)[:, :, None]
    col = np.where(land[:, :, None], landc, oc)
    # Wolken
    cl = cln[la, li]
    cloud = np.clip((cl - 0.55) * 3.5, 0, 0.85)[:, :, None]
    col = col * (1 - cloud) + np.array([0.92, 0.93, 0.95]) * cloud
    # Licht
    L = np.array([-0.55, -0.45, 0.7])
    L /= np.linalg.norm(L)
    lam = np.clip(x * L[0] + y * L[1] + z * L[2], 0, 1)
    shade = 0.08 + 0.92 * lam
    col *= shade[:, :, None]
    # Atmosphärenrand
    rim = np.clip(1 - z, 0, 1) ** 3
    col += np.array([0.35, 0.55, 0.8]) * rim[:, :, None] * (0.3 + 0.7 * lam[:, :, None])
    a = np.where(inside, 1.0, 0.0)
    # äußerer Schein
    rr = np.sqrt(r2)
    glow = np.clip(1 - (rr - 1) / 0.03, 0, 1) * (rr > 1)
    rgba = np.zeros((n, n, 4), np.float32)
    rgba[:, :, :3] = np.where(inside[:, :, None], col, np.array([0.4, 0.65, 1.0]))
    rgba[:, :, 3] = np.maximum(a, glow * 0.6)
    save_rgba(np.clip(rgba, 0, 1), out_path("story", "planet.png"))


# ------------------------------------------------------------------ Icons
def icon_surface():
    return surface(64, 64)


def save_icon(s, name):
    save_surface(s, out_path("icons", name + ".png"), grime=0.1, seed=abs(hash(name)) % 1000)


def icon_pipe():
    s, c = icon_surface()
    for y in (18, 38):
        cylinder(c, 6, y, 52, 12, (0.6, 0.62, 0.66), r=3)
        for x in (6, 50):
            metal_box(c, x, y - 2, 8, 16, (0.45, 0.47, 0.5), r=2, bevel=1)
    save_icon(s, "pipe")


def icon_engine():
    s, c = icon_surface()
    metal_box(c, 8, 16, 40, 34, (0.45, 0.46, 0.5), r=4)
    vents(c, 13, 22, 20, 22, 4, vertical=True)
    cylinder(c, 40, 26, 18, 14, (0.6, 0.62, 0.66), r=3)
    gear(c, 44, 18, 10, 9, (0.72, 0.6, 0.3), hole=0.3)
    save_icon(s, "engine_unit")


def pcb(name, col, chip_size=18, trace=(0.95, 0.8, 0.3)):
    s, c = icon_surface()
    metal_box(c, 6, 10, 52, 44, col, r=3, bevel=2)
    rng = random.Random(len(name))
    c.set_line_width(1.6)
    for _ in range(10):
        x, y = rng.uniform(10, 54), rng.uniform(14, 50)
        c.move_to(x, y)
        c.line_to(x + rng.choice([-8, 8]), y)
        c.line_to(x + rng.choice([-8, 8]), y + rng.choice([-8, 8]))
        c.set_source_rgba(*trace, 0.9)
        c.stroke()
    o = 32 - chip_size / 2
    metal_box(c, o, o, chip_size, chip_size, (0.1, 0.1, 0.11), r=2, bevel=1)
    for i in range(int(chip_size / 5)):
        for sx in (o - 2, o + chip_size):
            c.rectangle(sx, o + 2 + i * 5, 2, 2)
            c.set_source_rgb(0.85, 0.85, 0.85)
            c.fill()
    save_icon(s, name)


def icon_battery():
    s, c = icon_surface()
    cylinder(c, 18, 10, 28, 46, (0.75, 0.2, 0.15), vertical=True, r=6)
    metal_box(c, 26, 5, 12, 7, (0.7, 0.7, 0.72), r=2, bevel=1)
    c.rectangle(18, 40, 28, 16)
    c.set_source_rgba(0.2, 0.2, 0.22, 0.9)
    c.fill()
    c.set_source_rgb(1, 1, 1)
    c.set_line_width(2.5)
    c.move_to(32, 20)
    c.line_to(32, 32)
    c.move_to(26, 26)
    c.line_to(38, 26)
    c.stroke()
    save_icon(s, "battery")


def icon_hull():
    s, c = icon_surface()
    for i, y in enumerate((30, 20)):
        c.move_to(6, y + 14)
        c.curve_to(20, y - 2, 44, y - 2, 58, y + 14)
        c.line_to(58, y + 22)
        c.curve_to(44, y + 6, 20, y + 6, 6, y + 22)
        c.close_path()
        g = cairo.LinearGradient(0, y, 0, y + 22)
        g.add_color_stop_rgb(0, *lighten(HULL, 0.3))
        g.add_color_stop_rgb(1, *darken(HULL, 0.4))
        c.set_source(g)
        c.fill_preserve()
        c.set_line_width(1.2)
        c.set_source_rgb(0.05, 0.05, 0.05)
        c.stroke()
        if i == 1:
            c.rectangle(24, y + 4, 16, 4)
            c.set_source_rgb(*ORANGE)
            c.fill()
            for x in (14, 50):
                rivet(c, x, y + 13, 1.6)
    save_icon(s, "hull_plate")


def icon_heat_shield():
    s, c = icon_surface()
    for (x, y) in ((20, 22), (42, 22), (31, 41)):
        c.save()
        c.translate(x, y)
        for i in range(6):
            a = i * math.pi / 3 + math.pi / 6
            (c.move_to if i == 0 else c.line_to)(math.cos(a) * 13, math.sin(a) * 13)
        c.close_path()
        g = cairo.LinearGradient(-12, -12, 12, 12)
        g.add_color_stop_rgb(0, 0.3, 0.3, 0.32)
        g.add_color_stop_rgb(1, 0.08, 0.08, 0.09)
        c.set_source(g)
        c.fill_preserve()
        c.set_line_width(1.2)
        c.set_source_rgb(0.85, 0.5, 0.2)
        c.stroke()
        c.restore()
    save_icon(s, "heat_shield")


def icon_fuel():
    s, c = icon_surface()
    metal_box(c, 14, 12, 36, 46, (0.25, 0.55, 0.2), r=6)
    metal_box(c, 24, 5, 16, 9, (0.3, 0.3, 0.32), r=2, bevel=1)
    hazard(c, 14, 30, 36, 8, 4)
    c.arc(32, 48, 5, 0, 2 * math.pi)
    c.set_source_rgb(0.95, 0.85, 0.2)
    c.fill()
    save_icon(s, "rocket_fuel")


def icon_thruster():
    s, c = icon_surface()
    c.move_to(20, 10)
    c.line_to(44, 10)
    c.line_to(56, 56)
    c.line_to(8, 56)
    c.close_path()
    g = cairo.LinearGradient(8, 0, 56, 0)
    g.add_color_stop_rgb(0, 0.15, 0.15, 0.17)
    g.add_color_stop_rgb(0.35, 0.65, 0.66, 0.7)
    g.add_color_stop_rgb(1, 0.12, 0.12, 0.14)
    c.set_source(g)
    c.fill_preserve()
    c.set_line_width(1.5)
    c.set_source_rgb(0.05, 0.05, 0.05)
    c.stroke()
    for y in (22, 36):
        c.rectangle(10 + (y - 10) * 0.25, y, 44 - (y - 10) * 0.5, 4)
        c.set_source_rgb(*ORANGE)
        c.fill()
    ellipse(c, 32, 56, 24, 5)
    c.set_source_rgb(0.95, 0.55, 0.15)
    c.fill()
    save_icon(s, "thruster")


def icon_power_cell():
    s, c = icon_surface()
    metal_box(c, 12, 8, 40, 50, (0.35, 0.37, 0.42), r=5)
    inset_box(c, 19, 15, 26, 36, (0.05, 0.1, 0.2), r=3)
    g = cairo.LinearGradient(0, 15, 0, 51)
    g.add_color_stop_rgba(0, 0.4, 0.85, 1, 0.95)
    g.add_color_stop_rgba(1, 0.1, 0.4, 0.9, 0.95)
    c.rectangle(21, 24, 22, 25)
    c.set_source(g)
    c.fill()
    for y in (30, 37, 44):
        c.rectangle(21, y, 22, 1.5)
        c.set_source_rgba(0, 0, 0, 0.4)
        c.fill()
    save_icon(s, "power_cell")


def icon_nav():
    s, c = icon_surface()
    metal_box(c, 6, 12, 52, 42, (0.32, 0.34, 0.38), r=4)
    inset_box(c, 11, 17, 34, 26, (0.02, 0.08, 0.06), r=2)
    c.set_line_width(1.2)
    c.set_source_rgba(0.3, 1.0, 0.55, 0.9)
    c.arc(28, 30, 9, 0, 2 * math.pi)
    c.stroke()
    c.move_to(28, 30)
    c.line_to(35, 24)
    c.stroke()
    c.arc(22, 34, 1.5, 0, 2 * math.pi)
    c.fill()
    for i in range(3):
        c.arc(51, 21 + i * 9, 2.5, 0, 2 * math.pi)
        c.set_source_rgb(*[(1, 0.3, 0.2), (1, 0.8, 0.2), (0.3, 1, 0.4)][i])
        c.fill()
    vents(c, 12, 46, 32, 5, 1)
    save_icon(s, "nav_computer")


def icon_ship():
    im = Image.open(out_path("story", "ship.png")).convert("RGBA")
    im = im.resize((64, 43), Image.LANCZOS)
    out = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    out.alpha_composite(im, (0, 10))
    out.save(out_path("icons", "ship.png"))


def generate():
    player_sheet()
    ship_intact()
    ship_wreck()
    scorch()
    debris()
    for i in range(3):
        asteroid(50 + i, "asteroid_%d.png" % i)
    planet()
    icon_pipe()
    icon_engine()
    pcb("advanced_circuit", (0.62, 0.15, 0.12))
    pcb("processing_unit", (0.12, 0.25, 0.6), 26, (0.8, 0.85, 0.95))
    icon_battery()
    icon_hull()
    icon_heat_shield()
    icon_fuel()
    icon_thruster()
    icon_power_cell()
    icon_nav()
    icon_ship()


if __name__ == "__main__":
    generate()
