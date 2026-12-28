"""Gescannte Pflanzen (Poly Haven, CC0) fürs Spiel aufbereiten.
Jedes Blatt des Scans wird zu einem kleinen gebogenen Streifen mit Freistellung, Stämme und Äste werden vereinfacht.
Für die Ferne bleiben weniger, dafür größere Blätter übrig: Die Krone wirkt gleich dicht, braucht aber kaum noch Dreiecke.
Maßstab im Spiel: 1 Einheit = 2 m.
Aufruf: python3 tools/echt/pflanzen.py [name …]  ->  $VEG/netz/<name>_<stufe>.bin, danach tools/echt/bake.gd"""
import ctypes, json, os, sys
import numpy as np
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter
from meshoptimizer._loader import lib as _lib
sys.path.insert(0, os.path.dirname(__file__))
from gl import lies, inseln

VEG = os.environ.get('VEG', '/home/claude/veg')
rng = np.random.default_rng(5)


class Teil:
    """Punkte mit allem, was der Shader braucht. C: Verschattung, Zufall je Blatt, 255, 255. W: Flattern 0..1, Phase"""
    def __init__(s, P, N, U, F, C=None, W=None):
        s.P, s.N, s.U, s.F = P.astype('f4'), N.astype('f4'), U.astype('f4'), F.astype('i4')
        n = len(P)
        s.C = np.full((n, 4), 255, 'u1') if C is None else C
        s.W = np.zeros((n, 2), 'f4') if W is None else W

    @staticmethod
    def kette(l):
        o = np.cumsum([0] + [len(t.P) for t in l])
        return Teil(*[np.concatenate([getattr(t, k) for t in l]) for k in 'PNU'], np.concatenate([t.F + a for t, a in zip(l, o)]),
                    np.concatenate([t.C for t in l]), np.concatenate([t.W for t in l]))

    def lage(s, sc=1.0, rot=0.0, weg=(0, 0, 0), kipp=(0, 0)):
        c, q = np.cos(rot), np.sin(rot)
        R = np.array([[c, 0, q], [0, 1, 0], [-q, 0, c]], 'f4')
        a, b = kipp
        R = R @ np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]], 'f4') @ np.array([[np.cos(b), -np.sin(b), 0], [np.sin(b), np.cos(b), 0], [0, 0, 1]], 'f4')
        return Teil((s.P * np.asarray(sc, 'f4')) @ R.T + np.asarray(weg, 'f4'), s.N @ R.T, s.U, s.F, s.C.copy(), s.W.copy())


def schweissen(P, N, U, F):
    k = np.concatenate([np.round(P * 5000), np.round(N * 40), np.round(U * 4096)], 1).astype('i4')
    _, i, u = np.unique(k, axis=0, return_index=True, return_inverse=True)
    return P[i], N[i], U[i], u.ravel()[F]


_v = ctypes.c_void_p
_z = ctypes.c_size_t
_lib.meshopt_simplifyWithAttributes.argtypes = [_v, _v, _z, _v, _z, _z, _v, _z, _v, _z, _v, _z, ctypes.c_float, ctypes.c_uint, _v]
_lib.meshopt_simplifyWithAttributes.restype = _z


def _mo(P, A, w, F, ziel, fehler, opt):
    I = np.ascontiguousarray(F, 'u4').ravel().copy()
    d = np.zeros_like(I)
    P = np.ascontiguousarray(P, 'f4')
    A = np.ascontiguousarray(A, 'f4')
    w = np.array(w, 'f4')
    n = _lib.meshopt_simplifyWithAttributes(d.ctypes.data, I.ctypes.data, len(I), P.ctypes.data, len(P), 12, A.ctypes.data, 4 * A.shape[1], w.ctypes.data, len(w), None, int(ziel) * 3, fehler, opt, None)
    return d[:n].reshape(-1, 3).astype('i4')


def einfach(P, N, U, F, ziel, fehler=0.03, naht=True):
    """Dreiecke zusammenfassen, UV und Normalen zählen mit. Reicht das nicht, dürfen auch UV-Nähte verschmelzen;
    danach bekommt jede Ecke wieder die UV, die zu ihrem Dreieck passt."""
    P, N, U, F = schweissen(P, N, U, F)
    F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]
    if len(F) > ziel:
        G = _mo(P, np.concatenate([N, U * 3.0], 1), [.2, .2, .2, .5, .5], F, ziel, fehler, 0)
        if naht and len(G) > ziel * 1.25:
            _, i, u = np.unique(np.round(P * 5000).astype('i4'), axis=0, return_index=True, return_inverse=True)
            u = u.ravel()
            H = u[F]
            H = H[(H[:, 0] != H[:, 1]) & (H[:, 1] != H[:, 2]) & (H[:, 0] != H[:, 2])]
            H = _mo(P[i], N[i], [.15, .15, .15], H, ziel, fehler * 3, 0)
            gl = [[] for _ in i]
            for v, k in enumerate(u):
                gl[k].append(v)
            G = np.zeros_like(H)
            for t, (x, y, z) in enumerate(H):
                bk = 9e9
                for p in gl[x][:5]:
                    for q in gl[y][:5]:
                        e = abs(U[p] - U[q]).sum()
                        if e >= bk:
                            continue
                        for r in gl[z][:5]:
                            k = e + abs(U[p] - U[r]).sum() + abs(U[q] - U[r]).sum()
                            if k < bk:
                                bk = k; G[t] = p, q, r
        F = G
    b, F = np.unique(F, return_inverse=True)
    return P[b], N[b], U[b], F.reshape(-1, 3)


