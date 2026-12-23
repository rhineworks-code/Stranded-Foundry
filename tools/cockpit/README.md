# Cockpit der AURORA (Intro)

1. `python3 bau.py` – Form, Bedientafeln und Bedienteile (`pit.npz`, `tafeln.png`, `lage.json`)
2. `python3 schirme.py` – fünf Bildschirme und die Risse im Glas
3. `python3 backen.py himmel 64`, `schirm 64`, `rot 48`, `sonne 64`, `ao 32` – Licht je Ecke mit Blender (Cycles) rechnen
4. `python3 ausgabe.py` – Rohdaten nach `roh/`, danach `godot --headless --path . -s tools/bake_cockpit.gd -- <ordner>/roh`

`python3 vorschau.py "x,y,z,zx,zy,zz,winkel;…" 16` rendert Kontrollbilder. Die Pfade zeigen auf `/home/claude/pit` und `/home/claude/fg-repo`.
