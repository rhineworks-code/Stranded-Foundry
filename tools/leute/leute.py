"""Bewohner in Alltagskleidung für „Neue Heimat“: MakeHuman-Grundform, Kleidung, Haare und Haut (gebündelte Assets, CC0)
-> je Person ein GLB mit dem Skelett der Spielfigur (tools/pilot) und einem Texturblatt.
python3 leute.py [name …]      Pfade: SRC MakeHuman-Dateien, PIL Arbeitsordner der Spielfigur"""
import sys, json, math, os, re
import numpy as np, cv2, bpy
from mathutils import Matrix, Vector

W = '/home/claude/leute/'
AS = W + 'mpa/base/'
SRC = '/home/claude/astro/src/'
PIL = '/home/claude/astro/work/'
OUT = W + 'aus/'
# Name: Geschlecht, Herkunft {…}, Alter 0 jung … 1 alt, Gewicht (-1 … 1), Haut, Haar (Datei, Farbe), Kleidung (Datei, Farbton-Verschiebung der Oberteile), Schuhe, Augen, Kopfform, Größe
LEUTE = {
    'f1': dict(g='female', her={'caucasian': 1}, alt=.05, gew=0, haut='young_lightskinned_female_diffuse', haar=('long01', None), kl=('female_casualsuit01', 150), sch='shoes01', aug='green', kopf={'head_head-oval': .6}, m=1.70),
    'f2': dict(g='female', her={'african': 1}, alt=.0, gew=.1, haut='young_darkskinned_female_diffuse', haar=('braid01', None), kl=('female_casualsuit01', 35), sch='shoes02', aug='brown', kopf={'head_head-diamond': .4}, m=1.72),
    'f3': dict(g='female', her={'asian': 1}, alt=.0, gew=-.2, haut='young_lightskinned_female_diffuse3', haar=('bob01', (0, .25, .75)), kl=('female_casualsuit02', 175), sch='shoes05', aug='brown', kopf={'head_head-round': .5}, m=1.63),
    'f4': dict(g='female', her={'caucasian': 1}, alt=.55, gew=.35, haut='middleage_lightskinned_female_diffuse', haar=('bob02', None), kl=('female_elegantsuit01', None), sch='shoes04', aug='blue', kopf={'head_head-square': .4, 'nose_nose-scale-horiz-incr': .3}, m=1.67),
    'f5': dict(g='female', her={'caucasian': .5, 'asian': .5}, alt=.1, gew=0, haut='young_lightskinned_female_diffuse2', haar=('ponytail01', None), kl=('male_worksuit01', None), sch='shoes02', aug='brownlight', kopf={'cheek_l-cheek-bones-incr': .5, 'cheek_r-cheek-bones-incr': .5}, m=1.69),
    'm1': dict(g='male', her={'caucasian': 1}, alt=.05, gew=0, haut='young_lightskinned_male_diffuse', haar=('short02', None), kl=('male_casualsuit03', None), sch='shoes01', aug='grey', kopf={'head_head-rectangular': .4}, m=1.82),
    'm2': dict(g='male', her={'african': 1}, alt=.1, gew=.15, haut='young_darkskinned_male_diffuse', haar=('afro01', None), kl=('male_casualsuit02', 60), sch='shoes05', aug='brown', kopf={'chin_chin-width-incr': .4}, m=1.84),
    'm3': dict(g='male', her={'asian': 1}, alt=.0, gew=-.1, haut='young_lightskinned_male_diffuse2', haar=('short04', None), kl=('male_casualsuit05', None), sch='shoes02', aug='brown', kopf={'head_head-oval': .4}, m=1.75),
    'm4': dict(g='male', her={'caucasian': 1}, alt=.7, gew=.45, haut='old_lightskinned_male_diffuse', haar=('short02', (0, .15, 1.7)), kl=('male_worksuit01', None), sch='shoes04', aug='blue', kopf={'nose_nose-hump-incr': .5, 'head_head-round': .4}, m=1.78),
    'm5': dict(g='male', her={'caucasian': .5, 'african': .5}, alt=.25, gew=0, haut='middleage_darkskinned_male_diffuse', haar=('short04', None), kl=('male_casualsuit04', 200), sch='shoes01', aug='brownlight', kopf={'chin_chin-width-incr': .3}, m=1.80),
}
ATL = (2048, 1024)
# Bereiche im Blatt (x, y von oben, Breite, Höhe)
FELD = {'haut': (0, 0, 1024, 1024), 'kleid': (1024, 0, 1024, 576), 'haar': (1024, 576, 640, 448), 'schuh': (1664, 576, 384, 256), 'auge': (1664, 832, 192, 192), 'braue': (1856, 832, 192, 96), 'wimper': (1856, 928, 192, 96)}


