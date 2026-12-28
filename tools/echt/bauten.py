"""Oberflächen der Gebäude und Hallen aus Fotoscans (Poly Haven, CC0). Mittlere Farbe und Rauheit bleiben wie bei den früheren
gemalten Texturen, damit alle Farbtöne der Modelle stimmen. Die Blechfugen kommen aus der alten Zeichnung (tools/echt/alt).
Aufruf: python3 tools/echt/bauten.py  ->  assets/echt/"""
import os
import numpy as np, cv2
from flaechen import lade, weich, gleich, W
H = os.path.dirname(os.path.abspath(__file__)); Z = os.path.join(H, '..', '..', 'assets', 'echt')
lin = lambda c: np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4).astype('f4')
enc = lambda c: np.where(c <= .0031308, c * 12.92, 1.055 * np.clip(c, 0, None) ** (1 / 2.4) - .055)
grau = lambda c: c @ np.array([.12, .58, .30], 'f4')
alt = lambda n, g: cv2.resize(cv2.imread(f'{H}/alt/{n}.png', cv2.IMREAD_COLOR), (g, g), interpolation=cv2.INTER_CUBIC).astype('f4') / 255


def aufmittel(c, ziel):                          # lineare Farbe auf den Zielwert bringen (auch wenn oben gekappt wird)
    for _ in range(6):
        c = c * (np.array(ziel) / np.clip(c, 0, 1).reshape(-1, 3).mean(0))
    return np.clip(c, 0, 1)


def sicher(n, b):
    cv2.imwrite(f'{Z}/{n}.webp', (np.clip(b, 0, 1) * 255 + .5).astype('u1'), W)
    print(n, b.shape, os.path.getsize(f'{Z}/{n}.webp') // 1024, 'KB')


def normal(n, *teile):                           # Summe von (Karte BGR, Stärke)
    x = sum((k[..., 2] * 2 - 1) * s for k, s in teile); y = sum((k[..., 1] * 2 - 1) * s for k, s in teile)
    z = np.sqrt(np.clip(1 - x * x - y * y, .05, 1))
    l = np.sqrt(x * x + y * y + z * z)
    sicher(n, np.dstack([z / l * .5 + .5, y / l * .5 + .5, x / l * .5 + .5]))


def lack(g=2048):
    """lackiertes Blech: Fugen und Nieten der Zeichnung, darauf Kratzer, Läufer und Abrieb aus dem Scan"""
    a = lin(alt('steel2', g)); fuge = grau(a) / np.maximum(weich(grau(a), 60), .01)
    s = gleich(lade('green_metal_rust', 'Diffuse', g), .8, 120); l = lin(s); m = l.reshape(-1, 3).mean(0); f = l / m
    hell = grau(f)
    rost = np.clip((l[..., 2] / np.maximum(l[..., 1], .004) - 1.0) * 1.3, 0, 1)                # gelbbraune Stellen im grünen Lack
    b = lin(np.rot90(gleich(lade('blue_metal_plate', 'Diffuse', g), .9, 90)).copy()); schlier = grau(b / b.reshape(-1, 3).mean(0))
    c = np.clip(hell, .3, 1.5) ** .36 * np.clip(schlier, .5, 1.6) ** .28 * fuge
    c = c[..., None] * (1 - rost[..., None] * (1 - np.array([.22, .40, .66])) * .75)
    sicher('blech_a', enc(aufmittel(c, (.787, .788, .789))))
    normal('blech_n', (alt('steel2_n', g), .9), (lade('green_metal_rust', 'nor_gl', g), .26), (lade('leather_white', 'nor_gl', g), .12))
    # dieselben Spuren ohne Fugen für die Hallenteile: R Helligkeit (0.5 = unverändert), G Rost, B Rauheit
    rr = lade('green_metal_rust', 'Rough', g)[..., 0]
    p = np.dstack([.5 + (rr - rr.mean()) * 1.1, rost, .5 * np.clip(hell, .3, 1.8) ** .7 * np.clip(schlier, .5, 1.6) ** .3])
    sicher('lack_a', cv2.resize(p.astype('f4'), (1024, 1024), interpolation=cv2.INTER_AREA))
    r0 = alt('steel2_r', g)[..., 2]; r = lade('green_metal_rust', 'Rough', g)[..., 0]; q = np.rot90(lade('blue_metal_plate', 'Rough', g)[..., 0])
    r = r0 + (r - r.mean()) * .9 + (q - q.mean()) * .6 + rost * .25
    sicher('blech_r', np.repeat(np.clip(r - r.mean() + r0.mean(), .08, 1)[..., None], 3, 2))


def einfach(z, t, ziel, g=2048, k=.8, sigma=170, kon=1.0, staerke=1.0, satt=1.0):
    c = lin(gleich(lade(t, 'Diffuse', g), k, sigma)); m = c.reshape(-1, 3).mean(0)
    c = (c / m) ** kon; l = grau(c)[..., None]; c = l + (c - l) * satt
    sicher(z + '_a', enc(aufmittel(np.clip(c, 0, None), ziel[::-1])))
    normal(z + '_n', (lade(t, 'nor_gl', g), staerke))


if __name__ == '__main__':
    lack()
    einfach('beton', 'concrete_floor_02', (.320, .306, .279), kon=.62, satt=.5)
    einfach('schalbeton', 'concrete_layers_02', (.320, .310, .290), k=.6, kon=1.15)
    einfach('mauer', 'rock_wall_15', (.206, .183, .148), kon=.80, satt=.75, staerke=1.1)
    normal('lack_n', (lade('green_metal_rust', 'nor_gl', 1024), .7), (lade('leather_white', 'nor_gl', 1024), .25))
