"""Weiche Körper aus Grundformen (Abstandsfelder) -> Dreiecksnetz mit Knochengewichten.
Achsen wie im Spiel: +X vorn, +Y oben, +Z rechts. Maße in Kacheln (1 Kachel = 2 m)."""
import numpy as np, json, struct
from numba import njit, prange
from skimage.measure import marching_cubes
import fast_simplification


@njit(cache=True, fastmath=True)
def _dist(px, py, pz, q):
    # q: art, a(3), b(3), ra, rb, w(z-Streckung), hoch(y-Streckung), Rot(9), radien(3)
    if q[0] < 0.5:           # Kegel mit runden Enden, Querschnitt in z um w, in y um h gestreckt
        w = q[9]; h = q[10]
        ax = q[1]; ay = q[2] / h; az = q[3] / w
        bx = q[4] - ax; by = q[5] / h - ay; bz = q[6] / w - az
        x = px - ax; y = py / h - ay; z = pz / w - az
        l2 = bx * bx + by * by + bz * bz
        t = (x * bx + y * by + z * bz) / (l2 + 1e-12)
        t = 0.0 if t < 0 else (1.0 if t > 1 else t)
        x -= bx * t; y -= by * t; z -= bz * t
        return (np.sqrt(x * x + y * y + z * z) - (q[7] + (q[8] - q[7]) * t)) * min(1.0, min(w, h))
    x = px - q[1]; y = py - q[2]; z = pz - q[3]
    u = (q[11] * x + q[12] * y + q[13] * z) / q[20]
    v = (q[14] * x + q[15] * y + q[16] * z) / q[21]
    s = (q[17] * x + q[18] * y + q[19] * z) / q[22]
    k0 = np.sqrt(u * u + v * v + s * s)
    k1 = np.sqrt((u / q[20]) ** 2 + (v / q[21]) ** 2 + (s / q[22]) ** 2)
    if k1 < 1e-9:
        return -min(q[20], min(q[21], q[22]))
    return k0 * (k0 - 1.0) / k1


@njit(cache=True, fastmath=True)
def _feld1(px, py, pz, P, K, V):
    d = 1e9
    for i in range(P.shape[0]):
        e = _dist(px, py, pz, P[i])
        k = K[i]
        if V[i] > 0:                       # verschmelzen
            h = max(k - abs(d - e), 0.0) / k if k > 0 else 0.0
            d = min(d, e) - h * h * k * 0.25
        else:                              # abziehen
            h = max(k - abs(d + e), 0.0) / k if k > 0 else 0.0
            d = max(d, -e) + h * h * k * 0.25
    return d


@njit(cache=True, fastmath=True, parallel=True)
def _feld(pts, P, K, V):
    o = np.empty(pts.shape[0], np.float32)
    for i in prange(pts.shape[0]):
        o[i] = _feld1(pts[i, 0], pts[i, 1], pts[i, 2], P, K, V)
    return o


@njit(cache=True, fastmath=True, parallel=True)
def _einzeln(pts, P):
    o = np.empty((pts.shape[0], P.shape[0]), np.float32)
    for i in prange(pts.shape[0]):
        for j in range(P.shape[0]):
            o[i, j] = _dist(pts[i, 0], pts[i, 1], pts[i, 2], P[j])
    return o


def rot(rx=0, ry=0, rz=0):
    a, b, c = np.radians([rx, ry, rz])
    X = np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]])
    Y = np.array([[np.cos(b), 0, np.sin(b)], [0, 1, 0], [-np.sin(b), 0, np.cos(b)]])
    Z = np.array([[np.cos(c), -np.sin(c), 0], [np.sin(c), np.cos(c), 0], [0, 0, 1]])
    return Y @ X @ Z


