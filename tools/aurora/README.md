# AURORA – Schiff, Wrack und Trümmer

Form und Oberfläche des Schiffs werden berechnet (Python, numba, Blender als Python-Modul `bpy`).

1. `python3 mesh_hull.py .006 90000 hull.npz` und `python3 mesh_wreck.py .0085 66000,60000,12000,6000 wreck.npz` – Netze aus dem Abstandsfeld `sdf.py`
2. `python3 uv.py …` – Abwicklung (`uv.py wreck.npz wreck_uv.npz skin` nur Außenhaut)
3. `python3 paint.py hull_uv.npz schiff 0 4096`, `python3 paint.py wreck_uv.npz wrack 1 4096` – Kacheln, Fugen, Beschriftung, Ruß
4. `python3 technik.py` – Triebwerke, Fahrwerk, Kabel, Tanks
5. `python3 assemble.py` und danach getrennt `python3 assemble.py w` – GLB-Dateien in `assets/aurora/`
   (nur neue Bilder: `python3 tex4k.py`)

Die Pfade zeigen auf `/home/claude/ship` und `/home/claude/fg-repo`.
