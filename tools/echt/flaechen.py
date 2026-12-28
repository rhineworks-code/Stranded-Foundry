"""Kachelbare Oberflächen aus Fotoscans (Poly Haven, CC0) für Pilze, Basalt und Eis: <name>_a.webp (Farbe, linear um 0.5 verteilt), <name>_n.webp (Normale RG, Rauheit B).
eis.webp ist gerechnet: R feine Risse, G tiefe Sprünge, B Luftblasen und Schlieren.
Aufruf: python3 tools/echt/flaechen.py [namen]"""
import glob, os, sys
import numpy as np, cv2
VEG = os.environ.get('VEG', '/home/claude/veg')
ZIEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'echt')
W = [cv2.IMWRITE_WEBP_QUALITY, 94]
lade = lambda t, k, n: cv2.resize(cv2.imread(glob.glob(f'{VEG}/tex/{t}/{k}.*')[0], cv2.IMREAD_COLOR), (n, n), interpolation=cv2.INTER_AREA).astype('f4') / 255


def weich(c, s):
    r = int(s * 3)
    return cv2.GaussianBlur(cv2.copyMakeBorder(c, r, r, r, r, cv2.BORDER_WRAP), (0, 0), s)[r:-r, r:-r]


def gleich(c, k=.7, s=90):          # große Helligkeitsflecken herausnehmen
    return c * (c.reshape(-1, 3).mean(0) / np.maximum(weich(c, s), .01)) ** k


def mische(n1, n2, a, b):           # zwei Normalenkarten addieren (BGR)
    x = (n1[..., 2] * 2 - 1) * a + (n2[..., 2] * 2 - 1) * b
    y = (n1[..., 1] * 2 - 1) * a + (n2[..., 1] * 2 - 1) * b
    return np.clip(x * .5 + .5, 0, 1), np.clip(y * .5 + .5, 0, 1)


def schreibe(z, c, nx, ny, r):
    cv2.imwrite(f'{ZIEL}/{z}_a.webp', (np.clip(c, 0, 1) * 255 + .5).astype('u1'), W)
    cv2.imwrite(f'{ZIEL}/{z}_n.webp', (np.clip(np.dstack([r, ny, nx]), 0, 1) * 255 + .5).astype('u1'), W)
    print(z, c.reshape(-1, 3).mean(0).round(3), os.path.getsize(f'{ZIEL}/{z}_a.webp') // 1024, os.path.getsize(f'{ZIEL}/{z}_n.webp') // 1024, 'KB')


def einfach(z, t, n=1024, k=.7, a=1.0):
    nm = lade(t, 'nor_gl', n)
    schreibe(z, gleich(lade(t, 'Diffuse', n), k), *mische(nm, nm, a, 0), lade(t, 'Rough', n)[..., 0])


def pilzhut(n=1024):
    grau = lambda c: c @ np.array([.12, .58, .30], 'f4')
    f = grau(gleich(np.rot90(lade('fever_tree_bark', 'Diffuse', n)).copy()))
    g = grau(gleich(lade('bark_bluegum', 'Diffuse', n)))
    m = np.clip(.5 * (f / f.mean()) ** .8 * (g / g.mean()) ** .45, 0, 1)
    warm = weich(np.random.default_rng(3).random((n, n)).astype('f4'), 24); warm = (warm - warm.min()) / np.ptp(warm)
    c = np.dstack([m * (1.05 - .12 * warm), m, m * (.95 + .12 * warm)])
    x, y = mische(lade('leather_white', 'nor_gl', n), lade('bark_bluegum', 'nor_gl', n), 2.2, .45)
    schreibe('pilzhut', c, x, y, np.clip(.42 + (.5 - m) * .5, .2, .9))


def eis(n=1024):
    rng = np.random.default_rng(11)

    def zellen(k, verzerrt):
        p = rng.random((k, 2)).astype('f4') * n
        p = np.concatenate([p + np.array([i, j], 'f4') * n for i in (-1, 0, 1) for j in (-1, 0, 1)])
        r = np.dstack([weich(rng.random((n, n)).astype('f4'), s) for s in verzerrt for _ in (0, 1)])
        r = (r - r.mean((0, 1))) / r.std((0, 1))
        yy, xx = np.mgrid[0:n, 0:n].astype('f4')
        xx = xx + r[..., 0] * 9 + r[..., 2] * 2.2; yy = yy + r[..., 1] * 9 + r[..., 3] * 2.2
        from scipy.spatial import cKDTree
        d, _ = cKDTree(p).query(np.dstack([xx, yy]).reshape(-1, 2), 2, workers=2)
        return (d[:, 1] - d[:, 0]).reshape(n, n).astype('f4')
    a = np.exp(-(zellen(420, (12, 3)) / 1.6) ** .8) * np.clip(weich(rng.random((n, n)).astype('f4'), 40) * 18 - 8.4, 0, 1)
    b = np.exp(-(zellen(34, (30, 5)) / 3.2) ** .7)
    c = np.zeros((n, n), 'f4')
    for _ in range(900):
        x, y = rng.integers(8, n - 8, 2); cv2.circle(c, (int(x), int(y)), int(rng.choice([1, 1, 2, 2, 3, 5])), float(rng.uniform(.3, 1)), -1, cv2.LINE_AA)
    s = weich(cv2.resize(rng.random((n, 32)).astype('f4'), (n, n)), 5); s = (s - s.min()) / np.ptp(s)
    c = np.maximum(c * .8, np.clip(s - .5, 0, 1) * 1.2)
    cv2.imwrite(f'{ZIEL}/eis.webp', (np.clip(np.dstack([c, b, a]), 0, 1) * 255 + .5).astype('u1'), W)
    print('eis', os.path.getsize(f'{ZIEL}/eis.webp') // 1024, 'KB')


def wand(n=2048):
    """große Felswand für Berge, Klippen und Höhlen: geschichteter Fels, fast grau (die Landschaft färbt), Mittelwert wie die frühere Textur"""
    lin = lambda c: np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
    enc = lambda c: np.where(c <= .0031308, c * 12.92, 1.055 * np.clip(c, 0, None) ** (1 / 2.4) - .055)
    c = lin(gleich(lade('cliff_side', 'Diffuse', n), .8, 170))
    l = c @ np.array([.15, .50, .35], 'f4'); l = l / l.mean()
    f = c / c.reshape(-1, 3).mean(0)                       # Farbabweichung vom Mittel, ohne den Orangestich
    c = (l[..., None] * .62 + f * .38) ** .95 * np.array([.336, .379, .405])
    x, y = mische(lade('cliff_side', 'nor_gl', n), lade('cliff_side', 'nor_gl', n), 1.0, 0)
    schreibe('wand', enc(np.clip(c, 0, 1)), x, y, lade('cliff_side', 'Rough', n)[..., 0])


MACH = {'wand': wand, 'pilzhut': pilzhut, 'pilzstiel': lambda: einfach('pilzstiel', 'bark_willow_02'), 'basalt': lambda: einfach('basalt', 'dark_rock_02', a=1.2), 'eis': eis}
if __name__ == '__main__':
    for z in (sys.argv[1:] or MACH):
        MACH[z]()
