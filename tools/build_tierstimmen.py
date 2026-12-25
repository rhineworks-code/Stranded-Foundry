"""Baut die Stimmen der Tiere aus echten Aufnahmen (CC0/CC-BY-Clips von freesound.org über ESC-50).
python3 tools/build_tierstimmen.py <Zwischenordner> assets/sfx      – lädt fehlende Clips von GitHub."""
import os, re, sys, urllib.request
import numpy as np, soundfile as sf
from scipy.signal import butter, fftconvolve, resample, sosfilt, sosfiltfilt
TMP, OUT = sys.argv[1:3]; SR = 44100; rng = np.random.default_rng(3); BASIS = "https://raw.githubusercontent.com/karolpiczak/ESC-50/master/"
os.makedirs(TMP, exist_ok=True)
def hol(p):
    z = TMP + "/" + os.path.basename(p)
    if not os.path.exists(z): urllib.request.urlretrieve(BASIS + p, z)
    return z
LIC = {}
for l in open(hol("LICENSE")):
    m = re.match(r'- \[(.+?)\.ogg\]: clip derived from (.*?) \((http\S+)\) by (.*) \[(.+?)\]\s*$', l)
    if m: LIC[m[1]] = (m[2], m[3], m[4], m[5])
GENUTZT = set()
def E(f):
    k = "-".join(f.split("-")[:3]); assert LIC[k][3] in ("CC0", "CC-BY"), f; GENUTZT.add(k)
    x, r = sf.read(hol("audio/" + f + ".wav"), dtype="float32", always_2d=True); assert r == SR; x = x.mean(1); return x - x.mean()
def pit(x, k): return resample(x, int(len(x) / k)).astype(np.float32)
def fi(x, f, a): return sosfiltfilt(butter(2, f, a, fs=SR, output="sos"), x)
def nrm(x, p=1.0): return x * (p / max(np.abs(x).max(), 1e-9))
def huell(x, ms=12): n = int(ms * SR / 1000); return np.sqrt(np.convolve(x * x, np.ones(n) / n, "same"))
def rufe(x, thr=0.16, luecke=0.10, kurz=0.05, lang=1.6):
    """einzelne Rufe aus einer Aufnahme schneiden, lauteste zuerst"""
    h = huell(x); a = h > thr * h.max(); i = np.nonzero(a)[0]; out = []
    if not len(i): return out
    s = i[0]; v = i[0]
    for j in list(i[1:]) + [None]:
        if j is None or j - v > luecke * SR:
            if v - s > kurz * SR: out.append((h[s:v].max(), max(0, s - 200), min(len(x), min(v + int(.05 * SR), s + int(lang * SR)))))
            s = j
        v = j
    if not out: j = int(h.argmax()); return [x[max(0, j - int(.03 * SR)):j + int(.35 * SR)]]
    return [x[b:c] for _, b, c in sorted(out, key=lambda q: -q[0])]
