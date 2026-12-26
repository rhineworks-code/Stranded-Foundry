"""Blatt- und Rindentexturen der außerirdischen Pflanzen (cairo + numpy).
python3 tools/gen_flora_tex.py assets/flora"""
import math, os, sys
import numpy as np, cairocffi as cairo
from PIL import Image, ImageFilter
from scipy.ndimage import gaussian_filter

OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/flora"; os.makedirs(OUT, exist_ok=True)
N = 1024


def surf():
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, N, N); c = cairo.Context(s); c.set_antialias(cairo.ANTIALIAS_BEST); return s, c


def arr(s):
    a = np.frombuffer(bytes(s.get_data()), np.uint8).reshape(N, N, 4).astype(np.float32) / 255
    rgb = a[..., [2, 1, 0]]; al = a[..., 3:4]
    return np.concatenate([np.where(al > 0, rgb / np.maximum(al, 1e-3), 0), al], 2)


def bleed(a, it=6):       # Farbe unter den Rand ziehen, damit Mipmaps keinen dunklen Saum zeigen
    rgb = a[..., :3] * a[..., 3:4]; w = a[..., 3].copy(); acc = a[..., :3].copy(); m = a[..., 3] > 0.02
    for s in (2, 5, 12, 30, 80):
        ww = gaussian_filter(w, s); f = np.stack([gaussian_filter(rgb[..., i], s) for i in range(3)], 2) / np.maximum(ww, 1e-4)[..., None]
        upd = (~m) & (ww > 0.004); acc[upd] = f[upd]; m |= upd
    return np.concatenate([acc, a[..., 3:4]], 2)


def write(name, a): Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(f"{OUT}/{name}.png"); print(name)


def mixc(a, b, t): return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def leaf(c, x, y, ang, L, W, col, tip, r, shape="lanz", vein=.22, shade=True):
    """Ein Blatt mit Mittelrippe, Seitennerven, Verlauf und weichem Schatten darunter."""
    c.save(); c.translate(x, y); c.rotate(ang)
    def path():
        c.move_to(0, 0)
        if shape == "lanz": c.curve_to(L * .25, -W * .62, L * .7, -W * .5, L, 0); c.curve_to(L * .7, W * .5, L * .25, W * .62, 0, 0)
        elif shape == "rund": c.curve_to(L * .1, -W * .75, L * .8, -W * .85, L, -W * .05); c.curve_to(L * .82, W * .85, L * .1, W * .75, 0, 0)
        elif shape == "nadel": c.line_to(L * .2, -W * .5); c.line_to(L, 0); c.line_to(L * .2, W * .5); c.close_path()
        elif shape == "lapp":
            c.curve_to(L * .1, -W * .4, L * .2, -W * .9, L * .36, -W * .85); c.curve_to(L * .42, -W * .5, L * .5, -W * .5, L * .62, -W * .62)
            c.curve_to(L * .7, -W * .3, L * .85, -W * .25, L, 0); c.curve_to(L * .85, W * .25, L * .7, W * .3, L * .62, W * .62)
            c.curve_to(L * .5, W * .5, L * .42, W * .5, L * .36, W * .85); c.curve_to(L * .2, W * .9, L * .1, W * .4, 0, 0)
    if shade:
        c.save(); c.translate(3, 7); path(); c.set_source_rgba(0.01, 0.02, 0.02, .38); c.fill(); c.restore()
    v = r.uniform(.78, 1.18); a = tuple(min(1, k * v) for k in col); b = tuple(min(1, k * v) for k in tip)
    g = cairo.LinearGradient(0, 0, L, 0)
    for t in (0, .35, .75, 1): m = mixc(a, b, t); q = .72 if t == 0 else 1; g.add_color_stop_rgb(t, *(k * q for k in m))
    path(); c.set_source(g); c.fill_preserve()
    # obere Hälfte heller (Licht), untere dunkler
    g = cairo.LinearGradient(0, -W * .7, 0, W * .7)
    g.add_color_stop_rgba(0, 1, 1, .9, .20); g.add_color_stop_rgba(.48, 1, 1, 1, .03); g.add_color_stop_rgba(.52, 0, 0, 0, .10); g.add_color_stop_rgba(1, 0, 0, .05, .26)
    c.set_source(g); c.fill_preserve(); c.save(); c.clip()
    c.set_line_width(max(1, W * .05)); hl = mixc(b, (1, 1, .85), .45)
    if vein > 0 and shape != "nadel":
        n = max(3, int(L / 13))
        for i in range(1, n):
            t = i / n
            for s in (-1, 1): c.move_to(L * t * .92, 0); c.curve_to(L * (t * .92 + .05), s * W * .2, L * (t * .92 + .10), s * W * .42, L * (t * .92 + .17), s * W * .72)
        c.set_source_rgba(*hl, vein); c.stroke()
    c.set_line_width(max(1.4, W * .10)); c.move_to(0, 0); c.line_to(L * .97, 0); c.set_source_rgba(*hl, .55 if shape != "nadel" else .3); c.stroke()
    c.restore(); c.restore()


