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
    d = 1e9; r = 1e9
    for i in range(P.shape[0]):
        e = _dist(px, py, pz, P[i])
        k = K[i]
        if V[i] > 1.5 or V[i] < -2.5:      # Teil eines Rohrs: Teilstücke stoßen glatt aneinander, ohne an den Nähten dicker zu werden
            h = max(0.012 - abs(r - e), 0.0) / 0.012
            r = min(r, e) - h * h * 0.0006
            if V[i] > 0 and V[i] < 2.5:
                continue
            e = r; r = 1e9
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

    def rohr(s, st, kns, k=None, teil=5, ab=False):
        """Glatter Schlauch durch Stützstellen (x, y, z, Halbmesser hoch, Halbmesser breit); kns = Knochen je Abschnitt.
        Die Stellen werden mit einer Spline verbunden, der Querschnitt läuft stufenlos mit."""
        st = np.array([list(q) + [q[3]] if len(q) == 4 else list(q) for q in st], float); n = len(st); o = []; b = []
        for i in range(n - 1):
            a0, a1, a2, a3 = st[max(i - 1, 0)], st[i], st[i + 1], st[min(i + 2, n - 1)]
            l0, l1, l2 = [max(np.linalg.norm(q[:3]), 1e-4) for q in (a1 - a0, a2 - a1, a3 - a2)]
            m1 = ((a1 - a0) / l0 * l1 + (a2 - a1) / l1 * l0) / (l0 + l1) * l1 if i > 0 else (a2 - a1)
            m2 = ((a2 - a1) / l1 * l2 + (a3 - a2) / l2 * l1) / (l1 + l2) * l1 if i < n - 2 else (a2 - a1)
            for j in range(teil):
                u = j / teil; u2, u3 = u * u, u * u * u
                o.append((2 * u3 - 3 * u2 + 1) * a1 + (u3 - 2 * u2 + u) * m1 + (3 * u2 - 2 * u3) * a2 + (u3 - u2) * m2); b.append(kns[i] if isinstance(kns, (list, tuple)) else kns)
        o.append(st[-1]); kk = s.weich if k is None else k
        for i in range(len(o) - 1):
            p, q = o[i], o[i + 1]; w = (p[4] + q[4]) / max(p[3] + q[3], 1e-6)
            s.kegel(p[:3], q[:3], max(p[3], 1e-4), max(q[3], 1e-4), b[i], w, 1.0, kk); s.V[-1] = (-3.0 if ab else 3.0) if i == len(o) - 2 else 2.0
            if ab: s.loch = getattr(s, "loch", []) + [len(s.V) - 1]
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
            if i in getattr(s, "loch", []): s.loch.append(len(s.V) - 1)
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
        D[:, V < 0] = 1e3; D[:, getattr(g, 'loch', [])] = 1e3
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
            if g.bem == "mund":                    # Mund bewegt sich mit der Haut darunter
                from scipy.spatial import cKDTree
                h = [z for z in s.netze if z["mat"] == 0 and z["bem"] != "kiefer"]
                _, i = cKDTree(np.concatenate([z["v"] for z in h])).query(v); w = np.concatenate([z["w"] for z in h])[i]
            ao = np.ones(len(v))
            for k, d in enumerate([0.012, 0.03, 0.07, 0.14]):
                ao -= np.clip(d - _feld(v + n * d, PA, KA, VA), 0, d) / d * [0.10, 0.18, 0.24, 0.24][k]
            if getattr(g, "auge", None):
                m1, m2, hl = _augfarbe(g.auge, v); ao = np.maximum(ao, 0.55); st = 0.0
            else:
                m1, m2, *hl = farbe(s, g, v, n); st = hl[1] if len(hl) > 1 else 0.0
                if hl: hl = hl[0]
                else:                              # Schuppenhaut: um die Augen ohne Fleckenrauschen
                    hl = np.ones(len(v))
                    for m, r in getattr(s, "augen", []): hl = np.minimum(hl, smooth(r * 1.15, r * 2.2, am_auge(v, m)))
            s.netze.append(dict(mat=g.mat, bem=g.bem, v=v, n=n, t=t, w=w, m1=np.broadcast_to(m1, len(v)), m2=np.broadcast_to(m2, len(v)), ao=np.clip(ao, 0.12, 1), hl=np.broadcast_to(hl, len(v)), st=np.broadcast_to(st, len(v))))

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
        s.netze.append(dict(mat=mat, bem=bem, v=v, n=np.asarray(n, float), t=np.asarray(t, int), w=w, m1=np.broadcast_to(m1, L), m2=np.broadcast_to(m2, L), ao=np.broadcast_to(ao, L), hl=np.ones(L), st=np.zeros(L)))

    def wachsen(s, kn, f, mitte=None):
        """Körperteil ab Knochen kn samt allem, was daran hängt, weich vergrößern (Jungtier: größerer Kopf)"""
        k0 = s.kn[kn]; dazu = {k0}
        for i, e in enumerate(s.eltern):
            if e in dazu: dazu.add(i)
        C = np.array(s.kopf[k0] if mitte is None else mitte, float); ix = sorted(dazu)
        for z in s.netze:
            w = z["w"] / z["w"].sum(1, keepdims=True); a = w[:, ix].sum(1)[:, None]; a = a * a * (3 - 2 * a); z["v"] = z["v"] + (z["v"] - C) * (f - 1) * a
        for i in ix: s.kopf[i] = list(map(float, C + (np.array(s.kopf[i]) - C) * f))

    def speichern(s, ordner):
        # ein Netz: Punkte, Normalen, Farbe (m1, m2, Material/16, AO), 4 Knochen + Gewichte
        V, N, C, I, W4, T = [], [], [], [], [], []; o = 0
        for z in s.netze:
            w = z["w"]; idx = np.argsort(-w, 1)[:, :4]
            if idx.shape[1] < 4: idx = np.pad(idx, ((0, 0), (0, 4 - idx.shape[1])))
            g = np.take_along_axis(w, idx, 1); g[g < 0.02 * g[:, :1]] = 0; g /= g.sum(1, keepdims=True)
            V.append(z["v"]); N.append(z["n"]); I.append(idx); W4.append(g); T.append(z["t"] + o); o += len(z["v"])
            C.append(np.stack([z["m1"], z["m2"], np.full(len(z["v"]), z["mat"] / 16.0 + 1 / 255.0), z["ao"]], 1))
        H = np.concatenate([z["hl"] for z in s.netze]).astype("<f4"); R = np.concatenate([z["st"] for z in s.netze]).astype("<f4")
        V = np.concatenate(V).astype("<f4"); N = np.concatenate(N).astype("<f4"); C = np.clip(np.concatenate(C), 0, 1).astype("<f4")
        I = np.concatenate(I).astype("<i4"); W4 = np.concatenate(W4).astype("<f4"); T = np.concatenate(T).astype("<i4")
        kopf = json.dumps(dict(name=s.name, punkte=len(V), dreiecke=len(T), knochen=[dict(n=a, e=b, p=c) for a, b, c in zip(s.namen, s.eltern, s.kopf)])).encode()
        with open(f"{ordner}/{s.name}.tier", "wb") as f:
            f.write(struct.pack("<I", len(kopf))); f.write(kopf)
            for a in (V, N, C, I, W4, T, H, R): f.write(a.tobytes())
        print(f"{s.name}: {len(V)} Punkte, {len(T)} Dreiecke, {len(s.namen)} Knochen, Maße {np.round(V.min(0),2)} bis {np.round(V.max(0),2)}")