def blaetter(P, N, U, F, holz):
    """Jede Insel (ein Blatt oder Zweiglein) als Fläche 2. Grades: Rechteck in UV und Raumkurve"""
    k, l = inseln(P, F)
    o = np.argsort(l, kind='stable')
    s = np.searchsorted(l[o], np.arange(k + 1))
    baum = cKDTree(holz[::max(1, len(holz) // 60000)]) if holz is not None and len(holz) else None
    r = []
    for i in range(k):
        f = F[o[s[i]:s[i + 1]]]
        v = np.unique(f)
        if len(v) < 3:
            continue
        p, u = P[v].astype('f8'), U[v].astype('f8')
        um, pm = u.mean(0), p.mean(0)
        A, _, rk, _ = np.linalg.lstsq(np.c_[u - um, np.ones(len(u))], p - pm, rcond=None)
        if rk < 3:
            continue
        M = A[:2] @ A[:2].T
        w, V = np.linalg.eigh(M)
        if w[0] < 1e-12:
            continue
        L = np.sqrt(w)[:, None] * V.T                      # UV -> ebene Meter
        q = (u - um) @ L.T
        w2, V2 = np.linalg.eigh(q.T @ q)
        q = q @ V2[:, ::-1]                                # x = lange Achse
        a, b = q.min(0), q.max(0)
        zu_uv = lambda x, D=V2[:, ::-1].T @ np.linalg.inv(L).T, m0=um: x @ D + m0
        B = np.c_[np.ones(len(q)), q, q[:, 0] ** 2, q[:, 0] * q[:, 1], q[:, 1] ** 2] if len(q) >= 10 else np.c_[np.ones(len(q)), q]
        K, *_ = np.linalg.lstsq(B, p, rcond=None)
        nn = N[v].mean(0)
        r.append((a, b, K, zu_uv, nn, pm))
    # Ansatz: das Ende, das dem Holz näher ist
    if baum is not None and r:
        e0 = np.array([_ort(x, np.array([[x[0][0], 0.0]]))[0] for x in r])
        e1 = np.array([_ort(x, np.array([[x[1][0], 0.0]]))[0] for x in r])
        um = baum.query(e0)[0] > baum.query(e1)[0]
    else:
        um = np.array([_ort(x, np.array([[x[0][0], 0.0]]))[0][1] > _ort(x, np.array([[x[1][0], 0.0]]))[0][1] for x in r])
    return [(*x, bool(m)) for x, m in zip(r, um)]


def _ort(x, q):
    K = x[2]
    B = np.c_[np.ones(len(q)), q, q[:, 0] ** 2, q[:, 0] * q[:, 1], q[:, 1] ** 2][:, :len(K)]
    return B @ K


def streifen(bl, teile=1, anteil=1.0, stark=0.9, quer=1, deckel=1.35):
    """aus den Blättern Streifen bauen; nur ein Anteil bleibt, der wächst zum Ausgleich"""
    n = len(bl)
    nimm = rng.permutation(n)[:max(1, int(round(n * anteil)))]
    g = (1.0 / anteil) ** (0.5 * stark)
    P, N, U, F, C, W = [], [], [], [], [], []
    o = 0
    Q = quer + 1
    lang = np.array([b[1][0] - b[0][0] for b in bl])
    kappe = np.percentile(lang, 90) * deckel            # große Blätter wachsen nicht noch weiter
    g0 = g
    for i in nimm:
        a, b, K, zu, nn, pm, um = bl[i]
        g = max(1.0, min(g0, kappe / max(lang[i], 1e-6)))
        t = np.linspace(0, 1, teile + 1)
        y = np.linspace(0, 1, Q)
        q = np.array([[a[0] + (b[0] - a[0]) * s, a[1] + (b[1] - a[1]) * h] for s in t for h in y])
        p = _ort(bl[i], q)
        fuss = _ort(bl[i], np.array([[b[0] if um else a[0], 0.0]]))[0]
        p = fuss + (p - fuss) * g
        m = np.zeros_like(p)
        f = []
        for s in range(teile):
            for h in range(quer):
                j = s * Q + h
                f += [[j, j + 1, j + Q + 1], [j, j + Q + 1, j + Q]]
        f = np.array(f)
        c = np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]])
        for e in range(3):
            np.add.at(m, f[:, e], c)
        m /= np.linalg.norm(m, axis=1, keepdims=True) + 1e-12
        if (m * nn).sum() < 0:
            m, f = -m, f[:, ::-1]
        P.append(p); N.append(m); U.append(zu(q)); F.append(f + o)
        z = rng.random()
        w = np.repeat(t[::-1] if um else t, Q)
        W.append(np.c_[w, np.full(len(p), z)])
        C.append(np.tile(np.array([255, int(z * 255), 255, 255], 'u1'), (len(p), 1)))
        o += len(p)
    return Teil(*map(np.concatenate, (P, N, U, F, C, W)))


