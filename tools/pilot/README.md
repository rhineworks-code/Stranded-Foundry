# Raumfahrer „Pilot“

Quellen des Spielfiguren-Modells (`assets/pilot`). Reihenfolge:

1. `body.py` – Körper und Hände aus der MakeHuman-Grundform (CC0), Skelett mit 57 Knochen → `body.blend`, `rig.json`
2. `suitB.py` (`cloth.py`) – Stoffsimulation des Anzugs → `suitB.blend`
3. `buildB.py` (`parts.py`, `rig.py`, `glove.py`) – Helm, Schalen, Rucksack, Gurte, Stiefel, Handschuhe → `B.blend`
4. `game.py` – vereinfachte Netze und Texturblatt → `G1.blend`; `RES=4096 SP=4 bake.py` backt Farbe, Normalen, Rauheit, Metall, Schatten; `texturen.py` schreibt die Karten
5. `anim.py` (`mocap.py`, `clips.py`) – Bewegungen: Aufnahmen der CMU Motion Capture Database (BVH), Griffe an Spitzhacke und Waffen per IK → `anim.npz`
6. `export.py` – `pilot.glb` (Figur) und `pilot_arme.glb` (Ego-Ansicht)

Braucht Python mit `bpy` (Blender als Modul), `numpy`, `scipy`, `opencv-python`. Pfade am Anfang der Skripte anpassen.
Gemischt werden die Bewegungen im Spiel in `scripts/view3d/pilot.gd`.