def _augfarbe(auge, v):
    """Lage auf dem Auge: nach vorn (r), nach oben (g), zur Seite (Haarlänge). Pupille, Lichtpunkte und Lider malt der Shader."""
    m, r, b = auge; sg = np.sign(v[:, 2:3]); sp = np.concatenate([np.ones_like(sg), np.ones_like(sg), sg], 1)
    d = (v - m * sp) / r; d /= np.linalg.norm(d, axis=1, keepdims=True); B = b * sp
    S = np.cross(np.array([0.0, 1.0, 0.0]), B); S /= np.linalg.norm(S, axis=1, keepdims=True); O = np.cross(B, S)
    return np.clip((d * B).sum(1), 0, 1), (d * O).sum(1) * 0.5 + 0.5, (d * S).sum(1) * 0.5 + 0.5


def augen(t, kopf_m, kopf_r, richtung, r, raus, kn, blick, fein=0.0028, ziel=1100):
    """Augenpaar in einen eiförmigen Kopf einbetten: richtung = Ort auf dem Kopf, raus = wie weit es vorsteht. Rückgabe: Mitte, sichtbarer Radius"""
    q = np.array(richtung, float); q /= np.linalg.norm(q); R = np.array(kopf_r, float)
    ob = np.array(kopf_m, float) + q / np.sqrt(((q / R) ** 2).sum()); n = (ob - kopf_m) / R ** 2; n /= np.linalg.norm(n)
    rr = np.array([r] * 3 if np.ndim(r) == 0 else r, float); m = ob - n * (rr.mean() - raus)
    b = np.array(blick, float); b /= np.linalg.norm(b)
    g = t.gruppe(2, fein, 0.0, ziel, "auge"); g.ball(m, tuple(rr), kn); g.spiegel(); g.auge = (m, rr, b)
    return m, float(np.sqrt(max(rr.mean() ** 2 - (rr.mean() - raus) ** 2, 1e-6))) * 1.12