def stem(c, pts, w0, w1, col):
    for i in range(len(pts) - 1):
        t = i / (len(pts) - 1); c.set_line_width(w0 + (w1 - w0) * t); c.set_line_cap(cairo.LINE_CAP_ROUND)
        c.move_to(*pts[i]); c.line_to(*pts[i + 1]); c.set_source_rgb(*(k * (.85 + .3 * (i % 2)) for k in col)); c.stroke()


def curve(x, y, a, L, bend, n=26):
    p = [(x, y)]; 
    for i in range(n): a += bend / n; x += math.cos(a) * L / n; y += math.sin(a) * L / n; p.append((x, y))
    return p


def angs(p, i): j = min(i + 1, len(p) - 1); k = max(j - 1, 0); return math.atan2(p[j][1] - p[k][1], p[j][0] - p[k][0])


# A – Schirmbaum: gefiederte Wedel, blaugrün; Zweig wächst aus der Mitte unten nach oben/außen
def twig_feather(name, seed, cols, sc, nw=7):
    s, c = surf(); r = np.random.default_rng(seed)
    order = sorted(range(nw), key=lambda i: -abs(i - (nw - 1) / 2))
    for i in order:
        f = i / (nw - 1) - .5; a0 = -math.pi / 2 + f * 2.5; L = N * (.80 - abs(f) * .30) * r.uniform(.9, 1.05)
        p = curve(N * .5 + f * 40, N * .985, a0, L, f * 1.0 + r.uniform(-.15, .15), 44)
        stem(c, p, 9, 2, sc)
        for k in range(5, 45):
            t = k / 44; w = math.sin(math.pi * min(1, t * .93 + .10)) ** .7; ln = 108 * w * r.uniform(.85, 1.1) + 12; an = angs(p, k); x, y = p[k]
            col = mixc(cols[0], cols[1], min(1, t * .8 + r.uniform(0, .35))); tip = mixc(col, cols[2], .55 + .3 * t)
            for sd in (-1, 1): leaf(c, x, y, an + sd * (1.12 - t * .45) + r.uniform(-.09, .09), ln, 17, col, tip, r, "lanz", 0, k % 2 == 0)
    write(name, bleed(arr(s)))


# B – Breitblatt: gelappte Blätter an verzweigtem Zweig
def twig_broad(name, seed, cols, sc, shape="lapp", big=1.0, dens=1.0):
    s, c = surf(); r = np.random.default_rng(seed); L = []
    main = curve(N * .5, N * .99, -math.pi / 2, N * .82, r.uniform(-.2, .2), 40); stem(c, main, 13, 4, sc)
    br = [main]
    for i in range(9):
        k = 5 + i * 3; sd = -1 if i % 2 else 1; q = curve(*main[k], angs(main, k) + sd * r.uniform(.7, 1.05), N * (.46 - i * .028), -sd * .35, 22); stem(c, q, 7, 2, sc); br.append(q)
    for q in br:
        n = len(q)
        for k in range(3, n, max(1, int(1.6 / dens))):
            for sd in (-1, 1):
                L.append((q[k][0] + r.uniform(-9, 9), q[k][1] + r.uniform(-9, 9), angs(q, k) + sd * r.uniform(.5, 1.2), r.random()))
        L.append((q[-1][0], q[-1][1], angs(q, n - 1), .9))
    r.shuffle(L)
    for j, (x, y, a, u) in enumerate(L):
        d = j / len(L); ln = r.uniform(78, 122) * big; col = mixc(cols[0], cols[1], u); col = tuple(k * (.50 + .55 * d) for k in col)
        leaf(c, x, y, a, ln, ln * .56, col, mixc(col, cols[2], .30 + .35 * d), r, shape)
    write(name, bleed(arr(s)))


