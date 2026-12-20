"""Icons Phase 3: Munition, Schadens-Warnung."""
import math
from gen_lib import *


def warn_damage():
    s, c = surface(64, 64)
    c.arc(32, 32, 28, 0, 2 * math.pi)
    c.set_source_rgb(0.12, 0.12, 0.12)
    c.fill()
    c.arc(32, 32, 25, 0, 2 * math.pi)
    c.set_source_rgb(0.95, 0.55, 0.1)
    c.fill()
    # Schraubenschlüssel
    c.save()
    c.translate(32, 32)
    c.rotate(-math.pi / 4)
    c.set_source_rgb(0.12, 0.12, 0.12)
    c.rectangle(-4, -14, 8, 26)
    c.fill()
    c.arc(0, -15, 9, 0, 2 * math.pi)
    c.fill()
    c.set_source_rgb(0.95, 0.55, 0.1)
    c.rectangle(-3.5, -26, 7, 11)
    c.fill()
    c.arc(0, 15, 5, 0, 2 * math.pi)
    c.set_source_rgb(0.12, 0.12, 0.12)
    c.fill()
    c.restore()
    save_surface(s, out_path("fx", "warn_damage.png"))


def ammo():
    s, c = surface(64, 64)
    for i, x in enumerate((14, 26, 38)):
        y = 14 + (i % 2) * 4
        cylinder(c, x, y + 12, 12, 30, (0.82, 0.6, 0.22), vertical=True, r=2)
        c.move_to(x, y + 13)
        c.curve_to(x, y + 2, x + 12, y + 2, x + 12, y + 13)
        c.close_path()
        c.set_source_rgb(0.72, 0.42, 0.25)
        c.fill_preserve()
        c.set_source_rgba(0, 0, 0, 0.7)
        c.set_line_width(1.2)
        c.stroke()
        c.rectangle(x, y + 38, 12, 4)
        c.set_source_rgb(0.55, 0.4, 0.15)
        c.fill()
    save_surface(s, out_path("icons", "ammo.png"), grime=0.08, seed=5)


if __name__ == "__main__":
    warn_damage()
    ammo()
