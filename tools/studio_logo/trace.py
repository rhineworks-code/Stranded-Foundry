#!/usr/bin/env python3
"""Logo-Vorlage (Bild) -> saubere Umrisse je Teil. Kanten werden subpixelgenau gelesen, Geraden begradigt, Bögen geglättet."""
import cv2, numpy as np, json, sys
from skimage.measure import find_contours
from scipy.interpolate import splprep, splev
im = cv2.imread(sys.argv[1]); r = cv2.GaussianBlur(im[..., 2].astype(np.float32), (0, 0), 0.8)
m = (r < 150).astype(np.uint8); n, lab, st, _ = cv2.connectedComponentsWithStats(m, connectivity=4)

def resample(p, d):
    q = np.vstack([p, p[:1]]); s = np.r_[0, np.cumsum(np.hypot(*np.diff(q, axis=0).T))]; k = max(int(round(s[-1] / d)), 8)
    t = np.linspace(0, s[-1], k, endpoint=False); return np.c_[np.interp(t, s, q[:, 0]), np.interp(t, s, q[:, 1])]

def bez(P, t):
    t = np.asarray(t)[:, None]; return (1 - t) ** 3 * P[0] + 3 * (1 - t) ** 2 * t * P[1] + 3 * (1 - t) * t * t * P[2] + t ** 3 * P[3]

def fit(q, ta, tb, tol, depth=0):
    """Schneider: eine kubische Bézierkurve mit festen Endtangenten, bei zu großer Abweichung teilen"""
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(q, axis=0).T))]; L = s[-1]
    if len(q) < 4 or L < 3: return [np.array([q[0], q[0] + ta * L / 3, q[-1] + tb * L / 3, q[-1]])]
    u = s / L; best = None
    for it in range(6):
        b0, b1, b2, b3 = (1 - u) ** 3, 3 * u * (1 - u) ** 2, 3 * u * u * (1 - u), u ** 3
        A1, A2 = b1[:, None] * ta, b2[:, None] * tb; R = q - (b0 + b1)[:, None] * q[0] - (b2 + b3)[:, None] * q[-1]
        C = np.array([[np.sum(A1 * A1), np.sum(A1 * A2)], [np.sum(A1 * A2), np.sum(A2 * A2)]]); X = [np.sum(A1 * R), np.sum(A2 * R)]
        try: a, b = np.linalg.solve(C, X)
        except Exception: a = b = L / 3
        if a < L * 0.05 or b < L * 0.05 or a > L or b > L: a = b = L / 3
        P = np.array([q[0], q[0] + ta * a, q[-1] + tb * b, q[-1]]); T = np.linspace(0, 1, 200); C2 = bez(P, T)
        d = np.hypot(q[:, None, 0] - C2[None, :, 0], q[:, None, 1] - C2[None, :, 1]); k = d.argmin(1); e = d.min(1); u = np.maximum.accumulate(T[k]); u[0] = 0; u[-1] = 1
        if best is None or e.max() < best[0]: best = (e.max(), P, e.argmax())
    if best[0] <= tol or depth > 5: return [best[1]]
    m = int(np.clip(best[2], 4, len(q) - 5)) if len(q) > 10 else len(q) // 2; w = min(12, m, len(q) - 1 - m); tc = q[m + w] - q[m - w]; tc = tc / max(np.hypot(*tc), 1e-9)
    c = q[max(m - 2, 0):m + 3].mean(0); qa = np.vstack([q[:m], c]); qb = np.vstack([c, q[m + 1:]])
    return fit(qa, ta, -tc, tol, depth + 1) + fit(qb, tc, tb, tol, depth + 1)

def line(w):
    vx, vy, x0, y0 = cv2.fitLine(w.astype(np.float32), cv2.DIST_L2, 0, .01, .01).ravel(); d = np.array([vx, vy], float)
    if d @ (w[-1] - w[0]) < 0: d = -d
    if abs(d[0]) < 0.022: d = np.array([0.0, np.sign(d[1])])
    if abs(d[1]) < 0.022: d = np.array([np.sign(d[0]), 0.0])
    return np.array([x0, y0], float), d

