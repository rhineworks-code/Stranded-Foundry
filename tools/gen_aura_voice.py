"""Stimme der Bord-KI AURA: Supertonic 3 (MIT/OpenRAIL-M, sherpa-onnx), Deutsch, 44,1 kHz, stereo.
python3 tools/gen_aura_voice.py <Modellordner> assets/sfx [name ...]     (braucht sherpa-onnx, pyworld, scipy, soundfile)
Klang wie im Promo-Video: ruhiges Tempo, leicht elektronisch. Die Grundstimme bleibt, darunter liegt eine
auf Halbtöne gezogene zweite Stimme. Die Sprache muss immer klar verständlich bleiben."""
import sys, os
import numpy as np, soundfile as sf, sherpa_onnx, pyworld as pw
from scipy.signal import butter, sosfilt, fftconvolve

# Name: (Text, Tempo). „Wüh-sste“ (mit einem s klingt es wie „Wüschte“), „Wulkahn“, „Labohr“, „Mohdul“, „Not-Schtrohm“ und „aahtembahr“ stehen so da, damit die Stimme sie
# richtig ausspricht. Ob ein Satz stimmt, zeigt am besten eine Lauterkennung (allosaurus), normale Spracherkennung überhört das.
# Statt eines Texts geht auch eine Liste [(Sprache, Text), …], z. B. für englische Namen.
LINES = {
    "aura_status": ("Systemstatus: kritisch. Hüllenintegrität bei vierzehn Prozent.", 0.90),
    "aura_life": ("Lebenserhaltungssysteme auf Not-Schtrohm. Sauerstoffreserve: zwölf Minuten.", 0.90),
    "aura_evac": ("Empfehlung: sofortige Evakuierung der Kapsel.", 0.92),
    "aura_air": ("Die Atmosphäre ist aahtembahr, aber mit erhöhter Staubkonzentration. Filter aktiv.", 0.90),
    "aura_iron": ("Metallische Signatur erkannt: Eisenerz.", 0.90),
    "aura_handover": ("Notfall-Fertigungsprotokoll initialisiert. Manueller Abbau von Rohstoffen empfohlen.", 0.92),
    "aura_luck": ("Übergebe Kontrolle. Viel Glück.", 0.85),
    "aura_marked": ("Zwei Ziele markiert: ein Wrackteil und Eisenerz.", 0.90),
    "aura_mountain": ("Gute Arbeit. Ich messe Hohlräume in einem Berg. Dort könnten seltene Rohstoffe liegen.", 0.90),
    "aura_cave": ("Kein Tageslicht. Helmlampe aktiv.", 0.90),
    "aura_storm": ("Achtung. Eine Gewitterfront nähert sich. Blitzableiter prüfen.", 0.90),
    "aura_sand": ("Sandsturm voraus. Die Sicht wird schlecht.", 0.90),
    "aura_meteor": ("Warnung! Meteoritenschauer. Bitte Deckung suchen.", 0.92),
    "aura_rain": ("Regen setzt ein. Das Wasser ist unbedenklich.", 0.90),
    "aura_ice": ("Eisregion erreicht. Außentemperatur: minus vierzig Grad.", 0.90),
    "aura_lava": ("Wulkahn-Gebiet. Vorsicht, der Boden ist hier flüssig.", 0.90),
    "aura_shroom": ("Unbekannte Biolumineszenz. Der ganze Wald leuchtet.", 0.87),
    "aura_rust": ("Wüh-sste. Hoher Eisenanteil im Boden.", 0.90),
    # Ereignisse (scripts/aura_texte.gd). „Auroohra“ steht so da, damit das O lang klingt.
    "aura_g_sonar": ("Der Sonar-Roboter ist startklar. Er findet Kupfer, Kohle und Stein.", 0.90),
    "aura_g_bohrer": ("Von Hand dauert das zu lange. Ein Bohrer ins Erz, ein Ofen davor, dann läuft es von allein.", 0.90),
    "aura_g_kupfer": ("Eisen läuft. Jetzt Kupfer: gleicher Aufbau, anderes Erz.", 0.90),
    "aura_g_labor": ("Genug Material für ein Labohr. Dort finden wir heraus, was sich hier bauen lässt.", 0.90),
    "aura_g_strom": ("Das Labohr braucht Strom. Generator aufstellen und anschließen.", 0.90),
    "aura_g_forschung": ("Strom liegt an. Empfehlung für die erste Forschung: Automatisierung.", 0.90),
    "aura_g_maschine": ("Automatisierung verfügbar. Ab jetzt bauen Maschinen für uns.", 0.90),
    "aura_g_ende": ("Die Grundlagen stehen. Den Rest der Fabrik überlasse ich dir.", 0.88),
    "aura_stahl": ("Erster Stahl. Daraus besteht das halbe Schiff.", 0.90),
    "aura_huelle": ("Platten für die Außenhülle fertig. Damit lässt sich der Rumpf wieder schließen.", 0.90),
    "aura_schiff50": ("Reparatur bei fünfzig Prozent. Es melden sich Systeme zurück, die ich schon abgeschrieben hatte.", 0.90),
    "aura_schiff100": ("Alle Systeme bereit. Die Auroohra kann starten, sobald du willst.", 0.88),
    "aura_start": ("Umlaufbahn erreicht. Von hier oben sieht der Planet fast friedlich aus.", 0.87),
    "aura_rampe": ("Start-Rampe betriebsbereit. Eine Sonde könnte Daten aus dem All holen.", 0.90),
    "aura_sonde": ("Sonde unterwegs. Ich melde mich, wenn sie zurück ist.", 0.90),
    "aura_sonde_da": ("Die Sonde ist zurück. Die Sternendaten liegen in der Startrampe.", 0.90),
    "aura_station1": ("Das erste Modul ist oben. Wir haben eine Raumstation.", 0.88),
    "aura_station5": ("Station vollständig. Aus einer Notlandung ist ein Außenposten geworden.", 0.88),
    "aura_reaktor": ("Kernreaktor in Betrieb. Bitte behalte das Kühlwasser im Auge.", 0.90),
    "aura_zug": ("Erster Zug auf der Strecke. Pünktlich, wie es aussieht.", 0.90),
    "aura_drohnen": ("Baudrohnen verbunden. Sie bauen, was auf dem Plan steht.", 0.90),
    "aura_datenkern": ("Daten-Kern geborgen. Darin stecken Bauverfahren aus dem Bord-Archiv.", 0.90),
    "aura_partner": ("Ungewöhnlich. Dieses Tier scheint dir zu vertrauen.", 0.87),
    "aura_log": ("Ein Eintrag aus unserem Logbuch. Ich lege ihn im Archiv ab.", 0.90),
    "aura_log_alle": ("Das war der letzte Eintrag unserer Besatzung. Ich hebe sie alle auf.", 0.85),
    "aura_h_baum": ("Der erste Baum ist gesetzt. In ein paar Minuten spendet er Schatten.", 0.90),
    "aura_h_stadt": ("Lichterketten, Stände, Tische im Freien. Langsam fühlt es sich nach Stadt an.", 0.89),
    "aura_h_auto": ("Die ersten Autos rollen. Bitte erst schauen, dann über die Straße gehen.", 0.90),
    "aura_h_bus": ("Die erste Buslinie fährt. Fahrplan-Abweichung: null Sekunden.", 0.90),
    "aura_h_handel": ("Auftrag erfüllt, Kredits gutgeschrieben. Die Erde kauft jetzt bei uns ein.", 0.90),
    "aura_h_kind": ("Ein neues Lebenszeichen, ganz ohne Schiff. Das erste Kind dieses Planeten.", 0.87),
    "aura_h_50": ("Fünfzig Menschen. Ich habe mir alle Namen gemerkt.", 0.88),
    "aura_h_100": ("Einhundert Prozent. Auf diesem Planeten können Menschen leben. Ich habe es dreimal geprüft.", 0.89),
    "aura_h_arche_an": ("Großes Objekt im Anflug. Sehr großes Objekt. Das ist die Arche.", 0.87),
    "aura_h_arche": ("Die Arche ist gelandet. Ihre lange Reise ist zu Ende.", 0.87),
    "aura_h_name": ("Name gespeichert, auf allen Karten, für immer. Jetzt hat unser Zuhause einen Namen.", 0.87),
    "aura_h_vermisst": ("Jemand aus der Siedlung wird vermisst. Das letzte Signal ist markiert.", 0.90),
    "aura_h_grippe": ("Erhöhte Temperatur bei mehreren Bewohnern. Wir brauchen Medizin.", 0.90),
    "aura_h_fest": ("Heute wird gefeiert. Ich dimme die Alarme ein wenig.", 0.89),
    "aura_h_boden": ("Der Boden erholt sich. Von hier aus wird das Land grün.", 0.89),
    "aura_h_wasser": ("Die Seen werden klar. Laut Messung kann man daraus trinken.", 0.90),
    "aura_h_helm": ("Sauerstoff im grünen Bereich. Ihr könnt die Helme abnehmen.", 0.88),
    "aura_h_wetter": ("Die Stürme lassen nach. Sandstürme sind kaum noch zu erwarten.", 0.90),
    "aura_h_leben": ("Die Tiere weichen uns nicht mehr aus. Auch in den Nestern ist es ruhig.", 0.90),
    "aura_h_98": ("Achtundneunzig Prozent. So nah an der Erde war noch kein anderer Planet.", 0.87),
    "aura_angriff": ("Bewegung erkannt. Die Abgase haben die Nester aufgescheucht.", 0.91),
    "aura_speier": ("Neue Art erkannt. Sie verspritzt Säure. Abstand halten.", 0.91),
    "aura_schwirrer": ("Flugfähige Wesen im Anflug. Mauern halten sie nicht auf.", 0.91),
    "aura_titan": ("Achtung. Etwas sehr Großes kommt auf uns zu.", 0.88),
    # Neue Heimat
    "aura_h_da": ("Landung abgeschlossen. Fünfundneunzig Prozent wie die Erde. Um den Rest kümmern wir uns.", 0.88),
    "aura_h_modul": ("Das erste Wohn-Mohdul steht. Bald wohnt hier jemand.", 0.88),
    "aura_h_platz": ("Landeplatz bereit. Wenn Betten, Essen und Wasser reichen, kannst du das erste Schiff rufen.", 0.90),
    "aura_h_ruf": ("Signal gesendet. Ankunft in gut einer Minute.", 0.90),
    "aura_h_anflug": ("Da kommen sie. Bitte den Landeplatz freihalten.", 0.88),
    "aura_h_leute": ("Sechs neue Lebenszeichen. Willkommen zu Hause.", 0.85),
    "aura_h_beruf": ("Verstanden. Ich gebe die Einteilung weiter.", 0.90),
    "aura_h_ernte": ("Erste Ernte. Frisches Gemüse, gewachsen unter einer fremden Sonne.", 0.88),
    "aura_h_haus": ("Vier Wände, ein Dach und ein Bett. So fängt eine Stadt an.", 0.87),
    "aura_h_dorf": ("Dreißig Menschen. Das ist kein Lager mehr, das ist ein Dorf.", 0.86),
    "aura_h_mangel": ("Im Depot geht etwas zur Neige. Die Übersicht zeigt, was fehlt.", 0.90),
    "aura_h_hunger": ("Die Vorräte sind aufgebraucht. Unsere Leute brauchen Essen.", 0.90),
    "aura_h_durst": ("Kein Trinkwasser mehr im Depot. Bitte die Pumpe prüfen.", 0.90),
    "aura_stromaus": ("Stromausfall. Der Verbrauch liegt über der Leistung.", 0.91),
    "aura_vital": ("Vitalwerte kritisch. Rückzug empfohlen.", 0.92),
}
d = sys.argv[1].rstrip("/") + "/"
OUT = sys.argv[2]
cfg = sherpa_onnx.OfflineTtsConfig(model=sherpa_onnx.OfflineTtsModelConfig(num_threads=2, supertonic=sherpa_onnx.OfflineTtsSupertonicModelConfig(
    duration_predictor=d + "duration_predictor.int8.onnx", text_encoder=d + "text_encoder.int8.onnx",
    vector_estimator=d + "vector_estimator.int8.onnx", vocoder=d + "vocoder.int8.onnx",
    tts_json=d + "tts.json", unicode_indexer=d + "unicode_indexer.bin", voice_style=d + "voice.bin")))
