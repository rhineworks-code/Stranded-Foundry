"""Symbolschrift mit Controller-Knöpfen (Xbox und PlayStation) für Texte: assets/fonts/pad.ttf
Zeichen ab U+F0000 (Ebene 15, dort hat keine Systemschrift eigene Zeichen), Reihenfolge siehe NAMEN. Buchstaben stammen aus Chakra Petch (OFL)."""
import math, sys
from fontTools.ttLib import TTFont
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.pens.reverseContourPen import ReverseContourPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.boundsPen import BoundsPen

Q = TTFont("assets/fonts/ChakraPetch-SemiBold.ttf"); gs = Q.getGlyphSet(); cm = Q.getBestCmap(); U = Q["head"].unitsPerEm
EM = 1000; CY = 350; R = 610            # Mitte auf halber Versalhöhe, Symbole größer als die Schrift

def kreis(p, x, y, r, loch=False, n=8):
    a = [2 * math.pi * i / n for i in range(n)]
    if not loch: a = a[::-1]
    k = r / math.cos(math.pi / n); s = 1 if loch else -1; h = math.pi / n * s
    p.moveTo((x + r * math.cos(a[0]), y + r * math.sin(a[0])))
    for i in range(n):
        b = a[(i + 1) % n]; m = a[i] + h; p.qCurveTo((x + k * math.cos(m), y + k * math.sin(m)), (x + r * math.cos(b), y + r * math.sin(b)))
    p.closePath()

def poly(p, pts, loch=False):
    ar = sum(x0 * y1 - x1 * y0 for (x0, y0), (x1, y1) in zip(pts, pts[1:] + pts[:1]))
    if (ar > 0) != loch: pts = pts[::-1]
    p.moveTo(pts[0]); [p.lineTo(q) for q in pts[1:]]; p.closePath()

def rund(p, x0, y0, x1, y1, r, loch=False):
    r = r if isinstance(r, (list, tuple)) else [r] * 4; pts = []
    for cx, cy, rr, w in ((x1, y1, r[0], 0), (x0, y1, r[1], 90), (x0, y0, r[2], 180), (x1, y0, r[3], 270)):
        mx = cx - rr if cx == x1 else cx + rr; my = cy - rr if cy == y1 else cy + rr
        for i in range(7): a = math.radians(w + 15 * i); pts.append((mx + rr * math.cos(a), my + rr * math.sin(a)))
    poly(p, pts, loch)

def text(p, t, x, y, h, loch=True):
    """Text mittig, Versalhöhe h; als Loch in der Fläche"""
    adv = 0; teile = []
    for c in t: teile.append((cm[ord(c)], adv)); adv += Q["hmtx"][cm[ord(c)]][0]
    bp = BoundsPen(gs)
    for g, a in teile: gs[g].draw(TransformPen(bp, (1, 0, 0, 1, a, 0)))
    x0, y0, x1, y1 = bp.bounds; s = h / (y1 - y0)
    for g, a in teile:
        ziel = TransformPen(p, (s, 0, 0, s, x + (a - (x0 + x1) / 2) * s, y - (y0 + y1) / 2 * s))
        gs[g].draw(ReverseContourPen(ziel) if loch else ziel)

def knopf(t):
    def f(p): kreis(p, R, CY, R - 40); text(p, t, R, CY, 620)
    return f, 2 * R
def schulter(t, trigger=False):
    def f(p):
        rund(p, 40, CY - 400, 1500, CY + (560 if trigger else 400), [330, 330, 120, 120] if trigger else [240, 240, 120, 120]); text(p, t, 770, CY - (0 if not trigger else -20), 460)
    return f, 1540
def stick(t, druck=False):
    def f(p):
        kreis(p, R, CY, R - 30); kreis(p, R, CY, R - 120, True); kreis(p, R, CY, R - 190); text(p, t, R, CY, 470)
        if druck: poly(p, [(R - 150, CY + 760), (R + 150, CY + 760), (R, CY + 610)])
    return f, 2 * R
def kreuz(an):
    def f(p):
        a, b = 200, 560; q = lambda x, y: (R + x, CY + y)
        poly(p, [q(-a, -b), q(a, -b), q(a, -a), q(b, -a), q(b, a), q(a, a), q(a, b), q(-a, b), q(-a, a), q(-b, a), q(-b, -a), q(-a, -a)])
        for n, (dx, dy) in {"o": (0, 1), "u": (0, -1), "l": (-1, 0), "r": (1, 0)}.items():
            if n in an: continue
            i, o, w = 190, 495, 130            # nicht gemeinte Richtungen sind hohl
            pts = [q(dx * i + dy * w, dy * i + dx * w), q(dx * o + dy * w, dy * o + dx * w), q(dx * o - dy * w, dy * o - dx * w), q(dx * i - dy * w, dy * i - dx * w)]; poly(p, pts, True)
    return f, 2 * R
