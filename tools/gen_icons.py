"""Icons für alle Gegenstände (64x64)."""
import math
import random

from PIL import Image

from gen_lib import *
from gen_terrain import ore_cluster

I = 64


def save_icon(s, name):
    save_surface(s, out_path("icons", name + ".png"), grime=0.1, seed=hash(name) % 1000)


def ore_icon(name, kind):
    s, c = surface(I, I)
    from gen_terrain import ORE_STYLE
    st = ORE_STYLE[kind]
    rng = random.Random(kind * 3)
    for (x, y, r) in ((22, 26, 13), (42, 24, 12), (32, 40, 15), (16, 44, 10), (48, 44, 11)):
        col = mix(st["col"], st["alt"], rng.random() * 0.6)
        draw_rock(c, rng, x, y, r, col, gloss=st["gloss"], speck=st["speck"])
    save_icon(s, name)


def plates(name, col, n=3):
    s, c = surface(I, I)
    for i in range(n):
        y = 34 - i * 8
        x = 10 + i * 2
        c.move_to(x, y + 8)
        c.line_to(x + 14, y)
        c.line_to(x + 44, y)
        c.line_to(x + 30, y + 8)
        c.close_path()
        c.set_source_rgb(*lighten(col, 0.25))
        c.fill_preserve()
        c.set_line_width(1)
        c.set_source_rgba(0, 0, 0, 0.8)
        c.stroke()
        c.move_to(x, y + 8)
        c.line_to(x + 30, y + 8)
        c.line_to(x + 30, y + 14)
        c.line_to(x, y + 14)
        c.close_path()
        c.set_source_rgb(*darken(col, 0.25))
        c.fill_preserve()
        c.set_source_rgba(0, 0, 0, 0.8)
        c.stroke()
        c.move_to(x + 30, y + 8)
        c.line_to(x + 44, y)
        c.line_to(x + 44, y + 6)
        c.line_to(x + 30, y + 14)
        c.close_path()
        c.set_source_rgb(*darken(col, 0.45))
        c.fill_preserve()
        c.set_source_rgba(0, 0, 0, 0.8)
        c.stroke()
        c.move_to(x + 18, y + 2)
        c.line_to(x + 36, y + 2)
        c.set_line_width(1.5)
        c.set_source_rgba(1, 1, 1, 0.35)
        c.stroke()
    save_icon(s, name)


def bricks():
    s, c = surface(I, I)
    col = (0.62, 0.32, 0.22)
    for (x, y) in ((8, 34), (30, 34), (19, 18)):
        metal_box(c, x, y, 26, 14, mix(col, (0.7, 0.4, 0.3), random.random()), r=2, bevel=2)
    save_icon(s, "stone_brick")


def gear_icon():
    s, c = surface(I, I)
    gear(c, 32, 32, 27, 10, (0.62, 0.64, 0.67), hole=0.25)
    save_icon(s, "iron_gear")


def cable_icon():
    s, c = surface(I, I)
    for i in range(6):
        c.arc(32, 32, 10 + i * 3.2, 0, 2 * math.pi)
        c.set_line_width(3.2)
        c.set_source_rgb(0.25, 0.12, 0.05)
        c.stroke()
        c.arc(32, 32, 10 + i * 3.2, 0, 2 * math.pi)
        c.set_line_width(2.2)
        c.set_source_rgb(*mix((0.85, 0.48, 0.25), (1.0, 0.7, 0.45), i / 6))
        c.stroke()
    c.move_to(32 + 26, 32)
    c.curve_to(62, 40, 58, 56, 50, 60)
    c.set_line_width(2.4)
    c.set_source_rgb(0.95, 0.6, 0.35)
    c.stroke()
    save_icon(s, "copper_cable")


def circuit_icon():
    s, c = surface(I, I)
    metal_box(c, 6, 10, 52, 44, (0.12, 0.45, 0.18), r=3, bevel=2)
    rng = random.Random(5)
    c.set_line_width(1.6)
    for _ in range(9):
        x, y = rng.uniform(10, 54), rng.uniform(14, 50)
        c.move_to(x, y)
        c.line_to(x + rng.choice([-8, 8]), y)
        c.line_to(x + rng.choice([-8, 8]), y + rng.choice([-8, 8]))
        c.set_source_rgba(0.95, 0.8, 0.3, 0.9)
        c.stroke()
        c.arc(x, y, 1.8, 0, 2 * math.pi)
        c.fill()
    metal_box(c, 22, 22, 20, 20, (0.1, 0.1, 0.11), r=2, bevel=1)
    for i in range(4):
        for sx in (20, 42):
            c.rectangle(sx, 24 + i * 5, 2, 2)
            c.set_source_rgb(0.8, 0.8, 0.8)
            c.fill()
    save_icon(s, "circuit")


