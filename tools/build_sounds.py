"""Baut alle Spielgeräusche aus echten Aufnahmen (keine Synthese).
python3 tools/build_sounds.py <FilmCow-Ordner> <ESC-50-Ordner> assets/sfx
FilmCow Royalty Free SFX (github.com/mcdoolz/filmcow-recorded-sounds) und einzelne
CC0/CC-BY-Clips von freesound.org aus ESC-50. Schreibt auch CREDITS_ESC.txt."""
import glob, os, re, sys
import numpy as np, soundfile as sf
from scipy.ndimage import uniform_filter1d
from scipy.signal import butter, fftconvolve, resample, resample_poly, sosfilt, sosfiltfilt

FC, ESC, OUT = sys.argv[1:4]
ONLY = sys.argv[4:] 
SR = 44100
rng = np.random.default_rng(7)
IDX = {os.path.basename(f)[:-4].lower(): f for f in glob.glob(FC + "/**/*.wav", recursive=True)}
LIC = {}
for l in open(ESC + "/LICENSE"):
    m = re.match(r'- \[(.+?)\.ogg\]: clip derived from (.*?) \((http\S+)\) by (.*) \[(.+?)\]\s*$', l)
    if m: LIC[m[1]] = (m[2], m[3], m[4], m[5])
USED = set()


