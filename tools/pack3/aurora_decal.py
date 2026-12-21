"""Schriftzug der neuen AURORA: goldener Schwung + AURORA + Kennung."""
import math, sys, os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
from gen_lib import *

W, H = 1024, 256
s, c = surface(W, H)
gold = cairo.LinearGradient(0, 40, 0, 200)
gold.add_color_stop_rgb(0, 0.95, 0.82, 0.55)
gold.add_color_stop_rgb(0.5, 0.78, 0.58, 0.3)
gold.add_color_stop_rgb(1, 0.55, 0.38, 0.18)
# Schwung (zwei Wellen)
for k, (dy, lw) in enumerate([(0, 10), (16, 6)]):
    c.move_to(30, 70 + dy)
    c.curve_to(110, 20 + dy, 170, 120 + dy, 250, 60 + dy)
    c.curve_to(285, 38 + dy, 320, 50 + dy, 345, 62 + dy)
    c.set_line_width(lw)
    c.set_line_cap(cairo.LINE_CAP_ROUND)
    c.set_source(gold)
    c.stroke()
c.select_font_face("DejaVu Sans", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD)
c.set_font_size(150)
c.move_to(250, 200)
c.text_path("AURORA")
c.set_source(gold)
c.fill_preserve()
c.set_line_width(2)
c.set_source_rgba(0.35, 0.24, 0.1, 0.8)
c.stroke()
c.set_font_size(30)
c.move_to(560, 245)
c.set_source_rgb(0.55, 0.4, 0.2)
c.show_text("AURORA \u2022 ORBITER-01")
s.write_to_png(out_path("tex3d", "aurora_side.png"))
