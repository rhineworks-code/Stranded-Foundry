#!/usr/bin/env python3
"""Logo „rhineworks-code GMNG“: Zahnring (works), Spitzklammern (code), dazwischen als Schrägstrich der Rhein.
Aufruf: python3 make_studio_logo.py <Fontordner> <Ausgabe>   (Fonts: Michroma, Chakra Petch – SIL OFL)"""
import math, sys, os
import numpy as np, cairosvg
from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
F, OUT = sys.argv[1], sys.argv[2]
C = 512.0
def P(pts, close=True): return "M" + "L".join("%.2f %.2f" % (x, y) for x, y in pts) + ("Z" if close else "")

def gear(n=12, ro=446, rr=392, ri=338):
    pts = []
    for i in range(n):
        a0 = (i + 0.5) * 2 * math.pi / n
        for f, r in [(-0.5, rr), (-0.27, rr), (-0.205, ro), (0.205, ro), (0.27, rr), (0.5, rr)]:
            a = a0 + f * 2 * math.pi / n
            if f == -0.5 or f == 0.27:
                for k in range(8):
                    b = a + (0.23 * 2 * math.pi / n) * k / 8
                    pts.append((C + rr * math.cos(b), C + rr * math.sin(b)))
            elif f not in (0.5,): pts.append((C + r * math.cos(a), C + r * math.sin(a)))
    inner = [(C + ri * math.cos(-k * math.pi / 120), C + ri * math.sin(-k * math.pi / 120)) for k in range(240)]
    return P(pts) + P(inner)

T = np.linspace(0, 1, 900)
def center(t):
    return C + 178 * (1 - 2 * t) - 74 * np.sin(2 * math.pi * t) * (0.35 + 0.65 * np.sin(math.pi * t)), 26 + 972 * t
X, Y = center(T); DX = np.gradient(X, T); DY = np.gradient(Y, T); L = np.hypot(DX, DY); NX, NY = DY / L, -DX / L
def ribbon(off, half, ext0=0.0, ext1=1.0):
    m = (T >= ext0) & (T <= ext1); t = T[m]
    s = 0.55 + 0.45 * np.sin(math.pi * t)                     # in der Mitte breiter
    u = (t - ext0) / (ext1 - ext0); tip = np.minimum(1, np.minimum(u, 1 - u) / 0.16); tip = np.sin(tip * math.pi / 2) ** 0.8
    o, h = off * s, half * s * tip
    a = list(zip(X[m] + NX[m] * (o + h), Y[m] + NY[m] * (o + h))); b = list(zip(X[m] + NX[m] * (o - h), Y[m] + NY[m] * (o - h)))
    return P(a + b[::-1])
river = [ribbon(-46, 13, 0.07, 0.90), ribbon(0, 19), ribbon(46, 13, 0.10, 0.93)]
def band(w): return P([(x + nx * w * (0.55 + 0.45 * math.sin(math.pi * t)), y + ny * w * (0.55 + 0.45 * math.sin(math.pi * t))) for x, y, nx, ny, t in zip(X, Y, NX, NY, T)] + [(x - nx * w * (0.55 + 0.45 * math.sin(math.pi * t)), y - ny * w * (0.55 + 0.45 * math.sin(math.pi * t))) for x, y, nx, ny, t in list(zip(X, Y, NX, NY, T))[::-1]])
def chev(s):
    q = [(148, -152), (212, -152), (92 + 0, 0)]
    pts = [(-158, -146), (-90, -146), (-206, 0), (-90, 146), (-158, 146), (-274, 0)]
    return P([(C + s * x, C + y) for x, y in pts])

DEF = '''<defs>
<linearGradient id="st" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#f4f7fa"/><stop offset=".48" stop-color="#b9c4ce"/><stop offset=".52" stop-color="#8d9aa6"/><stop offset="1" stop-color="#dfe6ec"/></linearGradient>
<linearGradient id="rv" gradientUnits="userSpaceOnUse" x1="700" y1="20" x2="330" y2="1000"><stop offset="0" stop-color="#7df0ff"/><stop offset=".5" stop-color="#19b4e6"/><stop offset="1" stop-color="#0b63c8"/></linearGradient>
<linearGradient id="or" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffb347"/><stop offset="1" stop-color="#ff6a13"/></linearGradient>
<mask id="m"><rect width="1024" height="1024" fill="#fff"/><path d="%s" fill="#000"/></mask></defs>''' % band(92)
def svg(w, h, body, name, sc=1.0):
    cairosvg.svg2png(bytestring=('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d" width="%d" height="%d">%s%s</svg>' % (w, h, w, h, DEF, body)).encode(), write_to=os.path.join(OUT, name), output_width=int(w * sc), output_height=int(h * sc))
