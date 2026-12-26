"""Texturen für das Unterholz: Farne, Großblätter, Zweige, Blüten, Gräser, Schilf und leuchtende Arten (cairo + numpy).
python3 tools/gen_busch_tex.py assets/flora"""
import math, sys
import numpy as np, cairocffi as cairo
from PIL import Image
from scipy.ndimage import gaussian_filter
import gen_flora_tex as F
from gen_flora_tex import N, surf, arr, bleed, mixc, leaf, stem, curve, angs


def speichern(name, a, gr=512):
    im = Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)); im.resize((gr, gr), Image.LANCZOS).save(f"{F.OUT}/{name}.png"); print(name)


def glut(name, s, gr=256):
    a = arr(s); a = a[..., :3] * a[..., 3:4]; Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).resize((gr, gr), Image.LANCZOS).save(f"{F.OUT}/{name}_glow.png")


def tupf(c, x, y, r, col, kern=(1, 1, 1)):
    q = cairo.RadialGradient(x, y, 0, x, y, r); q.add_color_stop_rgba(0, *kern, 1); q.add_color_stop_rgba(.45, *col, 1); q.add_color_stop_rgba(1, *col, 0); c.set_source(q); c.arc(x, y, r, 0, 7); c.fill()


# Farnwedel: doppelt gefiedert, Stiel links, Spitze rechts
def farn(name, seed, cols, sc, licht=None, gr=1024):
    s, c = surf(); g, gc = surf(); r = np.random.default_rng(seed); p = curve(4, N * .5, 0, N * .97, .06, 60)
    for k in range(3, 60):
        t = k / 60; w = (math.sin(math.pi * min(1, t * .80 + .20)) ** .9) * (1 - t * .25); L = N * .47 * w + 8; x, y = p[k]; an = angs(p, k)
        for sd in (-1, 1):
            q = curve(x, y, an + sd * (1.32 - .45 * t) + r.uniform(-.04, .04), L * r.uniform(.93, 1.04), -sd * .28, 22); u = r.uniform(0, .35)
            for j in range(1, 22):
                v = j / 22; ln = (30 * (1 - v) ** .8 + 6) * (.6 + .5 * w); col = mixc(cols[0], cols[1], min(1, .1 + .6 * v + u)); tip = mixc(col, cols[2], .35 + .5 * v)
                for e in (-1, 1): leaf(c, *q[j], angs(q, j) + e * .95, ln, 10, col, tip, r, "lanz", 0, j % 3 == 0)
            stem(c, q, 3.4, 1.2, mixc(cols[0], sc, .5))
            if licht and k % 2 == 0: tupf(gc, *q[-2], 13 * (1 - .4 * t), licht); tupf(c, *q[-2], 7, licht); tupf(gc, *q[11], 6, licht)
    stem(c, p, 10, 2.5, sc); speichern(name, bleed(arr(s)), gr)
    if licht: stem(gc, p, 4, 1, tuple(k * .35 for k in licht)); glut(name, g)