def verschatten(laub, holz, flach=0.35, k=0.8, boden=0.38):
    """Licht in der Krone: Blattmasse in ein Gitter, dann aus 13 Richtungen nach außen aufsummieren"""
    P = laub.P
    lo, hi = P.min(0) - .05, P.max(0) + .05
    n = 40
    h = (hi - lo).max() / n
    dim = np.maximum(3, np.ceil((hi - lo) / h).astype(int) + 2)
    t = P[laub.F]
    ar = np.linalg.norm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), axis=1) / 2
    m = t.mean(1)
    D = np.zeros(dim)
    np.add.at(D, tuple(((m - lo) / h).astype(int).T), ar * .5)
    D = gaussian_filter(D / h ** 2, .8)
    r = [(0, 1, 0), (1, 1, 0), (-1, 1, 0), (0, 1, 1), (0, 1, -1), (1, 0, 0), (-1, 0, 0), (0, 0, 1), (0, 0, -1), (1, 1, 1), (-1, 1, 1), (1, 1, -1), (-1, 1, -1)]
    L = np.zeros(dim)
    S = 0
    for d in r:
        d = np.array(d)
        T = np.zeros(dim)
        for s in range(1, n):
            q = D
            z = np.zeros(dim)
            a = [slice(max(0, -e * s), dim[i] - max(0, e * s)) for i, e in enumerate(d)]
            b = [slice(max(0, e * s), dim[i] - max(0, -e * s)) for i, e in enumerate(d)]
            if any(x.stop <= x.start for x in a):
                break
            z[tuple(a)] = q[tuple(b)]
            T += z * np.linalg.norm(d)
        g = 1.6 if d[1] > 0 else .8
        L += g * np.exp(-T * k)
        S += g
    L /= S
    L /= np.percentile(L[D > D.max() * .02], 97)
    def an(Q):
        i = np.clip(((Q - lo) / h).astype(int), 0, dim - 1)
        return np.clip(L[tuple(i.T)], boden, 1.0)
    for x in (laub, holz):
        if x is not None:
            x.C[:, 0] = (an(x.P) * 255).astype('u1')
    # Normalen etwas zur Außenseite der Krone drehen: ruhigeres Licht
    c = np.array([(lo[0] + hi[0]) / 2, lo[1] + (hi[1] - lo[1]) * .35, (lo[2] + hi[2]) / 2])
    aus = (P - c) / (hi - lo)
    aus[:, 1] += .15
    aus /= np.linalg.norm(aus, axis=1, keepdims=True) + 1e-9
    sg = np.sign((laub.N * aus).sum(1, keepdims=True)); sg[sg == 0] = 1
    q = laub.N * sg * (1 - flach) + aus * flach
    laub.N = (q / (np.linalg.norm(q, axis=1, keepdims=True) + 1e-9)).astype('f4')


def holz_teil(l, ziel, mind=0.0, fehler=0.02, nah=False):
    """Holz: nur die größten Äste (je Ast sind mindestens ein paar Dreiecke nötig), Rest vereinfachen"""
    teile, gr = [], []
    for j, (P, N, U, F) in enumerate(l):
        k, i = inseln(P, F)
        c = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])
        fl = np.bincount(i, np.linalg.norm(c, axis=1), k)
        teile.append((i, fl))
        gr += [(f, j, q) for q, f in enumerate(fl)]
    gr.sort(reverse=True)
    n = max(3, int(ziel / 14))
    grenze = gr[min(n, len(gr)) - 1][0]
    da = sum(g[0] for g in gr[:n])
    out = []
    for (P, N, U, F), (i, fl) in zip(l, teile):
        f = F[fl[i] >= grenze]
        if len(f) == 0:
            out.append(None); continue
        # dicke Teile bekommen mehr
        z = max(40, int(ziel * (.35 * fl[fl >= grenze].sum() / da + .65 * (fl >= grenze).sum() / min(n, len(gr))))) if len(l) > 1 else ziel
        out.append(Teil(*einfach(P, N, U, f, z, fehler, not (nah and len(fl) == 1))))      # nahe Stämme behalten ihre UV-Nähte
    return out


def speichere(name, stufe, fl):
    """fl = [(Material, Teil)]"""
    os.makedirs(VEG + '/netz', exist_ok=True)
    kopf, daten, o = [], [], 0
    for mat, t in fl:
        e = {'mat': mat, 'v': len(t.P), 'i': int(t.F.size), 'o': o}
        b = b''.join([t.P.astype('<f4').tobytes(), t.N.astype('<f4').tobytes(), t.U.astype('<f4').tobytes(), t.W.astype('<f4').tobytes(), t.C.tobytes(), t.F[:, ::-1].astype('<i4').tobytes()])   # Godot: im Uhrzeigersinn
        kopf.append(e); daten.append(b); o += len(b)
    open(f'{VEG}/netz/{name}_{stufe}.bin', 'wb').write(b''.join(daten))
    json.dump(kopf, open(f'{VEG}/netz/{name}_{stufe}.json', 'w'))
    alle = np.concatenate([t.P for _, t in fl])
    print(f'{name}_{stufe}', {m: len(t.F) for m, t in fl}, 'Größe', (alle.max(0) - alle.min(0)).round(2), 'unten', alle[:, 1].min().round(2), flush=True)


# ---------------------------------------------------------------- Bäume
# Quelle, Objekt, Laub-Material, Holz-Materialien, Höhe im Spiel, [(Anteil Blätter, Teile je Blatt, Dreiecke Holz, kleinster Zweig in m)]
BAUM = {
    'schirm': ('jacaranda_tree', '_LOD0', 'leaves', ['branches', 'trunk'], 7.4, [(.46, 1, 15000, .5), (.12, 1, 3200, 1.4), (.045, 1, 700, 3.0), (.0115, 1, 130, 5.0)]),
    'weide': ('tree_small_02', '_LOD0', 'leaves', ['branches', 'trunk'], 6.0, [(.85, 1, 8000, .10), (.21, 1, 2200, .3), (.075, 1, 500, .8), (.018, 1, 120, 1.6)]),
    'tanne': ('fir_sapling_medium', '_a_', 'twigs', ['branches', 'dead'], 7.6, [(.42, 1, 5000, .1), (.13, 1, 1600, .5), (.062, 1, 320, 1.2), (.0145, 1, 90, 2.4)]),
    'tanne2': ('fir_sapling_medium', '_c_', 'twigs', ['branches', 'dead'], 5.4, [(.42, 1, 3600, .1), (.14, 1, 1200, .5), (.070, 1, 280, 1.2), (.017, 1, 80, 2.4)]),
    'oliv': ('island_tree_02', '_LOD0', 'leaves', ['island_tree_02_branches', 'island_tree_02'], 5.2, [(.95, 1, 14000, .06), (.24, 1, 3600, .15), (.075, 1, 800, .4), (.018, 1, 170, .8)]),
}


