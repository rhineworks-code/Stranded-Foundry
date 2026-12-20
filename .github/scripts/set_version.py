"""Trägt die Build-Version in project.godot ein (application/config/version).

Aufruf: python3 .github/scripts/set_version.py "build-20261220-abc1234 · 20.12.2026 22:40"
Das Spiel zeigt sie im Hauptmenü unten links, der Server in der Statusseite und in der Serverliste.
"""
import re
import sys

version = sys.argv[1].replace('"', "'")
path = "project.godot"
text = open(path, encoding="utf-8").read()
text = re.sub(r'^config/version=.*\n', "", text, flags=re.M)
text = re.sub(r"\[application\]\n+", lambda m: '[application]\n\nconfig/version="%s"\n' % version, text, count=1)
open(path, "w", encoding="utf-8").write(text)
print("Version:", version)