# Großblatt: eine einzige riesige Blattfläche mit kräftigen Nerven und Rissen am Rand (Stiel links, Spitze rechts)
def grossblatt(name, seed, cols, nerv, risse=9, breite=.46, licht=None, fleck=0.0, gr=1024):
    s, c = surf(); g, gc = surf(); r = np.random.default_rng(seed); M = N * .5; n = 120
    prof = [math.sin(math.pi * min(1, (i / n) ** .72 * .97 + .03)) ** .80 * (1 + .05 * math.sin(i * .55)) for i in range(n + 1)]
    def rand(sd): return [(8 + (N - 20) * i / n, M + sd * N * breite * prof[i]) for i in range(n + 1)]
    o, u = rand(-1), rand(1); c.move_to(*o[0]); [c.line_to(*q) for q in o[1:]]; [c.line_to(*q) for q in reversed(u)]; c.close_path(); c.save(); c.clip()
    l = cairo.LinearGradient(0, 0, 0, N); l.add_color_stop_rgb(0, *mixc(cols[1], cols[2], .45)); l.add_color_stop_rgb(.47, *cols[1]); l.add_color_stop_rgb(.5, *cols[0]); l.add_color_stop_rgb(.53, *mixc(cols[0], cols[1], .7)); l.add_color_stop_rgb(1, *mixc(cols[0], cols[1], .55)); c.set_source(l); c.paint()
    nv = 15
    for i in range(nv):                      # Felder zwischen den Seitennerven leicht gewölbt schattieren
        x0 = N * (.03 + .90 * i / nv)
        for sd in (-1, 1):
            for z in range(7):
                a = .055 * math.sin(math.pi * z / 7); xx = x0 + N * .90 / nv * z / 7; c.set_line_width(N * .9 / nv / 6); c.move_to(xx, M); c.curve_to(xx + N * .05, M + sd * N * .16, xx + N * .11, M + sd * N * .30, xx + N * .19, M + sd * N * .50)
                c.set_source_rgba(*((1, 1, .85, a) if z < 4 else (0, .02, .02, a * 1.6))); c.stroke()
            for cc, w, col, al in ((c, 6.5, nerv, .85), (gc, 5, licht, .8)) if licht else ((c, 6.5, nerv, .8),):
                cc.set_line_width(w * (1 - i / nv * .5)); cc.move_to(x0, M); cc.curve_to(x0 + N * .05, M + sd * N * .16, x0 + N * .11, M + sd * N * .30, x0 + N * .19, M + sd * N * .50); cc.set_source_rgba(*col, al); cc.stroke()
    for _ in range(int(260 * fleck)):
        x, y = r.uniform(.08, .92) * N, r.uniform(.1, .9) * N; tupf(c, x, y, r.uniform(6, 26), mixc(cols[2], (1, 1, .9), .3), mixc(cols[2], (1, 1, .9), .3))
        if licht and r.random() < .5: tupf(gc, x, y, r.uniform(5, 14), licht, licht)
    c.restore()
    for cc, w, col in ((c, 17, nerv), (gc, 8, licht)) if licht else ((c, 17, nerv),): stem(cc, [(4 + (N - 24) * i / 40, M) for i in range(41)], w, 3, col)
    c.set_operator(cairo.OPERATOR_CLEAR)      # Risse vom Rand zur Mitte, entlang der Nerven
    for i in range(risse):
        x0 = N * (.10 + .80 * (i + r.uniform(.1, .9)) / risse); sd = -1 if r.random() < .5 else 1; tief = r.uniform(.12, .24); w = r.uniform(5, 15)
        c.move_to(x0 + N * .19 - w, M + sd * N * .52); c.line_to(x0 + N * tief * .36, M + sd * N * tief); c.line_to(x0 + N * .19 + w, M + sd * N * .52); c.close_path(); c.fill()
    c.set_operator(cairo.OPERATOR_OVER); speichern(name, bleed(arr(s)), gr)
    if licht:
        m = arr(s)[..., 3]; a = arr(g); a = np.concatenate([a[..., :3], (a[..., 3] * (m > .5))[..., None]], 2); a = a[..., :3] * a[..., 3:4]; Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).resize((256, 256), Image.LANCZOS).save(f"{F.OUT}/{name}_glow.png")


# Buschzweig: lockeres, kleines Laub, auf Wunsch mit Blüten oder Beeren
def zweig(name, seed, cols, sc, form="rund", gross=1.0, bluete=None, beere=None, n=15, gr=512):
    s, c = surf(); r = np.random.default_rng(seed); L = []; main = curve(N * .5, N * .99, -math.pi / 2, N * .84, r.uniform(-.25, .25), 40); br = [main]
    for i in range(n):
        k = 3 + int(i * 36 / n); sd = -1 if i % 2 else 1; br.append(curve(*main[k], angs(main, k) + sd * r.uniform(.45, 1.0), N * (.50 - i * .40 / n) * r.uniform(.8, 1.1), -sd * r.uniform(.1, .5), 20))
    stem(c, main, 12, 3, sc); [stem(c, q, 6, 1.6, sc) for q in br[1:]]
    for q in br:
        for k in range(3, len(q), 2):
            for sd in (-1, 1): L.append((*q[k], angs(q, k) + sd * r.uniform(.4, 1.15), r.random()))
        L.append((*q[-1], angs(q, len(q) - 1), .9))
    r.shuffle(L); ende = []
    for j, (x, y, a, u) in enumerate(L):
        d = j / len(L); ln = r.uniform(46, 82) * gross; col = tuple(k * (.55 + .5 * d) for k in mixc(cols[0], cols[1], u)); leaf(c, x, y, a, ln, ln * (.52 if form == "rund" else .34), col, mixc(col, cols[2], .25 + .4 * d), r, form, .18)
    for q in br:
        for k in (len(q) - 1, len(q) - 6):
            x, y = q[k]
            if bluete and r.random() < .85:
                R = r.uniform(26, 44); a0 = r.random() * 6; hell = mixc(bluete[0], bluete[1], r.random())
                for e in range(5): leaf(c, x, y, a0 + e * math.tau / 5, R, R * .72, hell, mixc(hell, (1, 1, 1), .45), r, "rund", .12, e == 0)
                tupf(c, x, y, R * .26, (.95, .75, .2), (1, .95, .6))
            if beere and r.random() < .8:
                for e in range(3): bx, by = x + r.uniform(-20, 20), y + r.uniform(-14, 22); tupf(c, bx, by, 15, beere, mixc(beere, (1, 1, 1), .4)); c.arc(bx, by, 11, 0, 7); c.set_source_rgb(*beere); c.fill(); tupf(c, bx - 4, by - 4, 5, mixc(beere, (1, 1, 1), .7))
    speichern(name, bleed(arr(s)), gr)