def menue(p):
    kreis(p, R, CY, R - 40)
    for y in (-190, 0, 190): rund(p, R - 300, CY + y - 48, R + 300, CY + y + 48, 40, True)
def ansicht(p):
    kreis(p, R, CY, R - 40); rund(p, R - 310, CY - 40, R + 110, CY + 280, 40, True); rund(p, R - 220, CY + 40, R + 20, CY + 200, 20)
    poly(p, [(R - 110, CY - 100), (R - 110, CY - 280), (R + 310, CY - 280), (R + 310, CY + 40), (R + 170, CY + 40), (R + 170, CY - 60), (R + 220, CY - 60), (R + 220, CY - 190), (R - 20, CY - 190), (R - 20, CY - 100)], True)
def ps(art):
    def f(p):
        kreis(p, R, CY, R - 40)
        if art == "x":
            for s in (1, -1):
                c = [(-330, -230), (-230, -330), (330, 230), (230, 330)]
            a = 75; L = 330; pts = [(0, a), (L - a * 0, L + 0)]
            d = 62; e = 310; pts = [(-e - d, -e + d), (-e + d, -e - d), (0, -2 * d), (e - d, -e - d), (e + d, -e + d), (2 * d, 0), (e + d, e - d), (e - d, e + d), (0, 2 * d), (-e + d, e + d), (-e - d, e - d), (-2 * d, 0)]
            poly(p, [(R + x, CY + y) for x, y in pts], True)
        elif art == "o": kreis(p, R, CY, 360, True); kreis(p, R, CY, 250)
        elif art == "q": rund(p, R - 310, CY - 310, R + 310, CY + 310, 10, True); rund(p, R - 205, CY - 205, R + 205, CY + 205, 6)
        else:
            t = lambda r, o: [(R + r * math.cos(math.radians(w)), CY + o + r * math.sin(math.radians(w))) for w in (90, 210, 330)]
            poly(p, t(420, -70), True); poly(p, t(220, -70))
    return f, 2 * R
def ring(p):
    kreis(p, R, CY, R - 60); kreis(p, R, CY, 300, True)
    for i in range(8):
        w = math.radians(45 * i + 22.5); c, s = math.cos(w), math.sin(w); b = 22
        poly(p, [(R + c * 295 - s * b, CY + s * 295 + c * b), (R + c * 555 - s * b, CY + s * 555 + c * b), (R + c * 555 + s * b, CY + s * 555 - c * b), (R + c * 295 + s * b, CY + s * 295 - c * b)], True)
    kreis(p, R, CY, 120)

NAMEN = [("a", knopf("A")), ("b", knopf("B")), ("x", knopf("X")), ("y", knopf("Y")), ("lb", schulter("LB")), ("rb", schulter("RB")), ("lt", schulter("LT", True)), ("rt", schulter("RT", True)),
         ("ls", stick("L")), ("rs", stick("R")), ("ls_d", stick("L", True)), ("rs_d", stick("R", True)), ("hoch", kreuz("o")), ("runter", kreuz("u")), ("links", kreuz("l")), ("rechts", kreuz("r")), ("quer", kreuz("lr")), ("senk", kreuz("ou")), ("kreuz", kreuz("lrou")),
         ("start", (menue, 2 * R)), ("back", (ansicht, 2 * R)), ("ps_x", ps("x")), ("ps_o", ps("o")), ("ps_q", ps("q")), ("ps_d", ps("d")), ("l1", schulter("L1")), ("r1", schulter("R1")), ("l2", schulter("L2", True)), ("r2", schulter("R2", True)), ("ring", (ring, 2 * R))]
fb = FontBuilder(EM, isTTF=True); ord_ = [".notdef"] + [n for n, _ in NAMEN]; fb.setupGlyphOrder(ord_); fb.setupCharacterMap({0xF0000 + i: n for i, (n, _) in enumerate(NAMEN)})
gl, hm = {}, {".notdef": (500, 0)}; p = TTGlyphPen(None); gl[".notdef"] = p.glyph()
for n, (f, w) in NAMEN: p = TTGlyphPen(None); f(p); gl[n] = p.glyph(); hm[n] = (int(w) + 60, 0)
fb.setupGlyf(gl); fb.setupHorizontalMetrics({n: (hm[n][0], gl[n].xMin if hasattr(gl[n], "xMin") and gl[n].numberOfContours else 0) for n in ord_}); fb.setupHorizontalHeader(ascent=800, descent=-200)
fb.setupNameTable({"familyName": "Stranded Pad", "styleName": "Regular"}); fb.setupOS2(sTypoAscender=800, usWinAscent=1000, usWinDescent=400); fb.setupPost(); fb.save("assets/fonts/pad.ttf")
print(" ".join(f"{n}={0xF0000 + i:X}" for i, (n, _) in enumerate(NAMEN)))
