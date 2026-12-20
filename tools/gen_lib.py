"""Hilfsfunktionen für den Grafik-Generator (cairo + numpy)."""
import math
import os
import random

import cairocffi as cairo
import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")


def out_path(*parts):
    p = os.path.join(ROOT, *parts)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    return p


# ------------------------------------------------------------------ Farben
def rgb(c, a=1.0):
    return (c[0], c[1], c[2], a)


def lighten(c, f):
    return tuple(min(1.0, x + (1.0 - x) * f) for x in c[:3])


def darken(c, f):
    return tuple(x * (1.0 - f) for x in c[:3])


def mix(a, b, t):
    return tuple(a[i] * (1 - t) + b[i] * t for i in range(3))


# ------------------------------------------------------------------ Flächen
def surface(w, h):
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, int(w), int(h))
    ctx = cairo.Context(s)
    ctx.set_antialias(cairo.ANTIALIAS_BEST)
    return s, ctx


def surf_to_rgba(s):
    """cairo ARGB32 (premultipliziert, BGRA) -> float RGBA (nicht premultipliziert)"""
    s.flush()
    w, h = s.get_width(), s.get_height()
    buf = np.frombuffer(s.get_data(), dtype=np.uint8).reshape(h, s.get_stride() // 4, 4)[:, :w, :]
    a = buf[:, :, 3:4].astype(np.float32) / 255.0
    bgr = buf[:, :, :3].astype(np.float32) / 255.0
    with np.errstate(divide="ignore", invalid="ignore"):
        col = np.where(a > 0, bgr / np.maximum(a, 1e-6), 0)
    rgba = np.concatenate([col[:, :, ::-1], a], axis=2)
    return np.clip(rgba, 0, 1)


def save_rgba(arr, path):
    img = Image.fromarray((np.clip(arr, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")
    img.save(path)


def save_surface(s, path, grime=0.0, seed=1, ao=0.0):
    arr = surf_to_rgba(s)
    if grime > 0:
        arr = apply_grime(arr, grime, seed)
    if ao > 0:
        arr = apply_edge_ao(arr, ao)
    save_rgba(arr, path)
    return arr


# ------------------------------------------------------------------ Rauschen
def tile_noise(n, beta=2.0, seed=0, lowcut=1.0):
    """Kachelbares 1/f^beta Rauschen, normiert 0..1"""
    rng = np.random.default_rng(seed)
    w = rng.standard_normal((n, n))
    F = np.fft.fft2(w)
    fx = np.fft.fftfreq(n) * n
    r = np.sqrt(fx[:, None] ** 2 + fx[None, :] ** 2)
    r[0, 0] = 1
    amp = 1.0 / np.power(np.maximum(r, lowcut), beta / 2.0)
    amp[0, 0] = 0
    out = np.real(np.fft.ifft2(F * amp))
    out -= out.min()
    out /= max(out.max(), 1e-9)
    return out


def band_noise(n, freq, width, seed=0):
    """Kachelbares Rauschen mit Frequenzband um 'freq' (Perioden pro Bild)"""
    rng = np.random.default_rng(seed)
    w = rng.standard_normal((n, n))
    F = np.fft.fft2(w)
    fx = np.fft.fftfreq(n) * n
    r = np.sqrt(fx[:, None] ** 2 + fx[None, :] ** 2)
    amp = np.exp(-((r - freq) / width) ** 2)
    out = np.real(np.fft.ifft2(F * amp))
    out -= out.min()
    out /= max(out.max(), 1e-9)
    return out


def apply_grime(arr, strength, seed):
    h, w = arr.shape[:2]
    n = max(h, w)
    n2 = 1 << (n - 1).bit_length()
    nz = tile_noise(n2, 2.2, seed)[:h, :w]
    fine = tile_noise(n2, 0.8, seed + 1)[:h, :w]
    f = 1.0 - strength * (0.6 * nz + 0.4 * fine - 0.35)
    arr = arr.copy()
    arr[:, :, :3] *= f[:, :, None]
    return arr


def apply_edge_ao(arr, strength):
    """Dunkelt Pixel nahe der Alpha-Kante ab (Volumenwirkung)"""
    a = arr[:, :, 3]
    from PIL import ImageFilter
    img = Image.fromarray((a * 255).astype(np.uint8), "L").filter(ImageFilter.GaussianBlur(3))
    b = np.asarray(img).astype(np.float32) / 255.0
    f = 1.0 - strength * np.clip(1.0 - b, 0, 1) * 2.0
    arr = arr.copy()
    arr[:, :, :3] *= np.clip(f, 0, 1)[:, :, None]
    return arr


# ------------------------------------------------------------------ Formen
def rrect(ctx, x, y, w, h, r):
    r = min(r, w / 2, h / 2)
    ctx.new_sub_path()
    ctx.arc(x + w - r, y + r, r, -math.pi / 2, 0)
    ctx.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
    ctx.arc(x + r, y + h - r, r, math.pi / 2, math.pi)
    ctx.arc(x + r, y + r, r, math.pi, 1.5 * math.pi)
    ctx.close_path()


def chamfer_rect(ctx, x, y, w, h, c):
    ctx.move_to(x + c, y)
    ctx.line_to(x + w - c, y)
    ctx.line_to(x + w, y + c)
    ctx.line_to(x + w, y + h - c)
    ctx.line_to(x + w - c, y + h)
    ctx.line_to(x + c, y + h)
    ctx.line_to(x, y + h - c)
    ctx.line_to(x, y + c)
    ctx.close_path()


def diag_grad(x, y, w, h, col, light=0.25, dark=0.35):
    g = cairo.LinearGradient(x, y, x + w, y + h)
    g.add_color_stop_rgb(0, *lighten(col, light))
    g.add_color_stop_rgb(0.5, *col)
    g.add_color_stop_rgb(1, *darken(col, dark))
    return g


def metal_box(ctx, x, y, w, h, col, r=4, bevel=3, outline=1.5, chamfer=False):
    """Gefülltes Metallpanel mit Verlauf, Fase und Umriss"""
    path = (lambda: chamfer_rect(ctx, x, y, w, h, r)) if chamfer else (lambda: rrect(ctx, x, y, w, h, r))
    path()
    ctx.set_source(diag_grad(x, y, w, h, col))
    ctx.fill()
    if bevel > 0:
        # Licht oben links
        ctx.save()
        path()
        ctx.clip()
        ctx.set_line_width(bevel * 2)
        ctx.set_source_rgba(*lighten(col, 0.5), 0.55)
        ctx.move_to(x, y + h)
        ctx.line_to(x, y)
        ctx.line_to(x + w, y)
        ctx.stroke()
        ctx.set_source_rgba(*darken(col, 0.6), 0.6)
        ctx.move_to(x + w, y)
        ctx.line_to(x + w, y + h)
        ctx.line_to(x, y + h)
        ctx.stroke()
        ctx.restore()
    if outline > 0:
        path()
        ctx.set_line_width(outline)
        ctx.set_source_rgba(0.05, 0.05, 0.05, 0.9)
        ctx.stroke()


def inset_box(ctx, x, y, w, h, col, r=3):
    """Vertiefung (Schatten oben links)"""
    rrect(ctx, x, y, w, h, r)
    g = cairo.LinearGradient(x, y, x + w, y + h)
    g.add_color_stop_rgb(0, *darken(col, 0.35))
    g.add_color_stop_rgb(1, *lighten(col, 0.1))
    ctx.set_source(g)
    ctx.fill()
    ctx.save()
    rrect(ctx, x, y, w, h, r)
    ctx.clip()
    ctx.set_line_width(4)
    ctx.set_source_rgba(0, 0, 0, 0.45)
    ctx.move_to(x, y + h)
    ctx.line_to(x, y)
    ctx.line_to(x + w, y)
    ctx.stroke()
    ctx.restore()
    rrect(ctx, x, y, w, h, r)
    ctx.set_line_width(1)
    ctx.set_source_rgba(0, 0, 0, 0.7)
    ctx.stroke()


def rivet(ctx, x, y, r=2.2, col=(0.6, 0.6, 0.62)):
    g = cairo.RadialGradient(x - r * 0.4, y - r * 0.4, 0.1, x, y, r)
    g.add_color_stop_rgb(0, *lighten(col, 0.7))
    g.add_color_stop_rgb(0.6, *col)
    g.add_color_stop_rgb(1, *darken(col, 0.6))
    ctx.arc(x, y, r, 0, 2 * math.pi)
    ctx.set_source(g)
    ctx.fill()
    ctx.arc(x + 0.6, y + 0.8, r, 0, 2 * math.pi)
    ctx.set_source_rgba(0, 0, 0, 0.0)
    ctx.fill()


def rivets_rect(ctx, x, y, w, h, inset=5, spacing=0, r=2.2, col=(0.6, 0.6, 0.62)):
    pts = [(x + inset, y + inset), (x + w - inset, y + inset), (x + inset, y + h - inset), (x + w - inset, y + h - inset)]
    if spacing > 0:
        n = int((w - 2 * inset) // spacing)
        for i in range(1, n):
            pts += [(x + inset + i * spacing, y + inset), (x + inset + i * spacing, y + h - inset)]
        n = int((h - 2 * inset) // spacing)
        for i in range(1, n):
            pts += [(x + inset, y + inset + i * spacing), (x + w - inset, y + inset + i * spacing)]
    for p in pts:
        rivet(ctx, p[0], p[1], r, col)


def metal_disc(ctx, cx, cy, r, col, outline=True):
    g = cairo.RadialGradient(cx - r * 0.35, cy - r * 0.35, r * 0.05, cx, cy, r)
    g.add_color_stop_rgb(0, *lighten(col, 0.45))
    g.add_color_stop_rgb(0.7, *col)
    g.add_color_stop_rgb(1, *darken(col, 0.45))
    ctx.arc(cx, cy, r, 0, 2 * math.pi)
    ctx.set_source(g)
    ctx.fill()
    if outline:
        ctx.arc(cx, cy, r, 0, 2 * math.pi)
        ctx.set_line_width(1.2)
        ctx.set_source_rgba(0.05, 0.05, 0.05, 0.85)
        ctx.stroke()


def recess_disc(ctx, cx, cy, r, col=(0.12, 0.12, 0.12)):
    g = cairo.RadialGradient(cx + r * 0.3, cy + r * 0.3, r * 0.1, cx, cy, r)
    g.add_color_stop_rgb(0, *lighten(col, 0.15))
    g.add_color_stop_rgb(0.8, *col)
    g.add_color_stop_rgb(1, *darken(col, 0.5))
    ctx.arc(cx, cy, r, 0, 2 * math.pi)
    ctx.set_source(g)
    ctx.fill()
    ctx.arc(cx, cy, r, 0, 2 * math.pi)
    ctx.set_line_width(2)
    ctx.set_source_rgba(1, 1, 1, 0.12)
    ctx.stroke()


def cylinder(ctx, x, y, w, h, col, vertical=False, r=3):
    """Zylinder mit Glanzstreifen. vertical=True -> Achse senkrecht"""
    if vertical:
        g = cairo.LinearGradient(x, 0, x + w, 0)
    else:
        g = cairo.LinearGradient(0, y, 0, y + h)
    g.add_color_stop_rgb(0, *darken(col, 0.55))
    g.add_color_stop_rgb(0.25, *lighten(col, 0.25))
    g.add_color_stop_rgb(0.35, *lighten(col, 0.55))
    g.add_color_stop_rgb(0.5, *col)
    g.add_color_stop_rgb(1, *darken(col, 0.6))
    rrect(ctx, x, y, w, h, r)
    ctx.set_source(g)
    ctx.fill()
    rrect(ctx, x, y, w, h, r)
    ctx.set_line_width(1.2)
    ctx.set_source_rgba(0.04, 0.04, 0.04, 0.85)
    ctx.stroke()


def vents(ctx, x, y, w, h, n, vertical=False):
    for i in range(n):
        if vertical:
            vx = x + i * (w / n)
            inset_box(ctx, vx + 1, y, w / n - 2, h, (0.15, 0.15, 0.16), 1)
        else:
            vy = y + i * (h / n)
            inset_box(ctx, x, vy + 1, w, h / n - 2, (0.15, 0.15, 0.16), 1)


def hazard(ctx, x, y, w, h, stripe=6):
    ctx.save()
    ctx.rectangle(x, y, w, h)
    ctx.clip()
    ctx.set_source_rgb(0.92, 0.72, 0.12)
    ctx.paint()
    ctx.set_source_rgb(0.1, 0.1, 0.1)
    k = -h
    while k < w + h:
        ctx.move_to(x + k, y + h)
        ctx.line_to(x + k + stripe, y + h)
        ctx.line_to(x + k + stripe + h, y)
        ctx.line_to(x + k + h, y)
        ctx.close_path()
        ctx.fill()
        k += stripe * 2
    ctx.restore()
    ctx.rectangle(x, y, w, h)
    ctx.set_line_width(1)
    ctx.set_source_rgba(0, 0, 0, 0.8)
    ctx.stroke()


def gear_path(ctx, cx, cy, r_out, r_in, teeth, rot=0.0):
    pts = []
    for i in range(teeth * 4):
        a = rot + i * (2 * math.pi / (teeth * 4))
        rr = r_out if (i % 4) in (1, 2) else r_in
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    ctx.move_to(*pts[0])
    for p in pts[1:]:
        ctx.line_to(*p)
    ctx.close_path()


def gear(ctx, cx, cy, r_out, teeth, col, hole=0.3, rot=0.0):
    r_in = r_out * 0.8
    gear_path(ctx, cx, cy, r_out, r_in, teeth, rot)
    g = cairo.RadialGradient(cx - r_out * 0.4, cy - r_out * 0.4, r_out * 0.1, cx, cy, r_out)
    g.add_color_stop_rgb(0, *lighten(col, 0.5))
    g.add_color_stop_rgb(0.7, *col)
    g.add_color_stop_rgb(1, *darken(col, 0.4))
    ctx.set_source(g)
    ctx.fill_preserve()
    ctx.set_line_width(1.2)
    ctx.set_source_rgba(0.05, 0.05, 0.05, 0.9)
    ctx.stroke()
    # Innenring
    ctx.arc(cx, cy, r_in * 0.72, 0, 2 * math.pi)
    ctx.set_line_width(max(1.0, r_out * 0.06))
    ctx.set_source_rgba(*darken(col, 0.4), 0.7)
    ctx.stroke()
    if hole > 0:
        ctx.arc(cx, cy, r_out * hole, 0, 2 * math.pi)
        ctx.set_source_rgba(0.08, 0.08, 0.08, 1)
        ctx.fill()


def rock_poly(rng, cx, cy, r, n=None):
    n = n or rng.randint(6, 9)
    pts = []
    for i in range(n):
        a = i * 2 * math.pi / n + rng.uniform(-0.25, 0.25)
        rr = r * rng.uniform(0.72, 1.0)
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr * rng.uniform(0.75, 0.95)))
    return pts


def draw_rock(ctx, rng, cx, cy, r, col, gloss=0.0, speck=None, shadow=True):
    pts = rock_poly(rng, cx, cy, r)

    def path(dx=0.0, dy=0.0):
        ctx.move_to(pts[0][0] + dx, pts[0][1] + dy)
        for p in pts[1:]:
            ctx.line_to(p[0] + dx, p[1] + dy)
        ctx.close_path()

    if shadow:
        path(r * 0.18, r * 0.25)
        ctx.set_source_rgba(0, 0, 0, 0.35)
        ctx.fill()
    path()
    g = cairo.LinearGradient(cx - r, cy - r, cx + r, cy + r)
    g.add_color_stop_rgb(0, *lighten(col, 0.35))
    g.add_color_stop_rgb(0.55, *col)
    g.add_color_stop_rgb(1, *darken(col, 0.55))
    ctx.set_source(g)
    ctx.fill()
    # Facetten: obere linke Kanten heller
    ctx.save()
    path()
    ctx.clip()
    for i in range(len(pts)):
        a, b = pts[i], pts[(i + 1) % len(pts)]
        nx, ny = (b[1] - a[1]), -(b[0] - a[0])
        light = -(nx + ny)
        ln = math.hypot(nx, ny) + 1e-6
        light /= ln
        ctx.move_to(*a)
        ctx.line_to(*b)
        ctx.line_to(cx + (a[0] + b[0] - 2 * cx) * 0.35, cy + (a[1] + b[1] - 2 * cy) * 0.35)
        ctx.close_path()
        if light > 0:
            ctx.set_source_rgba(*lighten(col, 0.6), 0.25 * light)
        else:
            ctx.set_source_rgba(0, 0, 0, -0.25 * light)
        ctx.fill()
    if gloss > 0:
        ctx.arc(cx - r * 0.3, cy - r * 0.35, r * 0.28, 0, 2 * math.pi)
        ctx.set_source_rgba(1, 1, 1, gloss)
        ctx.fill()
    if speck:
        for _ in range(int(r * 0.6)):
            sx = cx + rng.uniform(-r * 0.7, r * 0.7)
            sy = cy + rng.uniform(-r * 0.6, r * 0.6)
            ctx.arc(sx, sy, max(0.5, rng.uniform(0.5, 1.2) * r / 14), 0, 2 * math.pi)
            ctx.set_source_rgba(*speck, rng.uniform(0.35, 0.75))
            ctx.fill()
    ctx.restore()
    path()
    ctx.set_line_width(max(0.8, r * 0.07))
    ctx.set_source_rgba(0.03, 0.03, 0.03, 0.75)
    ctx.stroke()