# Halme: dichtes, hohes Gras; ähren = Samenstände, kolben = Schilf
def halme(name, seed, cols, n=70, w=9, aehre=0.0, kolben=0.0, hoch=(.45, .97), gr=512):
    s, c = surf(); r = np.random.default_rng(seed); H = sorted((r.uniform(*hoch) for _ in range(n)), reverse=True)
    for j, hh in enumerate(H):
        x = N * (.5 + r.normal(0, .13)); a = -math.pi / 2 + (x / N - .5) * 1.5 + r.normal(0, .10); p = curve(x, N * 1.0, a, N * hh, (x / N - .5) * r.uniform(.6, 2.2) + r.normal(0, .25), 34); d = j / n
        col = tuple(k * (.55 + .55 * d) for k in mixc(cols[0], cols[1], r.random())); tip = mixc(col, cols[2], .75); ww = w * r.uniform(.7, 1.3)
        c.move_to(*p[0]); li, re = [], []
        for k, q in enumerate(p):
            t = k / 34; b = ww * (1 - t ** 2.2) * (.75 + .5 * t if t < .4 else .95); an = angs(p, k) + math.pi / 2; li.append((q[0] + math.cos(an) * b, q[1] + math.sin(an) * b)); re.append((q[0] - math.cos(an) * b, q[1] - math.sin(an) * b))
        c.move_to(*li[0]); [c.line_to(*q) for q in li[1:]]; [c.line_to(*q) for q in reversed(re)]; c.close_path()
        g = cairo.LinearGradient(*p[0], *p[-1]); g.add_color_stop_rgb(0, *(k * .45 for k in col)); g.add_color_stop_rgb(.45, *col); g.add_color_stop_rgb(1, *tip); c.set_source(g); c.fill()
        c.set_line_width(1.6); c.move_to(*p[0]); [c.line_to(*q) for q in p[1:-2]]; c.set_source_rgba(1, 1, .8, .22); c.stroke()
        if r.random() < aehre:
            for k in range(22, 34):
                for sd in (-1, 1): leaf(c, *p[k], angs(p, k) + sd * .5, 26, 9, cols[3], mixc(cols[3], (1, 1, .9), .4), r, "lanz", 0, False)
        if r.random() < kolben:
            q = p[24:31]; stem(c, q, 25, 21, cols[3]); stem(c, p[30:], 5, 2, mixc(cols[3], (1, .9, .6), .4))
    speichern(name, bleed(arr(s)), gr)


# Agave: fleischiges, spitzes Blatt mit Randdornen (Stiel links)
def agave(name, seed, cols, dorn, gr=512):
    s, c = surf(); r = np.random.default_rng(seed); M = N * .5; n = 60; W = N * .17; pr = [W * (.75 + .45 * math.sin(math.pi * min(1, i / n * 1.05))) * (1 - (i / n) ** 3.2) for i in range(n + 1)]
    for i in range(3, n - 4, 3):
        for sd in (-1, 1): leaf(c, 8 + (N - 16) * i / n, M + sd * pr[i] * .94, sd * 1.0, 38, 13, dorn, mixc(dorn, (1, 1, .8), .4), r, "nadel", 0, False)
    c.move_to(8, M); [c.line_to(8 + (N - 16) * i / n, M - pr[i]) for i in range(n + 1)]; [c.line_to(8 + (N - 16) * i / n, M + pr[i]) for i in range(n, -1, -1)]; c.close_path(); c.save(); c.clip()
    g = cairo.LinearGradient(0, M - W * 1.1, 0, M + W * 1.1); g.add_color_stop_rgb(0, *cols[2]); g.add_color_stop_rgb(.35, *cols[1]); g.add_color_stop_rgb(.55, *cols[0]); g.add_color_stop_rgb(.8, *cols[1]); g.add_color_stop_rgb(1, *mixc(cols[0], cols[1], .5)); c.set_source(g); c.paint()
    for i in range(26): y = M + r.normal(0, W * .55); c.set_line_width(r.uniform(2, 7)); c.move_to(0, y); c.curve_to(N * .4, y * .9 + M * .1, N * .7, y * .6 + M * .4, N, M); c.set_source_rgba(*((1, 1, .8, .10) if i % 2 else (0, 0, 0, .13))); c.stroke()
    g = cairo.LinearGradient(N * .72, 0, N, 0); g.add_color_stop_rgba(0, *dorn, 0); g.add_color_stop_rgba(1, *dorn, .95); c.set_source(g); c.paint(); c.restore(); speichern(name, bleed(arr(s)), gr)


