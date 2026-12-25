#!/usr/bin/env python3
"""Schneidet die Renderings aus render_icons.gd zu und legt sie als 128x128-Symbole in assets/icons/ ab."""
import glob, os, sys
import numpy as np
from PIL import Image
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "icons", *[a for a in sys.argv[2:] if not a.startswith("--")])
S, PAD = 128, 4
for f in sorted(glob.glob(sys.argv[1] + "/*.png")):
    im = Image.open(f).convert("RGBA")
    box = im.getchannel("A").point(lambda v: 255 if v > 12 else 0).getbbox()
    im = im.crop(box)
    a = np.asarray(im).astype(np.float32) / 255
    # Randpixel liegen vor Schwarz: Farbe bleibt vormultipliziert und wird erst nach dem Verkleinern zurückgerechnet
    pre = np.dstack([a[..., :3] * (1 if "--premul" in sys.argv else a[..., 3:]), a[..., 3:]])
    k = (S - 2 * PAD) / max(im.size)
    w, h = max(1, round(im.width * k)), max(1, round(im.height * k))
    ch = [np.asarray(Image.fromarray(pre[..., i]).resize((w, h), Image.LANCZOS)) for i in range(4)]
    al = np.clip(ch[3], 0, 1)
    rgb = np.dstack(ch[:3]) / np.maximum(al, 1e-3)[..., None]
    # sehr dunkle Gegenstände aufhellen, damit sie auf dem dunklen Inventarfeld erkennbar bleiben
    lum = float((rgb.mean(2) * al).sum() / al.sum())
    if lum < 0.33 and os.path.basename(f)[:-4] not in ("coal", "crude_oil", "heat_shield"):
        rgb = np.clip(rgb, 0, 1) ** (0.62 if lum < 0.25 else 0.78)
    o = np.zeros((S, S, 4), np.float32)
    y, x = (S - h) // 2, (S - w) // 2
    o[y:y + h, x:x + w] = np.dstack([np.clip(rgb, 0, 1), al])
    Image.fromarray((o * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, os.path.basename(f)))
