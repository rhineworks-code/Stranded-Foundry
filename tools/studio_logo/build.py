#!/usr/bin/env python3
"""Umrisse (teile.json) -> 3D-Körper mit abgeschrägten Kanten für Godot (logo3d.json) und Farbtextur der Schildfläche"""
import json, sys, numpy as np, cv2, mapbox_earcut as ec
from fontTools.ttLib import TTFont
from fontfit import glyph
D = json.load(open("teile.json")); im = cv2.imread(sys.argv[1]); CX, CY = 1242.0, 811.0
TX = (240, 495, 550, 625)                       # Ausschnitt der Farbtextur (x, y, Breite, Höhe)
def best(loops, depth, bw, bh, *a, **k):
    """Fase so breit wie möglich, bei schmalen Spitzen schmaler"""
    for f in (1, .85, .7, .55, .4, .28, .18):
        try: return solid(loops, depth, bw * f, bh * f, *a, **k)
        except AssertionError as e: err = e
    raise err
def area(p): return 0.5 * np.sum(p[:, 0] * np.roll(p[:, 1], -1) - np.roll(p[:, 0], -1) * p[:, 1])
def solid(loops, depth, bw, bh, z0=0.0, steps=5, hole=None):
    V, N, T, I = [], [], [], []; caps = []; bwx = bw
    for li, p in enumerate(loops):
        p = np.asarray(p, float); p = p[np.hypot(*(p - np.roll(p, 1, 0)).T) > 0.35]
        if (area(p) > 0) != (li == 0): p = p[::-1]                  # außen positiv, Löcher negativ: Normale zeigt nach außen
        bw0 = bw if li == 0 or hole is None else hole; n = len(p); e = np.roll(p, -1, 0) - p; e /= np.hypot(*e.T)[:, None]; en = np.c_[e[:, 1], -e[:, 0]]
        pe = np.roll(en, 1, 0); m = pe + en; ml = np.hypot(*m.T); m = m / np.maximum(ml, 1e-6)[:, None]; k = 1 / np.clip((m * en).sum(1), 0.07, 1); soft = (pe * en).sum(1) > np.cos(np.radians(26))
        prof = [(0.0, z0, 1.0, 0.0), (0.0, z0 + depth - bh, 1.0, 0.0)] + [(bw0 * (1 - np.cos(a)), z0 + depth - bh + bh * np.sin(a), np.cos(a), np.sin(a)) for a in np.linspace(0, np.pi / 2, steps + 1)]
        # weiche Fase: Mischung aus 45-Grad-Kante und Rundung
        for i in range(n):
            j = (i + 1) % n; na = m[i] if soft[i] else en[i]; nb = m[j] if soft[j] else en[i]; b0 = len(V)
            for d, z, c, s in prof:
                for q, nn, kk, mm in ((p[i], na, k[i], m[i]), (p[j], nb, k[j], m[j])):
                    x = q - mm * d * kk; V.append((x[0], x[1], z)); N.append((nn[0] * c, nn[1] * c, s))
            for r in range(len(prof) - 1):
                a = b0 + r * 2; I += [(a, a + 1, a + 3), (a, a + 3, a + 2)]
        caps.append(p - m * (bw0 * k)[:, None])
    allp = np.vstack(caps); ends = np.cumsum([len(c) for c in caps]); tri = ec.triangulate_float64(allp, np.array(ends, np.uint32)).reshape(-1, 3); b0 = len(V)
    A = abs(sum(area(c) for c in caps)); B = sum(abs(area(allp[t])) for t in tri); assert abs(A - B) < A * 0.004, ("Deckfläche überschneidet sich", A, B)
    for q in allp: V.append((q[0], q[1], z0 + depth)); N.append((0, 0, 1))
    for t in tri:
        a, b, c = allp[t]; s = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]); I.append(tuple(b0 + (t if s > 0 else t[::-1])))
    V, N = np.array(V), np.array(N); U = np.c_[(V[:, 0] - TX[0]) / TX[2], (V[:, 1] - TX[1]) / TX[3]]
    c = np.array([(V[:, 0].min() + V[:, 0].max()) / 2, (V[:, 1].min() + V[:, 1].max()) / 2, 0.0]); W = (V - c) * [1, -1, 1] / 100; N = N * [1, -1, 1]
    I = np.array(I)                                # y gespiegelt: Umlauf passt damit zu Godot (im Uhrzeigersinn vorn)
    print("%.1f" % bwx, end=" "); return {"v": np.round(W, 4).ravel().tolist(), "n": np.round(N, 4).ravel().tolist(), "u": np.round(U, 5).ravel().tolist(), "i": I.ravel().tolist(), "pos": [(c[0] - CX) / 100, -(c[1] - CY) / 100, 0.0]}
