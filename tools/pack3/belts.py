"""Förderband-Sprites im Stil des 2100-Packs: dunkle Lauffläche, Warnstreifen-Schienen, leuchtende Chevrons."""
import math, sys, os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
from gen_lib import *

S = 128
F = 16


def stripes(c, path_fn, col_a, col_b, width=10):
    """Fläche (path_fn) mit diagonalen Streifen füllen"""
    c.save()
    path_fn()
    c.clip()
    c.set_source_rgb(*col_b)
    c.paint()
    c.set_source_rgb(*col_a)
    for k in range(-20, 40):
        x = k * width * 2
        c.move_to(x, 0); c.line_to(x + width, 0); c.line_to(x + width - S, S); c.line_to(x - S, S); c.close_path()
        c.fill()
    c.restore()


def frame_edges(c, path_fn):
    path_fn()
    c.set_line_width(2.0)
    c.set_source_rgba(0.05, 0.05, 0.06, 1)
    c.stroke()


def tread_lines_straight(c, off, y0, y1):
    g = cairo.LinearGradient(0, y0, 0, y1)
    g.add_color_stop_rgb(0, 0.09, 0.09, 0.1)
    g.add_color_stop_rgb(0.5, 0.2, 0.2, 0.22)
    g.add_color_stop_rgb(1, 0.09, 0.09, 0.1)
    c.rectangle(0, y0, S, y1 - y0)
    c.set_source(g)
    c.fill()
    for k in range(-2, 18):
        x = k * 8 + off
        # gewellte Profilrillen
        c.move_to(x, y0)
        for yy in range(int(y0), int(y1) + 1, 4):
            c.line_to(x + math.sin(yy * 0.35) * 1.5, yy)
        c.set_line_width(2.4)
        c.set_source_rgba(0, 0, 0, 0.5)
        c.stroke()


def chevron(c, x, y, h, w, col):
    c.move_to(x - w, y - h)
    c.line_to(x + w, y)
    c.line_to(x - w, y + h)
    c.set_line_width(6)
    c.set_line_cap(cairo.LINE_CAP_ROUND)
    c.set_line_join(cairo.LINE_JOIN_ROUND)
    c.set_source_rgba(0, 0, 0, 0.6)
    c.stroke_preserve()
    c.set_line_width(4)
    c.set_source_rgb(*col)
    c.stroke()


def straight(name, rail_a, chev):
    s, c = surface(S * F, S)
    for f in range(F):
        c.save(); c.translate(f * S, 0); c.rectangle(0, 0, S, S); c.clip()
        off = f * 64.0 / F
        tread_lines_straight(c, off, 22, 106)
        for k in range(-1, 3):
            chevron(c, k * 64 + off + 16, 64, 22, 9, chev)
        for (y0, y1) in ((2, 22), (106, 126)):
            fn = lambda y0=y0, y1=y1: c.rectangle(0, y0, S, y1 - y0)
            stripes(c, fn, rail_a, (0.07, 0.07, 0.08), 9)
            frame_edges(c, fn)
        c.restore()
    save_surface(s, out_path("buildings", name + "_straight.png"), grime=0.12, seed=31)


def curve(name, rail_a, chev):
    s, c = surface(S * F, S)
    cx, cy = S, S
    step = (math.pi / 2) / 8.0
    for f in range(F):
        c.save(); c.translate(f * S, 0); c.rectangle(0, 0, S, S); c.clip()
        g = cairo.RadialGradient(cx, cy, 24, cx, cy, 104)
        g.add_color_stop_rgb(0, 0.09, 0.09, 0.1)
        g.add_color_stop_rgb(0.5, 0.2, 0.2, 0.22)
        g.add_color_stop_rgb(1, 0.09, 0.09, 0.1)
        c.arc(cx, cy, 104, math.pi, 1.5 * math.pi)
        c.arc_negative(cx, cy, 24, 1.5 * math.pi, math.pi)
        c.close_path(); c.set_source(g); c.fill()
        off = f / F * 4 * step
        for k in range(-1, 12):
            a = math.pi + k * step * 0.5 + off * 0.5
            c.move_to(cx + math.cos(a) * 25, cy + math.sin(a) * 25)
            c.line_to(cx + math.cos(a) * 103, cy + math.sin(a) * 103)
            c.set_line_width(2.4); c.set_source_rgba(0, 0, 0, 0.5); c.stroke()
        for k in range(-1, 3):
            a = math.pi + k * step * 4 + off
            p = lambda rr, aa: (cx + math.cos(aa) * rr, cy + math.sin(aa) * rr)
            c.move_to(*p(86, a - 0.16)); c.line_to(*p(64, a + 0.1)); c.line_to(*p(42, a - 0.16))
            c.set_line_width(6); c.set_line_cap(cairo.LINE_CAP_ROUND); c.set_line_join(cairo.LINE_JOIN_ROUND)
            c.set_source_rgba(0, 0, 0, 0.6); c.stroke_preserve()
            c.set_line_width(4); c.set_source_rgb(*chev); c.stroke()
        for r0, r1 in ((4, 24), (104, 124)):
            def fn(r0=r0, r1=r1):
                c.arc(cx, cy, r1, math.pi, 1.5 * math.pi)
                c.arc_negative(cx, cy, r0, 1.5 * math.pi, math.pi)
                c.close_path()
            stripes(c, fn, rail_a, (0.07, 0.07, 0.08), 9)
            frame_edges(c, fn)
        c.restore()
    save_surface(s, out_path("buildings", name + "_curve.png"), grime=0.12, seed=32)


straight("belt", (0.78, 0.56, 0.1), (1.0, 0.85, 0.25))
curve("belt", (0.78, 0.56, 0.1), (1.0, 0.85, 0.25))
straight("fast_belt", (0.7, 0.14, 0.1), (1.0, 0.32, 0.25))
curve("fast_belt", (0.7, 0.14, 0.1), (1.0, 0.32, 0.25))
