"""Asphalt, Gehwegplatten und Pflaster für „Neue Heimat“ aus Fotoscans (Poly Haven, CC0: asphalt_pit_lane, concrete_pavement, brick_pavement_02).
Aufruf: python3 tools/echt/strasse.py <Ordner mit den heruntergeladenen 1k-JPGs>  ->  assets/echt/{asphalt,gehweg,pflaster}_{a,n}.webp
_a: Farbe, Alpha = Rauheit; _n: Normale"""
import sys, os
import numpy as np, cv2
Q = sys.argv[1]; Z = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'echt')
lin = lambda c: np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
enc = lambda c: np.where(c <= .0031308, c * 12.92, 1.055 * np.clip(c, 0, None) ** (1 / 2.4) - .055)
for name, quelle, ziel, satt, kon in (('asphalt', 'asphalt_pit_lane', (.060, .061, .063), .25, .9), ('gehweg', 'concrete_pavement', (.235, .228, .212), .55, 1.0), ('pflaster', 'brick_pavement_02', (.200, .172, .148), .8, 1.0)):
    a = lin(cv2.imread(f'{Q}/{quelle}_diff.jpg').astype('f4') / 255); m = a.reshape(-1, 3).mean(0); g = a.mean(2, keepdims=True)
    # großflächige Helligkeit herausnehmen, sonst sieht man die Wiederholung
    w = cv2.GaussianBlur(cv2.copyMakeBorder(g[..., 0], 512, 512, 512, 512, cv2.BORDER_WRAP), (0, 0), 90)[512:-512, 512:-512][..., None]
    a = a * (g.mean() / w) ** .85; g = a.mean(2, keepdims=True); a = g + (a - g) * satt; a = (a / a.reshape(-1, 3).mean(0)) ** kon; a = a / a.reshape(-1, 3).mean(0) * np.array(ziel[::-1])
    r = cv2.imread(f'{Q}/{quelle}_rough.jpg', 0)
    b = np.dstack([(np.clip(enc(a), 0, 1) * 255 + .5).astype('u1'), np.maximum(r, 10)])
    cv2.imwrite(f'{Z}/{name}_a.webp', b, [cv2.IMWRITE_WEBP_QUALITY, 90]); cv2.imwrite(f'{Z}/{name}_n.webp', cv2.imread(f'{Q}/{quelle}_nor_gl.jpg'), [cv2.IMWRITE_WEBP_QUALITY, 90])
    print(name, b.shape, r.mean())