def clean(p, kind, big=False):
    """kind: 'text' = lange Geraden suchen, 'form' = weiche Bögen"""
    A = abs(0.5 * np.sum(p[:, 0] * np.roll(p[:, 1], -1) - np.roll(p[:, 0], -1) * p[:, 1])); L = np.hypot(*(p - np.roll(p, 1, 0)).T).sum()
    if 4 * np.pi * A / L ** 2 > 0.90:                       # Kreis
        c = p.mean(0); R = np.sqrt(A / np.pi); a = np.linspace(0, 2 * np.pi, 72, endpoint=False) * np.sign(1); return np.c_[c[0] + R * np.cos(a), c[1] + R * np.sin(a)]
    p = resample(p, 1.0); N = len(p); win = 8 if kind == "text" else 9
    a = p - np.roll(p, win, 0); b = np.roll(p, -win, 0) - p; turn = np.degrees(np.abs(np.arctan2(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0], (a * b).sum(1)))); ang = 40 if kind == "text" else 33
    cs = [i for i in range(N) if turn[i] > ang and turn[i] == max(turn[(i + k) % N] for k in range(-win, win + 1))]
    cs = [c for i, c in enumerate(cs) if i == 0 or c - cs[i - 1] > 3]
    # abgerundete Ecken (GMNG) sind keine Ecken: der Knick verteilt sich auf viele Pixel
    def sharp(i):
        w = 3; x = p[i] - p[(i - w) % N]; y = p[(i + w) % N] - p[i]; return np.degrees(abs(np.arctan2(x[0] * y[1] - x[1] * y[0], x @ y)))
    cs = [c for c in cs if max(sharp((c + k) % N) for k in range(-2, 3)) > (30 if kind == "text" else 24)]
    st = cs[0] if cs else int(np.argmin(turn)); p = np.roll(p, -st, 0); cs = sorted((c - st) % N for c in cs) or [0]; q = np.vstack([p, p[:1]]); marks = cs + [N]
    items = []                                              # ("L", Punkt, Richtung, i0, i1) oder ("E", i) Ecke
    tolL, minL = (0.50, 27) if kind == "text" else (0.7, 100000)
    for c0, c1 in zip(marks[:-1], marks[1:]):
        items.append(("E", c0)); runs = []
        def split(i0, i1):
            if minL > N: return
            # größte Gerade im Abschnitt, links und rechts davon weitersuchen
            best = None; i = i0
            while i < i1 - minL:
                lo, hi = i + minL, i1
                if dev(i, lo) > tolL: i += 3; continue
                while hi - lo > 1:
                    mid = (lo + hi) // 2
                    if dev(i, mid) <= tolL: lo = mid
                    else: hi = mid
                if dev(i, i1) <= tolL: lo = i1
                if best is None or lo - i > best[1] - best[0]: best = (i, lo)
                i += 3
            if best is None: return
            if best[0] - i0 > minL: split(i0, best[0])
            runs.append(best)
            if i1 - best[1] > minL: split(best[1], i1)
        def dev(i0, i1):
            z = q[i0 + 1:i1] if i1 - i0 > 6 else q[i0:i1 + 1]; x0, d = line(z); return np.abs((z[:, 0] - x0[0]) * d[1] - (z[:, 1] - x0[1]) * d[0]).max()
        if c1 - c0 > 4 and dev(c0, c1) < (1.0 if kind == "text" else 1.1): runs.append((c0, c1))      # ganze Kante gerade
        else: split(c0, c1)
        runs.sort()
        for r0, r1 in runs:
            t = 3 if r0 > c0 else 1; u = 3 if r1 < c1 else 1; x0, d = line(q[r0 + t:r1 - u]); items.append(("L", x0, d, r0 + (t if r0 > c0 else 0), r1 - (u if r1 < c1 else 0)))
    if not [c for c in items if c[0] == "L"] and cs == [0] and turn[st] < ang:   # rundum weich, keine Ecke
        t, _ = splprep(q.T, s=N * 0.25, per=True); return np.array(splev(np.linspace(0, 1, max(N // 4, 48), endpoint=False), t)).T
    # geschlossene Folge in Stützpunkte umsetzen
    real = [] if (cs == [0] and turn[st] < ang) else None
    if real is not None: items = items[1:]
    out = []; M = len(items)
    def on(it, i): return it[1] + it[2] * ((q[i] - it[1]) @ it[2])
    def corner(k):
        """Eckpunkt aus den angrenzenden Geraden"""
        i = items[k][1]; c = q[i]; A, B = items[k - 1], items[(k + 1) % M]
        la = A[0] == "L" and (A[4] % N) == (i % N); lb = B[0] == "L" and B[3] == i
        if la and lb:
            D = A[2][0] * B[2][1] - A[2][1] * B[2][0]
            if abs(D) > 0.15:
                x = A[1] + A[2] * (((B[1][0] - A[1][0]) * B[2][1] - (B[1][1] - A[1][1]) * B[2][0]) / D)
                if np.hypot(*(x - c)) < 6: return x
        if la: return on(A, i)
        if lb: return on(B, i)
        return c
    for k in range(M):
        A, B = items[k], items[(k + 1) % M]
        if A[0] == "E": pa = corner(k); ia = A[1]; ta = None; out.append(pa)
        else: pa = on(A, A[4]) if not (B[0] == "E" and B[1] % N == A[4] % N) else None; ia = A[4]; ta = A[2]
        if pa is None: continue                             # Gerade endet in der Ecke
        if A[0] == "L":
            if not (items[k - 1][0] == "E" and items[k - 1][1] == A[3]): pass
            out.append(pa)
        if B[0] == "E": pb = corner((k + 1) % M); ib = B[1]; tb = None
        else: pb = on(B, B[3]); ib = B[3]; tb = -B[2]
        ib = ib if ib > ia else ib + N
        if A[0] == "E" and B[0] == "L" and B[3] == A[1]: continue
        z = np.vstack([p, p])[ia:ib + 1].copy()
        if len(z) < 3: continue
        z[0], z[-1] = pa, pb
        if len(z) > 14:                                     # leichtes Rauschen glätten
            w = np.ones(len(z)); w[0] = w[-1] = 80; t, _ = splprep(z.T, w=w, s=len(z) * (0.10 if kind == "text" else (0.6 if big else 2.0))); z = np.array(splev(np.linspace(0, 1, len(z)), t)).T
        h = min(10, len(z) - 1); ta = ta if ta is not None else (z[h] - z[0]) / max(np.hypot(*(z[h] - z[0])), 1e-9); tb = tb if tb is not None else (z[-1 - h] - z[-1]) / max(np.hypot(*(z[-1 - h] - z[-1])), 1e-9)
        for P in fit(z, ta, tb, 0.8 if kind == "text" else (1.2 if big else 3.0)):
            L2 = np.hypot(*np.diff(P, axis=0).T).sum(); n2 = max(int(L2 / 4), 5); out += list(bez(P, np.linspace(0, 1, n2 + 1))[1:-1]); out.append(P[3]) if not (B[0] == "E" and np.allclose(P[3], pb)) else None
    o = np.array(out); keep = np.hypot(*(o - np.roll(o, 1, 0)).T) > 0.4; return o[keep]

parts = []
for k in range(1, n):
    if st[k, 4] < 60 or st[k, 3] < 60: continue            # „GAME DEVELOPMENT“ wird aus einer Schrift gesetzt
    x, y, w, h, area = st[k]; pad = 6
    reg = np.where(cv2.dilate((lab == k).astype(np.uint8), np.ones((5, 5)))[y - pad:y + h + pad, x - pad:x + w + pad] > 0, r[y - pad:y + h + pad, x - pad:x + w + pad], 255.0)
    dark = np.median(im[lab == k][:, 2]); cs = find_contours(reg, (255 + dark) / 2); loops = []
    for c in cs:
        p = c[:-1, ::-1] + [x - pad, y - pad]; A = 0.5 * np.sum(p[:, 0] * np.roll(p[:, 1], -1) - np.roll(p[:, 0], -1) * p[:, 1])
        if abs(A) < 25: continue
        if x == 263 and y == 934: p = p[np.hypot(p[:, 0] - 332, p[:, 1] - 968) > 15]       # Zacke der Vorlage glätten
        loops.append((abs(A), clean(p, "text" if x > 800 else "form", len(cs) > 5)))
    loops.sort(key=lambda t: -t[0]); parts.append({"id": k, "box": [int(v) for v in st[k]], "loops": [l[1].tolist() for l in loops]})

# ---------------------------------------------------------------- konstruierte Buchstaben (Maße aus der Vorlage)
def U(q): q = np.asarray(q, float); return (q / 0.65 + [1640, 900]) / 2
def rnd(pts):
    """Vieleck mit Eckradius je Punkt (x, y, r)"""
    o = []; n = len(pts); P = np.array([p[:2] for p in pts], float)
    for i in range(n):
        r = pts[i][2] if len(pts[i]) > 2 else 0; c = P[i]; a = P[i - 1] - c; b = P[(i + 1) % n] - c; a /= np.hypot(*a); b /= np.hypot(*b)
        if r <= 0: o.append(c); continue
        th = np.arccos(np.clip(a @ b, -1, 1)); d = r / np.tan(th / 2); m = a + b; m /= np.hypot(*m); z = c + m * r / np.sin(th / 2); s0 = c + a * d - z; s1 = c + b * d - z
        a0 = np.arctan2(s0[1], s0[0]); da = (np.arctan2(s1[1], s1[0]) - a0 + np.pi) % (2 * np.pi) - np.pi; k = max(int(abs(da) * r / 5), 4)
        o += [z + r * np.array([np.cos(a0 + da * t), np.sin(a0 + da * t)]) for t in np.linspace(0, 1, k + 1)]
    return U(o)
def path(start, segs):
    o = [np.array(start, float)]
    for g in segs:
        if len(g) == 2: o.append(np.array(g, float))
        else: o += list(bez(np.array([o[-1], g[0:2], g[2:4], g[4:6]], float), np.linspace(0, 1, 15))[1:])
    o = np.array(o); return U(o[np.hypot(*(o - np.roll(o, 1, 0)).T) > 0.3])
def R(dx):
    a = path((62, 237), [(146, 237), (188, 237, 210, 258, 210, 298), (210, 344), (210, 371, 199, 389, 178, 399), (217, 513), (166, 513), (132, 407), (111, 407), (111, 513), (62, 513)])
    b = path((111, 278), [(136, 278), (153, 278, 161, 286, 161, 303), (161, 342), (161, 359, 153, 367, 136, 367), (111, 367)]); d = np.array([dx / 1.3, 0]); return [a + d, b + d]
K = [path((1525, 237), [(1573, 237), (1573, 361), (1633, 237), (1685, 237), (1623, 366), (1689, 513), (1637, 513), (1591, 410), (1573, 440), (1573, 513), (1525, 513)])]
def ring(x0, y0, x1, y1, h, k):
    c = (x0 + x1) / 2; w = (x1 - x0) / 2
    return path((c, y0), [(c + w * k, y0, x1, y0 + h * (1 - k), x1, y0 + h), (x1, y1 - h), (x1, y1 - h * (1 - k), c + w * k, y1, c, y1), (c - w * k, y1, x0, y1 - h * (1 - k), x0, y1 - h), (x0, y0 + h), (x0, y0 + h * (1 - k), c - w * k, y0, c, y0)])
O = [ring(1160, 234, 1310, 516, 70, 0.60), ring(1209, 275, 1260, 475, 27, 0.60)]
S_ = [path((1842, 313), [(1842, 302), (1842, 258, 1816, 234, 1771, 234), (1725, 234, 1698, 260, 1698, 304), (1698, 331, 1708, 350, 1729, 368), (1779, 410), (1791, 420, 1797, 432, 1797, 447), (1797, 466, 1789, 475, 1772, 475), (1755, 475, 1746, 466, 1746, 447), (1746, 432), (1699, 432),
    (1699, 445), (1699, 491, 1726, 516, 1772, 516), (1818, 516, 1845, 491, 1845, 447), (1845, 419, 1835, 398, 1813, 379), (1763, 337), (1752, 328, 1746, 317, 1746, 303), (1746, 284, 1755, 274, 1771, 274), (1787, 274, 1795, 284, 1795, 303), (1795, 313)])]
def G(dx): return [rnd([(x + dx, y, r) for x, y, r in [(64, 575, 58), (272, 575, 6.4), (272, 613, 6.4), (106, 613, 27), (106, 721, 27), (234, 721, 13), (234, 682, 0), (155, 682, 6.4), (155, 650, 6.4), (272, 650, 6.4), (272, 758, 34), (64, 758, 58)]])]
M_ = [rnd([(309, 575, 20), (380, 575, 17), (445, 726, 6.4), (510, 575, 17), (580, 575, 20), (580, 758, 6.4), (540, 758, 6.4), (540, 608, 6.4), (473, 758, 17), (417, 758, 17), (350, 608, 6.4), (350, 758, 6.4), (309, 758, 6.4)])]
N_ = [rnd([(617, 575, 20), (683, 575, 17), (793, 723, 6.4), (793, 575, 6.4), (834, 575, 6.4), (834, 758, 20), (767, 758, 17), (658, 610, 6.4), (658, 758, 6.4), (617, 758, 6.4)])]
def V(q): return (np.asarray(q, float) / 0.8 + 440) / 2 + [0, 230]
def wave():
    B = [(70, 961), (105, 905, 170, 822, 243, 773), (255, 790, 268, 805, 283, 817), (205, 853, 130, 905, 70, 961)]; o = [np.array(B[0], float)]
    for g in B[1:]: o += list(bez(np.array([o[-1], g[0:2], g[2:4], g[4:6]], float), np.linspace(0, 1, 26))[1:])
    return [V(np.array(o[:-1]))]
neu = {(263, 934): wave(), (868, 633): R(0), (1855, 633): R(1282), (1994, 633): K, (1713, 631): O, (2127, 631): S_, (870, 893): G(0), (1058, 893): M_, (1295, 893): N_, (1489, 893): G(805)}
for p in parts:
    k = min(neu, key=lambda q: abs(q[0] - p["box"][0]) + abs(q[1] - p["box"][1])) if neu else None
    if k and abs(k[0] - p["box"][0]) + abs(k[1] - p["box"][1]) < 6: p["loops"] = [l.tolist() for l in neu.pop(k)]
assert not neu, neu.keys()
json.dump({"size": [im.shape[1], im.shape[0]], "parts": parts}, open("teile.json", "w"))
S = 2; o = np.full((im.shape[0] * S // 1, im.shape[1] * S, 3), 255, np.uint8)
for p in parts: cv2.fillPoly(o, [np.round(np.array(l) * S * 16).astype(np.int32) for l in p["loops"]], (90, 40, 20), cv2.LINE_AA, 4)
cv2.imwrite("/tmp/tr.png", o[900:2320, 440:4560]); src = cv2.resize(im, None, fx=S, fy=S, interpolation=cv2.INTER_CUBIC); d = src.copy(); d[..., 2] = o[..., 2]; cv2.imwrite("/tmp/trd.png", np.dstack([src[..., 2], src[..., 2], o[..., 2]])[900:2320, 440:4560]); print(len(parts), [len(p["loops"]) for p in parts])