def wood_icon():
    s, c = surface(I, I)
    for (y, x0) in ((38, 6), (24, 12)):
        cylinder(c, x0, y, 44, 14, (0.45, 0.30, 0.16), r=6)
        c.save()
        c.translate(x0 + 44, y + 7)
        c.scale(5, 7)
        c.arc(0, 0, 1, 0, 2 * math.pi)
        c.restore()
        c.set_source_rgb(0.75, 0.6, 0.38)
        c.fill_preserve()
        c.set_source_rgba(0.2, 0.1, 0, 0.8)
        c.set_line_width(1)
        c.stroke()
    save_icon(s, "wood")


def from_building(name, files, scale_to=58):
    """Gebäude-Icon aus den Sprites zusammensetzen"""
    base = Image.open(out_path("buildings", files[0])).convert("RGBA")
    for extra, pos in files[1:]:
        im = Image.open(out_path("buildings", extra)).convert("RGBA")
        if pos == "center":
            p = ((base.width - im.width) // 2, (base.height - im.height) // 2)
        else:
            p = pos
        base.alpha_composite(im, p)
    f = scale_to / max(base.width, base.height)
    im = base.resize((max(1, int(base.width * f)), max(1, int(base.height * f))), Image.LANCZOS)
    out = Image.new("RGBA", (I, I), (0, 0, 0, 0))
    out.alpha_composite(im, ((I - im.width) // 2, (I - im.height) // 2))
    out.save(out_path("icons", name + ".png"))


def building_icons():
    from_building("chest", ["chest.png"], 52)
    from_building("burner_drill", ["burner_drill.png", ("burner_drill_rotor.png", (24, 38))])
    from_building("electric_drill", ["electric_drill.png", ("electric_drill_rotor.png", (32, 40))])
    from_building("furnace", ["furnace.png"])
    from_building("assembler", ["assembler.png", ("assembler_arm.png", "center")])
    from_building("generator", ["generator.png", ("generator_wheel.png", (66, 104))])
    from_building("solar_panel", ["solar_panel.png"])
    from_building("pole", ["pole.png"], 60)
    # Greifarm
    base = Image.open(out_path("buildings", "inserter_base.png")).convert("RGBA")
    arm = Image.open(out_path("buildings", "inserter_arm.png")).convert("RGBA").rotate(45, expand=True)
    base.alpha_composite(arm, (14, 2))
    base.save(out_path("icons", "inserter.png"))
    burner_inserter_icon()
    # Band: diagonal ausgeschnitten
    belt = Image.open(out_path("buildings", "belt_straight.png")).convert("RGBA").crop((0, 0, 64, 64))
    belt = belt.rotate(35, expand=True, resample=Image.BICUBIC)
    f = 64 / belt.width
    belt = belt.resize((64, int(belt.height * f)), Image.LANCZOS)
    out = Image.new("RGBA", (I, I), (0, 0, 0, 0))
    out.alpha_composite(belt, (0, (I - belt.height) // 2))
    out.save(out_path("icons", "belt.png"))


def burner_inserter_icon():
    """Kohle-Greifarm: Greifarm-Icon in Eisen/Rost-Tönen mit Glut"""
    import numpy as np
    im = np.asarray(Image.open(out_path("icons", "inserter.png")).convert("RGBA")).astype(np.float32) / 255
    r, g, b, a = im[..., 0], im[..., 1], im[..., 2], im[..., 3]
    yellow = (r > 0.45) & (g > 0.3) & (b < 0.45) & (r - b > 0.25)
    lum = 0.3 * r + 0.55 * g + 0.15 * b
    for k, f in enumerate((0.78, 0.64, 0.54)):
        im[..., k] = np.where(yellow, lum * f, im[..., k])
    out = Image.fromarray((np.clip(im, 0, 1) * 255).astype(np.uint8), "RGBA")
    from PIL import ImageDraw
    d = ImageDraw.Draw(out)
    d.ellipse((6, 44, 20, 58), fill=(40, 36, 34, 255))
    d.ellipse((9, 47, 17, 55), fill=(255, 130, 40, 255))
    out.save(out_path("icons", "burner_inserter.png"))


def generate():
    ore_icon("iron_ore", 1)
    ore_icon("copper_ore", 2)
    ore_icon("coal", 3)
    ore_icon("stone", 4)
    plates("iron_plate", (0.70, 0.73, 0.77))
    plates("copper_plate", (0.85, 0.48, 0.28))
    plates("steel_plate", (0.50, 0.55, 0.62), 4)
    bricks()
    gear_icon()
    cable_icon()
    circuit_icon()
    wood_icon()
    building_icons()


if __name__ == "__main__":
    generate()