def obj(f):
    V, T, F = [], [], []; g = None
    for l in open(f, errors='replace'):
        p = l.split()
        if not p: continue
        if p[0] == 'v': V.append([float(x) for x in p[1:4]])
        elif p[0] == 'vt': T.append([float(x) for x in p[1:3]])
        elif p[0] == 'g': g = p[1]
        elif p[0] == 'f':
            q = [x.split('/') for x in p[1:]]; F.append((g, [int(x[0]) - 1 for x in q], [int(x[1]) - 1 if len(x) > 1 and x[1] else 0 for x in q]))
    return np.array(V), np.array(T), F


BV, BT, BF = obj(SRC + 'base.obj')


def tgt(V, f, w):
    if abs(w) < 1e-4: return
    for l in open(W + 't/' + f + '.target'):
        if l[0] == '#' or not l.strip(): continue
        i, x, y, z = l.split(); V[int(i)] += np.array([float(x), float(y), float(z)]) * w


def koerper(p):
    V = BV.copy(); g = p['g']; a = p['alt']
    for alter, wa in (('young', 1 - a), ('old', a)):
        for h, wh in p['her'].items(): tgt(V, f'macrodetails_{h}-{g}-{alter}', wa * wh)
        gw = p['gew']; tgt(V, f'macrodetails_universal-{g}-{alter}-averagemuscle-averageweight', wa * (1 - abs(gw))); tgt(V, f'macrodetails_universal-{g}-{alter}-averagemuscle-{"max" if gw > 0 else "min"}weight', wa * abs(gw))
        tgt(V, f'macrodetails_proportions_{g}-{alter}-averagemuscle-averageweight-idealproportions', wa * .5)
    for f, w in p['kopf'].items(): tgt(V, f, w)
    tgt(V, 'ausdruck_mouth-corner-puller', .42); tgt(V, 'ausdruck_eye-left-slit', .10); tgt(V, 'ausdruck_eye-right-slit', .10)      # freundlich
    return V


def mhclo(f):
    """[(Punkte, Gewichte, Versatz)], Maße, zu löschende Punkte"""
    ref, sc, weg, z = [], {}, set(), None
    for l in open(f, errors='replace'):
        l = l.strip()
        if not l or l[0] == '#': continue
        p = l.split()
        if p[0] in ('x_scale', 'y_scale', 'z_scale'): sc[p[0][0]] = (int(p[1]), int(p[2]), float(p[3])); continue
        if p[0] == 'verts': z = 'v'; continue
        if p[0] == 'delete_verts': z = 'd'; p = p[1:]
        elif re.match(r'^[a-zA-Z_]', p[0]):
            if z == 'd': z = None
            continue
        if z == 'v':
            if len(p) == 1: ref.append(([int(p[0])], [1.], [0, 0, 0]))
            elif len(p) >= 9: ref.append(([int(x) for x in p[:3]], [float(x) for x in p[3:6]], [float(x) for x in p[6:9]]))
        elif z == 'd':
            i = 0
            while i < len(p):
                if i + 2 < len(p) and p[i + 1] == '-': weg.update(range(int(p[i]), int(p[i + 2]) + 1)); i += 3
                else: weg.add(int(p[i])); i += 1
    return ref, sc, weg


def anziehen(V, f):
    ref, sc, weg = mhclo(f)
    s = np.array([abs(V[sc[a][0]][i] - V[sc[a][1]][i]) / sc[a][2] if a in sc else 1. for i, a in enumerate('xyz')])
    return np.array([sum(V[i] * w for i, w in zip(ix, ws)) + np.array(o) * s for ix, ws, o in ref]), ref, weg


# ---------------------------------------------------------------- Gewichte und Skelett
sk = json.load(open(SRC + 'default.mhskel')); GW = json.load(open(SRC + 'default_weights.mhw'))['weights']