out = {}
from shapely.geometry import Polygon
for p in D["parts"]:                            # winzige Überschneidungen an spitzen Enden bereinigen, Spitzen minimal stumpf
    if p["box"][0] < 800:
        for i, l in enumerate(p["loops"]):
            if i: continue
            q = Polygon(l).buffer(0); q = max(q.geoms, key=lambda g: g.area) if q.geom_type != "Polygon" else q; q = q.buffer(-1.1, join_style=2, mitre_limit=20).buffer(1.1, join_style=2, mitre_limit=2.0)
            q = max(q.geoms, key=lambda g: g.area) if q.geom_type != "Polygon" else q; p["loops"][i] = np.array(q.simplify(0.05).exterior.coords)[:-1].tolist()
by = lambda f: sorted([p for p in D["parts"] if f(p["box"])], key=lambda p: p["box"][0])
sh = by(lambda b: b[0] < 800); big = [p for p in sh if p["box"][0] == 373 and p["box"][1] == 681][0]
for i, p in enumerate(q for q in sh if q is not big): out["S%d" % i] = best(p["loops"], 34, 5, 5)
out["C"] = best(big["loops"], 46, 9, 9, 6, 7, 3.0)
for i, l in enumerate(big["loops"][1:]): out["L%d" % i] = best([np.asarray(l)[::-1] if False else l], 40, 2.5, 2.5, 6)      # leuchtende Tasten in den Aussparungen
for i, p in enumerate(by(lambda b: b[0] > 800 and b[1] < 700)): out["R%d" % i] = best(p["loops"], 52, 5.0, 5.0)
for i, p in enumerate(by(lambda b: b[0] > 800 and b[1] > 800)): out["G%d" % i] = best(p["loops"], 40, 4.0, 4.0)
f = TTFont("node_modules/@fontsource/raleway/files/raleway-latin-600-normal.woff2")
boxes = [(868,1072,40,46),(922,1073,42,43),(978,1073,45,43),(1042,1073,29,43),(1113,1073,38,43),(1168,1073,29,44),(1209,1073,39,43),(1262,1073,29,43),(1308,1073,25,44),(1345,1072,46,45),(1408,1073,29,43),(1452,1073,46,43),(1517,1073,29,43),(1563,1073,37,43),(1615,1073,34,43)]
for i, (ch, (x, y, w, h)) in enumerate(zip("GAMEDEVELOPMENT", boxes)):
    g = glyph(f, ch); a = np.vstack(g); lo, hi = a.min(0), a.max(0); ls = [np.c_[x + (c[:, 0] - lo[0]) / (hi[0] - lo[0]) * w, y + (hi[1] - c[:, 1]) / (hi[1] - lo[1]) * h] for c in g]
    from shapely.geometry import Polygon; from shapely.ops import unary_union
    ls.sort(key=lambda l: -abs(area(l))); P = Polygon(ls[0]).buffer(0)
    for l in ls[1:]: q = Polygon(l).buffer(0); P = P.difference(q) if P.buffer(.1).contains(q) and area(l) * area(ls[0]) < 0 else P.union(q)
    out["D%02d" % i] = best([np.array(P.exterior.coords)[:-1]] + [np.array(r.coords)[:-1] for r in P.interiors], 14, 1.2, 1.2, steps=2)
json.dump(out, open("logo3d.json", "w")); print({k: len(v["i"]) // 3 for k, v in out.items()})
# Farbfläche: Weiß durch die nächste Teilefarbe ersetzen, damit an den Kanten nichts blitzt
x, y, w, h = TX; c = im[y:y + h, x:x + w]; mask = np.zeros((h, w), np.uint8)
for p in sh: cv2.fillPoly(mask, [np.round((np.array(l) - [x, y]) * 16).astype(np.int32) for l in p["loops"]], 255, 0, 4)
mask = cv2.erode(mask, np.ones((7, 7))); mask[(c.min(2) > 150)] = 0
_, lab = cv2.distanceTransformWithLabels(255 - mask, cv2.DIST_L2, 5, labelType=cv2.DIST_LABEL_PIXEL); ys, xs = np.where(mask > 0); lut = np.zeros((lab.max() + 1, 3), np.uint8); lut[lab[ys, xs]] = c[ys, xs]
t = lut[lab]; t = np.where(mask[..., None] > 0, c, t); t = cv2.bilateralFilter(t, 9, 14, 7); cv2.imwrite("schild_farbe.png", cv2.resize(t, None, fx=2, fy=2, interpolation=cv2.INTER_CUBIC))
