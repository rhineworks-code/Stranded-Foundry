"""Stimme der Bord-KI AURA: espeak-ng (de, weiblich) -> Funkfilter, Ringmodulation, Stottern, Knistern.
pip install espeakng-loader ; python3 tools/gen_aura_voice.py assets/sfx"""
import ctypes, sys, os, json
import numpy as np, soundfile as sf, espeakng_loader
from scipy.signal import butter, sosfilt, resample_poly

# Name: (Text, Störung 0..1, Tempo, geflüstert)
LINES = {
    "aura_status": ("Systemstatus: kritisch. Hüllenintegrität bei vierzehn Prozent.", 0.72, 148, False),
    "aura_life": ("Lebenserhaltungssysteme, auf Notstrom. Sauerstoffreserve: zwölf Minuten.", 0.62, 150, False),
    "aura_evac": ("Empfehlung: Sofortige Evakuierung der Kapsel!", 0.55, 150, False),
    "aura_air": ("Atmosphäre atembar, aber mit erhöhter Staubkonzentration. Filter aktiv.", 0.4, 155, False),
    "aura_core": ("Warnung: Treibstoffzellen zerstört. Antriebskern offline.", 0.45, 150, False),
    "aura_iron": ("Metallische Signatur erkannt: Eisenerz.", 0.3, 152, False),
    "aura_handover": ("Notfall-Fertigungsprotokoll initialisiert. Manueller Abbau von Rohstoffen empfohlen.", 0.35, 146, True),
    "aura_luck": ("Übergebe Kontrolle. Viel Glück.", 0.25, 128, True),
    "aura_marked": ("Zwei Ziele markiert: ein Wrackteil, und Eisenerz.", 0.15, 158, False),
    "aura_mountain": ("Gute Arbeit. Ich messe Hohlräume in einem Berg. Dort könnten seltene Rohstoffe liegen.", 0.15, 158, False),
    "aura_cave": ("Kein Tageslicht. Helmlampe aktiv.", 0.2, 155, False),
}
L = ctypes.CDLL(espeakng_loader.get_library_path())
L.espeak_Initialize.restype = ctypes.c_int
rate = L.espeak_Initialize(1, 0, espeakng_loader.get_data_path().encode(), 0)
buf = []
CB = ctypes.CFUNCTYPE(ctypes.c_int, ctypes.POINTER(ctypes.c_short), ctypes.c_int, ctypes.c_void_p)


@CB
def cb(w, n, ev):
    if w and n > 0: buf.append(np.ctypeslib.as_array(w, shape=(n,)).copy())
    return 0


L.espeak_SetSynthCallback(cb)


def say(text, speed, voice):
    buf.clear()
    assert L.espeak_SetVoiceByName(voice.encode()) == 0, voice
    L.espeak_SetParameter(1, speed, 0); L.espeak_SetParameter(3, 52, 0); L.espeak_SetParameter(4, 38, 0)
    b = text.encode('utf-8')
    L.espeak_Synth(b, len(b) + 1, 0, 0, 0, 1, None, None); L.espeak_Synchronize()
    return np.concatenate(buf).astype(np.float32) / 32768


