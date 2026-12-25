import sys, importlib, os
sys.path.insert(0, os.path.dirname(__file__))
ziel = sys.argv[1]
for n in sys.argv[2:]:
    importlib.import_module(n).bau().speichern(ziel)
