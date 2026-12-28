"""Bodenschichten aus Fotoscans (Poly Haven, CC0): je Schicht <name>_a.png (Farbe + Höhe) und <name>_n.png (Normale RG, Rauheit, Verschattung).
Die mittlere Farbe wird an die bisherige angeglichen, darauf bauen die Einfärbungen der Landschaften auf.
Aufruf: python3 tools/echt/boden.py <ausgabe>   danach  godot -s tools/bake_ground.gd -- <ausgabe>"""
import glob, os, sys
import numpy as np, cv2
VEG = os.environ.get('VEG', '/home/claude/veg')
N = 2048
# Name: (Scan, Zielfarbe linear, wie stark einzelne Kanäle angeglichen werden, Kontrast)
S = {'gras': ('forrest_ground_01', (.110, .122, .042), .85, 1.0), 'trocken': ('leafy_grass', (.215, .172, .080), .8, 1.0),
     'erde': ('forest_ground_04', (.118, .080, .048), .7, 1.05), 'sand': ('sandy_gravel_02', (.405, .295, .170), .9, 1.0),
     'geroell': ('ganges_river_pebbles', (.185, .162, .135), .5, 1.0), 'erz': ('rock_boulder_dry', (.176, .159, .139), .6, 1.15),
     'wueste': ('red_mud_stones', (.400, .165, .072), .8, 1.1), 'eis': ('snow_02', (.600, .670, .760), .6, .85),
     'schlacke': ('rock_ground', (.052, .046, .045), .5, 1.25), 'pilzmoos': ('concrete_moss', (.052, .088, .100), .9, 1.35),
     'schotter': ('gray_rocks', (.160, .158, .150), 1.0, 1.25)}
lin = lambda c: np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
enc = lambda c: np.where(c <= .0031308, c * 12.92, 1.055 * np.clip(c, 0, None) ** (1 / 2.4) - .055)
lade = lambda t, k: cv2.resize(cv2.imread(glob.glob(f'{VEG}/tex/{t}/{k}.*')[0], cv2.IMREAD_COLOR), (N, N), interpolation=cv2.INTER_AREA).astype('f4') / 255

for z, (t, ziel, k, kon) in S.items():
    c = lin(lade(t, 'Diffuse')[..., ::-1])
    m = c.reshape(-1, 3).mean(0)
    ziel = np.array(ziel)
    g = (ziel / m) ** k * (ziel.mean() / m.mean()) ** (1 - k)
    # große Flecken im Foto abschwächen, sonst sieht man die Wiederholung
    w = cv2.copyMakeBorder(c.astype('f4'), 400, 400, 400, 400, cv2.BORDER_WRAP)
    w = cv2.resize(cv2.GaussianBlur(cv2.resize(w, None, fx=.125, fy=.125, interpolation=cv2.INTER_AREA), (0, 0), 22), (N + 800, N + 800))[400:-400, 400:-400]
    c = c * (m / np.maximum(w, .01)) ** .65
    c = m * (c / m) ** kon
    c = c * (m / c.reshape(-1, 3).mean(0)) * g
    h = lade(t, 'Displacement')[..., 0]
    lo, hi = np.percentile(h, [1, 99]); h = np.clip((h - lo) / (hi - lo), 0, 1)
    h = np.clip(.5 + (h - h.mean()) * .85, 0, 1)
    n = lade(t, 'nor_gl'); r = lade(t, 'Rough')[..., 0]; ao = lade(t, 'AO')[..., 0]
    a = np.dstack([enc(np.clip(c, 0, 1))[..., ::-1], h])
    if z == 'erz':              # Adern der bisherigen Schicht (Alpha) behalten
        ao = cv2.resize(cv2.imread(f'{VEG}/boden_alt/5_n.png', -1)[..., 3], (N, N), interpolation=cv2.INTER_CUBIC).astype('f4') / 255
    else:
        ao = np.clip(ao, .2, 1)
    cv2.imwrite(f'{sys.argv[1]}/{z}_a.png', (np.clip(a, 0, 1) * 255 + .5).astype('u1'))
    cv2.imwrite(f'{sys.argv[1]}/{z}_n.png', (np.clip(np.dstack([r, n[..., 1], n[..., 2], ao]), 0, 1) * 255 + .5).astype('u1'))
    print(z, c.reshape(-1, 3).mean(0).round(3))
