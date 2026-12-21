"""Icons Phase 5: Sonar-Roboter."""
import math
from gen_lib import *


def save_icon(s, name):
    save_surface(s, out_path("icons", name + ".png"), grime=0.06, seed=hash(name) % 1000)


def bot(name, body, accent):
    s, c = surface(64, 64)
    # Sonar-Wellen
    for i, rr in enumerate((27, 21)):
        c.set_line_width(2.2)
        c.set_source_rgba(0.35, 0.85, 1.0, 0.55 - i * 0.15)
        c.arc(32, 46, rr, math.pi * 1.15, math.pi * 1.85)
        c.stroke()
    # Rotorarme + Düsen
    for sx in (-1, 1):
        c.set_source_rgb(0.25, 0.26, 0.28)
        c.set_line_width(3)
        c.move_to(32, 34); c.line_to(32 + sx * 20, 30); c.stroke()
        c.save(); c.translate(32 + sx * 20, 30); c.scale(1, 0.38)
        c.arc(0, 0, 8, 0, 2 * math.pi); c.restore()
        c.set_source_rgb(0.18, 0.18, 0.2); c.fill()
        c.save(); c.translate(32 + sx * 20, 31.5); c.scale(1, 0.3)
        c.arc(0, 0, 5, 0, 2 * math.pi); c.restore()
        c.set_source_rgba(0.45, 0.85, 1.0, 0.9); c.fill()
    # Körper
    g = cairo.RadialGradient(27, 27, 2, 32, 33, 14)
    g.add_color_stop_rgb(0, *lighten(body, 0.45))
    g.add_color_stop_rgb(1, *darken(body, 0.55))
    c.arc(32, 33, 12.5, 0, 2 * math.pi)
    c.set_source(g); c.fill()
    c.set_line_width(3.2)
    c.set_source_rgb(*accent)
    c.arc(32, 33, 12.6, math.pi * 0.05, math.pi * 0.95); c.stroke()
    # Antenne + Lampe
    c.set_line_width(1.5); c.set_source_rgb(0.25, 0.25, 0.25)
    c.move_to(32, 21); c.line_to(32, 13); c.stroke()
    c.arc(32, 12, 2.4, 0, 2 * math.pi); c.set_source_rgb(1.0, 0.3, 0.2); c.fill()
    # Sonar-Schüssel
    c.move_to(25, 45); c.line_to(39, 45); c.line_to(35, 49); c.line_to(29, 49); c.close_path()
    c.set_source_rgb(0.62, 0.64, 0.68); c.fill()
    save_icon(s, name)


bot("survey_bot", (0.86, 0.87, 0.89), (1.0, 0.62, 0.15))
bot("survey_bot_mk2", (0.3, 0.35, 0.42), (0.2, 0.75, 1.0))