def baum(name):
    q, ob, lm, hm, hoch, stufen = BAUM[name]
    d = [x for x in lies(q) if ob in x[0]]
    laub = [x for x in d if lm in x[1]]
    holz = [x for x in d if lm not in x[1]]
    a = np.concatenate([x[2] for x in d])
    fuss = np.concatenate([x[2] for x in holz])
    fuss = fuss[fuss[:, 1] < a[:, 1].min() + .3]
    c = np.array([fuss[:, 0].mean(), 0, fuss[:, 2].mean()])
    s = hoch / a[:, 1].max()
    hp = np.concatenate([x[2] for x in holz])
    bl = sum([blaetter(x[2], x[3], x[4], x[5], hp) for x in laub], [])
    # winzige Blätter zählen nicht einzeln
    fl = np.array([np.prod(b[1] - b[0]) for b in bl])
    bl = [b for b, f in zip(bl, fl) if f > np.median(fl) * .12]
    print(name, 'Blätter', len(bl), 'Faktor', round(s, 2))
    for i, (ant, teile, zh, mind) in enumerate(stufen):
        L = streifen(bl, teile, ant, 1.0, 1, (1.35, 1.8, 3.6, 7.0)[i])
        L = L.lage(s, 0, -c * s)
        H = [(x[1], h.lage(s, 0, -c * s)) for x, h in zip(holz, holz_teil([x[2:] for x in holz], zh, mind, .02 if i == 0 else .06, i == 0)) if h is not None]
        verschatten(L, None, .35 if i == 0 else .5)
        for _, h in H:
            h.W[:, 0] = 0
        T = Teil.kette([h for _, h in H]); tmp = L.C.copy(); verschatten(L, T, 0.0); L.C[:] = tmp
        o = 0
        for _, h in H:
            h.C[:, 0] = T.C[o:o + len(h.P), 0]; o += len(h.P)
        speichere(name, i, [('laub', L)] + [(m, h) for m, h in H])


def leuchtbaum():
    """Hängebaum: Holz des Jacaranda, lichte Krone und lange Ranken aus Farnwedeln"""
    d = lies('jacaranda_tree')
    laub = [x for x in d if 'leaves' in x[1]]; holz = [x for x in d if 'leaves' not in x[1]]
    a = np.concatenate([x[2] for x in d]); fuss = np.concatenate([x[2] for x in holz]); fuss = fuss[fuss[:, 1] < a[:, 1].min() + .3]
    c = np.array([fuss[:, 0].mean(), 0, fuss[:, 2].mean()]); s = 6.6 / a[:, 1].max()
    bl = blaetter(*laub[0][2:], np.concatenate([x[2] for x in holz]))
    # Aufhängepunkte: Enden der Zweige, gleichmäßig über die Krone, unten und außen bevorzugt
    p = (np.array([_ort(b, np.array([[b[1][0] if b[6] else b[0][0], 0.0]]))[0] for b in bl]) - c) * s
    ra = np.hypot(p[:, 0], p[:, 2])
    p = p[(ra > .9) & (p[:, 1] > 2.6)]
    z = np.random.default_rng(21)
    w = [b for b in blaetter(*[x for x in lies('fern_02') if '_b' in x[0]][0][2:], None)]
    w = max(w, key=lambda b: b[1][0] - b[0][0])                     # längster Wedel des Farns
    q0, q1, zu, um = w[0], w[1], w[3], w[6]
    for stufe, (n, br, teile, ant, zh, mind) in enumerate(((520, .115, 3, .10, 13000, .5), (260, .17, 2, .045, 2600, 1.4), (105, .30, 1, .016, 600, 3.0), (44, .52, 1, .005, 130, 5.0))):
        wahl = []
        for i in z.permutation(len(p)):
            if all(np.hypot(*(p[i] - x)[[0, 2]]) > .75 / np.sqrt(n / 100) * .62 for x in wahl[-400:]):
                wahl.append(p[i])
            if len(wahl) >= n:
                break
        P, N, U, F, C, W = [], [], [], [], [], []
        o = 0
        for x in wahl:
            L = min(z.uniform(1.0, 3.6) * (.75 + .12 * np.hypot(x[0], x[2])), x[1] - z.uniform(.5, 1.3))
            if L < .5:
                continue
            y = 0.0
            ph = z.random(); a0 = z.uniform(0, 6.28); k = 0
            aus = np.array([x[0], 0, x[2]]) / (np.hypot(x[0], x[2]) + 1e-6)
            while y < L:
                l = min(1.25 * z.uniform(.85, 1.1), L - y + .25)
                an = a0 + k * 2.1; sd = np.array([np.cos(an), 0, np.sin(an)])
                t = np.linspace(0, 1, teile + 1)
                for j, u in enumerate(t):
                    yy = y + l * u
                    mitte = x + np.array([0, -yy, 0]) + aus * .10 * np.sin(min(1, yy / 1.2) * 1.57) + sd[[2, 1, 0]] * .03 * np.sin(yy * 3 + ph * 6)
                    lu = 1 - u if um else u
                    for e in (0, 1):
                        P.append(mitte + sd * br * (e - .5) * (1 - .25 * yy / L)); N.append(aus * .8 + [0, .6, 0])
                        U.append(zu(np.array([[q0[0] + (q1[0] - q0[0]) * lu, q0[1] + (q1[1] - q0[1]) * e]]))[0]); W.append([min(1, yy / 2.2), ph])
                        C.append([int(255 * np.clip(.62 + .38 * yy / L, 0, 1)), int(ph * 255), 255, int(255 * np.clip(1 - yy / L, 0, 1))])
                    if j:
                        g = o + j * 2; F += [[g - 2, g - 1, g + 1], [g - 2, g + 1, g]]
                o = len(P); y += l * .82; k += 1
        N = np.array(N); N /= np.linalg.norm(N, axis=1, keepdims=True)
        R = Teil(np.array(P), N, np.array(U), np.array(F), np.array(C, 'u1'), np.array(W, 'f4'))
        K = streifen(bl, 1, ant, 1.0, 1, (1.4, 2.0, 3.2, 6.0)[stufe]).lage(s, 0, -c * s)
        verschatten(K, None, .4)
        H = [(x[1], h.lage(s, 0, -c * s)) for x, h in zip(holz, holz_teil([x[2:] for x in holz], zh, mind, .02 if stufe == 0 else .06, stufe == 0)) if h is not None]
        for _, h in H:
            h.C[:, 0] = np.clip(255 * (.55 + .45 * np.hypot(h.P[:, 0], h.P[:, 2]) / 3), 0, 255).astype('u1')
        speichere('leucht', stufe, [('ranke', R), ('laub', K)] + H)