def quellen():
    B = {'pelvis': ['root', 'spine05', 'pelvis.L', 'pelvis.R'], 'spine_01': ['spine04'], 'spine_02': ['spine03'], 'spine_03': ['spine02', 'spine01', 'breast.L', 'breast.R'], 'neck': ['neck01', 'neck02', 'neck03'], 'head': ['head']}
    def desc(b): return [y for n, x in sk['bones'].items() if x['parent'] == b for y in [n] + desc(n)]
    B['head'] += desc('head')
    for s, q in (('L', '_l'), ('R', '_r')):
        f = lambda n: n + '.' + s
        B['clavicle' + q] = [f('clavicle'), f('shoulder01')]; B['upperarm' + q] = [f('upperarm01')]; B['upperarm_twist' + q] = [f('upperarm02')]; B['lowerarm' + q] = [f('lowerarm01')]; B['lowerarm_twist' + q] = [f('lowerarm02')]
        B['hand' + q] = [f('wrist')] + [f('metacarpal%d' % i) for i in range(1, 5)]
        for i, n in enumerate(('thumb', 'index', 'middle', 'ring', 'pinky')):
            for j in range(3): B['%s_0%d%s' % (n, j + 1, q)] = [f('finger%d-%d' % (i + 1, j + 1))]
        B['thigh' + q] = [f('upperleg01'), f('upperleg02')]; B['calf' + q] = [f('lowerleg01'), f('lowerleg02')]; B['foot' + q] = [f('foot')]; B['ball' + q] = [n for n in sk['bones'] if n.startswith('toe') and n.endswith('.' + s)]
    return B


QU = quellen(); KN = list(QU); WM = np.zeros((len(BV), len(KN)))
for k, b in enumerate(KN):
    for s in QU[b]:
        for i, x in GW.get(s, []): WM[i, k] += x


def gelenk(V, n): return V[sk['joints'][n]].mean(0)


def koepfe(V):
    H = lambda b: gelenk(V, sk['bones'][b]['head'])
    o = {'pelvis': H('spine05'), 'spine_01': H('spine04'), 'spine_02': H('spine03'), 'spine_03': H('spine02'), 'neck': H('neck01'), 'head': H('head')}
    T = lambda b: gelenk(V, sk['bones'][b]['tail'])
    for s, q in (('L', '_l'), ('R', '_r')):
        f = lambda n: n + '.' + s
        o['clavicle' + q] = H(f('clavicle')); a, b = H(f('upperarm01')), T(f('upperarm02')); o['upperarm' + q] = a; o['upperarm_twist' + q] = (a + b) / 2; a, b = H(f('lowerarm01')), T(f('lowerarm02')); o['lowerarm' + q] = a; o['lowerarm_twist' + q] = (a + b) / 2; o['hand' + q] = H(f('wrist'))
        for i, n in enumerate(('thumb', 'index', 'middle', 'ring', 'pinky')):
            for j in range(3): o['%s_0%d%s' % (n, j + 1, q)] = H(f('finger%d-%d' % (i + 1, j + 1)))
        o['thigh' + q] = H(f('upperleg01')); o['calf' + q] = H(f('lowerleg01')); o['foot' + q] = H(f('foot')); o['ball' + q] = sum(H('toe%d-1.%s' % (i, s)) for i in range(1, 6)) / 5
    return o


# ---------------------------------------------------------------- Bilder
def lies(f):
    i = cv2.imread(f, cv2.IMREAD_UNCHANGED)
    assert i is not None, f
    if i.ndim == 2: i = cv2.cvtColor(i, cv2.COLOR_GRAY2BGRA)
    if i.shape[2] == 3: i = np.dstack([i, np.full(i.shape[:2], 255, np.uint8)])
    return i


def hsv(i, f):
    """f = (Farbton, Sättigung, Helligkeit) als (Verschiebung in Grad/2, Faktor, Faktor)"""
    h = cv2.cvtColor(i[..., :3], cv2.COLOR_BGR2HSV).astype(np.float32); h[..., 0] = (h[..., 0] + f[0]) % 180; h[..., 1] = np.clip(h[..., 1] * f[1], 0, 255); h[..., 2] = np.clip(h[..., 2] * f[2], 0, 255)
    o = i.copy(); o[..., :3] = cv2.cvtColor(h.astype(np.uint8), cv2.COLOR_HSV2BGR); return o


