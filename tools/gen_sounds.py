"""Prozedural erzeugte Soundeffekte (WAV, 22,05 kHz, mono). Aufruf: python gen_sounds.py"""
import math
import os
import wave

import numpy as np

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sfx")
rng = np.random.default_rng(7)


def t_(d):
    return np.arange(int(SR * d)) / SR


def noise(d):
    return rng.uniform(-1, 1, int(SR * d))


def band(x, lo, hi):
    """Bandpass per FFT"""
    f = np.fft.rfft(x)
    fr = np.fft.rfftfreq(len(x), 1 / SR)
    m = ((fr >= lo) & (fr <= hi)).astype(float)
    # weiche Kanten
    m = np.convolve(m, np.ones(9) / 9, mode="same")
    return np.fft.irfft(f * m, len(x))


def lowpass(x, hi):
    return band(x, 0, hi)


def env_exp(d, k, attack=0.002):
    t = t_(d)
    e = np.exp(-t * k)
    a = int(SR * attack)
    if a > 0:
        e[:a] *= np.linspace(0, 1, a)
    return e


def sine(f, d, phase=0.0):
    t = t_(d)
    if callable(f):
        ph = np.cumsum(f(t)) * 2 * math.pi / SR
        return np.sin(ph + phase)
    return np.sin(2 * math.pi * f * t + phase)


def metal(d, freqs, k=12.0, amps=None):
    out = np.zeros(int(SR * d))
    for i, f in enumerate(freqs):
        a = amps[i] if amps else 1.0 / (i + 1)
        out += a * sine(f, d, rng.uniform(0, 6)) * env_exp(d, k * (1 + i * 0.4))
    return out


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[: len(p)] += p
    return out


def pad(x, d):
    n = int(SR * d)
    return np.concatenate([x, np.zeros(max(0, n - len(x)))])


def at(x, offset, d_total):
    n = int(SR * d_total)
    out = np.zeros(n)
    o = int(SR * offset)
    e = min(n, o + len(x))
    out[o:e] += x[: e - o]
    return out


def save(name, x, vol=0.8, loop=False):
    x = np.asarray(x, dtype=np.float64)
    if loop:
        # nahtlos: Ende in den Anfang überblenden
        n = len(x)
        fade = int(SR * 0.4)
        head = x[:fade].copy()
        tail = x[-fade:].copy()
        w = np.linspace(0, 1, fade)
        x = x[: n - fade].copy()
        x[:fade] = head * w + tail * (1 - w)
    else:
        f = min(len(x), int(SR * 0.004))
        x[-f:] *= np.linspace(1, 0, f)
    peak = np.max(np.abs(x)) or 1.0
    x = x / peak * vol
    data = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


# ---------------------------------------------------------------- Oberfläche
def ui():
    save("ui_click", mix(sine(1800, 0.03) * env_exp(0.03, 160), noise(0.004) * 0.4), 0.45)
    save("ui_open", mix(sine(lambda t: 520 + t * 5000, 0.08) * env_exp(0.08, 30, 0.005)), 0.4)
    save("ui_close", mix(sine(lambda t: 900 - t * 5000, 0.08) * env_exp(0.08, 30, 0.005)), 0.35)
    d = 0.45
    ding = mix(sine(1320, d) * env_exp(d, 9), 0.4 * sine(2640, d) * env_exp(d, 14), 0.2 * sine(3960, d) * env_exp(d, 20))
    save("craft_done", ding, 0.4)
    notes = [523.25, 659.25, 783.99, 1046.5]
    d = 1.4
    out = np.zeros(int(SR * d))
    for i, f in enumerate(notes):
        b = mix(sine(f, 0.9) * env_exp(0.9, 4.5), 0.35 * sine(f * 2.01, 0.9) * env_exp(0.9, 7), 0.15 * sine(f * 3.02, 0.9) * env_exp(0.9, 10))
        out += at(b, i * 0.11, d)
    save("research_done", out, 0.55)
    d = 2.0
    out = np.zeros(int(SR * d))
    chord = [392.0, 493.88, 587.33, 783.99]
    for i, f in enumerate(chord):
        sw = sine(f, 1.6) + 0.3 * sine(f * 2, 1.6) + 0.15 * sine(f * 3, 1.6)
        e = np.minimum(1, t_(1.6) * 6) * np.exp(-t_(1.6) * 1.8)
        out += at(sw * e, i * 0.08, d)
    out += at(mix(sine(1567.98, 1.0) * env_exp(1.0, 5)), 0.45, d) * 0.5
    save("goal_done", out, 0.55)
    sq = np.sign(sine(150, 0.2)) * env_exp(0.2, 10, 0.004)
    save("error", lowpass(sq, 1800), 0.4)
    save("rotate", mix(at(noise(0.01) * env_exp(0.01, 300), 0, 0.1), at(sine(2400, 0.03) * env_exp(0.03, 120), 0.0, 0.1),
                       at(sine(1900, 0.03) * env_exp(0.03, 120), 0.045, 0.1)), 0.35)