# C – Hängeranken: senkrechte Stränge mit Blättchen, unten Leuchtperlen (eigene Leuchtmaske)
def vines(name, seed, cols, sc):
    s, c = surf(); g, gc = surf(); gc.set_source_rgb(0, 0, 0); gc.paint(); r = np.random.default_rng(seed)
    for i in range(15):
        x = N * (.05 + .9 * i / 14) + r.uniform(-14, 14); L = N * r.uniform(.55, .97); p = curve(x, -4, math.pi / 2 + r.uniform(-.06, .06), L, r.uniform(-.2, .2), 60); stem(c, p, 4.5, 1.6, sc)
        for k in range(1, 60):
            t = k / 60
            for sd in (-1, 1):
                if r.random() < .9:
                    col = mixc(cols[0], cols[1], r.random()); leaf(c, *p[k], angs(p, k) + sd * r.uniform(.5, .95), r.uniform(26, 44) * (1.15 - t * .5), 14, col, mixc(col, cols[2], t), r, "rund", .12, False)
        for cc, k in ((c, 1.), (gc, 1.)):
            x1, y1 = p[-1]; q = cairo.RadialGradient(x1, y1, 0, x1, y1, 15); q.add_color_stop_rgba(0, .85, 1, .95, 1); q.add_color_stop_rgba(.55, .25, .95, .85, 1); q.add_color_stop_rgba(1, .1, .7, .6, 0); cc.set_source(q); cc.arc(x1, y1, 15, 0, 7); cc.fill()
    write(name, bleed(arr(s))); a = arr(g)[..., :3]; Image.fromarray((a * 255).astype(np.uint8)).resize((512, 512), Image.LANCZOS).save(f"{OUT}/{name}_glow.png")


# D – großer Wedel (Blattstiel links, Spitze rechts), für die Fächertürme
def frond(name, seed, cols, sc):
    s, c = surf(); r = np.random.default_rng(seed); p = curve(4, N * .5, 0, N * .97, .10, 90)
    for k in range(4, 90):
        t = k / 90; w = math.sin(math.pi * min(1, t * .90 + .12)) ** .55; ln = N * .43 * w * r.uniform(.9, 1.06) + 14; x, y = p[k]; an = angs(p, k)
        for sd in (-1, 1):
            col = mixc(cols[0], cols[1], min(1, .15 + .6 * t + r.uniform(0, .3))); leaf(c, x, y, an + sd * (1.22 - .62 * t) + r.uniform(-.05, .05), ln, 25 * (1.1 - .4 * t), col, mixc(col, cols[2], .6), r, "lanz", 0, k % 3 == 0)
    stem(c, p, 15, 3, sc); write(name, bleed(arr(s)))


# E – Reifzweig: Eisnadeln
def frost(name, seed):
    s, c = surf(); r = np.random.default_rng(seed); main = curve(N * .5, N * .99, -math.pi / 2, N * .86, .1, 40); br = [main]
    for i in range(12):
        k = 4 + i * 2; sd = -1 if i % 2 else 1; br.append(curve(*main[k], angs(main, k) + sd * r.uniform(.6, 1.), N * (.50 - i * .027), -sd * .3, 26))
    for q in br:
        for k in range(1, len(q)):
            for _ in range(5):
                a = angs(q, k) + r.choice([-1, 1]) * r.uniform(.25, 1.35); col = mixc((.55, .74, .88), (.90, .96, 1.), r.random()); leaf(c, *q[k], a, r.uniform(26, 78), 6.5, col, (1, 1, 1), r, "nadel", 0, False)
        stem(c, q, 7, 2, (.62, .74, .84))
    write(name, bleed(arr(s)))


