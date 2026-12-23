"""Stimme der Bord-KI AURA: Supertonic 3 (MIT/OpenRAIL-M, sherpa-onnx), Deutsch, 44,1 kHz.
python3 tools/gen_aura_voice.py <Modellordner> assets/sfx
Nur leichter Funkklang: die Sprache muss immer klar verständlich bleiben."""
import sys, os
import numpy as np, soundfile as sf, sherpa_onnx
from scipy.signal import butter, sosfilt, fftconvolve

# Name: (Text, Störung 0..1, Tempo)
LINES = {
    "aura_status": ("Systemstatus: kritisch. Hüllenintegrität bei vierzehn Prozent.", 1.0, 0.99),
    "aura_life": ("Lebenserhaltungssysteme auf Notstrom. Sauerstoffreserve: zwölf Minuten.", 0.8, 0.99),
    "aura_evac": ("Empfehlung: sofortige Evakuierung der Kapsel.", 0.6, 1.02),
    "aura_air": ("Atmosphäre atembar, aber mit erhöhter Staubkonzentration. Filter aktiv.", 0.3, 0.99),
    "aura_core": ("Warnung: Treibstoffzellen zerstört. Antriebskern offline.", 0.4, 0.99),
    "aura_iron": ("Metallische Signatur erkannt: Eisenerz.", 0.15, 0.99),
    "aura_handover": ("Notfall-Fertigungsprotokoll initialisiert. Manueller Abbau von Rohstoffen empfohlen.", 0.25, 1.02),
    "aura_luck": ("Übergebe Kontrolle. Viel Glück.", 0.1, 0.90),
    "aura_marked": ("Zwei Ziele markiert: ein Wrackteil und Eisenerz.", 0.0, 0.99),
    "aura_mountain": ("Gute Arbeit. Ich messe Hohlräume in einem Berg. Dort könnten seltene Rohstoffe liegen.", 0.0, 0.99),
    "aura_cave": ("Kein Tageslicht. Helmlampe aktiv.", 0.0, 0.99),
    "aura_storm": ("Achtung. Eine Gewitterfront nähert sich. Blitzableiter prüfen.", 0.0, 0.99),
    "aura_sand": ("Sandsturm voraus. Die Sicht wird schlecht.", 0.0, 0.99),
    "aura_meteor": ("Warnung! Meteoritenschauer. Bitte Deckung suchen.", 0.0, 1.02),
    "aura_rain": ("Regen setzt ein. Das Wasser ist unbedenklich.", 0.0, 0.99),
    "aura_ice": ("Eisregion erreicht. Außentemperatur: minus vierzig Grad.", 0.0, 0.99),
    "aura_lava": ("Vulkangebiet. Vorsicht, der Boden ist hier flüssig.", 0.0, 0.99),
    "aura_shroom": ("Unbekannte Biolumineszenz. Der ganze Wald leuchtet.", 0.0, 0.96),
    "aura_rust": ("Rostwüste. Hoher Eisenanteil im Boden.", 0.0, 0.99),
}
d = sys.argv[1].rstrip("/") + "/"
OUT = sys.argv[2]
cfg = sherpa_onnx.OfflineTtsConfig(model=sherpa_onnx.OfflineTtsModelConfig(num_threads=2, supertonic=sherpa_onnx.OfflineTtsSupertonicModelConfig(
    duration_predictor=d + "duration_predictor.int8.onnx", text_encoder=d + "text_encoder.int8.onnx",
    vector_estimator=d + "vector_estimator.int8.onnx", vocoder=d + "vocoder.int8.onnx",
    tts_json=d + "tts.json", unicode_indexer=d + "unicode_indexer.bin", voice_style=d + "voice.bin")))
T = sherpa_onnx.OfflineTts(cfg)


def say(text, speed):
    g = sherpa_onnx.GenerationConfig()
    g.sid, g.speed, g.num_steps, g.extra = 4, speed, 24, {"lang": "de"}
    a = T.generate(text, g)
    return np.array(a.samples, np.float32), a.sample_rate


for k, (text, dirt, speed) in LINES.items():
    r = np.random.default_rng(sum(map(ord, k)))
    x, SR = say(text, speed)
    nz = np.nonzero(np.abs(x) > 0.01)[0]
    x = x[max(0, nz[0] - 400):nz[-1] + 3000]
    # Stottern nur am Satzanfang und nur bei stark gestörtem Funk
    if dirt >= 0.6:
        n = int(SR * 0.13)
        s = x[400:400 + n].copy()
        e = 400
        s[:e] *= np.linspace(0, 1, e); s[-e:] *= np.linspace(1, 0, e)
        gap = np.zeros(int(SR * 0.05), np.float32)
        x = np.concatenate([s * 0.7, gap] * (2 if dirt > 0.9 else 1) + [x])
    # Helmlautsprecher: leichte zweite Stimme, Tiefen weg, kurzer Raum
    y = x.copy()
    dl = int(SR * 0.013)
    y[dl:] += 0.22 * x[:-dl]
    y = sosfilt(butter(2, 170, "high", fs=SR, output="sos"), y)
    ir = np.exp(-np.arange(int(SR * 0.16)) / (SR * 0.035)) * r.standard_normal(int(SR * 0.16))
    ir /= np.sqrt((ir ** 2).sum())
    y = np.concatenate([y, np.zeros(int(SR * 0.2))])
    y = y + 0.10 * fftconvolve(y, ir)[:len(y)]
    # Funkrauschen liegt leise unter der Sprache und knackt nur in den Pausen
    env = np.sqrt(np.convolve(y ** 2, np.ones(1500) / 1500, "same"))
    quiet = np.clip(1.0 - env / (env.max() * 0.25), 0, 1)
    nz = sosfilt(butter(2, [700, 6000], "band", fs=SR, output="sos"), r.standard_normal(len(y)))
    y = y + nz * dirt * (0.006 + 0.022 * quiet)
    fi = int(SR * 0.03)
    y[:fi] *= np.linspace(0, 1, fi); y[-fi * 3:] *= np.linspace(1, 0, fi * 3)
    y = np.tanh(y / np.abs(y).max() * 1.5) * 0.86
    sf.write(os.path.join(OUT, k + ".wav"), y.astype(np.float32), SR, subtype="PCM_16")
    print(k, round(len(y) / SR, 2))