def kohlebaum():
    """verbrannter Baum: Stamm und nur die Äste, die wirklich zusammenhängen (ohne Laub fielen lose Zweige auf)"""
    from scipy.spatial import cKDTree
    q, ob, lm, hm, hoch, _ = BAUM['oliv']
    d = [x for x in lies(q) if ob in x[0] and lm not in x[1]]
    a = np.concatenate([x[2] for x in d]); s = hoch * .94 / a[:, 1].max()
    f = a[a[:, 1] < a[:, 1].min() + .3]; c = np.array([f[:, 0].mean(), 0, f[:, 2].mean()])
    P, I, FL, o = [], [], [], 0
    for _, _, p, N, U, F in d:
        k, i = inseln(p, F); vi = np.full(len(p), -1); vi[F.ravel()] = np.repeat(i, 3)
        fl = np.bincount(i, np.linalg.norm(np.cross(p[F[:, 1]] - p[F[:, 0]], p[F[:, 2]] - p[F[:, 0]]), axis=1), k)
        P.append(p[vi >= 0]); I.append(vi[vi >= 0] + o); FL.append(fl); o += k
    P = np.concatenate(P); I = np.concatenate(I); FL = np.concatenate(FL)
    e = cKDTree(P).query_pairs(.035, output_type='ndarray'); e = np.unique(np.sort(I[e], 1), axis=0); e = e[e[:, 0] != e[:, 1]]
    nb = [[] for _ in FL]
    for x, y in e: nb[x].append(y); nb[y].append(x)
    eltern = {int(FL.argmax()): -1}; reihe = [int(FL.argmax())]
    for x in reihe:
        for y in nb[x]:
            if y not in eltern: eltern[y] = x; reihe.append(y)
    print('kohlebaum: Äste', len(FL), 'hängen am Stamm', len(eltern))
    for i, (zahl, ziel) in enumerate(((90, 9000), (34, 2200), (14, 600), (9, 170))):
        nimm = set()
        for x in sorted(eltern, key=lambda x: -FL[x]):
            if len(nimm) >= zahl: break
            while x != -1 and x not in nimm: nimm.add(x); x = eltern[x]
        fl, o = [], 0
        ges = sum(FL[x] for x in nimm)
        for _, m, p, N, U, F in d:
            k, j = inseln(p, F); w = np.isin(j + o, list(nimm)); an = FL[o:o + k][np.isin(np.arange(k) + o, list(nimm))]; o += k
            if not w.any(): continue
            t = Teil(*einfach(p, N, U, F[w], max(60, int(ziel * (.45 * an.sum() / ges + .55 * len(an) / len(nimm)))), .02 if i == 0 else .05)).lage(s, 0, -c * s)
            t.C[:, 0] = 255
            fl.append((m, t))
        speichere('kohlebaum', i, fl)


def massiv(name, q, hoch, stufen, mats=None):
    """dicke Blätter und Stämme als Geometrie; je Material eine Fläche"""
    d = lies(q)
    a = np.concatenate([x[2] for x in d]); s = hoch / a[:, 1].max()
    f = a[a[:, 1] < a[:, 1].min() + .08 * a[:, 1].max()]; c = np.array([f[:, 0].mean(), a[:, 1].min(), f[:, 2].mean()])
    for i, st in enumerate(stufen):
        fl = []
        for (n, m, P, N, U, F), z in zip(d, st):
            t = Teil(*einfach((P - c) * s, N, U, F, z, .02 if i == 0 else .08))
            t.C[:, 0] = np.clip(255 * (.6 + .4 * np.clip(t.P[:, 1] / hoch * 1.5, 0, 1)), 0, 255).astype('u1')
            fl.append((m, t))
        speichere(name, i, fl)


# ---------------------------------------------------------------- Unterholz
def quelle(q, ob):
    return [x for x in lies(q) if ob in x[0]]