# F – Dornenzweig der Rostwüste
def thorn(name, seed):
    s, c = surf(); r = np.random.default_rng(seed)
    def rec(x, y, a, L, w, d):
        p = curve(x, y, a, L, r.uniform(-.7, .7), 14); stem(c, p, w, w * .55, (.34, .20, .15))
        for k in range(1, 14):
            if r.random() < .8: leaf(c, *p[k], angs(p, k) + r.choice([-1, 1]) * r.uniform(.9, 1.4), 26, 5, (.45, .28, .2), (.85, .72, .6), r, "nadel", 0, False)
            if d < 2 and r.random() < .75:
                col = mixc((.52, .13, .05), (.86, .36, .10), r.random()); leaf(c, *p[k], angs(p, k) + r.choice([-1, 1]) * r.uniform(.4, 1.1), r.uniform(28, 58), 19, col, (.98, .62, .24), r, "rund", .2, False)
        if d > 0:
            for _ in range(3): k = r.integers(5, 14); rec(*p[k], angs(p, k) + r.uniform(-.95, .95), L * .66, w * .6, d - 1)
    for f in (-.5, 0, .5): rec(N * .5, N * .99, -math.pi / 2 + f, N * .42, 13, 3)
    write(name, bleed(arr(s)))


# ---------------------------------------------------------------- Rinden: kachelbar, Höhe in Alpha
def fnoise(shape, sx, sy, seed):
    n = np.random.default_rng(seed).standard_normal(shape); f = gaussian_filter(n, (sy, sx), mode="wrap"); return (f - f.mean()) / f.std()


def bark(name, seed, dark, light, moss, stretch=9, ring=0.0):
    S = 512; w = fnoise((S, S), 9, 40, seed) * 9; yy, xx = np.mgrid[0:S, 0:S]
    base = fnoise((S, S), 3.2, 3.2 * stretch, seed + 1); q = base[yy, (xx + w.astype(int)) % S]
    ridge = 1 - np.clip(np.abs(q) * 1.15, 0, 1); fiss = ridge ** 2.2
    h = 1 - fiss * .85 + fnoise((S, S), 1.3, 6, seed + 2) * .06 + fnoise((S, S), 14, 14, seed + 3) * .07
    if ring: h -= ring * (np.clip(np.cos(yy / S * math.tau * 9 + fnoise((S, S), 40, 12, seed + 5) * .8) - .72, 0, 1) * 3.2)
    h = np.clip((h - h.min()) / (h.max() - h.min()), 0, 1); t = np.clip(h * 1.1 - .1 + fnoise((S, S), 22, 22, seed + 4) * .10, 0, 1)[..., None]
    col = np.array(dark) * (1 - t) + np.array(light) * t; m = np.clip(fnoise((S, S), 26, 34, seed + 6) * .5 + h * .5 - .35, 0, 1)[..., None] * .8; col = col * (1 - m) + np.array(moss) * (.5 + .6 * t) * m
    write(name, np.concatenate([col, h[..., None]], 2))
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 3.2; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 3.2; nn = np.stack([-gx, gy, np.ones_like(h)], 2); nn /= np.linalg.norm(nn, axis=2, keepdims=True)
    Image.fromarray(((nn * .5 + .5) * 255).astype(np.uint8)).save(f"{OUT}/{name}_n.png")


if __name__ == "__main__":
    twig_feather("feder", 3, [(.05, .24, .22), (.10, .40, .31), (.52, .74, .42)], (.30, .24, .20))
    twig_broad("breit", 5, [(.34, .07, .20), (.55, .12, .24), (.95, .46, .38)], (.25, .17, .19), "lapp", 1.0, .62)
    twig_broad("breit2", 8, [(.07, .23, .16), (.16, .38, .18), (.66, .76, .30)], (.27, .21, .16), "rund", .92, .62)
    vines("ranke", 9, [(.07, .25, .27), (.14, .42, .38), (.50, .85, .72)], (.17, .24, .22))
    frond("wedel", 12, [(.05, .20, .25), (.09, .36, .36), (.45, .72, .55)], (.32, .30, .22))
    frost("reif", 14); thorn("dorn", 21)
    bark("rinde_a", 1, (.13, .10, .11), (.46, .39, .37), (.20, .32, .22)); bark("rinde_b", 2, (.10, .08, .10), (.52, .47, .50), (.24, .34, .36), 5, .5)
    bark("rinde_eis", 3, (.36, .46, .56), (.86, .91, .96), (.95, .98, 1.)); bark("rinde_kohle", 4, (.012, .010, .010), (.115, .105, .10), (.18, .17, .16), 4); bark("rinde_rost", 6, (.16, .07, .05), (.52, .30, .20), (.55, .36, .2), 7)