def kleidbild(name, ton):
    """Kleidungsblatt: Aufdrucke und Zierstreifen weg; Alpha = Maske des Oberteils, das im Spiel umgefärbt wird"""
    i = lies(AS + f'clothes/{name}/{name}_diffuse.png'); n = i.shape[0]; k = n / 2048; rng = np.random.default_rng(3)
    logo = {'female_casualsuit01': (1440, 300, 390, 330), 'female_casualsuit02': (1440, 300, 390, 330), 'female_sportsuit01': (1440, 300, 390, 330), 'male_casualsuit02': (985, 190, 300, 300), 'male_casualsuit04': (1075, 180, 300, 300)}.get(name)
    maske = np.zeros(i.shape[:2], np.uint8)
    if logo:
        x, y, b, h = [int(v * k) for v in logo]; st = i[y:y + h, x:x + b, :3].copy()
        hs = cv2.cvtColor(st, cv2.COLOR_BGR2HSV); blau = (hs[..., 0] > 98) & (hs[..., 0] < 118) & (hs[..., 1] > 120)
        m = cv2.dilate((~blau).astype(np.uint8) * 255, np.ones((9, 9), np.uint8)); f = cv2.inpaint(cv2.GaussianBlur(st, (0, 0), 1.2), m, 7, cv2.INPAINT_TELEA)
        r = rng.normal(0, 3.0, f.shape[:2])[..., None]; mm = cv2.GaussianBlur(m, (0, 0), 3)[..., None] / 255.
        i[y:y + h, x:x + b, :3] = np.clip(st * (1 - mm) + (f + r) * mm, 0, 255).astype(np.uint8)
        hs = cv2.cvtColor(i[..., :3], cv2.COLOR_BGR2HSV); z = np.ones(i.shape[:2], bool); z[int(.42 * n):, :int(.72 * n)] = False
        blau = (hs[..., 0] > 100) & (hs[..., 0] < 116) & (hs[..., 1] > 165) & z; streif = (hs[..., 0] < 30) & (hs[..., 1] > 90) & (hs[..., 2] > 90) & z
        streif = cv2.dilate(streif.astype(np.uint8), np.ones((7, 7), np.uint8)) > 0; streif &= z
        hell = i[..., :3].astype(np.float32).mean(2)
        blauton = np.median(i[blau][:, :3], 0); i[streif, :3] = np.clip(blauton * (.62 + .25 * (hell[streif, None] / 200.)), 0, 255)
        maske = cv2.GaussianBlur(cv2.morphologyEx(((blau | streif) * 255).astype(np.uint8), cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8)), (0, 0), 1.5)
        if ton is not None: o = hsv(i, ((ton - 212) / 2, .82, 1.05)); mm = maske[..., None] / 255.; i[..., :3] = (i[..., :3] * (1 - mm) + o[..., :3] * mm).astype(np.uint8)
    i[..., 3] = maske
    return i, maske


