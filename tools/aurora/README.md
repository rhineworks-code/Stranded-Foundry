# AURORA – Schiff, Wrack und Trümmer

Vorlage ist die weiße AURORA mit Panoramavisier, Goldlinie und goldenem Schriftzug (Stand afa9a3f), neu gerechnet in hoher Auflösung.
Form und Oberfläche werden berechnet (Python, numba, Blender als Python-Modul `bpy`).

1. `python3 felder.py` – echte Abstandsfelder für Flügel und Leitwerk (`felder.npz`), damit die Übergänge zum Rumpf glatt sind
2. `python3 mesh_hull.py .0052 130000 hull.npz` und `python3 mesh_wreck.py .0085 66000,60000,12000,6000 wreck.npz` – Netze aus dem Abstandsfeld `sdf.py`
3. `python3 uv.py …` – Abwicklung (`uv.py wreck.npz wreck_uv.npz skin` nur Außenhaut)
4. `python3 schrift.py` – Schriftzug mit Welle und rundes Emblem
5. `python3 paint.py hull_uv.npz schiff 0 4096`, `python3 paint.py wreck_uv.npz wrack 1 4096` – Kacheln, Fugen, Gold, Beschriftung, Ruß
6. `python3 technik.py` – Triebwerke, Visierrahmen, Kabine, Fahrwerk, Kabel, Tanks
7. `python3 assemble.py` und danach getrennt `python3 assemble.py w` – GLB-Dateien und Karten nach `neu/`, von dort nach `assets/aurora/`
8. `python3 luke.py` – Rahmen des Notausstiegs und die abgesprengte Luke (`aurora_luke.glb`)
9. `python3 hoehe.py` – Höhenkarte des Wracks für Kollision und Laufwege (`wrack_hoehe.bin`)

Die Pfade zeigen auf `/home/claude/ship2` und `/home/claude/fg-repo`.