class Gruppe:
    """Ein zusammenhängender Körperteil aus einem Material."""
    def __init__(s, tier, mat, fein, weich=0.05, ziel=None, bem=None):
        s.t = tier; s.mat = mat; s.fein = fein; s.weich = weich; s.ziel = ziel; s.bem = bem
        s.P = []; s.K = []; s.V = []; s.B = []

    def kegel(s, a, b, ra, rb, kn, w=1.0, h=1.0, k=None, ab=False):
        q = np.zeros(23); q[0] = 0; q[1:4] = a; q[4:7] = b; q[7] = ra; q[8] = rb; q[9] = w; q[10] = h
        s._neu(q, kn, k, ab); return s

    def ball(s, m, r, kn, dreh=(0, 0, 0), k=None, ab=False):
        q = np.zeros(23); q[0] = 1; q[1:4] = m
        q[11:20] = rot(*dreh).T.reshape(9); q[20:23] = r if np.ndim(r) else (r, r, r)
        s._neu(q, kn, k, ab); return s

    def _neu(s, q, kn, k, ab):
        s.P.append(q); s.K.append(s.weich if k is None else k); s.V.append(-1.0 if ab else 1.0); s.B.append(s.t.kn[kn])

    def kette(s, pts, rs, kns, w=1.0, h=1.0, k=None):
        for i in range(len(pts) - 1):
            s.kegel(pts[i], pts[i + 1], rs[i], rs[i + 1], kns[i] if isinstance(kns, (list, tuple)) else kns, w, h, k)
        return s

    def spiegel(s, ab=0):
        """alles ab Eintrag ab nach -Z spiegeln, Knochen *_r -> *_l"""
        for i in range(ab, len(s.P)):
            q = s.P[i].copy(); q[3] *= -1; q[6] *= -1
            if q[0] > 0.5:
                R = q[11:20].reshape(3, 3).copy(); R[:, 2] *= -1; q[11:20] = R.reshape(9)
            n = s.t.namen[s.B[i]]
            m = n[:-2] + "_l" if n.endswith("_r") else n
            s.P.append(q); s.K.append(s.K[i]); s.V.append(s.V[i]); s.B.append(s.t.kn[m])
        return s