G = '<path d="%s" fill="url(#st)" fill-rule="evenodd"/>' % gear()
def cut(name):
    # Lücke im Zahnring, durch die der Rhein fließt
    from PIL import Image, ImageChops
    svg(1024, 1024, '<path d="%s" fill="#fff"/>' % band(92), "_band.png")
    im = Image.open(os.path.join(OUT, name)); b = Image.open(os.path.join(OUT, "_band.png")).getchannel("A")
    im.putalpha(ImageChops.multiply(im.getchannel("A"), ImageChops.invert(b))); 
    import cv2                                               # lose Splitter der angeschnittenen Zähne entfernen
    al = np.array(im.getchannel("A")); n, lab, st, _ = cv2.connectedComponentsWithStats((al > 8).astype(np.uint8), connectivity=8)
    for k in range(1, n):
        if st[k, 4] < 6000: al[lab == k] = 0
    im.putalpha(Image.fromarray(al)); im.save(os.path.join(OUT, name)); os.remove(os.path.join(OUT, "_band.png"))
R = "".join('<path d="%s" fill="url(#rv)"/>' % r for r in river)
K = '<path d="%s" fill="url(#or)"/><path d="%s" fill="url(#or)"/>' % (chev(1), chev(-1))
# einzeln für die Animation
svg(1024, 1024, G, "ring.png"); cut("ring.png"); svg(1024, 1024, R, "rhein.png"); svg(1024, 1024, K, "klammern.png")
def text(font, s, size, x, y, track=0.0, fill="#fff"):
    f = TTFont(os.path.join(F, font)); gs = f.getGlyphSet(); cm = f.getBestCmap(); k = size / f["head"].unitsPerEm; out = []
    for ch in s:
        g = gs[cm[ord(ch)]]; pen = SVGPathPen(gs); g.draw(TransformPen(pen, (k, 0, 0, -k, x, y))); out.append(pen.getCommands()); x += g.width * k + track
    return '<path d="%s" fill="%s"/>' % (" ".join(out), fill), x - track
MI, CP = "michroma-latin-400-normal.woff2", "chakra-petch-latin-600-normal.woff2"
def words(x0, y0, sc=1.0):
    a, x = text(MI, "rhineworks", 118 * sc, x0, y0, 1.5 * sc, "#eef3f7")
    b, x1 = text(MI, "-code", 118 * sc, x + 1.5 * sc, y0, 1.5 * sc, "#2fc3ef")
    w = x1 - x0; g, xe = text(MI, "GMNG", 74 * sc, 0, 0, 0); gw = xe; tr = 74 * sc * 0.62
    gw = gw + 3 * tr; gx = x0 + (w - gw) / 2; gy = y0 + 128 * sc
    c, _ = text(MI, "GMNG", 74 * sc, gx, gy, tr, "url(#orw)")
    ly = gy - 27 * sc; ln = '<path d="M%.1f %.1fH%.1f M%.1f %.1fH%.1f" stroke="#ff8a24" stroke-width="%.1f" opacity=".85"/>' % (x0 + 4, ly, gx - 44 * sc, gx + gw + 44 * sc, ly, x1 - 4, 4 * sc)
    grad = '<defs><linearGradient id="orw" gradientUnits="userSpaceOnUse" x1="0" y1="%.0f" x2="0" y2="%.0f"><stop offset="0" stop-color="#ffc25e"/><stop offset="1" stop-color="#ff6a13"/></linearGradient></defs>' % (gy - 56 * sc, gy)
    return a, b, grad + c + ln, w
a, b, c, w = words(40, 130)
W = int(w + 80)
svg(W, 300, a + b, "wort1.png"); svg(W, 300, c, "wort2.png"); print("Wortbreite", W)
# fertige Gesamtlogos auf durchsichtigem Grund
from PIL import Image
def load(n): return Image.open(os.path.join(OUT, n)).convert("RGBA")
emb = load("ring.png")
for n in ["klammern.png", "rhein.png"]: emb.alpha_composite(load(n))
emb.save(os.path.join(OUT, "studio_emblem.png"))
hoch = Image.new("RGBA", (W, 1360)); hoch.alpha_composite(emb, (W // 2 - 512, 0)); quer = Image.new("RGBA", (1040 + W, 1024)); quer.alpha_composite(emb, (0, 0))
for n in ["wort1.png", "wort2.png"]: hoch.alpha_composite(load(n), (0, 1040)); quer.alpha_composite(load(n), (1020, 372))
hoch.save(os.path.join(OUT, "studio_logo.png")); quer.save(os.path.join(OUT, "studio_logo_quer.png"))