T = sherpa_onnx.OfflineTts(cfg)


def say(text, speed, lang="de"):
    if not isinstance(text, str):
        teile = []
        for la, t in text:
            x, sr = say(t, speed, la)
            teile += [x, np.zeros(int(sr * 0.22))]
        return np.concatenate(teile[:-1]), sr
    g = sherpa_onnx.GenerationConfig()
    g.sid, g.speed, g.num_steps, g.extra = 4, speed, 32, {"lang": lang}
    a = T.generate(text, g)
    x = np.array(a.samples, np.float64)
    nz = np.nonzero(np.abs(x) > 0.01)[0]
    return x[max(0, nz[0] - 400):nz[-1] + 3000], a.sample_rate


def band(o, lo, hi, sr):
    return sosfilt(butter(2, [lo, hi], "band", fs=sr, output="sos"), o)


def elektro(x, sr):
    f0, t = pw.harvest(x, sr, f0_floor=90, f0_ceil=500)
    sp = pw.cheaptrick(x, f0, t, sr)
    ap = pw.d4c(x, f0, t, sr)
    v = f0 > 0
    m = np.exp(np.log(f0[v]).mean())
    c = np.zeros_like(f0)
    c[v] = 12 * np.log2(f0[v] / m) * 0.55                      # Melodie flacher
    q = np.convolve(np.pad(np.round(c), 2, "edge"), np.ones(5) / 5, "valid")      # Halbtonstufen, kurze Übergänge
    f = np.where(v, m * 2 ** (q / 12), 0.0)
    rms = lambda s: np.sqrt((s ** 2).mean()) + 1e-9

    def synth(fz, luft):
        y = pw.synthesize(fz, sp, np.clip(ap * luft, 0, 1), sr)[:len(x)]
        y = np.pad(y, (0, len(x) - len(y)))
        return y * rms(x) / rms(y)

    s = 0.62 * x + 0.62 * synth(f, 0.75) + 0.13 * synth(f * 0.5, 0.6)
    s = s * (0.90 + 0.10 * np.sin(2 * np.pi * 62 * np.arange(len(s)) / sr))       # ganz leichtes Schnarren
    z = np.concatenate([s, np.zeros(int(sr * 0.7))])
    o = z.copy()
    for ms, a in [(7.3, 0.20), (11.9, -0.14), (17.1, 0.10)]:                      # Helmlautsprecher
        k = int(sr * ms / 1000)
        o[k:] += a * z[:-k]
    o = sosfilt(butter(2, 150, "high", fs=sr, output="sos"), o)
    o = o + 0.35 * np.tanh(band(o, 2500, 7000, sr) * 4) / 4 * 2
    n = int(sr * 0.7)
    out = []
    for keim, verz in [(5, 0.21), (6, 0.27)]:                                     # Raum und Echo, links und rechts verschieden
        ir = np.exp(-np.arange(n) / (sr * 0.15)) * np.random.default_rng(keim).standard_normal(n)
        ir = band(ir, 400, 7000, sr)
        ir /= np.sqrt((ir ** 2).sum())
        dl = int(sr * verz)
        e = np.zeros_like(o)
        e[dl:] = o[:-dl]
        out.append(o + 0.13 * fftconvolve(o, ir)[:len(o)] + 0.05 * band(e, 600, 4500, sr))
    o = np.stack(out, 1)
    return np.tanh(o / np.abs(o).max() * 1.5) * 0.86


if __name__ == "__main__":
    for k, (text, speed) in LINES.items():
        if len(sys.argv) > 3 and k not in sys.argv[3:]:
            continue
        x, SR = say(text, speed)
        y = elektro(x, SR)
        sf.write(os.path.join(OUT, k + ".wav"), y.astype(np.float32), SR, subtype="PCM_16")
        print(k, round(len(x) / SR, 2), round(len(y) / SR, 2))