def pflanze(q, ob, sc, fern=None, teile=4, quer=2, anteil=1.0, dicht=None):
    """eine gescannte Pflanze als Streifen; Stängel bleiben Geometrie"""
    out = []
    for n, m, P, N, U, F in quelle(q, ob):
        P = P - np.array([P[:, 0].mean(), 0, P[:, 2].mean()])
        out.append((m, P * sc, N, U, F))
    return out


def buschbau(name, liste, *stufen, schatten=.35, mat='laub'):
    """liste = [(Quelle, Objekt, Maßstab, Drehung, (x, z))]; Stufen = (Anteil, Teile, quer, Dreiecke je Stängel)"""
    for stufe, (ant, teile, quer, rest) in enumerate(stufen):
        alles = []
        for q, ob, sc, rot, weg in liste:
            for n, m, P, N, U, F in quelle(q, ob):
                P = P - np.array([P[:, 0].mean(), 0, P[:, 2].mean()])
                k, i = inseln(P, F)
                gz = np.bincount(i)
                # Blätter zeigen in eine Richtung, Stängel sind Röhren: Dort heben sich die Flächennormalen auf
                c = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])
                fl = np.linalg.norm(c, axis=1)
                r = np.stack([np.bincount(i, c[:, e], k) for e in range(3)], 1)
                stiel = np.linalg.norm(r, axis=1) < .40 * np.bincount(i, fl, k)
                b = F[~stiel[i]]
                if len(b):
                    bl = blaetter(P, N, U, b, P[F[stiel[i]]].reshape(-1, 3) if stiel.any() else None)
                    alles.append(streifen(bl, teile, ant, .8, quer).lage(sc, rot, (weg[0], -.01, weg[1])))
                if stiel.any() and rest > 0:
                    h = holz_teil([(P, N, U, F[stiel[i]])], rest, 0, .05)[0]
                    if h is not None:
                        alles.append(h.lage(sc, rot, (weg[0], -.01, weg[1])))
        T = Teil.kette(alles)
        verschatten(T, None, schatten if stufe == 0 else .5, .7, .45)
        speichere(name, stufe, [(mat, T)])


def kreis(q, obs, n, r, sc, sd=0, strecke=.25):
    z = np.random.default_rng(sd)
    return [(q, obs[i % len(obs)], np.asarray(sc) * z.uniform(1 - strecke, 1 + strecke), z.uniform(0, 6.28), (np.cos(i * 2.4 + sd) * r * np.sqrt((i + .3) / n), np.sin(i * 2.4 + sd) * r * np.sqrt((i + .3) / n))) for i in range(n)]


BUSCH = {
    'farn': lambda: buschbau('farn', [('fern_02', '_b', .92, 0, (0, 0)), ('fern_02', '_c', .74, 2.1, (.10, .06))], (1, 6, 2, 0), (1, 3, 1, 0), (.55, 1, 1, 0)),
    'gross': lambda: buschbau('gross', [('anthurium_botany_01', '_01_a', .95, 0, (0, 0)), ('anthurium_botany_01', '_01_b', .95, 1.9, (.12, -.08)), ('anthurium_botany_01', '_01_c', .8, 4.2, (-.12, .1))], (1, 8, 4, 0), (1, 4, 2, 0), (.7, 2, 1, 0)),
    'strauch': lambda: buschbau('strauch', [('searsia_lucida', '_d_', .72, 0, (0, 0)), ('searsia_lucida', '_e_', .74, 2.0, (.22, .16)), ('searsia_lucida', '_e_', .66, 4.1, (-.24, .10)), ('searsia_lucida', '_e_', .60, 5.2, (.02, -.22))], (.42, 1, 1, 60), (.12, 1, 1, 0), (.017, 1, 1, 0)),
    'bluete': lambda: buschbau('bluete', kreis('periwinkle_plant', ['_01_', '_02_', '_03_', '_02_', '_04_', '_05_', '_01_'], 20, .40, 1.55, 3), (1, 1, 1, 20), (.45, 1, 1, 0), (.075, 1, 1, 0)),
    'beere': lambda: buschbau('beere', [('shrub_02', '_a', .62, 0, (0, 0)), ('shrub_02', '_c', .62, 1.6, (.05, .1)), ('shrub_02', '_d', .66, 3.3, (-.1, 0)), ('shrub_02', '_b', .66, 4.9, (.08, -.1))], (1, 3, 1, 90), (.75, 1, 1, 0), (.19, 1, 1, 0)),
    'halm': lambda: buschbau('halm', kreis('grass_medium_02', ['_e', '_d', '_e', '_c'], 9, .28, 1.45, 1), (.8, 4, 1, 0), (.40, 2, 1, 0), (.11, 1, 1, 0), schatten=.6),
}

def fels(name, q, ob, breit, stufen=(2600, 700, 160), tief=.14):
    """Findling: Boden leicht versenkt, Verschattung nur nach Höhe"""
    d = quelle(q, ob)
    P = np.concatenate([x[2] for x in d]); lo, hi = P.min(0), P.max(0)
    s = breit / max(hi[0] - lo[0], hi[2] - lo[2])
    for i, z in enumerate(stufen):
        t = Teil(*einfach(*d[0][2:], z, .05))
        t.P = (t.P - [(lo[0] + hi[0]) / 2, lo[1] + (hi[1] - lo[1]) * tief, (lo[2] + hi[2]) / 2]).astype('f4') * s
        h = np.clip(t.P[:, 1] / (.35 * breit), 0, 1)
        t.C[:, :3] = (110 + 145 * h).astype('u1')[:, None]
        speichere(name, i, [('fels', t)])


