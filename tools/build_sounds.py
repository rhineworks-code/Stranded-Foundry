"""Baut die Spielsounds aus CC0-Aufnahmen (OpenGameArt / Kenney) – siehe assets/sfx/CREDITS.txt.
Aufruf: python3 build_sounds.py <Rohordner>   (Rohdateien werden nicht mitgeliefert)"""
import os, subprocess, sys
import numpy as np

RAW = sys.argv[1] if len(sys.argv) > 1 else "../../snd_raw"
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sfx")
SR = 44100


def load(rel, ch=1, ss=None, t=None, af=None):
    cmd = ["ffmpeg", "-v", "error"]
    if ss is not None:
        cmd += ["-ss", str(ss)]
    if t is not None:
        cmd += ["-t", str(t)]
    cmd += ["-i", os.path.join(RAW, rel)]
    if af:
        cmd += ["-af", af]
    cmd += ["-ac", str(ch), "-ar", str(SR), "-f", "f32le", "-"]
    x = np.frombuffer(subprocess.run(cmd, capture_output=True, check=True).stdout, np.float32).copy()
    if len(x) == 0:
        raise SystemExit("leer: " + rel)
    return x.reshape(-1, ch)


def trim(x, thr=0.01):
    a = np.abs(x).max(1)
    idx = np.where(a > thr * a.max())[0]
    if len(idx) == 0:
        return x
    s, e = max(0, idx[0] - 200), min(len(x), idx[-1] + 2000)
    return x[s:e]


def fade(x, fi=0.003, fo=0.05):
    n = len(x)
    a, b = int(fi * SR), int(fo * SR)
    if a:
        x[:a] *= np.linspace(0, 1, a)[:, None]
    if b and b < n:
        x[-b:] *= np.linspace(1, 0, b)[:, None]
    return x


def norm(x, peak_db=-3.0):
    p = np.abs(x).max()
    return x * (10 ** (peak_db / 20) / p) if p > 0 else x


def norm_rms(x, rms_db=-20.0):
    r = np.sqrt((x ** 2).mean())
    x = x * (10 ** (rms_db / 20) / max(r, 1e-9))
    p = np.abs(x).max()
    return x * (0.95 / p) if p > 0.95 else x


def mix(*parts):
    n = max(len(p[0]) + int(p[2] * SR) if len(p) > 2 else len(p[0]) for p in parts)
    ch = max(p[0].shape[1] for p in parts)
    out = np.zeros((n, ch), np.float32)
    for p in parts:
        x, g = p[0], p[1]
        off = int(p[2] * SR) if len(p) > 2 else 0
        if x.shape[1] < ch:
            x = np.repeat(x, ch, 1)
        out[off:off + len(x)] += x * g
    return out


def make_loop(x, length, xf=1.0):
    """Nahtlose Schleife: Ende per Leistungs-Überblendung in den Anfang."""
    L, F = int(length * SR), int(xf * SR)
    while len(x) < L + F:
        x = np.concatenate([x, x])
    body = x[:L].copy()
    tail = x[L:L + F]
    t = np.linspace(0, 1, F)[:, None]
    body[:F] = body[:F] * np.sin(t * np.pi / 2) + tail * np.cos(t * np.pi / 2)
    return body


def save(name, x):
    x = np.clip(x, -1, 1)
    data = (x * 32767).astype("<i2")
    ch = x.shape[1]
    import wave
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(ch)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    print(f"{name:22s} {len(x) / SR:6.2f}s {ch}ch")


def one(name, rel, peak=-3.0, af=None, ss=None, t=None, fo=0.05):
    save(name, norm(fade(trim(load(rel, ss=ss, t=t, af=af)), fo=fo), peak))


K = "x_kenney_interfaceSounds/"
SF = "x_sci-fi_sounds/Audio/"
RK = "x_RPGsounds_Kenney/"
BF = "x_sfx_breaking_and_falling/"
C1 = "x_100-CC0-SFX_0/"
C2 = "x_sfx_100_v2/"
LP = "x_sfx_loops/"
FZ = "x_Fantozzi-footsteps/"
KD = "x_[kdd]DifferentSteps_0/"
QI = "x_qubodupImpact/"
WS = "x_workshop/workshop/workshop - "


def find(prefix, fname):
    for root, _, files in os.walk(os.path.join(RAW, prefix)):
        if fname in files:
            return os.path.relpath(os.path.join(root, fname), RAW)
    raise SystemExit("fehlt: " + prefix + fname)


