"""Geräusche für „Neue Heimat“ aus vorhandenen Aufnahmen: Triebwerks-Dauerschleife aus dem gleichmäßigen Mittelteil von launch.wav."""
import os, wave
import numpy as np

SFX = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "sfx")


def lesen(n):
    w = wave.open(os.path.join(SFX, n + ".wav"))
    a = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).reshape(-1, w.getnchannels()).mean(1) / 32768.0
    return a, w.getframerate()


def schreiben(n, a, r):
    w = wave.open(os.path.join(SFX, n + ".wav"), "wb")
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(r)
    w.writeframes((np.clip(a, -1, 1) * 32767).astype(np.int16).tobytes()); w.close()


def schleife(a, r, von, bis, blende):
    """[von, bis] nahtlos: das Stück vor dem Anfang blendet in das Ende über"""
    s = a[int(von * r):int(bis * r)].copy()
    k = int(blende * r)
    v = a[int(von * r) - k:int(von * r)]
    t = np.linspace(0, np.pi / 2, k)
    s[-k:] = s[-k:] * np.cos(t) + v * np.sin(t)
    return s


a, r = lesen("launch")
s = schleife(a, r, 3.6, 8.4, 1.0)
# Pegel über die Länge ausgleichen
f = int(r * 0.4)
h = np.sqrt(np.convolve(np.concatenate([s[-f:], s, s[:f]]) ** 2, np.ones(f) / f, "same"))[f:-f]
s = s / np.maximum(h, 1e-3) * 0.21
schreiben("loop_schub", s, r)
print("loop_schub", len(s) / r, "s, Spitze", abs(s).max())