def auge_echt(t, g, von, r, kn, vor=0.45, offen=(0.52, 0.88), kipp=0.0, lid=0.09, raus=0.36, fein=0.0020, ziel=1400, k=0.010, hoch=0.0, achse=(0, 0, -1)):
    """Augapfel mit Lidern in den Schädel einpassen. von = Startpunkt neben dem Kopf, von dort geht es entlang achse bis auf die Haut.
    Die Lider sind Haut der Gruppe g, die Öffnung ist mandelförmig (Höhe, Breite in Augenradien, kipp in Grad) und steht quer zur Schädelfläche.
    Der Blick ist um vor nach vorn gedreht. Vor g.spiegel() aufrufen. Rückgabe: Mitte, Achsen (Öffnung nach außen, oben, zur Seite)"""
    P = np.array(g.P, float); K = np.array(g.K, float); V = np.array(g.V, float); p = np.array(von, float)[None, :]; a = np.array(achse, float); a /= np.linalg.norm(a)
    for _ in range(200): p = p + a * np.maximum(_feld(p, P, K, V)[0] * 0.7, 1e-5)
    p = p[0]; w = r * 0.8; n = np.array([_feld(p[None] + np.eye(3)[i] * w, P, K, V)[0] - _feld(p[None] - np.eye(3)[i] * w, P, K, V)[0] for i in range(3)]); n /= np.linalg.norm(n)
    n[1] = n[1] * 0.5 + hoch; b = n / np.linalg.norm(n); m = p - b * r * (1 - raus)
    se = np.cross(b, np.array([0.0, 1.0, 0.0])); se /= np.linalg.norm(se); se *= np.sign(-se[0]) if abs(se[0]) > 0.05 else 1.0        # se zeigt nach hinten außen
    ob = np.array([0.0, 1.0, 0.0]) - b * b[1]; ob /= np.linalg.norm(ob)
    c = np.radians(kipp); o2 = ob * np.cos(c) - se * np.sin(c); s2 = se * np.cos(c) + ob * np.sin(c); R = np.stack([b, o2, s2], 1)
    def form(q0, rad, ab, kk):
        q = np.zeros(23); q[0] = 1; q[1:4] = q0; q[11:20] = R.T.reshape(9); q[20:23] = rad; g._neu(q, kn, kk, ab)
    form(m, (r * (1 + lid),) * 3, False, k)
    form(m + b * r * 1.02, (r * 0.80, r * offen[0], r * offen[1]), True, r * 0.10)
    bl = b * (1 - vor) + np.array([1.0, 0.03, 0.12]) * vor; bl /= np.linalg.norm(bl)
    t.augen = getattr(t, "augen", []) + [(m, r)]
    e = t.gruppe(2, fein, 0.0, ziel, "auge"); e.ball(m, r, kn); e.spiegel(); e.auge = (m, np.array([r] * 3), bl)
    return m, R


def lidmaske(v, m, R, r, offen, breit=1.0):
    """1 auf dem Lidrand (dunkle, feuchte Haut), fällt nach außen ab"""
    w = v.copy(); w[:, 2] = np.abs(w[:, 2]); q = (w - m) @ R
    d = np.sqrt((q[:, 1] / (r * offen[0])) ** 2 + (q[:, 2] / (r * offen[1])) ** 2)
    return smooth(1.0 + 0.42 * breit, 1.0 + 0.16 * breit, d) * (q[:, 0] > 0)


def am_auge(v, m, n=None):
    """Abstand zur Augenmitte (beide Seiten)"""
    return np.sqrt((v[:, 0] - m[0]) ** 2 + (v[:, 1] - m[1]) ** 2 + (np.abs(v[:, 2]) - m[2]) ** 2)


def mund(t, gruppen, pts, dicke, kn, raus=0.0, mat=6, fein=0.0022, ziel=500, start=1.2, achse=(-1, 0, 0)):
    """Mundlinie: Punkte (y, z) von vorn auf die Oberfläche legen (oder mit achse aus einer anderen Richtung)"""
    P = np.concatenate([np.array(g.P) for g in gruppen]); K = np.concatenate([g.K for g in gruppen]); V = np.concatenate([g.V for g in gruppen])
    a = np.array(achse, float); o = []
    for p in pts:
        q = (np.array([start, p[0], p[1]]) if len(p) == 2 else np.array(p, float))[None, :].copy()
        for _ in range(160): q = q + a * np.maximum(_feld(q, P, K, V)[0] * 0.8, 1e-5)
        e = 0.002; n = np.array([_feld(q + np.eye(3)[i] * e, P, K, V)[0] - _feld(q - np.eye(3)[i] * e, P, K, V)[0] for i in range(3)]); n /= np.linalg.norm(n) + 1e-9
        o.append(q[0] + n * raus)
    g = t.gruppe(mat, fein, 0.003, ziel, "mund")
    for i in range(len(o) - 1): g.kegel(o[i], o[i + 1], dicke * (0.62 if i == 0 else 1), dicke * (0.62 if i == len(o) - 2 else 1), kn)
    return g


def bogen(y, breite, hoch, n=11, w=0.0):
    """Lächeln: Mundwinkel um hoch über der Mitte; w > 0 gibt die Katzenform mit zwei Bögen"""
    return [(y + hoch * u * u - w * np.sin(np.pi * abs(u)), breite * u) for u in np.linspace(-1, 1, n)]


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
