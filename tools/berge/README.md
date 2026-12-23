# Berge der Absturzstelle (Hauptmenü und Intro)

`gcc -O3 -march=native -ffast-math berge.c -lm -o berge && ./berge` rechnet Gratrauschen, Regen-Erosion und Hangrutschung,
`python3 bake.py` macht daraus Normalen, Masken und Netz,
`godot --headless --path . -s tools/bake_berge.gd -- <ordner>` legt `assets/terrain/berge*.res` ab.