class Tier:
    def __init__(s, name):
        s.name = name; s.kn = {}; s.namen = []; s.eltern = []; s.kopf = []; s.gr = []; s.netze = []

    def knochen(s, n, eltern, p):
        s.kn[n] = len(s.namen); s.namen.append(n); s.eltern.append(s.kn[eltern] if eltern else -1); s.kopf.append(list(map(float, p)))

    def paar(s, n, eltern, p):
        e = eltern
        s.knochen(n + "_r", e + "_r" if e and e + "_r" in s.kn else e, p)
        s.knochen(n + "_l", e + "_l" if e and e + "_l" in s.kn else e, [p[0], p[1], -p[2]])

    def gruppe(s, mat, fein, weich=0.05, ziel=None, bem=None):
        g = Gruppe(s, mat, fein, weich, ziel, bem); s.gr.append(g); return g

    # ---------------------------------------------------------------- Netz
    def _netz(s, g, verform=None):
        P = np.array(g.P, np.float64); K = np.array(g.K, np.float64); V = np.array(g.V, np.float64); B = np.array(g.B)
        lo = np.full(3, 1e9); hi = -lo
        for q in P:
            if q[0] < 0.5:
                r = max(q[7], q[8]); rr = np.array([r, r * q[10], r * q[9]])
                lo = np.minimum(lo, np.minimum(q[1:4], q[4:7]) - rr); hi = np.maximum(hi, np.maximum(q[1:4], q[4:7]) + rr)
            else:
                r = max(q[20:23]); lo = np.minimum(lo, q[1:4] - r); hi = np.maximum(hi, q[1:4] + r)
        rand = g.fein * 3 + max(g.K) * 0.3 + (0.04 if verform else 0)
        lo -= rand; hi += rand
        n = np.ceil((hi - lo) / g.fein).astype(int) + 1
        # grob vorab, fein nur in der Nähe der Oberfläche
        ax = [lo[i] + np.arange(n[i]) * g.fein for i in range(3)]
        f = lambda pts: _feld(pts, P, K, V) if verform is None else _feld(pts, P, K, V) + verform(pts)
        st = 4
        gx = [np.append(a[::st], a[-1] + g.fein * st) for a in ax]
        G = np.stack(np.meshgrid(*gx, indexing="ij"), -1).reshape(-1, 3)
        gr = _feld(G, P, K, V).reshape([len(a) for a in gx])
        from scipy.ndimage import zoom
        F = np.repeat(np.repeat(np.repeat(gr, st, 0), st, 1), st, 2)[:n[0], :n[1], :n[2]].astype(np.float32)
        nah = np.abs(F) < g.fein * st * 1.9 + 0.03
        idx = np.argwhere(nah)
        pts = np.stack([ax[i][idx[:, i]] for i in range(3)], -1)
        F[nah] = f(pts)
        v, t, _, _ = marching_cubes(F, 0.0, spacing=(g.fein,) * 3)
        v = v + lo
        t = t[:, ::-1]
        if g.ziel and len(t) > g.ziel:
            v, t = fast_simplification.simplify(v.astype(np.float32), t.astype(np.int32), target_count=g.ziel, agg=4)
        v = np.asarray(v, np.float64); t = np.asarray(t, np.int64)
        # auf die Oberfläche ziehen, Normalen aus dem Feld
        e = g.fein * 0.6
        def grad(p):
            o = np.zeros_like(p)
            for i in range(3):
                d = np.zeros(3); d[i] = e
                o[:, i] = f(p + d) - f(p - d)
            return o / (np.linalg.norm(o, axis=1, keepdims=True) + 1e-9)
        for _ in range(2):
            v = v - grad(v) * np.clip(f(v), -g.fein, g.fein)[:, None]
        nn = grad(v)
        # Umlaufsinn prüfen
        fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
        if (fn * nn[t[:, 0]]).sum() < 0:
            t = t[:, ::-1]
        gut = np.linalg.norm(np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]), axis=1) > 1e-10
        t = t[gut]
        # Gewichte: nahe Formen ziehen am stärksten
        D = _einzeln(v, P)
        D[:, V < 0] = 1e3
        nb = len(s.namen); W = np.full((len(v), nb), 1e3)
        for j in range(P.shape[0]):
            W[:, B[j]] = np.minimum(W[:, B[j]], D[:, j])
        m = W.min(1, keepdims=True)
        wk = np.exp(-(W - m) / np.maximum(getattr(g, "gelenk", 0.022), 1e-4))
        return v, nn, t, wk

    def bauen(s, farbe, verform=None):
        """farbe(tier, gruppe, v, n) -> (m1, m2) in 0..1; AO kommt aus dem gemeinsamen Feld"""
        alle = [np.array(g.P) for g in s.gr if g.mat != 5]
        PA = np.concatenate(alle); KA = np.concatenate([g.K for g in s.gr if g.mat != 5]); VA = np.concatenate([g.V for g in s.gr if g.mat != 5])
        for g in s.gr:
            v, n, t, w = s._netz(g, verform.get(g.bem) if verform else None)
            ao = np.ones(len(v))
            for k, d in enumerate([0.012, 0.03, 0.07, 0.14]):
                ao -= np.clip(d - _feld(v + n * d, PA, KA, VA), 0, d) / d * [0.10, 0.18, 0.24, 0.24][k]
            m1, m2, *hl = farbe(s, g, v, n); hl = hl[0] if hl else 1.0
            s.netze.append(dict(mat=g.mat, bem=g.bem, v=v, n=n, t=t, w=w, m1=np.broadcast_to(m1, len(v)), m2=np.broadcast_to(m2, len(v)), ao=np.clip(ao, 0.12, 1), hl=np.broadcast_to(hl, len(v))))

    def platte(s, mat, v, n, t, w, m1=0.0, m2=0.0, ao=1.0, bem=None):
        """fertiges Netz anhängen (Federn, Flughäute); w: Knochenname je Punkt oder Matrix"""
        v = np.asarray(v, float); L = len(v)
        if not isinstance(w, np.ndarray):
            W = np.zeros((L, len(s.namen)))
            for i, k in enumerate(w if isinstance(w, (list, tuple)) else [w] * L):
                if isinstance(k, dict):
                    for a, b in k.items(): W[i, s.kn[a]] = b
                else: W[i, s.kn[k]] = 1
            w = W
        s.netze.append(dict(mat=mat, bem=bem, v=v, n=np.asarray(n, float), t=np.asarray(t, int), w=w, m1=np.broadcast_to(m1, L), m2=np.broadcast_to(m2, L), ao=np.broadcast_to(ao, L), hl=np.ones(L)))

    def speichern(s, ordner):
        # ein Netz: Punkte, Normalen, Farbe (m1, m2, Material/16, AO), 4 Knochen + Gewichte
        V, N, C, I, W4, T = [], [], [], [], [], []; o = 0
        for z in s.netze:
            w = z["w"]; idx = np.argsort(-w, 1)[:, :4]
            if idx.shape[1] < 4: idx = np.pad(idx, ((0, 0), (0, 4 - idx.shape[1])))
            g = np.take_along_axis(w, idx, 1); g[g < 0.02 * g[:, :1]] = 0; g /= g.sum(1, keepdims=True)
            V.append(z["v"]); N.append(z["n"]); I.append(idx); W4.append(g); T.append(z["t"] + o); o += len(z["v"])
            C.append(np.stack([z["m1"], z["m2"], np.full(len(z["v"]), z["mat"] / 16.0 + 1 / 255.0), z["ao"]], 1))
        H = np.concatenate([z["hl"] for z in s.netze]).astype("<f4")
        V = np.concatenate(V).astype("<f4"); N = np.concatenate(N).astype("<f4"); C = np.clip(np.concatenate(C), 0, 1).astype("<f4")
        I = np.concatenate(I).astype("<i4"); W4 = np.concatenate(W4).astype("<f4"); T = np.concatenate(T).astype("<i4")
        kopf = json.dumps(dict(name=s.name, punkte=len(V), dreiecke=len(T), knochen=[dict(n=a, e=b, p=c) for a, b, c in zip(s.namen, s.eltern, s.kopf)])).encode()
        with open(f"{ordner}/{s.name}.tier", "wb") as f:
            f.write(struct.pack("<I", len(kopf))); f.write(kopf)
            for a in (V, N, C, I, W4, T, H): f.write(a.tobytes())
        print(f"{s.name}: {len(V)} Punkte, {len(T)} Dreiecke, {len(s.namen)} Knochen, Maße {np.round(V.min(0),2)} bis {np.round(V.max(0),2)}")


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def rausch(p, f, saat=0):
    """einfaches glattes Rauschen aus Sinuswellen, -1..1"""
    r = np.random.RandomState(saat); o = np.zeros(len(p))
    for i in range(6):
        d = r.normal(size=3); d /= np.linalg.norm(d); o += np.sin(p @ d * f * (0.7 + 0.25 * i) + r.rand() * 6.28)
    return o / 3.2


def feder(wurzel, richtung, oben, laenge, breite, woelbung=0.06, n=7, spitz=1.6):
    """eine Feder: zwei Hälften mit Kiel, leicht gewölbt. Rückgabe v, n, t"""
    r = np.array(richtung, float); r /= np.linalg.norm(r); o = np.array(oben, float); q = np.cross(o, r); q /= np.linalg.norm(q); o = np.cross(r, q)
    V, N, T = [], [], []
    for i in range(n + 1):
        u = i / n; b = breite * (np.sin(np.pi * min(1, u * 0.93 + 0.07)) ** 0.55) * (1 - u ** 6) if u < 1 else 0.0
        m = np.array(wurzel) + r * laenge * u - o * woelbung * laenge * u ** spitz
        for s, k in ((-1, -0.10), (0, 0.05), (1, -0.10)):
            V.append(m + q * s * b * 0.5 + o * k * b); N.append(o + q * s * 0.35)
    for i in range(n):
        for j in (0, 1):
            a = i * 3 + j; T += [[a, a + 3, a + 1], [a + 1, a + 3, a + 4]]
    N = np.array(N); N /= np.linalg.norm(N, axis=1, keepdims=True)
    return np.array(V), N, np.array(T)