SR = 32000
dur = {}
for k, (text, dirt, speed, wh) in LINES.items():
    r = np.random.default_rng(abs(hash(k)) % 1000 if False else sum(map(ord, k)))
    x = say(text, speed, 'de+f3')
    if wh:
        w = say(text, speed, 'de+whisperf'); n = min(len(x), len(w)); x = x[:n] * 0.55 + w[:n] * 0.9
    x = resample_poly(x, SR, rate)
    nz = np.nonzero(np.abs(x) > 0.01)[0]; x = x[nz[0]:nz[-1] + 1600]
    # Stottern: kurze Silbenstücke wiederholen
    out = []; i = 0
    while i < len(x):
        n = int(SR * r.uniform(0.35, 0.9)); seg = x[i:i + n]
        if r.random() < dirt * 0.55 and np.abs(seg[:2600]).mean() > 0.02:
            s = seg[:int(SR * r.uniform(0.055, 0.11))] * np.hanning(int(1e9))[:0].sum() if False else seg[:int(SR * r.uniform(0.055, 0.11))].copy()
            e = min(160, len(s) // 3); s[:e] *= np.linspace(0, 1, e); s[-e:] *= np.linspace(1, 0, e)
            for _ in range(int(r.integers(1, 4))): out.append(s)
        out.append(seg); i += n
    x = np.concatenate(out); t = np.arange(len(x)) / SR
    # leicht versetzte zweite Stimme + Ringmodulation = künstlicher Klang
    d = int(SR * 0.011); y = x.copy(); y[d:] += 0.45 * x[:-d]
    y = y * (1 - 0.35 * dirt) + y * np.sin(2 * np.pi * 62 * t) * (0.30 + 0.35 * dirt)
    hp = butter(2, [260, 6200 - 2400 * dirt], 'band', fs=SR, output='sos'); y = sosfilt(hp, y)
    y = np.tanh(y * (3.0 + 3 * dirt)) * 0.6
    # Aussetzer und Bitreduktion in Schüben
    g = np.ones(len(y)); q = y.copy()
    for _ in range(int(len(y) / SR * 2.2 * dirt)):
        a = r.integers(0, max(1, len(y) - 4000)); n = int(SR * r.uniform(0.02, 0.07)); m = r.random()
        if m < 0.4: g[a:a + n] = 0.08
        else:
            st = int(r.integers(6, 14)); z = q[a:a + n * 2]; q[a:a + n * 2] = np.repeat(z[::st], st)[:len(z)]
    y = q * np.convolve(g, np.ones(200) / 200, 'same')
    noise = sosfilt(butter(2, [900, 5000], 'band', fs=SR, output='sos'), r.standard_normal(len(y)))
    env = np.convolve((r.random(len(y) // 800 + 1) < 0.18 * dirt).repeat(800)[:len(y)].astype(float), np.ones(500) / 500, 'same')
    y = y + noise * (0.010 + 0.09 * env)
    pad = np.zeros(int(SR * 0.12)); y = np.concatenate([pad, y, pad])
    y *= 0.82 / np.abs(y).max()
    sf.write(os.path.join(sys.argv[1], k + '.wav'), y.astype(np.float32), SR, subtype='PCM_16')
    dur[k] = round(len(y) / SR, 2)
# Herzschlag, Metallknacken, Druckverlust/Sprengbolzen, Display-Piep
r = np.random.default_rng(2)
def w(name, y, p=0.8): sf.write(os.path.join(sys.argv[1], name + '.wav'), (y * p / np.abs(y).max()).astype(np.float32), SR, subtype='PCM_16'); dur[name] = round(len(y) / SR, 2)
t = np.arange(int(SR * 1.1)) / SR
w('heartbeat', sum(np.sin(2 * np.pi * (52 - 14 * np.clip((t - o) * 5, 0, 1)) * (t - o)) * np.exp(-np.maximum(t - o, 0) * 17) * (t >= o) * a for o, a in ((0.02, 1), (0.30, .7))), .7)
for i in range(3):
    t = np.arange(int(SR * 1.4)) / SR; y = np.zeros(len(t))
    for f, a, dc in ((r.uniform(300, 420), 1, 9), (r.uniform(700, 1000), .7, 13), (r.uniform(1500, 2300), .5, 22), (r.uniform(3000, 4200), .3, 35)):
        y += a * np.sin(2 * np.pi * f * t * (1 - 0.02 * t)) * np.exp(-t * dc)
    y += r.standard_normal(len(t)) * np.exp(-t * 90) * 1.5; w('creak_%d' % i, y, .55)
t = np.arange(int(SR * 2.6)) / SR
n = sosfilt(butter(2, [200, 5200], 'band', fs=SR, output='sos'), r.standard_normal(len(t)))
w('hatch', np.sin(2 * np.pi * 58 * t * np.exp(-t * 1.5)) * np.exp(-t * 7) * 1.6 + n * (np.exp(-t * 18) * 2.4 + 0.55 * np.exp(-((t - .5) / .75) ** 2)), .9)
t = np.arange(int(SR * .22)) / SR
w('hud_beep', (np.sin(2 * np.pi * 1760 * t) + .4 * np.sin(2 * np.pi * 2640 * t)) * np.exp(-t * 16), .45)
print(json.dumps(dur))
