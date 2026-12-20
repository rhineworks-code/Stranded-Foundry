"""Erzeugt alle Grafiken des Spiels nach ../assets.

Voraussetzungen:  pip install cairocffi numpy pillow
Aufruf:           python generate_assets.py
"""
import gen_buildings
import gen_icons
import gen_story
import gen_research
import gen_3d
import gen_terrain
import gen_ground

if __name__ == "__main__":
    print("Gelände ...")
    gen_terrain.generate()
    print("Boden-Details ...")
    gen_ground.generate()
    print("Gebäude ...")
    gen_buildings.generate()
    print("Icons ...")
    gen_icons.generate()
    print("Story ...")
    gen_story.generate()
    print("Forschung ...")
    gen_research.generate()
    print("3D-Texturen ...")
    gen_3d.generate()
    print("Fertig.")