# ---------------------------------------------------------------- Bauen
def build():
    d = 0.45
    thud = sine(lambda t: 120 - t * 120, d) * env_exp(d, 18)
    clank = metal(d, [310, 740, 1130, 1690, 2310], 9)
    tr = lowpass(noise(0.03), 3000) * env_exp(0.03, 80)
    save("place", mix(thud, 0.5 * clank, 0.6 * tr), 0.7)
    d = 0.5
    rat = np.zeros(int(SR * d))
    for k in range(6):
        rat += at(band(noise(0.012), 1500, 6000) * env_exp(0.012, 300), 0.04 * k, d)
    pop = at(sine(lambda t: 400 + t * 3000, 0.1) * env_exp(0.1, 25), 0.26, d)
    save("remove", mix(rat * 0.7, pop), 0.55)
    save("pickup", sine(lambda t: 520 + t * 6000, 0.07) * env_exp(0.07, 40, 0.003), 0.35)
    save("collect", mix(sine(lambda t: 760 + t * 3000, 0.09) * env_exp(0.09, 35, 0.003), 0.3 * sine(2200, 0.09) * env_exp(0.09, 60)), 0.32)
    d = 0.4
    servo = sine(lambda t: 650 + 260 * np.sin(np.minimum(t / d, 1) * math.pi), d)
    servo = servo + 0.4 * sine(lambda t: 1300 + 520 * np.sin(np.minimum(t / d, 1) * math.pi), d)
    e = np.minimum(1, t_(d) * 25) * np.minimum(1, (d - t_(d)) * 25)
    save("inserter", (servo * e + 0.2 * band(noise(d), 2000, 6000) * e), 0.18)
    d = 0.9
    clunk = mix(sine(lambda t: 90 - t * 40, d) * env_exp(d, 8), 0.6 * metal(d, [220, 530, 870, 1410], 6))
    chime = at(mix(sine(1046.5, 0.6) * env_exp(0.6, 6), 0.5 * sine(1568, 0.6) * env_exp(0.6, 6)), 0.25, d)
    save("deliver", mix(clunk, 0.6 * chime), 0.6)


