"""Soundeffekte Phase 3: Schüsse, Laser, Explosion, Donner, Meteor, Kreaturen, Treffer."""
import math
import os

import numpy as np

from gen_sounds import SR, OUT, t_, noise, band, lowpass, env_exp, sine, metal, mix, at, save


def gen():
    # Schuss: kurzer Knall + Metall-Klick
    d = 0.25
    crack = band(noise(d), 300, 5000) * env_exp(d, 40, 0.001)
    boom = sine(lambda t: 140 - t * 300, d) * env_exp(d, 25)
    save("shot", mix(crack, 0.8 * boom, 0.2 * metal(d, [2100, 3300], 40)), 0.5)
    # Laser
    d = 0.3
    save("laser", mix(sine(lambda t: 1800 - t * 4000, d) * env_exp(d, 14, 0.002), 0.3 * sine(lambda t: 3600 - t * 8000, d) * env_exp(d, 20)), 0.35)
    # Explosion
    d = 1.6
    rumble = lowpass(noise(d), 250) * env_exp(d, 2.5, 0.004)
    blast = band(noise(d), 200, 3000) * env_exp(d, 8, 0.001)
    save("blast", mix(1.2 * rumble, 0.7 * blast, 0.6 * sine(lambda t: 70 - t * 30, d) * env_exp(d, 4)), 0.85)
    # Donner
    d = 3.0
    crack = band(noise(d), 1000, 8000) * env_exp(d, 25, 0.001)
    roll = lowpass(noise(d), 120) * (env_exp(d, 1.2, 0.05)) * (0.6 + 0.4 * np.sin(t_(d) * 2 * math.pi * 1.3))
    save("thunder", mix(0.6 * crack, 1.4 * roll), 0.9)
    # Meteor (Pfeifen)
    d = 1.1
    whistle = band(noise(d), 600, 2500) * np.minimum(1, t_(d) * 2.0)
    save("meteor", mix(whistle, 0.4 * sine(lambda t: 900 - t * 500, d) * np.minimum(1, t_(d) * 2)), 0.45)
    # Kreatur stirbt
    d = 0.45
    sq = sine(lambda t: 700 - t * 900, d) * env_exp(d, 7)
    save("creature_die", mix(0.7 * sq, 0.5 * band(noise(d), 800, 3000) * env_exp(d, 12)), 0.45)
    # Kreatur-Zischen
    d = 0.5
    save("creature_hiss", band(noise(d), 2500, 7000) * env_exp(d, 6, 0.05), 0.35)
    # Spieler getroffen
    d = 0.25
    save("hurt", mix(sine(lambda t: 220 - t * 300, d) * env_exp(d, 14), 0.5 * lowpass(noise(d), 600) * env_exp(d, 20)), 0.55)
    # Regen (Schleife)
    d = 4.0
    rain = band(noise(d), 1500, 9000) * 0.5 + lowpass(noise(d), 400) * 0.3
    save("amb_rain", rain, 0.45, loop=True)
    # Sandsturm (Schleife)
    wind = band(noise(d), 200, 1400) * (0.7 + 0.3 * np.sin(t_(d) * 2 * math.pi * 0.5))
    save("amb_storm", wind, 0.5, loop=True)


if __name__ == "__main__":
    gen()
    print("ok")