def _load(path):
    x, r = sf.read(path, dtype="float32", always_2d=True)
    x = x.mean(1)
    if r != SR: x = resample_poly(x, SR // 300, r // 300)
    return x - x.mean()


def F(name, a=0.0, d=None):
    x = _load(IDX[name.lower()])
    return x[int(a * SR):None if d is None else int((a + d) * SR)]


def E(cid, a=0.0, d=None):
    assert LIC[cid][3] in ("CC0", "CC-BY"), cid
    USED.add(cid)
    x = _load(glob.glob(f"{ESC}/audio/{cid}-*.wav")[0])
    return x[int(a * SR):None if d is None else int((a + d) * SR)]


def pit(x, k):            # Tonhöhe/Tempo wie ein Bandgerät: k<1 = tiefer und länger
    return resample(x, int(len(x) / k)).astype(np.float32)


def lp(x, f, o=2): return sosfilt(butter(o, f, "low", fs=SR, output="sos"), x)
def hp(x, f, o=2): return sosfilt(butter(o, f, "high", fs=SR, output="sos"), x)
def bp(x, a, b): return sosfilt(butter(2, [a, b], "band", fs=SR, output="sos"), x)


def trim(x, thr=0.03, pre=0.004, post=0.06):
    a = np.abs(x); i = np.nonzero(a > thr * a.max())[0]
    return x[max(0, i[0] - int(pre * SR)):i[-1] + int(post * SR)]


def nrm(x, p=1.0): return x * (p / max(np.abs(x).max(), 1e-9))


def lay(*parts):          # (Klang, Pegel, Versatz s) – jeder Teil wird vorher auf 1 gebracht
    n = max(int(p[2] * SR) + len(p[0]) for p in parts); y = np.zeros(n)
    for x, g, o in parts:
        i = int(o * SR); y[i:i + len(x)] += nrm(x) * g
    return y


def room(x, t=0.5, g=0.18, lo=4500):   # kurzer natürlicher Raum
    n = int(t * SR); ir = rng.standard_normal(n) * np.exp(-np.arange(n) / (n * 0.22)); ir = lp(ir, lo); ir /= np.sqrt((ir ** 2).sum())
    w = fftconvolve(np.concatenate([x, np.zeros(n)]), ir)[:len(x) + n]
    y = np.concatenate([x, np.zeros(n)]); return y + g * w


def env(x, fi=0.002, fo=0.05):
    x = x.copy(); a, b = int(fi * SR), min(int(fo * SR), len(x))
    x[:a] *= np.linspace(0, 1, a); x[-b:] *= np.linspace(1, 0, b) ** 1.5; return x


def comp(x, k=1.6): x = nrm(x); return np.tanh(x * k) / np.tanh(k)


def save(name, x, peak=0.8, st=None):
    if ONLY and not any(name.startswith(o) for o in ONLY): return
    f = 34 if not name.startswith("amb") else 45
    x = nrm(hp(np.asarray(x, np.float64), f), peak)
    if st is not None: st = nrm(hp(st, f), peak)
    sf.write(os.path.join(OUT, name + ".wav"), (x if st is None else np.stack([x, st], 1)).astype(np.float32), SR, subtype="PCM_16")


CAP = {"swim": .95, "step": .5, "step_cave": 1.1, "pickup": .45, "collect": .4, "rotate": .3, "mine_ore": .7, "mine_stone": .8, "chop": .55, "rascheln": .7, "sense": .95, "remove": .9, "ui": .4}


def one(name, x, peak=0.8, fo=0.06):
    x = trim(x); c = next((CAP[k] for k in sorted(CAP, key=len, reverse=True) if name.startswith(k)), 99)
    if len(x) > c * SR: x, fo = x[:int(c * SR)], max(fo, c * .4)
    save(name, env(x, 0.002, fo), peak)


def lvl(x, win=0.4):      # Schwankungen im Dauerklang ausgleichen, damit die Schleife nicht pumpt
    n = int(win * SR); e = np.sqrt(uniform_filter1d(x.astype(np.float64) ** 2, n, mode="reflect")) + 1e-5
    return x / e ** 0.8


def chain(parts, xf=0.5):  # mehrere Aufnahmen weich hintereinander
    f = int(xf * SR); y = parts[0].copy(); t = np.linspace(0, np.pi / 2, f)
    for p in parts[1:]:
        m = y[-f:] * np.cos(t) + p[:f] * np.sin(t); y = np.concatenate([y[:-f], m, p[f:]])
    return y


def fill(x, sec, xf=0.6):  # auf Länge bringen
    n = int(sec * SR); ps = [x]
    while sum(len(p) for p in ps) - (len(ps) - 1) * int(xf * SR) < n: ps.append(x)
    return chain(ps, xf)[:n]


def loop(name, layers, sec, peak=0.55, wide=False, k=1.2):
    """layers: (Klang, Pegel). Nahtlos: Ende wird in den Anfang geblendet."""
    if ONLY and not any(name.startswith(o) for o in ONLY): return
    f = int(1.0 * SR); n = int(sec * SR)
    def mk(shift):
        y = np.zeros(n + f)
        for i, (x, g) in enumerate(layers):
            z = fill(x, sec + 1.0 + shift * (i + 1) * 1.7)[-(n + f):]
            z = z / (np.sqrt((z ** 2).mean()) + 1e-9); y += z * g
        t = np.linspace(0, np.pi / 2, f); o = y[:n].copy(); o[:f] = y[:f] * np.sin(t) + y[n:] * np.cos(t); return o
    a = mk(0); r = np.percentile(np.abs(a), 99.7); q = lambda z: np.tanh(z / r * k) / np.tanh(k)
    save(name, q(a), peak, q(mk(1)) * peak if wide else None)


# ------------------------------------------------------------------ Oberfläche: kleine echte Schalter
for i, n in enumerate((2, 5, 7, 9)): one(f"ui_click_{i}", lp(F(f"clicky button {n}"), 7000), 0.34)
one("ui_open", lay((F("small metal device extend 2"), 0.6, 0), (lp(F("swoosh 2"), 5000), 0.7, 0)), 0.36)
one("ui_close", lay((F("small metal device contract 2"), 0.6, 0.02), (lp(F("swoosh 4"), 4000), 0.6, 0)), 0.34)
sw = trim(lp(F("plastic switch 1"), 2600)); one("error", lay((pit(sw, .8), 1, 0), (pit(sw, .7), 1, 0.13)), 0.55)
for i, n in enumerate((3, 11, 22)): one(f"rotate_{i}", F(f"knob clicky turn {n}"), 0.4)
def bell(k, n=2): return env(trim(F(f"glass ding {n}")), 0.002, 0.5) if k == 1 else env(trim(pit(F(f"glass ding {n}"), k)), 0.002, 0.5)
one("craft_done", room(lay((lp(trim(F("metal latch 3")), 4500), 0.8, 0), (pit(bell(1, 6), .5), 0.3, 0.10)), .4, .15), 0.5, .2)
one("goal_done", room(lay((pit(bell(1, 6), .5), 0.7, 0), (pit(bell(1, 6), .63), 0.7, 0.14), (pit(bell(1, 6), .75), 0.8, 0.28)), 1.2, .35), 0.6, .8)
one("research_done", room(lay((pit(bell(1, 3), .42), 0.8, 0), (pit(bell(1, 3), .56), 0.7, 0.2), (pit(bell(1, 6), .5), 0.35, 0.2)), 1.4, .4), 0.6, .9)
one("hud_beep", room(lp(pit(bell(1, 3), .9), 6000), .2, .1), 0.34, .15)
al = E("1-74517-A", 0, .5); one("alarm", room(lp(pit(al, .62), 2600), .5, .25), 0.6, .3)

# ------------------------------------------------------------------ Hände: Aufheben, Bauen, Abbauen
for i, n in enumerate((3, 8, 14)): one(f"pickup_{i}", lay((lp(F(f"book pick up {1 + i}"), 4500), 0.7, 0), (lp(F(f"clothing movement {n}"), 5000), 0.7, 0)), 0.45)
for i, n in enumerate((1, 4, 9)): one(f"collect_{i}", lay((F(f"catch ball {n}"), 0.8, 0), (F(f"clothing movement {n}"), 0.4, 0)), 0.45)
for i, n in enumerate((1, 3, 4)):
    one(f"place_{i}", room(lay((lp(pit(F(f"metal hit floor medium {n}", 0, .9), .62), 3200), 0.45, 0), (lp(pit(F(f"gas canister dropped {n}"), .7), 900), 0.8, 0), (F(f"metal latch {n}"), 0.25, 0.16)), .5, .2), 0.7, .3)
for i, n in enumerate((2, 4, 6)):
    one(f"remove_{i}", lay((F(f"metal device extended {n}"), 0.5, 0), (lp(F(f"metal sliding {n}"), 6000)[:int(.7 * SR)], 0.6, 0.05), (F(f"metal latches {n}"), 0.4, 0.02)), 0.55, .2)
for i, n in enumerate((1, 4, 6)): one(f"deliver_{i}", room(lp(F(f"metal hatch {n}")[:int(1.3 * SR)], 5000), .5, .2), 0.6, .4)
for i, n in enumerate((1, 2)): 
    s = F(f"car sedan window rolled up {n}", .8, .42); one(f"inserter_{i}", lay((env(pit(s, 1.25), .05, .1), 0.7, 0), (F(f"metal switch {n + 2}"), 0.35, 0.28)), 0.3)

# ------------------------------------------------------------------ Bergbau und Holz
for i, n in enumerate((2, 6, 11, 14)):
    one(f"mine_ore_{i}", room(lay((lp(F(f"metal hits metal {1 + i * 2}")[:int(.5 * SR)], 7000), 0.45, 0), (pit(F(f"rock {n}"), .8), 1.0, 0.0), (F(f"rocks handle {n}"), 0.25, 0.09)), .35, .12), 0.6, .15)
    one(f"mine_stone_{i}", room(lay((pit(F(f"rock {n + 9}"), .72), 1.0, 0), (F(f"rock {n + 3}"), 0.4, 0.05), (F(f"rocks handle {n + 5}"), 0.3, 0.08)), .3, .1), 0.65, .15)
    one(f"chop_{i}", lay((F(f"wood hitting tree {n - 1 if n < 12 else 9}"), 1.0, 0), (lp(F(f"wood hit {n}"), 3000), 0.6, 0)), 0.65, .12)
for i, n in enumerate((3, 12)):
    one(f"rock_break_{i}", room(lay((lp(pit(F(f"rock {n}"), .5), 3500), 1, 0), (pit(F(f"garbage pile hit {i + 1}"), .7), 0.4, 0.04), (F(f"rocks handle {n}"), 0.6, 0.12), (F(f"rocks handle {n + 9}"), 0.5, 0.35)), .6, .2), 0.8, .3)
    one(f"tree_fall_{i}", lay((pit(F("wood break"), .7) if "wood break" in IDX else pit(F("wood break 1"), .7), 1, 0), (pit(F(f"wood falling into bush {i + 1}"), .75), 0.8, 0.45), (lp(pit(F(f"body fall with lots of bass {i + 1}"), .7), 500), 0.9, 1.3), (F(f"wood hitting tree and falling into leaves {i + 2}"), 0.6, 0.9)), 0.8, .5)

# Unterholz: Büsche ausreißen, Motorsense
for i, n in enumerate((1, 5, 9, 19)):
    one(f"rascheln_{i}", lay((F(f"bushes {n}"), 1.0, 0), (hp(F(f"leaves rustle {1 + i}"), 500)[:int(.6 * SR)], 0.55, 0.03), (lp(F(f"footstep grass {3 + i * 4}"), 1800), 0.35, 0.02)), 0.55, .2)
for i, (a, n) in enumerate(((0.6, 2), (2.2, 11), (3.3, 15))):
    saege = env(pit(bp(E("1-116765-A", a, .75), 160, 7000), 1.18), .05, .30)
    one(f"sense_{i}", lay((saege, 0.75, 0), (F(f"bushes {n}"), 0.9, 0.06), (hp(F(f"leaves rustle {1 + i}"), 700)[:int(.7 * SR)], 0.6, 0.12)), 0.6, .28)

# ------------------------------------------------------------------ Schritte
for i in range(6):
    one(f"step_grass_{i}", lay((F(f"footstep grass {3 + i * 4}"), 1, 0), (lp(F(f"footstep dirt {2 + i * 3}"), 700), 0.5, 0)), 0.42)
    one(f"step_sand_{i}", lp(F(f"footstep dirt {1 + i * 4}"), 6500), 0.42)
    one(f"step_gravel_{i}", lay((F(f"footstep dirt {3 + i * 4}"), 0.8, 0), (F(f"rocks handle {4 + i * 5}")[:int(.28 * SR)], 0.42, 0.01)), 0.45)
    one(f"step_leaves_{i}", lay((F(f"footstep leaves {4 + i * 7}"), 1, 0), (lp(F(f"footstep dirt {2 + i * 3}"), 600), 0.4, 0)), 0.42)
    s = F(f"foam friction {1 + i}")[:int(.32 * SR)]
    one(f"step_snow_{i}", lay((lp(F(f"footstep grass and leaves hard {1 + i}"), 3800), 0.8, 0), (bp(env(s, .02, .15), 500, 5200), 0.5, 0.02), (lp(F(f"footstep dirt {5 + i * 2}"), 500), 0.6, 0)), 0.42)
    one(f"step_cave_{i}", room(lay((F(f"footstep dirt {3 + i * 4}"), 1, 0), (F(f"rock {5 + i * 3}"), 0.25, 0.02)), 1.1, .4, 3000), 0.42, .6)

# ------------------------------------------------------------------ Waffen, Treffer, Explosionen, Wetter
def bang(x, a=.004, d=.9):
    i = int(np.argmax(np.abs(x))); return x[max(0, i - int(a * SR)):i + int(d * SR)]
for i, (n, c) in enumerate(((4, "1-115545-B"), (15, "2-117615-A"), (9, "1-160563-A"))):
    one(f"shot_{i}", room(comp(lay((F(f"gun fired no bullets {n}")[:int(.25 * SR)], 0.55, 0), (hp(bang(E(c), .004, .45), 90), 1.0, 0.004), (lp(pit(F(f"gas canister dropped {1 + i}"), .75), 260), 0.9, 0.002)), 2.4), .7, .2), 0.8, .35)
for i, n in enumerate((1, 4, 6)):
    cr = bang(E("2-30322-B"), .003, .25); jet = E("5-182010-A", i, .5) * np.exp(-np.arange(int(.5 * SR)) / SR / .09)
    one(f"laser_{i}", room(comp(lay((cr, 1, 0), (bp(jet, 500, 6500), 0.7, 0.004), (lp(pit(F(f"punch {n}"), .7), 400), 0.8, 0), (pit(F(f"swoosh {n}"), .8), 0.3, 0.02)), 1.8), .6, .22), 0.55, .25)
for i, c in enumerate(("1-23222-B", "2-39443-B", "2-39945-C")):
    b = bang(E(c), .02, 3.0)
    one(f"blast_{i}", comp(lay((b, 1, 0), (pit(F(f"crashing through debris {i + 1}"), .6), 0.45, 0.06), (lp(pit(F(f"body fall with lots of bass {i + 1}"), .55), 300), 0.9, 0)), 2.0), 0.9, .9)
one("explosion", comp(lay((bang(E("1-23222-B"), .02, 3.5), 1, 0), (pit(bang(E("2-39945-C"), .02, 3), .6), 0.8, 0.05), (pit(F("crashing through debris 4"), .55), 0.5, 0.15), (pit(F("metal hit floor large 4"), .5), 0.3, 0.3)), 2.4), 0.95, 1.6)
one("impact", comp(room(lay((lp(pit(F("metal hatch 1"), .6), 3500), 1, 0), (pit(F("crashing through debris 1"), .7), 0.6, 0.03), (lp(pit(F("body fall with lots of bass 2"), .6), 300), 1, 0), (pit(F("metal hit floor large 1"), .6), 0.35, 0.1)), .8, .25), 1.8), 0.9, .8)
one("meteor", lay((lp(np.linspace(0, 1, int(1.6 * SR)) ** 3 * E("5-182010-A", 0, 1.6), 3000), 0.6, 0), (bang(E("1-23222-B"), .02, 2.5), 1, 1.5), (pit(F("rocks handle 9"), .6), 0.5, 1.8), (pit(F("crashing through debris 2"), .6), 0.5, 1.55)), 0.9, .9)
for i, c in enumerate(("1-23222-A", "2-39945-A", "1-24524-B", "2-39945-B")): one(f"thunder_{i}", comp(E(c), 1.8), 0.9, 1.5)
for i, n in enumerate((1, 2, 3)): one(f"hurt_{i}", lay((lp(pit(F(f"oof {n}"), .92), 3800), 0.8, 0), (F(f"punch soft thud {n}"), 0.8, 0)), 0.55)
for i, c in enumerate(("1-260640-B", "1-260640-C", "2-158746-A")):
    g = E(c); a = np.argmax(uniform_filter1d(g ** 2, SR // 4)); g = g[max(0, a - SR // 5):a + SR // 3]
    one(f"creature_hiss_{i}", room(comp(lay((pit(g, .62), 1, 0), (F(f"vape sound {i + 1}", .5, .9), 0.3, 0)), 1.8), .5, .15), 0.6, .25)
    one(f"creature_die_{i}", room(comp(lay((pit(g, .45), 1, 0), (lp(F(f"body fall {i + 2}"), 1500), 0.7, 0.55), (F(f"punch flesh {i + 3}"), 0.4, 0.02)), 1.8), .6, .15), 0.65, .3)
j = chain([E("5-182010-A"), E("5-182012-A"), E("4-181999-A")], 1.5); n = len(j); up = np.clip(np.arange(n) / SR / 2.2, 0, 1) ** 1.5
one("launch", comp(lay((lp(j, 2600) * up, 0.8, 0), (lp(pit(j, .4), 220)[:n] * up, 1, 0), (pit(F("metal hatch 5"), .7), 0.5, 0)), 2.2), 0.95, 3.0)

# ------------------------------------------------------------------ Intro
t1 = lp(pit(F("punch soft thud 4"), .55), 240); one("heartbeat", lay((t1, 1, 0.0), (pit(t1, 1.12), 0.7, 0.27)), 0.75, .2)
for i, (n, a) in enumerate(((2, 1.0), (5, 1.5), (7, 1.0))): one(f"creak_{i}", room(pit(F(f"rusty oven {n}", a, 1.8), .55), .9, .3), 0.6, .8)
one("hatch", room(comp(lay((pit(F("metal hatch 4"), .8), 1, 0), (pit(bang(E("2-39443-B"), .01, 1.5), 1), 0.7, 0.02), (F("gas leak", .5, 3.0) * np.exp(-np.arange(int(3 * SR)) / SR / 1.0), 0.45, 0.1), (pit(F("metal hit floor large 2"), .7), 0.3, 0.5)), 2.0), .8, .2), 0.9, 1.0)

# ------------------------------------------------------------------ Maschinen (Dauerklang)
fire = chain([lvl(E(c), .8) for c in ("1-17565-A", "2-65747-A", "2-18766-B")], .8)
hum = lvl(F("ventilation hum")); dryer = lvl(F("clothes dryer", 3, 22)); cold = lvl(F("cold storage fan", 4, 30)); aircon = lvl(F("ambience - air conditioner", 5, 30))
grind = lvl(F("rumbling 4", 1, 12)); gears = lvl(F("rumbling 6", .5, 11)); drops = lvl(F("ambience - small motor and water dripping 1", 5, 30)); pool = lvl(F("ambience - pool and pump", .3, 9))
prn = F("laser printer printing 2", 3, 15); spin = lvl(F("metal spinning 40", .5, 6.5)); hiss = lvl(F("gas leak", .5, 9))
bub = chain([F(f"bubbles {n}") for n in (1, 2, 3, 5, 2, 1)], .25)
loop("loop_furnace", [(lp(dryer, 420), .9), (fire, .55), (lp(hum, 900), .4)], 11, .5)
loop("loop_fire", [(fire, 1.0), (lp(lvl(E("1-17808-A")), 700), .45)], 11, .5)
loop("loop_burner_drill", [(lvl(E("4-195451-A")), .8), (pit(grind, .7), .7), (lp(dryer, 300), .5)], 9, .5)
loop("loop_electric_drill", [(lp(pit(lvl(E("5-231551-A", .3, 4.5)), .7), 4500), .6), (pit(spin, .75), .7), (lp(dryer, 260), .5)], 9, .45)
loop("loop_assembler", [(lp(pit(prn, .8), 6000), .8), (lp(gears, 3000), .5), (lp(cold, 1200), .4)], 14, .42)
loop("loop_belt", [(gears, .7), (lp(pit(spin, .9), 4000), .4), (lp(dryer, 350), .3)], 9, .4)
loop("loop_generator", [(lvl(E("1-50661-A")), .9), (lvl(E("5-232272-A")), .4), (lp(dryer, 200), .4)], 9, .5)
loop("loop_shredder", [(lp(lvl(E("5-222524-A")), 5200), .8), (lp(gears, 1800), .4), (lp(dryer, 260), .5)], 10, .5)
loop("loop_lab", [(aircon, .7), (lp(cold, 1500), .5), (lp(bub, 1500), .18)], 16, .34)
loop("loop_engine", [(lp(pit(lvl(E("5-182010-A")), .6), 900), .9), (lp(lvl(E("4-172732-A")), 1200), .5), (lp(dryer, 200), .6)], 12, .55)
loop("loop_pump", [(drops, .7), (pool, .5), (pit(lvl(E("1-32373-A")), .8), .5)], 13, .42)
loop("loop_chem", [(bub, .6), (hiss, .16), (lp(cold, 1000), .5), (lp(drops, 2500), .4)], 13, .4)
loop("loop_centrifuge", [(lvl(E("1-27166-A")), .7), (lp(dryer, 500), .5), (lp(pit(lvl(E("5-231551-A", .3, 4.5)), 1.1), 3000), .25)], 9, .42)
loop("loop_steam", [(lp(hiss, 6500), .35), (lvl(E("1-32373-B")), .7), (lp(dryer, 260), .5)], 11, .45)
loop("loop_electric", [(bp(hum, 90, 1800), .8), (bp(cold, 100, 2200), .6)], 11, .35)

# ------------------------------------------------------------------ Wasser: Armzüge und Eintauchen
for i, (n, k) in enumerate([(2, .8), (5, .78), (7, .85), (8, .75), (3, .8), (1, .85)]):
    one(f"swim_{i}", lay((lp(pit(F(f"splash small {n}"), k), 3600), 0.8, 0), (lp(pit(F(f"splash {[10, 12, 13, 14, 10, 13][i]}"), .8), 1800), 0.35, 0.05)), 0.40, .25)
for i, n in enumerate((5, 11)):
    one(f"splash_{i}", lay((lp(F(f"splash {n}"), 6000), 0.9, 0), (lp(pit(F("splash small 1"), .7), 2200), 0.4, 0.12)), 0.6, .3)

# ------------------------------------------------------------------ Hypertube: Ansaugen, Fahrtwind, Ausstieg
sog = lvl(F("gas leak", .5, 9))
one("tube_in", lay((lp(pit(F("swoosh 2"), .62), 5200), 0.9, 0.05), (env(lp(sog[:int(1.3 * SR)], 4200), .25, .8), 0.55, 0), (lp(F("metal impact 1") if "metal impact 1" in IDX else F("splash small 6"), 900), 0.25, 0)), 0.7, .3)
one("tube_out", lay((lp(pit(F("swoosh 3"), .7), 5600), 0.9, 0), (env(lp(sog[2 * SR:int(3.4 * SR)], 3800), .01, 1.0), 0.6, 0.06)), 0.7, .3)
wnd = chain([lvl(E(c), 2.5) for c in ("3-246513-A", "5-217186-C", "3-246513-B")], 1.5)
loop("loop_tube", [(lp(sog, 2600), .55), (bp(pit(wnd, 1.7), 180, 2600), .8), (lp(dryer, 240), .45)], 10, .55)

# ------------------------------------------------------------------ Windrad: Blätter rauschen im Takt vorbei
blatt = bp(pit(wnd, 1.25), 160, 1900)
takt = 0.30 + 0.70 * np.clip(np.sin(2 * np.pi * 1.1 * np.arange(len(blatt)) / SR), 0, 1) ** 1.6
loop("loop_wind_turbine", [(blatt * (takt[:, None] if blatt.ndim > 1 else takt), .9), (lp(dryer, 180), .25)], 10, .5)

# ------------------------------------------------------------------ Kreaturen: jede Art mit eigener Stimme
def ab(x, k): return x * np.exp(-np.arange(len(x)) / SR / k)       # ausklingen
def auf(x, s): return x * np.clip(np.arange(len(x)) / SR / s, 0, 1) ** 1.5
def kern(x, s):                                                    # lauteste Stelle
    a = int(np.argmax(uniform_filter1d(x.astype(np.float64) ** 2, SR // 4))); return x[max(0, a - int(s * .4 * SR)):a + int(s * .6 * SR)]
def gleit(x, k0, k1):                                              # Tonhöhe gleitet wie bei einem abgebremsten Band
    n = len(x); k = np.linspace(k0, k1, int(n / (.5 * (k0 + k1)))); q = np.cumsum(k); q = q[q < n - 1]; return np.interp(q, np.arange(n), x)
frosch = [E("1-15689-A"), E("4-154793-A"), E("1-17970-A")]
zisch = F("gas leak", .5, 6)
for i, (n, sp, fr) in enumerate(((1, 1, 0), (2, 2, 1), (1, 4, 2))):
    kehle = lp(pit(kern(frosch[fr], .5), .55), 2600)
    one(f"speier_{i}", room(comp(lay((env(kehle, .02, .3), .8, 0), (lp(pit(trim(F(f"pipe backup {n}")), .7), 1800), .7, .08), (lp(pit(trim(F(f"gulp {i + 2}")), .7), 2500), .4, .5)), 1.7), .45, .15), .55, .3)
    one(f"speier_spuck_{i}", room(comp(lay((pit(trim(F(f"gas splash {sp}")), .72), 1, .05), (lp(pit(trim(F("ranch dressing 1" if i % 2 else "ranch dressing 2"))[:int(.5 * SR)], .8), 5200), .55, 0), (lp(pit(F(f"swoosh {i + 2}"), .85), 4200), .5, .06)), 1.8), .3, .1), .62, .2)
    one(f"saeure_{i}", room(lay((lp(trim(F(f"liquid hit ground {1 + i % 2}"))[:int(.55 * SR)], 6000), .8, 0), (ab(hp(zisch[i * SR // 2:i * SR // 2 + int(1.5 * SR)], 1800), .5), .5, .04), (ab(hp(pit(F(f"bubbles {1 + i}")[:int(1.6 * SR)], 1.5), 500), .6), .5, .08)), .3, .1), .6, .5)
for i in range(2):
    one(f"speier_stirbt_{i}", room(comp(lay((gleit(kern(frosch[i], .8), .75, .28), .9, 0), (pit(trim(F(f"toilet plunger {2 + i}")), .6), .6, .15), (pit(F(f"punch flesh {i + 3}"), .7), .5, .25), (ab(hp(zisch[:int(1.4 * SR)], 1500), .45), .3, .35)), 1.8), .5, .15), .62, .4)
brumm = lvl(E("2-99955-A"), .3); fliege = lvl(E("4-143118-A"), .3)
loop("loop_schwirrer", [(lp(pit(brumm, .62), 4200), .9), (lp(pit(fliege, .8), 3600), .45), (lp(pit(brumm, .31), 500), .5)], 8, .5)
for i in range(2):
    one(f"schwirrer_stich_{i}", room(comp(lay((auf(pit(brumm[i * SR:i * SR + int(.4 * SR)], 1.05), .2), .9, 0), (F(f"stab {i + 1}") if f"stab {i + 1}" in IDX else F("stabs wet", .2, .3), .6, .26), (F(f"swoosh {i + 3}"), .35, .1)), 1.6), .25, .1), .5, .12)
    one(f"schwirrer_stirbt_{i}", room(comp(lay((env(gleit(brumm[i * SR:i * SR + int(.5 * SR)], .75, .25), .01, .15), 1, 0), (bang(F(f"body fall {i + 3}"), .02, .5), .6, .85), (F(f"rocks handle {i + 6}")[:int(.5 * SR)], .3, .9)), 1.6), .4, .12), .55, .3)
stier = [E("2-103423-A"), E("2-103427-A"), E("1-202111-A")]
for i in range(3):
    one(f"titan_schritt_{i}", room(comp(lay((lp(bang(pit(F(f"body fall with lots of bass {i + 1}"), .45), .03, .75), 260), 1, 0), (lp(bang(pit(F(f"rock {3 + i * 5}"), .45), .01, .6), 2200), .5, .02), (lp(pit(trim(F(f"rocks handle {4 + i * 3}"))[:int(.4 * SR)], .6), 3000), .35, .10), (lp(bang(pit(F("bag of mulch dropped 1" if "bag of mulch dropped 1" in IDX else "bag of mulch dropped"), .6), .02, .5), 1500), .5, .02)), 1.8), .6, .18), .75, .5)
for i, (a, b) in enumerate(((0, .36), (1, .33), (2, .42))):
    ruf = kern(stier[a], 1.3)
    one(f"titan_ruf_{i}", room(comp(lay((lp(pit(ruf, b), 2400), 1, 0), (lp(pit(ruf, b * 1.5), 1800), .45, .05), (lp(pit(F(f"rusty oven {2 + i * 2}", .8, 1.2), .3), 900), .4, .1), (lp(ab(E("2-39945-A", 0, 3.0), 1.2), 200), .7, .05)), 2.0), 1.6, .4, 2600), .85, 1.2)
one("titan_stirbt", room(comp(lay((gleit(kern(stier[1], 1.3), .42, .2), 1, 0), (lp(pit(F("rusty oven 5", .8, 1.6), .3), 900), .4, .3), (lp(pit(F("crashing through debris 2"), .4), 1800), .8, 3.0), (lp(bang(pit(F("body fall with lots of bass 2"), .32), .05, 1.6), 220), 1, 3.0), (lp(pit(F("rocks handle 9")[:int(1.2 * SR)], .5), 2600), .5, 3.2)), 2.0), 1.6, .4), .9, 1.6)

# ------------------------------------------------------------------ Waffen und Geschütze
for i, (n, c) in enumerate(((4, "1-23222-B"), (12, "2-39443-B"))):
    one(f"schrot_{i}", room(comp(lay((hp(bang(E("1-115545-B" if i else "2-117615-A"), .004, .5), 70), 1, .004), (lp(bang(E(c), .004, .7), 1500), .8, .004), (lp(pit(F(f"gas canister dropped {2 + i}"), .6), 220), .9, 0), (F(f"gun movement {n}")[:int(.55 * SR)], .28, .34)), 2.6), .8, .22), .85, .45)
for i, n in enumerate((1, 2)):
    knall = bang(E("2-30322-B"), .003, .18); roehre = trim(F(f"tube tv turn on {n}"))
    one(f"lasergewehr_{i}", room(comp(lay((knall, .8, 0), (ab(hp(pit(roehre[:int(.5 * SR)], 1.7), 200), .12), 1, .002), (bp(ab(E("5-182010-A", 1 + i, .45), .08), 700, 3000), .5, .004), (lp(pit(F(f"punch {n + 1}"), .8), 500), .5, 0)), 1.9), .45, .18), .55, .2)
    jet = E("5-182010-A", i * 1.5, 1.3)
    one(f"rakete_{i}", room(comp(lay((lp(bang(E("1-23222-B" if i else "2-39443-B"), .004, .5), 900), .6, 0), (ab(lp(jet, 3000, 4), .42), 1, .02), (lp(pit(F(f"swoosh {n + 1}"), .55), 3800), .7, .03), (F(f"metal latch {n + 2}"), .25, 0)), 2.0), .7, .2), .72, .5)

# ------------------------------------------------------------------ Baudrohnen
rotor = lvl(F("fan friction 4", .3, 6)); vent = lvl(E("5-182012-A", 0, 4.5))
schlag = lambda x, f: x * (.62 + .38 * np.sin(2 * np.pi * f * np.arange(len(x)) / SR) ** 2)
loop("loop_drohne", [(schlag(lp(bp(pit(vent, 1.35), 250, 3800), 3800, 4), 21), .8), (schlag(lp(pit(vent, .7), 1100), 27), .5), (bp(pit(rotor, 1.1), 500, 3000), .25)], 7, .42)
for i, n in enumerate((3, 5)):
    s = F("car sedan window rolled up 1", .8 + i * .2, .35)
    one(f"drohne_baut_{i}", room(lay((env(pit(s, 1.6), .03, .1), .5, 0), (lp(F(f"metal latch {n}"), 6000), .7, .22), (F(f"small metal device contract {1 + i}"), .4, .1), (lp(pit(F(f"metal hit floor small {n - 2}"), .8), 3500), .35, .24)), .3, .1), .42, .15)

# ------------------------------------------------------------------ Startrampe
pieps = lp(pit(trim(F("beep 2")), .8), 5000)
one("rampe_countdown", room(lay((pieps, .7, 0), (pieps, .7, .6), (pieps, .7, 1.2), (pit(trim(F("beep 1")), .8), .9, 1.8), (lp(pit(F("metal hatch 2"), .6), 2600), .7, 1.55), (auf(lp(zisch[:int(2.0 * SR)], 4500), 1.6), .3, .2)), .6, .2), .5, .3)
one("sonde_landet", comp(room(lay((auf(lp(j[:int(2.6 * SR)], 1800, 4), 1.2) * np.clip((2.6 - np.arange(int(2.6 * SR)) / SR) / .25, 0, 1), .8, 0), (lp(pit(F("body fall with lots of bass 1"), .6), 300), .9, 2.45), (lp(pit(F("metal hatch 3"), .7), 3500), .7, 2.45), (ab(zisch[:int(2.4 * SR)], .8), .45, 2.6), (pit(F("metal hit floor medium 3", 0, .9), .6), .3, 2.5)), .9, .25), 1.8), .75, .9)

# ------------------------------------------------------------------ Strom: Kabel stecken, Schalter, Netz an und aus
netz = lp(F("ventilation hum", 1, 1.2), 1600)
for i, n in enumerate((1, 2, 4)):
    one(f"kabel_an_{i}", room(lay((lp(F(f"lever {[2, 4, 6][i]}"), 5200), .8, 0), (F(f"airpods case closed {n}"), .5, .10), (ab(hp(pit(trim(F(f"tube tv turn on {1 + i % 2}"))[:int(.45 * SR)], 1.3), 300), .1), .22, .12), (ab(netz, .22), .35, .12)), .25, .1), .5, .25)
one("kabel_ab_0", lay((lp(pit(F("lever 5"), 1.1), 5000), .8, 0), (F("landline phone pick up 2"), .4, .05)), .45, .15)
one("kabel_ab_1", lay((lp(pit(F("lever 3"), 1.0), 5000), .8, 0), (F("landline phone pick up 1"), .4, .03)), .45, .15)
for i, n in enumerate((2, 3)): one(f"kabel_zieh_{i}", lay((lp(F(f"rope tighten {n}", .1, .5), 4000), .7, 0), (lp(F("measuring tape extend 1", .1, .4), 3000), .25, .05)), .32, .2)
one("strom_an", room(lay((lp(pit(F("lever big 1"), .7), 3200), .8, 0), (auf(lp(pit(vent[:int(2.2 * SR)], .5), 900), .9) * np.clip((4.0 - np.arange(int(4.4 * SR)) / SR) / 2.6, 0, 1)[:len(pit(vent[:int(2.2 * SR)], .5))], .7, .12), (lp(pit(trim(F("tube tv turn on 1")), .6), 1600), .4, .15)), .8, .25), .55, .9)
one("strom_aus", room(lay((lp(pit(F("lever big 2"), .6), 2600), .8, 0), (env(lp(gleit(lvl(E("5-182012-A", 0, 1.5)), .8, .14), 1400), .02, 1.2), .9, .08), (lp(pit(trim(F("tube tv turn off 1")), .5), 1800), .5, .02)), .9, .3), .6, 1.0)

# ------------------------------------------------------------------ Kamera, Erfolg, Logbuch
one("kamera", lay((F("switch blade 2"), .7, 0), (lp(F("mouse click double 2"), 8000), .8, .05), (F("small metal device contract 3"), .25, .08)), .5, .1)
one("erfolg", room(lay((pit(bell(1, 3), .5), .7, 0), (pit(bell(1, 3), .667), .6, .11), (pit(bell(1, 6), .75), .6, .22), (pit(bell(1, 6), 1.0), .5, .36), (lp(pit(F("hit with melodic resonance 4"), .5), 900), .35, 0)), 1.4, .4), .6, 1.0)
funk = bp(E("1-17367-A") if "1-17367-A" in LIC and LIC["1-17367-A"][3] in ("CC0", "CC-BY") else hiss[:3 * SR], 700, 3600)
one("log", room(lay((F("old cell phone button press 1"), .6, 0), (env(ab(funk[:int(1.3 * SR)], .5), .02, .4), .4, .10), (lp(F("paper handled 1") if "paper handled 1" in IDX else F("paper picked up 1"), 5000)[:int(.8 * SR)], .5, .05), (pit(bell(1, 3), .42), .25, .25)), .5, .2), .5, .5)

# ------------------------------------------------------------------ Umgebung (breit)
w1 = chain([lvl(E(c), 2.5) for c in ("3-246513-A", "5-217186-C", "3-246513-B", "4-163609-A")], 1.5)
w2 = chain([lvl(E(c), 2.5) for c in ("5-217186-B", "5-217186-A", "5-217186-B")], 1.8)
loop("amb_wind", [(hp(w1, 60), .8), (bp(w2, 150, 1800), .35)], 16, .5, True, 1.0)
loop("amb_storm", [(hp(lvl(E("2-205966-A"), 1.5), 90), .8), (hp(w2, 120), .6), (hp(chain([lvl(E("5-182007-A"), 1.5)] * 3, 1), 2200), .22)], 14, .7, True)
loop("amb_ice", [(hp(w2, 200), .8), (hp(w1, 400), .3)], 13, .5, True, 1.0)
cv = F("ambience - dripping water 1", 8, 44); loop("amb_cave", [(room(cv, 2.2, 1.2, 3500)[:len(cv)], 1.0), (lp(aircon, 160), .5)], 34, .6, True, 1.0)
loop("amb_lava", [(lp(pit(bub, .35), 500), .7), (lp(pit(fire, .33), 700), .3), (lp(dryer, 160), .8)], 18, .6, True)
sw = F("ambience - swamp", 6, 60); loop("amb_shroom", [(lp(lvl(sw, 3), 5000), .8), (lp(pit(cv, .7), 1200), .35)], 36, .5, True, 1.0)

with open(os.path.join(OUT, "CREDITS_ESC.txt"), "w") as f:
    for c in sorted(USED): a, u, by, l = LIC[c]; f.write(f"- {a} – {by} ({u}) [{l}]\n")
print("fertig", len(glob.glob(OUT + "/*.wav")), "Dateien, Quellen:", len(USED))
