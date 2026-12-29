# Bewohner in Alltagskleidung

`leute.py` baut die zehn Menschen aus `assets/leute`, die in „Neue Heimat“ ohne Raumanzug herumlaufen (`scripts/view3d/mensch3d.gd`).

- Körper, Gesichter, Haut, Haare, Kleidung und Schuhe stammen aus **MakeHuman** (www.makehumancommunity.org). Die mit MakeHuman ausgelieferten Assets stehen
  laut der Lizenz des Projekts unter **CC0**. Aufdrucke und Schriftzüge auf der Kleidung entfernt das Skript.
- Das Skelett ist das der Spielfigur (`tools/pilot`), deshalb passen alle Bewegungen aus `assets/pilot/pilot.glb`.
- Je Person entstehen ein GLB und ein Texturblatt: links die Haut, rechts oben die Kleidung (Alpha = Oberteil, das im Spiel umgefärbt wird), darunter Haare, Schuhe, Augen, Brauen und Wimpern.

Aufruf: `python3 leute.py [name …]` (braucht `bpy`, `numpy`, `opencv-python`; Pfade stehen oben im Skript).