def fuell(i, runden=48):
    """Farbe über den Rand der Alphamaske ausbreiten, damit beim Verkleinern nichts dunkel wird"""
    if i.shape[0] > 1100: i = cv2.resize(i, (1024, 1024 * i.shape[0] // i.shape[1]), interpolation=cv2.INTER_AREA)
    a = i[..., 3] > 40; c = i[..., :3].astype(np.float32); w = a.astype(np.float32); o = c * w[..., None]; s = 1
    for _ in range(9):
        b = cv2.GaussianBlur(o, (0, 0), s); bw = cv2.GaussianBlur(w, (0, 0), s)[..., None]
        neu = (w[..., None] < .5) & (bw > .004); o = np.where(neu, b / np.maximum(bw, 1e-4), o); w = np.where(neu[..., 0], 1., w); s *= 1.8
    r = i.copy(); r[..., :3] = np.clip(o, 0, 255); return r


def mal(atl, feld, bild, uv0=None):
    x, y, b, h = FELD[feld]
    if uv0 is not None:                                    # nur den benutzten Ausschnitt (u0, v0, u1, v1)
        n = bild.shape[0]; bild = bild[int((1 - uv0[3]) * n):int((1 - uv0[1]) * n), int(uv0[0] * n):int(uv0[2] * n)]
    atl[y:y + h, x:x + b] = cv2.resize(bild, (b, h), interpolation=cv2.INTER_AREA)


def uvs(T, feld, uv0=None):
    T = np.array(T, float) % 1.0000001
    if uv0 is not None: T = (T - np.array(uv0[:2])) / np.array([uv0[2] - uv0[0], uv0[3] - uv0[1]])
    x, y, b, h = FELD[feld]; e = 1.5
    return np.stack([(x + e + np.clip(T[:, 0], 0, 1) * (b - 2 * e)) / ATL[0], 1 - (y + e + (1 - np.clip(T[:, 1], 0, 1)) * (h - 2 * e)) / ATL[1]], 1)


# ---------------------------------------------------------------- Zusammenbau
def bauen(name, p):
    V = koerper(p); g = p['g']
    teile = []                    # (Punkte, Gewichte, Flächen, UV je Ecke, durchsichtig?)
    weg = set(); farbe = np.zeros((ATL[1], ATL[0], 4), np.uint8); normal = np.zeros((ATL[1], ATL[0], 3), np.uint8); normal[:] = (255, 128, 128)
    def stueck(objf, clof, feld, alpha):
        ov, ot, of = obj(objf); P, ref, w = anziehen(V, clof); assert len(P) == len(ov), (clof, len(P), len(ov))
        G_ = np.array([sum(WM[i] * x for i, x in zip(ix, ws)) for ix, ws, _ in ref]); T = uvs(ot, feld); teile.append((P, G_, [f[1] for f in of], [[T[i] for i in f[2]] for f in of], alpha)); return w
    kl, ton = p['kl']; weg |= stueck(AS + f'clothes/{kl}/{kl}.obj', AS + f'clothes/{kl}/{kl}.mhclo', 'kleid', False); roh = lies(AS + f'clothes/{kl}/{kl}_diffuse.png'); kb, mk = kleidbild(kl, ton); kb[..., 3] = roh[..., 3]; kb = fuell(kb); kb[..., 3] = cv2.resize(mk, kb.shape[1::-1], interpolation=cv2.INTER_AREA); mal(farbe, 'kleid', kb)
    nf = AS + f'clothes/{kl}/{kl}_normal.png'
    if os.path.exists(nf): x, y, b, h = FELD['kleid']; normal[y:y + h, x:x + b] = cv2.resize(lies(nf)[..., :3], (b, h), interpolation=cv2.INTER_AREA)
    s = p['sch']; weg |= stueck(AS + f'clothes/{s}/{s}.obj', AS + f'clothes/{s}/{s}.mhclo', 'schuh', False); mal(farbe, 'schuh', fuell(lies(AS + f'clothes/{s}/{s}_diffuse.png')))
    h, hf = p['haar']; stueck(AS + f'hair/{h}/{h}.obj', AS + f'hair/{h}/{h}.mhclo', 'haar', True); hb = fuell(lies(AS + f'hair/{h}/' + ('afro_diffuse.png' if h == 'afro01' else h + '_diffuse.png'))); mal(farbe, 'haar', hsv(hb, hf) if hf else hb)
    stueck(W + 'augen/high-poly.obj', W + 'augen/high-poly.mhclo', 'auge', False)
    ab = lies(AS + 'eyes/materials/%s_eye.png' % p['aug']) if os.path.exists(AS + 'eyes/materials/%s_eye.png' % p['aug']) else lies(W + 'augen/brown_eye.png'); mal(farbe, 'auge', fuell(ab))
    br = 'eyebrow001' if g == 'female' else 'eyebrow011'; stueck(AS + f'eyebrows/{br}/{br}.obj', AS + f'eyebrows/{br}/{br}.mhclo', 'braue', True); mal(farbe, 'braue', fuell(lies(AS + f'eyebrows/{br}/{br}.png')))
    el = 'eyelashes01'; stueck(AS + f'eyelashes/{el}/{el}.obj', AS + f'eyelashes/{el}/{el}.mhclo', 'wimper', True); mal(farbe, 'wimper', fuell(lies(AS + f'eyelashes/{el}/{el}.png')))
    # Körper: nur was die Kleidung freilässt
    fk = [f for f in BF if f[0] == 'body' and any(i not in weg for i in f[1])]; ix = sorted({i for f in fk for i in f[1]}); m = {i: n for n, i in enumerate(ix)}; tu = np.array([BT[i] for f in fk for i in f[2]]); uv0 = (max(0, tu[:, 0].min() - .004), max(0, tu[:, 1].min() - .004), min(1, tu[:, 0].max() + .004), min(1, tu[:, 1].max() + .004))
    T = uvs(BT, 'haut', uv0); teile.append((V[ix], WM[ix], [[m[i] for i in f[1]] for f in fk], [[T[i] for i in f[2]] for f in fk], False)); mal(farbe, 'haut', lies(AS + 'skins/textures/%s.png' % p['haut']), uv0)
    farbe[FELD['haut'][1]:, :1024, 3] = 255
    # Maßstab: Hüfthöhe wie bei der Spielfigur, damit die Bewegungen auf dem Boden bleiben
    bi = sorted({i for f in BF if f[0] == 'body' for i in f[1]}); K = koepfe(V); lo = V[bi][:, 1].min(); hi = V[bi][:, 1].max()
    bpy.ops.wm.open_mainfile(filepath=PIL + 'G2.blend'); rig = bpy.data.objects['Rig']
    for o in list(bpy.data.objects):
        if o is not rig: bpy.data.objects.remove(o)
    for a in list(bpy.data.actions): bpy.data.actions.remove(a)
    hip = rig.data.bones['thigh_l'].head_local.z; k = hip / (K['thigh_l'][1] - lo); gr = (hi - lo) * k
    U = lambda a: np.stack([a[:, 0] * k, -a[:, 2] * k, (a[:, 1] - lo) * k], 1)
    mb = {b.name: b.matrix_local.copy() for b in rig.data.bones}
    bpy.context.view_layer.objects.active = rig; rig.select_set(True); bpy.ops.object.mode_set(mode='EDIT')
    for b in rig.data.edit_bones: b.use_connect = False
    for b in rig.data.edit_bones:
        if b.name in K:
            q = U(K[b.name][None])[0]; l = b.length; M = mb[b.name].copy(); M.translation = Vector(q); b.matrix = M; b.length = l
        elif b.name == 'tool': b.matrix = mb['tool']
    bpy.ops.object.mode_set(mode='OBJECT')
    # Netz
    co, we, fa, uv, mat, n = [], [], [], [], [], 0
    for P, G_, F, UVF, al in teile:
        co.append(U(P)); we.append(G_)
        for f, u in zip(F, UVF): fa.append([i + n for i in f]); uv += list(u); mat.append(int(al))
        n += len(P)
    co = np.concatenate(co); we = np.concatenate(we); me = bpy.data.meshes.new(name); me.from_pydata(co.tolist(), [], fa); me.update()
    lay = me.uv_layers.new(name='UVMap'); lay.data.foreach_set('uv', np.array(uv, np.float32).ravel()); me.polygons.foreach_set('material_index', np.array(mat, np.int32)); me.polygons.foreach_set('use_smooth', np.ones(len(fa), bool))
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    for t in ('L_Haut', 'L_Haar'): me.materials.append(bpy.data.materials.new(t))
    top = np.argsort(-we, 1)[:, :4]; vg = [o.vertex_groups.new(name=b) for b in KN]
    for v in range(len(co)):
        w = we[v, top[v]]; s = w.sum()
        if s < 1e-6: vg[KN.index('head')].add([v], 1., 'REPLACE'); continue
        for j, x in zip(top[v], w / s):
            if x > .002: vg[j].add([v], float(x), 'REPLACE')
    md = o.modifiers.new('Rig', 'ARMATURE'); md.object = rig; o.parent = rig
    dreiecke = sum(len(f) - 2 for f in fa); print('LEUTE', name, 'Punkte', len(co), 'Dreiecke', dreiecke, 'Größe %.2f' % gr, 'Haut-Ausschnitt', [round(float(x), 2) for x in uv0], flush=True)
    bpy.context.view_layer.update(); print('OBJ', [(v.name, v.type, v.hide_get(), v.visible_get()) for v in bpy.context.view_layer.objects])
    for v in bpy.context.view_layer.objects: v.hide_set(False); v.hide_viewport = False; v.select_set(True)
    bpy.ops.export_scene.gltf(filepath=OUT + name + '.glb', export_format='GLB', use_selection=True, export_apply=False, export_tangents=True, export_animations=False, export_materials='EXPORT', export_image_format='NONE', export_yup=True, export_skins=True, export_def_bones=False, export_morph=False)
    farbe[..., 3] = np.maximum(farbe[..., 3], 8)      # WebP wirft sonst die Farbe unter ganz durchsichtigen Stellen weg
    cv2.imwrite(OUT + name + '_farbe.webp', farbe, [cv2.IMWRITE_WEBP_QUALITY, 93]); cv2.imwrite(OUT + name + '_normal.webp', normal, [cv2.IMWRITE_WEBP_QUALITY, 92])
    json.dump({'groesse': gr}, open(OUT + name + '.json', 'w'))


if __name__ == '__main__':
    for n in (sys.argv[1:] or LEUTE): bauen(n, LEUTE[n])
