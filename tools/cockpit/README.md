# Cockpit der AURORA (Intro)

1. `python3 bau.py` – lädt `huelle.py` (Rumpf, Panoramavisier und Rahmen passend zur Außenform), dazu Form, Bedientafeln und Bedienteile (`pit.npz`, `tafeln.png`, `lage.json`)
2. `python3 schirme.py` – fünf Bildschirme und die Risse im Glas
3. `python3 backen.py himmel 64`, `schirm 64`, `rot 48`, `sonne 64`, `ao 32` – Licht je Ecke mit Blender (Cycles) rechnen
4. `python3 ausgabe.py` – Rohdaten nach `roh/`, danach `godot --headless --path . -s tools/bake_cockpit.gd -- <ordner>/roh`

Kleine Änderungen an der Form: `pit.npz` als `pit_alt.npz` und `licht_*.npy` als `alt_*.npy` sichern, `bau.py`, `abgleich.py`, dann `backen.py <art> <anzahl> neu` rechnet nur die geänderten Ecken.

`python3 vorschau.py "x,y,z,zx,zy,zz,winkel;…" 16` rendert Kontrollbilder. Die Pfade zeigen auf `/home/claude/pit2` und `/home/claude/fg-repo`.