# ---------------------------------------------------------------- Rasen
# Horste in der Textur von grass_medium_01 (2048 Pixel): x0, y0, x1, y1
HORST = [(410, 1520, 973, 1793), (1210, 1546, 1690, 1751), (58, 1783, 410, 2000), (486, 1815, 1024, 2010), (1178, 1764, 1619, 2034)]


def horste(n, breit, streu, neig, sd, seg=1, je=3):
    """je = so viele gekreuzte Karten bilden einen Horst und verschwinden gemeinsam; die Halme fallen nach außen"""
    z = np.random.default_rng(sd)
    P, N, U, F, C, W = [], [], [], [], [], []
    m = n // je; n = m * je
    ord_ = z.permutation(m)
    gr = z.uniform(.62, 1.25, m); dreh = z.uniform(0, 6.283, m); ruf = z.random(m)
    for i in range(n):
        g_, e_ = divmod(i, je)
        x0, y0, x1, y1 = HORST[z.integers(5)]
        b = breit * gr[g_] * z.uniform(.85, 1.15) * (x1 - x0) / 480
        h = b * (y1 - y0) / (x1 - x0) * z.uniform(.9, 1.25)
        # gleichmäßig über die Kachel verteilt (R2-Folge)
        p = np.array([(.5 + (g_ + 1) * .7548777) % 1 - .5, 0, (.5 + (g_ + 1) * .5698403) % 1 - .5]) * streu
        a = dreh[g_] + e_ * 6.283 / je + z.uniform(-.35, .35)
        s = np.array([np.cos(a), 0, np.sin(a)]); q = np.array([-s[2], 0, s[0]])
        p = p + q * b * z.uniform(.04, .22) + s * b * z.uniform(-.12, .12)
        k = z.uniform(.15, 1.0) * neig
        sp = z.integers(2)
        o = len(P) * (2 * seg + 2)
        pp, uu = [], []
        for j in range(seg + 1):
            t = j / seg
            auf = p + np.array([0, h * t * np.cos(k * t) - .012, 0]) + q * h * np.sin(k * t) * t
            for e in (0, 1):
                pp.append(auf + s * b * (e - .5))
                uu.append([(x0 + (x1 - x0) * (e if sp else 1 - e)) / 2048, (y1 + (y0 - y1) * t) / 2048])
        P.append(pp); U.append(uu); N.append([[0, 1, 0]] * (2 * seg + 2))
        f = []
        for j in range(seg):
            g = o + j * 2
            f += [[g, g + 1, g + 3], [g, g + 3, g + 2]]
        F.append(f); C.append(np.full((2 * seg + 2, 4), 255, 'u1')); W.append([[(ord_[g_] + .5) / m, np.clip(ruf[g_] + z.uniform(-.15, .15), 0, 1)]] * (2 * seg + 2))
    return Teil(*[np.concatenate(x) for x in (P, N, U)], np.concatenate(F), np.concatenate(C), np.concatenate(W))


def halme(gruppen, je, hoch, breit, neig, sd, seg):
    """einzelne Halme als schmale Bänder in lockeren Gruppen; UV.x ab 2 sagt dem Shader: Halm (Seite 2..3, Höhe 0..1)"""
    z = np.random.default_rng(sd); n = gruppen * je
    P, N, U, F, W, o = [], [], [], [], [], 0
    nr = (z.permutation(n) + .5) / n
    for i in range(n):
        g, e = divmod(i, je)
        if e == 0:
            m = np.array([z.random() - .5, 0, z.random() - .5]) * 1.05; gh = z.uniform(.6, 1.25)
        a = z.uniform(0, 6.283); p = m + np.array([np.cos(a), 0, np.sin(a)]) * abs(z.normal()) * .06
        d = a + z.normal() * .5; aus = np.array([np.cos(d), 0, np.sin(d)]); q = np.array([-aus[2], 0, aus[0]]) * z.uniform(*breit)
        h = z.uniform(*hoch) * gh; k = z.uniform(*neig); r = z.random()
        sg = seg if i % 3 else max(1, seg - 1)
        for j in range(sg + 1):
            t = j / sg; m_ = p + aus * k * h * t * t + np.array([0, h * (t - .28 * k * t * t) - .008, 0]); w = q * (1 - t ** 1.8)
            if j < sg:
                P += [m_ - w, m_ + w]; U += [[2, 1 - t], [3, 1 - t]]
            else:
                P += [m_]; U += [[2.5, 0]]
        c = 2 * sg + 1
        for j in range(sg - 1):
            x = o + 2 * j; F += [[x, x + 1, x + 3], [x, x + 3, x + 2]]
        F.append([o + 2 * sg - 2, o + 2 * sg - 1, o + 2 * sg])
        N += [[0, 1, 0]] * c; W += [[nr[i], r]] * c; o += c
    return Teil(np.array(P), np.array(N), np.array(U), np.array(F), np.full((o, 4), 255, 'u1'), np.array(W))


def rasen(name, sd):
    speichere(name, 0, [('gras', Teil.kette([horste(24, .175, 1.25, .75, sd, 1, 3), halme(27, 7, (.13, .29), (.006, .011), (.25, 1.15), sd + 9, 2)]))])
    speichere(name, 1, [('gras', Teil.kette([horste(12, .32, 1.2, .5, sd + 50, 1, 2), halme(14, 3, (.14, .28), (.017, .028), (.25, 1.0), sd + 60, 1)]))])


def kraut(name, q, ob, sc, teile=2):
    for stufe, (ant, tl) in enumerate(((1, teile), (.6, 1))):
        n, m, P, N, U, F = quelle(q, ob)[0]
        P = P - np.array([P[:, 0].mean(), 0, P[:, 2].mean()])
        T = streifen(blaetter(P, N, U, F, None), tl, ant, .8).lage(sc)
        verschatten(T, None, .4, .5, .55)
        speichere(name, stufe, [('laub', T)])