# ---------------------------------------------------------------- Abbau
def mining():
    for i in range(3):
        d = 0.3
        crunch = band(noise(0.08), 1800 + i * 300, 6500) * env_exp(0.08, 55)
        ping = metal(d, [2500 + i * 180, 3900 + i * 200, 5200], 22, [1, 0.5, 0.25])
        low = lowpass(noise(0.12), 600) * env_exp(0.12, 30)
        save("mine_stone_%d" % i, mix(crunch, 0.35 * ping, 0.7 * low), 0.6)
    for i in range(3):
        d = 0.35
        crunch = band(noise(0.1), 1200 + i * 200, 5000) * env_exp(0.1, 45)
        ping = metal(d, [1700 + i * 150, 2900 + i * 120, 4300], 14, [1, 0.6, 0.3])
        save("mine_ore_%d" % i, mix(crunch, 0.55 * ping), 0.6)
    for i in range(2):
        d = 0.25
        thock = band(noise(d), 250 + i * 60, 1100) * env_exp(d, 26)
        body = sine(170 + i * 25, d) * env_exp(d, 30)
        save("chop_%d" % i, mix(thock, 0.8 * body), 0.65)
    d = 1.6
    creak = sine(lambda t: 210 - t * 70 + 12 * np.sin(t * 40), 0.7)
    creak = np.sign(creak) * 0.4 + creak
    creak = lowpass(creak, 1400) * np.minimum(1, t_(0.7) * 4) * np.exp(-t_(0.7) * 2)
    crash = lowpass(noise(1.0), 1800) * env_exp(1.0, 4, 0.01)
    leaves = band(noise(0.9), 2500, 8000) * env_exp(0.9, 5, 0.05) * 0.3
    save("tree_fall", mix(at(creak, 0, d) * 0.6, at(crash, 0.55, d), at(leaves, 0.6, d)), 0.6)
    d = 0.8
    out = np.zeros(int(SR * d))
    for k in range(9):
        out += at(lowpass(noise(0.12), 1500 + k * 120) * env_exp(0.12, 30), rng.uniform(0, 0.5), d) * rng.uniform(0.4, 1)
    save("rock_break", out, 0.6)


def steps():
    for i in range(4):
        d = 0.12
        e = np.minimum(1, t_(d) * 80) * np.exp(-t_(d) * 30)
        save("step_grass_%d" % i, band(noise(d), 900 + i * 150, 4500) * e + 0.5 * lowpass(noise(d), 300) * e, 0.28)
    for i in range(4):
        d = 0.14
        out = lowpass(noise(d), 700) * env_exp(d, 30, 0.004) * 0.6
        for k in range(14):
            out += at(band(noise(0.006), 2500, 8000) * env_exp(0.006, 500), rng.uniform(0, 0.09), d) * rng.uniform(0.3, 1)
        save("step_gravel_%d" % i, out, 0.3)
    for i in range(2):
        d = 0.13
        e = np.minimum(1, t_(d) * 60) * np.exp(-t_(d) * 25)
        save("step_sand_%d" % i, band(noise(d), 400, 2500) * e, 0.24)


# ---------------------------------------------------------------- Story
def story():
    d = 2.2
    boom = lowpass(noise(d), 400) * env_exp(d, 2.2, 0.005)
    sub = sine(lambda t: 70 - t * 25, d) * env_exp(d, 2.5)
    crack = band(noise(0.25), 1500, 7000) * env_exp(0.25, 18)
    save("explosion", mix(boom, 0.9 * sub, 0.5 * crack), 0.9)
    d = 1.2
    save("impact", mix(lowpass(noise(d), 600) * env_exp(d, 4), 0.6 * metal(d, [180, 410, 730, 1210], 3)), 0.85)
    d = 0.9
    a = np.concatenate([np.sign(sine(880, 0.22)), np.zeros(int(SR * 0.08)), np.sign(sine(660, 0.22)), np.zeros(int(SR * 0.38))])
    save("alarm", lowpass(a, 3000) * 0.7, 0.4)
    d = 7.0
    t = t_(d)
    roar = lowpass(noise(d), 900) * (0.3 + 0.7 * np.minimum(1, t / 2.5))
    rumble = lowpass(noise(d), 120) * 2.0 * np.minimum(1, t / 1.5)
    crackle = band(noise(d), 2000, 7000) * (rng.uniform(0, 1, len(t)) > 0.97) * 3
    e = np.minimum(1, t * 3) * np.minimum(1, (d - t) / 2.0)
    save("launch", mix(roar, rumble, crackle * 0.3) * e, 0.9)