# verkohlter Zweig: kahl, mit glimmenden Spitzen
def glutzweig(name, seed):
    s, c = surf(); g, gc = surf(); r = np.random.default_rng(seed)
    def rec(x, y, a, L, w, d):
        p = curve(x, y, a, L, r.uniform(-.8, .8), 12); stem(c, p, w, w * .5, (.105, .085, .085))
        if d <= 1:
            for k in range(5, 13): 
                if r.random() < .55: leaf(c, *p[k], angs(p, k) + r.choice([-1, 1]) * r.uniform(.3, 1.1), r.uniform(22, 44), 13, (.16, .06, .05), (.75, .22, .06), r, "rund", .1, False)
        if d == 0: tupf(gc, *p[-1], 17, (1., .32, .04), (1, .8, .35)); tupf(c, *p[-1], 10, (1., .40, .08), (1, .85, .5)); stem(gc, p[6:], 2, 5, (.55, .12, .02)); return
        for _ in range(3): k = r.integers(5, 13); rec(*p[k], angs(p, k) + r.uniform(-.9, .9), L * .68, w * .6, d - 1)
    for f in (-.6, -.2, .25, .65): rec(N * .5, N * .99, -math.pi / 2 + f, N * .40, 12, 3)
    speichern(name, bleed(arr(s)), 512); glut(name, g)


if __name__ == "__main__":
    farn("farn", 31, [(.05, .20, .05), (.13, .40, .09), (.55, .78, .24)], (.30, .24, .12))
    farn("farn_licht", 32, [(.03, .14, .22), (.05, .30, .38), (.25, .75, .75)], (.10, .22, .30), (.15, .95, .85), 512)
    farn("farn_glut", 33, [(.07, .035, .04), (.17, .06, .06), (.42, .13, .07)], (.10, .05, .05), (1., .30, .05), 512)
    grossblatt("gross", 34, [(.05, .22, .07), (.11, .40, .11), (.40, .68, .20)], (.62, .78, .38))
    grossblatt("ader", 35, [(.12, .05, .24), (.27, .10, .44), (.60, .30, .74)], (.72, .45, .85), 5, .44, (.75, .25, 1.), .25, 512)
    zweig("strauch", 36, [(.06, .24, .06), (.16, .42, .10), (.62, .78, .26)], (.27, .20, .13))
    zweig("bluete", 37, [(.05, .22, .10), (.12, .36, .14), (.45, .66, .28)], (.27, .20, .15), "rund", .95, [(.90, .20, .50), (.98, .55, .30)])
    zweig("beerig", 38, [(.06, .20, .11), (.13, .34, .16), (.48, .62, .30)], (.26, .17, .15), "lanz", 1.15, None, (.62, .06, .28))
    halme("halm", 39, [(.10, .26, .04), (.24, .44, .09), (.72, .78, .32), (.74, .62, .30)], 78, 9, .16)
    halme("steppe", 40, [(.42, .24, .08), (.66, .42, .16), (.95, .78, .42), (.86, .58, .30)], 64, 6.5, .25, 0, (.35, .92))
    halme("reifgras", 41, [(.42, .58, .68), (.68, .82, .90), (.97, 1., 1.), (.9, .97, 1.)], 60, 6, .10, 0, (.30, .85))
    halme("schilf", 42, [(.10, .27, .10), (.22, .42, .15), (.62, .70, .32), (.30, .15, .07)], 46, 10, 0, .24, (.60, .99))
    agave("agave", 43, [(.34, .10, .06), (.62, .24, .11), (.92, .56, .26)], (.22, .06, .05)); glutzweig("glutzweig", 44)
