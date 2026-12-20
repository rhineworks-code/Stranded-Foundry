"""Icons Phase 4: Anzugmodule."""
import math
from gen_lib import *


def save_icon(s, name):
    save_surface(s, out_path("icons", name + ".png"), grime=0.08, seed=hash(name) % 1000)


def module_base(c, col):
    metal_box(c, 6, 6, 52, 52, (0.32, 0.33, 0.36), r=8, bevel=3)
    c.arc(32, 32, 19, 0, 2 * math.pi)
    c.set_source_rgb(*darken(col, 0.55))
    c.fill()


def exo():
    s, c = surface(64, 64)
    module_base(c, (0.6, 0.65, 0.7))
    c.set_line_width(4)
    c.set_source_rgb(0.85, 0.87, 0.9)
    c.move_to(26, 16); c.line_to(30, 32); c.line_to(26, 48)
    c.move_to(38, 16); c.line_to(34, 32); c.line_to(40, 48)
    c.stroke()
    for (x, y) in ((30, 32), (34, 32)):
        c.arc(x, y, 3.5, 0, 2 * math.pi)
        c.set_source_rgb(0.95, 0.65, 0.15)
        c.fill()
    save_icon(s, "exoskeleton")


def shield():
    s, c = surface(64, 64)
    module_base(c, (0.3, 0.6, 1.0))
    pts = [(32 + 15 * math.cos(a * math.pi / 3 + math.pi / 6), 32 + 15 * math.sin(a * math.pi / 3 + math.pi / 6)) for a in range(6)]
    c.move_to(*pts[0])
    for p in pts[1:]:
        c.line_to(*p)
    c.close_path()
    c.set_source_rgba(0.35, 0.7, 1.0, 0.9)
    c.fill_preserve()
    c.set_source_rgb(0.8, 0.95, 1.0)
    c.set_line_width(2)
    c.stroke()
    save_icon(s, "shield_module")


def nightvision():
    s, c = surface(64, 64)
    module_base(c, (0.3, 0.9, 0.4))
    for x in (24, 40):
        c.arc(x, 32, 8, 0, 2 * math.pi)
        c.set_source_rgb(0.1, 0.1, 0.1)
        c.fill()
        c.arc(x, 32, 5.5, 0, 2 * math.pi)
        c.set_source_rgb(0.35, 1.0, 0.45)
        c.fill()
    c.rectangle(30, 30, 4, 4)
    c.set_source_rgb(0.1, 0.1, 0.1)
    c.fill()
    save_icon(s, "night_vision")


def reach():
    s, c = surface(64, 64)
    module_base(c, (0.95, 0.75, 0.3))
    c.set_source_rgb(0.95, 0.78, 0.3)
    c.set_line_width(4)
    c.move_to(18, 44); c.line_to(32, 30); c.line_to(44, 22)
    c.stroke()
    c.move_to(44, 22); c.line_to(48, 14)
    c.move_to(44, 22); c.line_to(52, 24)
    c.set_line_width(3)
    c.stroke()
    c.arc(32, 30, 4, 0, 2 * math.pi)
    c.set_source_rgb(0.2, 0.2, 0.2)
    c.fill()
    save_icon(s, "reach_module")


if __name__ == "__main__":
    exo(); shield(); nightvision(); reach()