# ---------------------------------------------------------------- Schleifen
def loops():
    d = 6.0
    t = t_(d)
    w = lowpass(noise(d), 500) * (0.6 + 0.4 * np.sin(t * 2 * math.pi / 6.0) ** 2)
    w += 0.3 * band(noise(d), 600, 1400) * (0.5 + 0.5 * np.sin(t * 2 * math.pi / 3.0 + 1))
    save("amb_wind", w, 0.5, loop=True)
    d = 8.0
    out = lowpass(noise(d), 400) * 0.05
    for k in range(9):
        f0 = rng.uniform(2600, 4200)
        n = rng.integers(2, 5)
        st = rng.uniform(0, d - 1)
        for j in range(n):
            dd = 0.09
            ch = sine(lambda tt: f0 + 900 * np.sin(tt * 60) - tt * 3000, dd) * np.sin(np.linspace(0, math.pi, int(SR * dd)))
            out += at(ch * 0.4, st + j * 0.13, d)
    save("amb_birds", out, 0.4, loop=True)
    d = 6.0
    out = lowpass(noise(d), 300) * 0.04
    for k in range(int(d / 0.5)):
        st = k * 0.5 + rng.uniform(0, 0.08)
        for j in range(3):
            dd = 0.025
            out += at(sine(4600, dd) * np.sin(np.linspace(0, math.pi, int(SR * dd))) * 0.35, st + j * 0.035, d)
    save("amb_night", out, 0.35, loop=True)
    d = 4.0
    out = lowpass(noise(d), 250) * 0.5
    for k in range(70):
        out += at(band(noise(0.01), 800, 6000) * env_exp(0.01, 300), rng.uniform(0, d - 0.02), d) * rng.uniform(0.2, 1)
    save("loop_furnace", out, 0.5, loop=True)
    save("loop_fire", out * 1.0 + lowpass(noise(d), 150), 0.55, loop=True)
    d = 4.0
    t = t_(d)
    chug = (0.5 + 0.5 * np.sign(np.sin(t * 2 * math.pi * 4))) * lowpass(noise(d), 500)
    grind = band(noise(d), 1500, 4000) * (0.5 + 0.5 * np.sin(t * 2 * math.pi * 2))
    save("loop_burner_drill", mix(chug, 0.35 * grind), 0.5, loop=True)
    whine = sine(220, d) + 0.5 * sine(440, d) + 0.25 * sine(660, d)
    save("loop_electric_drill", mix(0.4 * whine, 0.6 * band(noise(d), 1200, 3500)), 0.45, loop=True)
    out = 0.3 * (sine(120, d) + 0.5 * sine(240, d))
    for k in range(int(d / 0.5)):
        out += at(band(noise(0.02), 1500, 6000) * env_exp(0.02, 200), k * 0.5, d)
        out += at(sine(lambda tt: 500 + tt * 2000, 0.15) * env_exp(0.15, 20) * 0.4, k * 0.5 + 0.12, d)
    save("loop_assembler", out, 0.4, loop=True)
    rattle = band(noise(d), 1500, 6000) * (0.6 + 0.4 * np.sign(np.sin(t * 2 * math.pi * 12)))
    save("loop_belt", mix(rattle, 0.4 * lowpass(noise(d), 300)), 0.35, loop=True)
    hum = sine(50, d) + 0.6 * sine(100, d) + 0.3 * sine(150, d)
    piston = (0.5 + 0.5 * np.sin(t * 2 * math.pi * 8)) * lowpass(noise(d), 700)
    save("loop_generator", mix(0.6 * hum, piston), 0.5, loop=True)
    out = 0.25 * (sine(330, d) + 0.5 * sine(495, d)) * (0.7 + 0.3 * np.sin(t * 2 * math.pi * 0.5))
    for k in range(10):
        out += at(sine(rng.choice([1200, 1500, 1800, 2400]), 0.06) * env_exp(0.06, 30) * 0.4, rng.uniform(0, d - 0.1), d)
    save("loop_lab", out, 0.35, loop=True)
    eng = lowpass(noise(d), 160) + 0.4 * sine(55, d) + 0.2 * sine(110, d)
    save("loop_engine", eng, 0.6, loop=True)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    ui()
    build()
    mining()
    steps()
    story()
    loops()
    print(sorted(os.listdir(OUT)))