def main():
    global K, RK, C2, LP, FZ, KD, QI, BF, C1
    K = os.path.dirname(find(K, "click_002.ogg")) + "/"
    RK = os.path.dirname(find(RK, "chop.ogg")) + "/"
    C2 = os.path.dirname(find(C2, "sfx100v2_thunder_01.ogg")) + "/"
    LP = os.path.dirname(find(LP, "rolling.ogg")) + "/"
    FZ = os.path.dirname(find(FZ, "Fantozzi-SandL1.ogg")) + "/"
    KD = os.path.dirname(find(KD, "gravel.ogg")) + "/"
    QI = os.path.dirname(find(QI, "qubodupImpactWood.ogg")) + "/"
    BF = os.path.dirname(find(BF, "bfh1_rock_hit_01.ogg")) + "/"
    C1 = os.path.dirname(find(C1, "shot_01.ogg")) + "/"

    # ---------- Oberfläche ----------
    one("ui_click", K + "click_001.ogg", -12)
    one("ui_open", K + "open_001.ogg", -9)
    one("ui_close", K + "close_001.ogg", -9)
    one("error", K + "error_006.ogg", -8)
    one("rotate", K + "switch_002.ogg", -10)
    one("craft_done", K + "confirmation_001.ogg", -9)
    one("goal_done", K + "confirmation_004.ogg", -5)
    save("research_done", norm(fade(mix((trim(load(K + "confirmation_003.ogg")), 1.0),
                                        (trim(load(SF + "forceField_001.ogg")), 0.35, 0.05))), -5))
    one("collect", K + "drop_002.ogg", -10)
    one("pickup", RK + "handleSmallLeather.ogg", -9)

    # ---------- Bauen ----------
    save("place", norm(fade(mix((trim(load(SF + "impactMetal_003.ogg")), 1.0),
                                (trim(load(BF + "bfh1_metal_hit_01.ogg")), 0.25))), -5))
    one("remove", WS + "ratchet1.wav", -7, t=0.9, fo=0.2, af="lowpass=f=3500")
    one("deliver", RK + "metalLatch.ogg", -6)
    one("inserter", RK + "metalClick.ogg", -14)

    # ---------- Abbau ----------
    one("chop_0", RK + "chop.ogg", -5)
    one("chop_1", QI + "qubodupImpactWood.ogg", -6)
    one("tree_fall", BF + "bfh1_wood_falling_01.ogg", -4, fo=0.3)
    clink = trim(load(BF + "bfh1_metal_hit_04.ogg"))
    for i, src in enumerate([BF + "bfh1_rock_hit_01.ogg", QI + "qubodupImpactStone.ogg", C2 + "sfx100v2_stones_03.ogg"]):
        save("mine_ore_%d" % i, norm(fade(mix((trim(load(src)), 1.0), (clink, 0.18))), -7))
    for i, src in enumerate([BF + "bfh1_rock_hit_01.ogg", BF + "bfh1_rock_falling_01.ogg", QI + "qubodupImpactStone.ogg"]):
        save("mine_stone_%d" % i, norm(fade(trim(load(src, af="asetrate=%d,aresample=%d" % (SR * (1.0 + 0.06 * (i - 1)), SR)))), -7))
    one("rock_break", BF + "bfh1_rock_breaking_01.ogg", -4)

    # ---------- Schritte ----------
    for i, src in enumerate([KD + "leaves01.ogg", KD + "leaves02.ogg", FZ + "Fantozzi-SandL1.ogg", FZ + "Fantozzi-SandR1.ogg"]):
        one("step_grass_%d" % i, src, -16, af="highpass=f=120")
    for i, src in enumerate([KD + "gravel.ogg", FZ + "Fantozzi-StoneL1.ogg", FZ + "Fantozzi-StoneR1.ogg", FZ + "Fantozzi-StoneL2.ogg"]):
        one("step_gravel_%d" % i, src, -15, af="highpass=f=120")
    for i, src in enumerate([FZ + "Fantozzi-SandL2.ogg", FZ + "Fantozzi-SandR2.ogg"]):
        one("step_sand_%d" % i, src, -16, af="highpass=f=120")

    # ---------- Kampf, Wetter, Ereignisse ----------
    one("shot", C1 + "shot_01.ogg", -6)
    one("laser", SF + "laserLarge_001.ogg", -8)
    save("hurt", norm(fade(trim(load(QI + "qubodupImpactMeat01.ogg"))), -6))
    save("creature_die", norm(fade(mix((trim(load(SF + "slime_000.ogg")), 1.0),
                                       (trim(load(find("x_rpg_sound_pack/", "slime3.wav"))), 0.6))), -6))
    one("creature_hiss", find("x_rpg_sound_pack/", "mnstr2.wav"), -8)
    one("thunder", C2 + "sfx100v2_thunder_01.ogg", -2, fo=0.8)
    m = trim(load(SF + "thrusterFire_002.ogg", t=1.3))
    m[:] *= np.linspace(0.05, 1, len(m))[:, None]
    save("meteor", norm(fade(m, fo=0.05), -6))
    save("blast", norm(fade(mix((trim(load(SF + "explosionCrunch_001.ogg")), 1.0),
                                (trim(load(SF + "lowFrequency_explosion_001.ogg")), 0.9),
                                (trim(load("nenadsimic__muffled distant explosion.ogg")), 0.5, 0.05)), fo=0.4), -1.5))
    save("explosion", norm(fade(mix((trim(load(SF + "explosionCrunch_004.ogg")), 1.0),
                                    (trim(load(SF + "lowFrequency_explosion_000.ogg")), 1.0)), fo=0.5), -1.0))
    save("impact", norm(fade(mix((trim(load(SF + "lowFrequency_explosion_000.ogg")), 1.0),
                                 (trim(load(BF + "bfh1_metal_falling_01.ogg")), 0.7, 0.1)), fo=0.6), -1.0))
    one("alarm", LP + "alarm_03.ogg", -8)
    thr = load(SF + "thrusterFire_001.ogg")
    low = load(SF + "spaceEngineLow_000.ogg")
    th = make_loop(thr, 4.0, 0.8)
    lo = make_loop(low, 4.0, 0.8)
    launch = np.concatenate([th, th]) * 0.9 + np.concatenate([lo, lo]) * 0.7
    env = np.minimum(1, np.linspace(0, 8, len(launch)) / 1.5)[:, None] * np.minimum(1, np.linspace(8, 0, len(launch)) / 2.0)[:, None]
    save("launch", norm(launch * env, -1.5))

    # ---------- Schleifen (Maschinen) ----------
    def loop(name, x, length, rms=-20.0, xf=1.0):
        save(name, norm_rms(make_loop(x, length, xf), rms))

    loop("loop_furnace", load(SF + "spaceEngineSmall_000.ogg", af="lowpass=f=900"), 4.0, -21)
    loop("loop_burner_drill", load("steamboat_engine.wav"), 6.0, -20, 0.6)
    loop("loop_electric_drill", load(C2 + "sfx100v2_loop_machine_04.ogg", af="lowpass=f=5000"), 4.0, -21, 0.5)
    loop("loop_assembler", load(C2 + "sfx100v2_loop_machine_01.ogg"), 6.5, -20, 0.8)
    loop("loop_belt", load(LP + "rolling.ogg", af="lowpass=f=3500"), 3.0, -24, 0.3)
    loop("loop_generator", load("generator_loop.wav", ss=2.0), 12.0, -20, 1.5)
    loop("loop_lab", load(SF + "computerNoise_001.ogg"), 4.0, -24, 0.8)
    loop("loop_engine", mix((load(SF + "spaceEngineLow_000.ogg"), 1.0), (load(SF + "spaceEngine_003.ogg"), 0.5)), 4.0, -18, 0.8)
    loop("loop_pump", load(LP + "pump_01.ogg", af="lowpass=f=4000"), 3.0, -22, 0.3)
    loop("loop_chem", load(C2 + "sfx100v2_loop_machine_02.ogg"), 8.0, -22, 1.0)
    loop("loop_centrifuge", load(SF + "engineCircular_002.ogg", af="lowpass=f=4000"), 4.0, -23, 0.8)
    loop("loop_steam", load("generator_loop.wav", ss=10.0, af="asetrate=%d,aresample=%d" % (int(SR * 1.15), SR)), 8.0, -21, 1.0)

    # ---------- Umgebung (Stereo) ----------
    def amb(name, rel, ss, length, rms, af=None, xf=2.0):
        save(name, norm_rms(make_loop(load(rel, ch=2, ss=ss, t=length + xf + 1, af=af), length, xf), rms))

    amb("amb_birds", "park_ambience_birds.wav", 60.0, 40.0, -26, af="highpass=f=150")
    amb("amb_wind", "park_ambience_wind.wav", 30.0, 40.0, -27, af="lowpass=f=6000")
    amb("amb_night", "crickets_1.mp3", 0.0, 9.0, -30, xf=1.5)
    amb("amb_rain", "x_Rain OGG/3.ogg", 2.0, 30.0, -22)
    amb("amb_storm", "wind1.wav", 5.0, 30.0, -20, af="highpass=f=60")


if __name__ == "__main__":
    main()