def rand(x, a=4, b=40):
    x = np.array(x, float); n = int(a * SR / 1000); m = min(len(x) // 2, int(b * SR / 1000)); x[:n] *= np.linspace(0, 1, n); x[-m:] *= np.linspace(1, 0, m) ** 1.5; return x
def hall(x, t=0.8, k=0.25, f=3500):
    n = int(t * SR); r = rng.normal(size=n) * np.exp(-np.arange(n) / (t * SR / 5)); r = fi(r, f, "low"); r /= np.sqrt((r * r).sum()); y = np.concatenate([x, np.zeros(n)]); c = fftconvolve(x, r); y[:len(c)] += k * c; return y
def folge(*q):
    n = max(int(o * SR) + len(x) for x, g, o in q); y = np.zeros(n)
    for x, g, o in q: i = int(o * SR); y[i:i + len(x)] += nrm(rand(x)) * g
    return y
def raus(n, x, p=0.8):
    x = nrm(rand(x, 3, 60), p); sf.write(f"{OUT}/{n}.wav", (x * 32767).astype(np.int16), SR, subtype="PCM_16"); f = np.abs(np.fft.rfft(x)); print(f"{n}: {len(x)/SR:.2f} s, Schwerpunkt {int((f * np.fft.rfftfreq(len(x), 1/SR)).sum() / f.sum())} Hz")

# Rako: kleine Hunde, heller und kürzer
a = rufe(E("5-208030-A-0")); b = rufe(E("3-170015-A-0")); c = rufe(E("5-213855-A-0")); m = rufe(E("2-110011-A-5"))
raus("tier_rako_0", folge((pit(a[0], 1.25), 1, 0), (pit(a[min(1, len(a) - 1)], 1.42), .8, .20)))
raus("tier_rako_1", pit(b[0], 1.32)); raus("tier_rako_2", folge((pit(c[0], 1.15), .9, 0), (pit(m[0], 1.75), .45, .12)))
# Dornrücken: Schwein und Bulle, tief
g = rufe(E("2-158746-A-2"), .2, .12); h = rufe(E("5-117250-A-2"), .2, .12); u = rufe(E("2-103424-A-3"), .15, .2)
raus("tier_dornruecken_0", fi(pit(g[0], .62), 2600, "low")); raus("tier_dornruecken_1", fi(pit(h[0], .60), 2600, "low")); raus("tier_dornruecken_2", folge((fi(pit(u[0], .72), 1800, "low"), 1, 0), (fi(pit(g[min(1, len(g) - 1)], .6), 2200, "low"), .5, .3)))
# Frostschwinge: Krähe hoch wie ein Falke, mit Hall
k = rufe(E("4-138344-A-9")); l = rufe(E("1-75162-A-9")); n = rufe(E("4-188287-A-9"))
for i, q in enumerate((k[0], l[0], n[0])): raus(f"tier_frostschwinge_{i}", hall(fi(pit(q, [1.75, 1.6, 1.9][i]), 900, "high"), .9, .22, 6000))
# Glutmolch: Frösche tief, etwas Feuer
f1 = rufe(E("4-154793-A-4"), .2, .08); f2 = rufe(E("3-102908-A-4"), .2, .08); feu = E("4-181563-A-12")
raus("tier_glutmolch_0", folge((pit(f1[0], .68), 1, 0), (fi(feu[:int(.7 * SR)], 900, "high"), .22, 0))); raus("tier_glutmolch_1", folge((pit(f2[0], .62), 1, 0), (pit(f2[min(1, len(f2) - 1)], .70), .7, .28)))
# Sporenling: Tropfen als weiches Glucksen
t1 = rufe(E("3-156907-A-15"), .15, .05, .01); t2 = rufe(E("4-188293-A-15"), .15, .05, .01); t3 = rufe(E("3-166326-A-15"), .15, .05, .01)
raus("tier_sporenling_0", hall(folge((pit(t1[0], .55), 1, 0), (pit(t2[0], .72), .8, .16), (pit(t1[0], .90), .6, .30)), 1.2, .35, 5000)); raus("tier_sporenling_1", hall(folge((pit(t3[0], .60), .9, 0), (pit(t1[0], .68), .8, .13)), 1.2, .35, 5000))
# Hüpfling: kurze Vogellaute
z = rufe(E("3-181132-A-14"), .2, .03, .03, .5); z2 = rufe(E("4-182795-A-14"), .2, .03, .03, .5)
raus("tier_huepfling_0", folge((pit(z[0], .85), 1, 0), (pit(z[min(1, len(z) - 1)], 1.0), .7, .13))); raus("tier_huepfling_1", pit(z2[0], .80)); raus("tier_huepfling_2", folge((pit(z2[min(1, len(z2) - 1)], .9), .8, 0), (pit(z[0], 1.1), .6, .10), (pit(z[0], .95), .7, .20)))
# Stelzer: Kälber, weich mit Hall
w = rufe(E("5-253085-A-3"), .2, .25, .2, 2.0); w2 = rufe(E("3-163727-A-3"), .2, .25, .2, 2.0)
raus("tier_stelzer_0", hall(fi(pit(w[0], 1.22), 2600, "low"), 1.6, .30, 2500)); raus("tier_stelzer_1", hall(fi(pit(w2[0], 1.45), 2600, "low"), 1.6, .30, 2500))
# Rollkäfer: Grillenzirpen
q = rufe(E("2-110613-A-13"), .25, .06, .04, .5); q2 = rufe(E("2-80844-A-13"), .25, .06, .04, .5)
raus("tier_rollkaefer_0", pit(q[0], .75), .6); raus("tier_rollkaefer_1", pit(q2[0], .7), .6)
# Segler: Kuhruf stark verlangsamt, fern
raus("tier_segler_0", hall(fi(pit(w2[0], .50), 1300, "low"), 2.4, .55, 1500), .7); raus("tier_segler_1", hall(fi(pit(u[0], .85), 1500, "low"), 2.4, .55, 1500), .7)
# Kampf: Biss, Frost, Glutball, Sporenwolke
an = rufe(E("2-117271-A-0"), .25, .05, .05, .45); raus("tier_biss_0", pit(an[0], 1.1)); raus("tier_biss_1", pit(an[min(1, len(an) - 1)], 1.2))
gl = E("3-203374-A-39"); gl2 = E("4-204777-A-39"); raus("tier_frost_0", fi(pit(rufe(gl, .1, .3, .05, .9)[0], 1.5), 1500, "high"), .6); raus("tier_frost_1", fi(pit(rufe(gl2, .1, .3, .05, .9)[0], 1.6), 1500, "high"), .6)
ws = E("5-213802-A-12")[:int(.9 * SR)]; e = np.exp(-np.linspace(0, 5, len(ws))) * np.minimum(1, np.linspace(0, 14, len(ws))); raus("tier_glut_0", folge((fi(pit(ws, .7)[:len(e)], 1700, "low") * e, 1, 0), (feu[:int(.5 * SR)] * np.linspace(1, 0, int(.5 * SR)), .35, .05)))
sp = rng.normal(size=int(1.3 * SR)); e = np.minimum(1, np.linspace(0, 20, len(sp))) * np.exp(-np.linspace(0, 4.5, len(sp))); raus("tier_sporen_0", folge((fi(sp, [500, 3200], "band") * e, .5, 0), (hall(pit(t1[0], .4), 1.0, .5, 4000), 1, .02)), .7)
with open(TMP + "/credits.txt", "w") as f:
    for k in sorted(GENUTZT): f.write(f"- {LIC[k][0]} – {LIC[k][2]} ({LIC[k][1]}) [{LIC[k][3]}]\n")
