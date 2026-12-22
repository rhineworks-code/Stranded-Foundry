#!/usr/bin/env python3
"""Schaltet in allen 3D-Textur-Importen Mipmaps ein (sonst flimmern Flächen in der Ferne)."""
import glob, os, sys
root = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..")
for f in glob.glob(os.path.join(root, "assets/tex3d/*.import")):
    t = open(f).read()
    n = t.replace("mipmaps/generate=false", "mipmaps/generate=true")
    if n != t:
        open(f, "w").write(n); print(os.path.basename(f))