RASEN = {'rasen1': 11, 'rasen2': 12}
KRAUT = {'kraut1': ('weed_plant_02', '_a_', .95), 'kraut2': ('flower_ursinia', '_c_', 1.15), 'kraut3': ('dandelion_01', '_c_', 1.3), 'kraut4': ('grass_medium_01', '_tall_a_', 1.1), 'kraut5': ('weed_plant_02', '_b_', 1.1)}
BUSCH['dorn'] = lambda: buschbau('dorn', [('wild_rooibos_bush', '_e', .92, 0, (0, 0)), ('wild_rooibos_bush', '_d', .9, 2.0, (.2, .12)), ('wild_rooibos_bush', '_a', .9, 4.0, (-.22, .1))], (.55, 1, 1, 260), (.17, 1, 1, 60), (.045, 1, 1, 24))
BUSCH['sukkulente'] = lambda: buschbau('sukkulente', [('cheiridopsis_succulent', '_g_', 1.9, 0, (0, 0)), ('cheiridopsis_succulent', '_c_', 1.8, 2.2, (.42, .2)), ('cheiridopsis_succulent', '_b_', 1.6, 4.4, (-.36, .28))], (1, 2, 1, 1700), (1, 2, 2, 1000), (1, 1, 1, 260))
BUSCH['lila'] = lambda: buschbau('lila', [('leipoldtia_schultzei', '_Large', 1.15, 0, (0, 0)), ('leipoldtia_schultzei', '_Medium', 1.1, 2.4, (.3, .25))], (.55, 1, 1, 1500), (.2, 1, 1, 350), (.05, 1, 1, 60))
BUSCH['schilf'] = lambda: buschbau('schilf', kreis('grass_medium_02', ['_e', '_e', '_c'], 8, .22, (1.15, 2.9, 1.15), 7), (.55, 4, 1, 0), (.28, 2, 1, 0), (.08, 1, 1, 0), schatten=.6)

def kiesel(name, q, ob, breit):
    d = quelle(q, ob)
    t = Teil(*einfach(*d[0][2:], 90, .1))
    lo, hi = t.P.min(0), t.P.max(0)
    t.P = ((t.P - (lo + hi) / 2 + [0, (hi[1] - lo[1]) * .3, 0]) * breit / max(hi[0] - lo[0], hi[2] - lo[2])).astype('f4')
    speichere(name, 0, [('fels', t)])


KIES = {'kiesel1': ('rock_moss_set_02', '_rock07', .10), 'kiesel2': ('rock_moss_set_02', '_rock12', .15), 'kiesel3': ('rock_moss_set_02', '_rock13', .13), 'kiesel4': ('rock_moss_set_02', '_rock10', .20)}

FELS = {'fels1': ('rock_moss_set_02', '_rock07', 1.40), 'fels2': ('rock_moss_set_02', '_rock09', 1.55), 'fels3': ('rock_moss_set_02', '_rock10', 1.25)}

# Klippenfuß: ein Stück Felswand und zwei Blöcke
KLIPPE = {'klippe1': ('namaqualand_cliff_01', '', 2.3, (5200, 1400, 320), .06), 'klippe2': ('rock_moss_set_01', '_rock01', 1.25, (2400, 700, 180), .12), 'klippe3': ('namaqualand_boulder_04', '', 1.15, (2400, 700, 180), .10)}


def block(name, q, ob):
    """Gesteinsbrocken für Erzvorkommen: auf halbe Ausdehnung 1 gebracht, Mitte im Ursprung (die Textur kommt vom Erz-Shader)"""
    x = quelle(q, ob)[0]
    for i, z in enumerate((760, 230, 64)):
        t = Teil(*einfach(*x[2:], z, .10)); lo, hi = t.P.min(0), t.P.max(0)
        t.P = ((t.P - (lo + hi) / 2) / ((hi - lo) / 2)).astype('f4')
        t.N = t.N * ((hi - lo) / 2); t.N = (t.N / np.linalg.norm(t.N, axis=1, keepdims=True)).astype('f4')
        t.C[:] = 255
        speichere(name, i, [('fels', t)])


BLOCK = {f'block{i}': ('rock_moss_set_01', f'_rock0{i}') for i in range(1, 7)} | {'block7': ('boulder_01', '')}


if __name__ == '__main__':
    for n in sys.argv[1:] or [*BAUM, 'leucht', 'kohlebaum', 'koecher', 'koecher2', *BUSCH, *FELS, *KLIPPE, *BLOCK, *RASEN, *KRAUT, *KIES]:
        if n in FELS: fels(n, *FELS[n])
        elif n in BLOCK: block(n, *BLOCK[n])
        elif n in KLIPPE: fels(n, *KLIPPE[n])
        elif n in BAUM: baum(n)
        elif n == 'leucht': leuchtbaum()
        elif n == 'kohlebaum': kohlebaum()
        elif n == 'koecher': massiv(n, 'quiver_tree_01', 4.8, ((2600, 9000), (800, 2400), (220, 620), (90, 230)))
        elif n == 'koecher2': massiv(n, 'quiver_tree_02', 2.9, ((10000,), (2600,), (650,), (240,)))
        elif n in KIES: kiesel(n, *KIES[n])
        elif n in RASEN: rasen(n, RASEN[n])
        elif n in KRAUT: kraut(n, *KRAUT[n])
        else: BUSCH[n]()
