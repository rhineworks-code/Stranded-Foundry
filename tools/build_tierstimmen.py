"""Baut die Stimmen der Tiere aus echten Aufnahmen (CC0/CC-BY-Clips von freesound.org über ESC-50) und aus eigener Klangsynthese.
Die Rufe werden mit dem WORLD-Vocoder zerlegt: Der Klangkörper (Kehle, Maul) stammt von der Aufnahme, Tonhöhe, Verlauf und Dauer sind
für jede Art und Stimmung neu gezeichnet. Jede Art hat Rufe (tier_<art>), Freude (_froh), Schmerz (_aua) und Drohen (_warn).
python3 tools/build_tierstimmen.py <Zwischenordner> assets/sfx      – lädt fehlende Clips von GitHub."""
import os, re, sys, urllib.request
import numpy as np, soundfile as sf, pyworld as pw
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
    x = nrm(rand(x, 3, 60), p); f = np.abs(np.fft.rfft(x)); e = np.cumsum(f * f); hz = np.searchsorted(e, .9995 * e[-1]) / len(x) * SR        # dunkle Laute kommen mit halber Abtastrate aus
    sf.write(f"{OUT}/{n}.wav", ((resample(x, len(x) // 2) if hz < 9000 else x) * 32000).clip(-32767, 32767).astype(np.int16), SR // 2 if hz < 9000 else SR, subtype="PCM_16"); print(f"{n}: {len(x)/SR:.2f} s, Schwerpunkt {int((f * np.fft.rfftfreq(len(x), 1/SR)).sum() / f.sum())} Hz")


# ---------------------------------------------------------------- Vocoder
_zer = {}
def zerlegen(clip, nr=0, lang=1.6, stimmhaft=True):
    """lautesten (nr = 0) oder nächsten Ruf eines Clips in Tonhöhe, Klangfarbe und Rauschanteil zerlegen"""
    k = (clip, nr)
    if k not in _zer:
        x = fi(E(clip), 70, "high"); r = rufe(x, .14, .07, .05, lang); y = np.ascontiguousarray(r[min(nr, len(r) - 1)], dtype=np.float64); y = y / np.abs(y).max()
        f0, t = pw.harvest(y, SR, f0_floor=71, f0_ceil=1500, frame_period=2.5); f0 = pw.stonemask(y, f0, t, SR); sp = pw.cheaptrick(y, np.where(f0 > 0, f0, 180.0), t, SR); ap = pw.d4c(y, f0, t, SR)
        i = np.nonzero(f0 > 0)[0] if stimmhaft else np.arange(len(f0))
        if len(i) > 12:                    # stumme Stellen im Ruf klingen wie ihre Nachbarn, sonst rauscht es dazwischen
            j = np.clip(np.searchsorted(i, np.arange(len(f0))), 0, len(i) - 1); ap = ap[i[j]]
            s = slice(max(0, i[0] - 4), i[-1] + 4); f0, sp, ap = f0[s], sp[s], ap[s]
        _zer[k] = (f0, sp, ap)
    return _zer[k]
def ruf(clip, verlauf, dauer, kehle=1.0, hauch=0.0, nr=0, rauh=0.0, zittern=(0, 0), huelle=None, hell=0.0):
    """verlauf = [(Zeit 0..1, Hz)], kehle > 1 = kleineres Tier (Resonanzen höher), hauch 0..1, rauh = Unterton-Rauheit, zittern = (Hz, Anteil), hell = Anhebung der Höhen in dB/Oktave"""
    f0, sp, ap = zerlegen(clip, nr); n = int(dauer * 400); u = np.linspace(0, 1, n); q = u * (len(f0) - 1); i0 = np.floor(q).astype(int); i1 = np.minimum(i0 + 1, len(f0) - 1); w = (q - i0)[:, None]
    S = np.exp(np.log(sp[i0] + 1e-14) * (1 - w) + np.log(sp[i1] + 1e-14) * w); A = ap[i0] * (1 - w) + ap[i1] * w; m = S.shape[1]; k = np.arange(m)
    if kehle != 1.0:
        z = np.minimum(k / kehle, m - 1); j = np.floor(z).astype(int); r = z - j; j1 = np.minimum(j + 1, m - 1); S = S[:, j] * (1 - r) + S[:, j1] * r; A = A[:, j] * (1 - r) + A[:, j1] * r
    fr = k * SR / 2 / (m - 1); S = S * 10 ** (hell * np.log2(np.maximum(fr, 200) / 1000) / 10)
    A = np.clip(A + hauch * (1 - A), 0, 1)
    from scipy.interpolate import PchipInterpolator
    t_, h_ = zip(*verlauf); f = np.exp(PchipInterpolator(t_, np.log(h_))(u)); ts = np.arange(n) / 400
    j = np.cumsum(rng.normal(size=n)) ; j -= np.linspace(j[0], j[-1], n); j /= max(np.abs(j).max(), 1e-9); f = f * (1 + .012 * j + zittern[1] * np.sin(2 * np.pi * zittern[0] * ts))
    y = pw.synthesize(f.astype(np.float64), np.ascontiguousarray(S), np.ascontiguousarray(A), SR, 2.5)
    if rauh: y = y * (1 + rauh * np.sin(np.cumsum(np.repeat(f, int(SR / 400))[:len(y)] if len(f) * int(SR / 400) >= len(y) else np.resize(np.repeat(f, int(SR / 400)), len(y))) / SR * np.pi))
    if huelle is None: huelle = [(0, 0), (.06, 1), (.7, .8), (1, 0)]
    a, b = zip(*huelle); return nrm(y * np.interp(np.linspace(0, 1, len(y)), a, b))
def ton(verlauf, dauer, obert=(1, .25, .08), hauch=0.02, huelle=None, zittern=(0, 0), band=(1.0, 2.2)):
    """reiner Tierton aus wenigen Obertönen mit etwas Atemrauschen in der Nähe des Tons"""
    from scipy.interpolate import PchipInterpolator
    n = int(dauer * SR); u = np.linspace(0, 1, n); t_, h_ = zip(*verlauf); f = np.exp(PchipInterpolator(t_, np.log(h_))(u)); ts = np.arange(n) / SR
    j = np.interp(np.arange(n), np.arange(0, n + 900, 900), np.cumsum(rng.normal(size=len(np.arange(0, n + 900, 900))) * .0016)); f = f * (1 + j - np.linspace(j[0], j[-1], n) + zittern[1] * np.sin(2 * np.pi * zittern[0] * ts))
    ph = 2 * np.pi * np.cumsum(f) / SR; y = sum(a * np.sin((i + 1) * ph + i) for i, a in enumerate(obert)); m = float(np.median(f)); r = fi(rng.normal(size=n), [m * band[0] * .8, min(m * band[1], 18000)], "band"); y = y + hauch * r / r.std()
    if huelle is None: huelle = [(0, 0), (.12, 1), (.75, .85), (1, 0)]
    a, b = zip(*huelle); return y * np.interp(u, a, b)
def rausch_(dauer, band, huelle): n = int(dauer * SR); r = fi(rng.normal(size=n), band, "band"); a, b = zip(*huelle); return r / r.std() * .3 * np.interp(np.linspace(0, 1, n), a, b)
draussen = lambda x, k=.10: hall(x, .7, k, 2800)

# Rako: junger Fuchs. Heiseres „wau-wau-wau“, hohes Fiepen vor Freude, Keckern beim Drohen
H = ["3-155312-A-0", "4-192236-A-0", "1-32318-A-0", "5-203128-B-0", "4-191687-A-0"]; KA = ["3-95695-A-5", "2-82274-A-5", "5-259169-A-5", "5-172639-A-5"]
for v, (n, f, g) in enumerate(((3, 1.0, .235), (4, 1.08, .20), (2, .94, .26), (3, 1.14, .215))):
    q = []
    for i in range(n):
        p = f * (1 + .05 * np.sin(i * 1.7 + v)); d = .15 + .02 * ((i + v) % 2) + (.05 if i == n - 1 else 0)
        q.append((ruf(H[(i * 2 + v) % 5], [(0, 520 * p), (.28, 860 * p), (.6, 700 * p), (1, 430 * p)], d, 1.22, .22, huelle=[(0, 0), (.08, 1), (.5, .85), (1, 0)]), .72 + .28 * min(1, i / 1.5), i * g + .012 * ((i * 7 + v) % 3)))
    raus(f"tier_rako_{v}", draussen(folge(*q)))
for v in range(3):
    q = [(ruf(KA[(v + i) % 4], [(0, 1050 + 90 * v), (.25, 1480 + 60 * i), (.6, 1250), (1, 900 - 40 * i)], .20 + .05 * ((v + i) % 2), 1.45, .10, zittern=(24, .02), huelle=[(0, 0), (.15, .9), (.55, 1), (1, 0)]), .9 - .15 * i, i * .27) for i in range(2 + v % 2)]
    raus(f"tier_rako_froh_{v}", draussen(folge(*q), .06), .6)
raus("tier_rako_aua_0", ruf("4-192236-A-0", [(0, 700), (.18, 1500), (.5, 1150), (1, 620)], .24, 1.3, .12)); raus("tier_rako_aua_1", folge((ruf("4-199261-A-0", [(0, 800), (.2, 1420), (.6, 1000), (1, 560)], .20, 1.3, .12), 1, 0), (ruf(KA[0], [(0, 1100), (.4, 900), (1, 700)], .26, 1.4, .15), .4, .24)))
for v in range(2):      # Keckern: schnelle, raue Stöße
    raus(f"tier_rako_warn_{v}", folge(*[(ruf(H[(i + v) % 5], [(0, 430 + 40 * ((i * 3 + v) % 3)), (.4, 640), (1, 380)], .075, 1.15, .40, rauh=.5, huelle=[(0, 0), (.12, 1), (.5, .8), (1, 0)]), .6 + .4 * np.sin(np.pi * (i + 1) / 9), i * .092 + .006 * ((i * 5) % 3)) for i in range(7 + v)]), .7)

# Dornrücken: Brummen aus der Brust, Grunzen beim Fressen, Schnauben
KU = ["2-103427-A-3", "5-194899-D-3", "2-103428-A-3", "5-194899-C-3"]; SW = ["2-158746-A-2", "5-117250-A-2", "5-103418-A-2", "3-253084-C-2"]
schnaub = lambda d, k=1.0: rausch_(d, [240, 2300], [(0, 0), (.08, 1), (.4, .6), (1, 0)]) * (1 + .6 * np.sin(2 * np.pi * 27 * np.arange(int(d * SR)) / SR)) * k
raus("tier_dornruecken_0", draussen(ruf(KU[0], [(0, 74), (.3, 98), (.65, 88), (1, 66)], 1.35, .74, .10, rauh=.35, hell=-1)));  raus("tier_dornruecken_1", draussen(folge((ruf(KU[1], [(0, 70), (.4, 86), (1, 62)], .85, .72, .12, rauh=.4, hell=-1), 1, 0), (schnaub(.45), .45, .92))))
raus("tier_dornruecken_2", draussen(folge(*[(ruf(SW[i % 4], [(0, 92), (.5, 104 - 4 * i), (1, 76)], .24, .68, .25, rauh=.4, hell=-1), 1 - .12 * i, i * .33) for i in range(3)]))); raus("tier_dornruecken_3", draussen(folge((schnaub(.5), .8, 0), (ruf(KU[2], [(0, 82), (.4, 94), (1, 70)], .7, .70, .15, rauh=.3, hell=-1), .8, .42))))
for v in range(2): raus(f"tier_dornruecken_froh_{v}", folge(*[(ruf(SW[(i + v) % 4], [(0, 105 + 8 * v), (.4, 128 - 6 * i), (1, 90)], .17 + .03 * (i % 2), .74, .22, rauh=.25, hell=-1), .9 - .1 * i, i * .21) for i in range(4)]), .6)
raus("tier_dornruecken_aua_0", ruf(KU[3], [(0, 120), (.25, 190), (.6, 150), (1, 96)], .55, .80, .15, rauh=.35)); raus("tier_dornruecken_warn_0", ruf(KU[1], [(0, 60), (.5, 70), (1, 56)], 1.3, .66, .20, rauh=.75, zittern=(17, .05), hell=-1))

# Frostschwinge: Eulenrufe, weicher Triller, Kreischen, Schnabelknappen
hu = lambda f, d, g=1.0: ton([(0, f * .93), (.18, f), (.7, f * .985), (1, f * .90)], d, (1, .10, .05, .015), .035, [(0, 0), (.16, .9), (.45, 1), (.8, .7), (1, 0)], (5.2, .006)) * g
wald = lambda x: hall(x, 1.5, .20, 1700)
raus("tier_frostschwinge_0", wald(folge((hu(352, .30), .8, 0), (hu(348, .22), .55, .52), (hu(356, .62), 1, .86)))); raus("tier_frostschwinge_1", wald(folge((hu(338, .36), .9, 0), (hu(342, .66), 1, .60))))
raus("tier_frostschwinge_2", wald(folge((hu(362, .28), .8, 0), (hu(358, .28), .85, .44), (hu(352, .28), .9, .88), (hu(344, .55), 1, 1.32)))); raus("tier_frostschwinge_3", wald(folge((ton([(0, 700), (.3, 1250), (.7, 1500), (1, 1100)], .22, (1, .5, .3, .15, .08), .10), .8, 0), (hu(350, .50), .8, .40))))
for v in range(2): raus(f"tier_frostschwinge_froh_{v}", wald(folge(*[(hu(400 + 14 * np.sin(i * .8 + v), .075), .45 + .55 * np.sin(np.pi * (i + 1) / (11 + v)), i * .098) for i in range(10 + v)])), .6)
raus("tier_frostschwinge_aua_0", hall(ruf("4-188287-A-9", [(0, 900), (.2, 1650), (.6, 1450), (1, 900)], .34, 1.35, .35, rauh=.4), .8, .12, 4000), .7)
knapp = lambda: fi(rng.normal(size=int(.03 * SR)) * np.exp(-np.linspace(0, 9, int(.03 * SR))), [900, 5200], "band")
raus("tier_frostschwinge_warn_0", folge(*[(knapp(), .8 + .2 * (i % 2), i * .13 + .01 * (i % 3)) for i in range(4)], (ruf("4-188287-A-9", [(0, 520), (.3, 720), (1, 480)], .24, 1.1, .45, rauh=.6), .8, .60)), .7)

# Glutmolch: tiefes Quarren, schnurrendes Trillern, Fauchen
FR = ["1-17970-A-4", "4-99193-A-4", "1-18757-A-4", "4-99644-A-4"]; fauch = lambda d: rausch_(d, [1400, 8200], [(0, 0), (.12, 1), (.5, .7), (1, 0)])
puls = lambda x, f, t=.35: x * (1 - t + t * (.5 + .5 * np.tanh(3.5 * (np.sin(2 * np.pi * f * np.arange(len(x)) / SR) + .25))))
raus("tier_glutmolch_0", draussen(folge(*[(puls(ruf(FR[i % 4], [(0, 190), (.4, 232), (1, 168)], .30, .80, .15, nr=1 if i % 4 == 0 else 0, rauh=.5), 38), 1 - .1 * i, i * .40) for i in range(2)]))); raus("tier_glutmolch_1", draussen(puls(ruf(FR[2], [(0, 170), (.5, 214), (1, 150)], .62, .76, .15, rauh=.5), 31)))
raus("tier_glutmolch_2", draussen(folge(*[(ruf(FR[(i + 1) % 4], [(0, 240), (.4, 300), (1, 200)], .13, .88, .15, rauh=.4), .7 + .1 * i, i * .19) for i in range(4)])))
for v in range(2): raus(f"tier_glutmolch_froh_{v}", puls(ruf(FR[1 + v], [(0, 210), (.3, 268 + 20 * v), (.7, 250), (1, 200)], .80, .92, .10, rauh=.3), 23 + 3 * v, .75), .55)
raus("tier_glutmolch_aua_0", ruf(FR[1], [(0, 380), (.25, 640), (1, 330)], .22, 1.1, .2)); raus("tier_glutmolch_warn_0", folge((fauch(.75), .8, 0), (puls(ruf(FR[2], [(0, 130), (.5, 150), (1, 118)], .6, .70, .3, rauh=.6), 27), .8, .05)))

# Sporenling: singende, gläserne Töne wie unter Wasser
glas = lambda v, d, g=1.0: ton(v, d, (1, .0, .22, .05, .0, .03), .012, [(0, 0), (.22, 1), (.5, .75), (1, 0)], (4.6, .010)) * g; nass = lambda x: hall(x, 2.2, .42, 4200)
raus("tier_sporenling_0", nass(folge((glas([(0, 420), (.4, 610), (1, 560)], .75), 1, 0), (glas([(0, 640), (.5, 840), (1, 780)], .80), .65, .42)))); raus("tier_sporenling_1", nass(folge((glas([(0, 760), (.5, 560), (1, 520)], .90), 1, 0), (glas([(0, 390), (.6, 470), (1, 440)], .9), .6, .50))))
raus("tier_sporenling_2", nass(glas([(0, 500), (.3, 700), (.6, 620), (1, 830)], 1.25)))
for v in range(2): raus(f"tier_sporenling_froh_{v}", nass(folge(*[(glas([(0, f * .8), (.4, f), (1, f * .98)], .26), .7 + .1 * i, i * .13) for i, f in enumerate([[523, 659, 784, 1047], [587, 740, 880, 1175, 1480]][v])])), .55)
raus("tier_sporenling_aua_0", nass(glas([(0, 980), (.3, 700), (.6, 780), (1, 430)], .42)), .7); raus("tier_sporenling_warn_0", nass(ton([(0, 150), (.4, 172), (1, 140)], 1.1, (1, .5, .3, .18, .1), .05, zittern=(7, .05))), .7)

# Hüpfling: kurze Pfiffe und Quieken
pfiff = lambda a, b, c, d: ton([(0, a), (.45, b), (1, c)], d, (1, .28, .10, .04), .05, [(0, 0), (.10, 1), (.6, .8), (1, 0)])
raus("tier_huepfling_0", draussen(folge((pfiff(2300, 3100, 2600, .075), 1, 0), (pfiff(2400, 3300, 2500, .085), .8, .14))), .55); raus("tier_huepfling_1", draussen(pfiff(2000, 2900, 2200, .11)), .55); raus("tier_huepfling_2", draussen(folge(*[(pfiff(2700, 3200, 2800, .042), .6 + .1 * i, i * .074) for i in range(5)])), .5)
raus("tier_huepfling_3", draussen(ruf(KA[1], [(0, 1700), (.4, 2500), (1, 1900)], .14, 2.0, .15)), .55); raus("tier_huepfling_froh_0", folge(*[(pfiff(1900 + 160 * i, 2600 + 160 * i, 2300 + 160 * i, .06), .8, i * .095) for i in range(4)]), .5); raus("tier_huepfling_aua_0", ruf(KA[1], [(0, 2200), (.2, 3300), (1, 2000)], .20, 2.0, .15), .7)

# Stelzer: langgezogener, klarer Ruf wie ein Hirschkalb, darüber ein leiser Pfeifton
SC = ["2-119161-A-8", "3-152039-B-3", "4-250864-A-8", "2-103428-A-3"]; weite = lambda x: hall(x, 1.9, .26, 2200)
for v, (c, d, f) in enumerate(((SC[3], 1.25, 1.0), (SC[0], 1.0, 1.1), (SC[2], 1.4, .92))):
    y = ruf(c, [(0, 250 * f), (.25, 420 * f), (.6, 390 * f), (1, 235 * f)], d, .98, .14, zittern=(5.5, .012), hell=-1); p = ton([(0, 760 * f), (.3, 1260 * f), (.65, 1180 * f), (1, 760 * f)], d, (1, .08), .03); raus(f"tier_stelzer_{v}", weite(folge((fi(y, 2300, "low"), 1, 0), (p, .16, 0))))
raus("tier_stelzer_froh_0", weite(folge(*[(fi(ruf(SC[3], [(0, 270), (.4, 350 + 25 * i), (1, 260)], .26, 1.0, .18, hell=-1), 2100, "low"), .8, i * .36) for i in range(3)])), .6); raus("tier_stelzer_aua_0", weite(ruf(SC[1], [(0, 420), (.2, 680), (.6, 560), (1, 380)], .55, 1.05, .15)), .75)

# Rollkäfer: Zirpen aus schnellen Klicks
def zirp(n, takt, f, saat):
    q = np.random.default_rng(saat); return folge(*[(fi(q.normal(size=int(.011 * SR)) * np.exp(-np.linspace(0, 7, int(.011 * SR))), [f * .75, f * 1.35], "band"), .5 + .5 * np.sin(np.pi * (i + 1) / (n + 1)), i * takt * (1 + .04 * q.normal())) for i in range(n)])
raus("tier_rollkaefer_0", draussen(folge((zirp(9, .017, 3900, 1), 1, 0), (zirp(9, .017, 4000, 2), .9, .24), (zirp(12, .016, 4100, 3), .8, .48))), .45); raus("tier_rollkaefer_1", draussen(folge((zirp(16, .015, 3600, 4), 1, 0), (zirp(7, .019, 3700, 5), .7, .36))), .45); raus("tier_rollkaefer_aua_0", zirp(22, .010, 4600, 6), .6)

# Segler: ferne, langsame Gesänge wie von Walen
meer = lambda x: hall(x, 3.2, .60, 1500)
raus("tier_segler_0", meer(folge((ton([(0, 170), (.3, 330), (.7, 300), (1, 150)], 2.2, (1, .35, .16, .07), .03, zittern=(3.6, .012)), 1, 0), (ton([(0, 340), (.5, 470), (1, 420)], 1.3, (1, .2, .06), .02), .45, 1.5)))); raus("tier_segler_1", meer(ton([(0, 420), (.35, 210), (.6, 250), (1, 130)], 2.8, (1, .4, .18, .08), .03, zittern=(3.1, .015))), .8); raus("tier_segler_2", meer(folge(*[(ton([(0, 260 + 40 * i), (.5, 330 + 60 * i), (1, 280 + 50 * i)], .8, (1, .25, .1), .02), .8, i * .7) for i in range(3)])), .7)

# Körpergeräusche: Schnuppern, Schütteln, Schnauben, Gähnen, Flügelschlag
for v in range(3): raus(f"tier_schnuppern_{v}", folge(*[(rausch_(.075 + .02 * (i % 2), [700, 5200], [(0, 0), (.3, 1), (1, 0)]), .6 + .1 * ((i + v) % 4), i * .155 + .02 * ((i * 3 + v) % 3)) for i in range(4 + v)]), .35)
for v in range(2):
    n = int(.95 * SR); t = np.arange(n) / SR; r = fi(rng.normal(size=n), [260, 3400], "band"); s = np.abs(np.sin(2 * np.pi * (6.1 + .4 * v) * t)) ** 5; raus(f"tier_schuetteln_{v}", r * s * np.interp(t, [0, .12, .6, .95], [0, 1, .7, 0]), .5)
raus("tier_schnauben_0", schnaub(.55), .5); raus("tier_schnauben_1", folge((schnaub(.35), .8, 0), (schnaub(.42), 1, .42)), .5)
raus("tier_gaehnen_0", folge((ruf(KA[2], [(0, 620), (.35, 900), (.8, 520), (1, 380)], .85, 1.35, .45, huelle=[(0, 0), (.3, .8), (.6, .6), (1, 0)]), .8, .18), (rausch_(1.1, [400, 3800], [(0, 0), (.3, .8), (.7, .5), (1, 0)]), .35, 0)), .4)
for v in range(3): raus(f"tier_fluegel_{v}", rausch_(.24 + .02 * v, [90, 900], [(0, 0), (.35, 1), (1, 0)]), .4)

# Kampf: Biss, Frost, Glutball, Sporenwolke
an = rufe(E("2-117271-A-0"), .25, .05, .05, .45); raus("tier_biss_0", pit(an[0], 1.1)); raus("tier_biss_1", pit(an[min(1, len(an) - 1)], 1.2))
gl = E("3-203374-A-39"); gl2 = E("4-204777-A-39"); raus("tier_frost_0", fi(pit(rufe(gl, .1, .3, .05, .9)[0], 1.5), 1500, "high"), .6); raus("tier_frost_1", fi(pit(rufe(gl2, .1, .3, .05, .9)[0], 1.6), 1500, "high"), .6)
ws = E("5-213802-A-12")[:int(.9 * SR)]; e = np.exp(-np.linspace(0, 5, len(ws))) * np.minimum(1, np.linspace(0, 14, len(ws))); raus("tier_glut_0", folge((fi(pit(ws, .7)[:len(e)], 1700, "low") * e, 1, 0), (E("4-181563-A-12")[:int(.5 * SR)] * np.linspace(1, 0, int(.5 * SR)), .35, .05)))
sp = rng.normal(size=int(1.3 * SR)); e = np.minimum(1, np.linspace(0, 20, len(sp))) * np.exp(-np.linspace(0, 4.5, len(sp))); raus("tier_sporen_0", folge((fi(sp, [500, 3200], "band") * e, .5, 0), (hall(pit(rufe(E("3-156907-A-15"), .15, .05, .01)[0], .4), 1.0, .5, 4000), 1, .02)), .7)
with open(TMP + "/credits.txt", "w") as f:
    for k in sorted(GENUTZT): f.write(f"- {LIC[k][0]} – {LIC[k][2]} ({LIC[k][1]}) [{LIC[k][3]}]\n")
