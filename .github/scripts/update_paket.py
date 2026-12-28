"""Baut aus der fertigen exe das Paket für kleine Updates (siehe scripts/updater.gd).

Aufruf: python3 .github/scripts/update_paket.py <exe> <Zielordner> <Build-Name>

Die exe besteht aus der Engine und dem angehängten Spielpaket (PCK). Sie wird in Teile zerlegt: die Engine in Blöcke,
das Spielpaket Datei für Datei. Daraus entstehen
  <Build>.daten   alle Teile einzeln gepackt hintereinander; das Spiel holt sich nur die Abschnitte, die ihm fehlen
  <Build>.liste   zlib-gepacktes JSON: {"v", "exe_size", "exe_sha256", "teile": [[md5, Länge, Ort in .daten, gepackte Länge], …]}
                  in der Reihenfolge der exe; md5 "" bedeutet Nullbytes, gepackte Länge = Länge bedeutet ungepackt.
Vorne in .daten liegt, was sich fast immer ändert (Skripte, Szenen, Verzeichnis), damit wenige Abschnitte genügen.
"""
import hashlib
import json
import os
import struct
import sys
import zlib
from concurrent.futures import ThreadPoolExecutor

BLOCK = 1 << 20          # Blockgröße für die Engine, muss zu updater.gd passen


def paket(f, laenge):
    """Beginn des Spielpakets und seine Dateien: [(Ort in der exe, Länge, md5), …]"""
    f.seek(laenge - 12)
    groesse, marke = struct.unpack("<QI", f.read(12))
    assert marke == 0x43504447, "kein angehängtes Spielpaket"
    start = laenge - 12 - groesse
    f.seek(start)
    marke, version, _, _, _, flags = struct.unpack("<6I", f.read(24))
    basis, verzeichnis = struct.unpack("<QQ", f.read(16))
    assert marke == 0x43504447 and version >= 3 and flags & 1 == 0, "unbekanntes Paketformat %d" % version
    f.seek(start + verzeichnis)
    dateien = []
    for _ in range(struct.unpack("<I", f.read(4))[0]):
        n = struct.unpack("<I", f.read(4))[0]
        name = f.read(n).rstrip(b"\0").decode()
        ort, lang = struct.unpack("<QQ", f.read(16))
        md5 = f.read(16).hex()
        f.read(4)
        dateien.append((start + basis + ort, lang, md5, name))
    return start, dateien


def main(exe, ziel, build):
    laenge = os.path.getsize(exe)
    with open(exe, "rb") as f:
        start, dateien = paket(f, laenge)
        f.seek(0)
        ganz = f.read()
    # exe lückenlos in Teile schneiden: (Ort, Länge, md5, Rang)
    schnitte = [(o, min(BLOCK, start - o), None, 2) for o in range(0, start, BLOCK)]
    pos = start
    for ort, lang, md5, name in sorted(dateien):
        if lang == 0:
            continue
        if ort > pos:
            schnitte.append((pos, ort - pos, None, 0))
        klein = not name.startswith((".godot/imported/", "assets/"))
        schnitte.append((ort, lang, md5, 0 if klein else 1))
        pos = ort + lang
    if pos < laenge:
        schnitte.append((pos, laenge - pos, None, 0))
    assert sum(s[1] for s in schnitte) == laenge

    def teil(s):
        ort, lang, md5, rang = s
        roh = ganz[ort:ort + lang]
        if md5 is None and not any(roh):
            return "", lang, b"", rang
        echt = hashlib.md5(roh).hexdigest()
        assert md5 is None or md5 == echt, "Prüfsumme im Spielpaket stimmt nicht"
        z = zlib.compress(roh, 9)
        return echt, lang, z if len(z) < lang * 0.97 else roh, rang

    with ThreadPoolExecutor(os.cpu_count()) as ex:
        teile = list(ex.map(teil, schnitte))
    orte = {}
    with open(os.path.join(ziel, build + ".daten"), "wb") as aus:
        for rang in range(3):
            for md5, lang, daten, r in teile:
                if r == rang and md5 and md5 not in orte:
                    orte[md5] = (aus.tell(), len(daten))
                    aus.write(daten)
        gesamt = aus.tell()
    liste = {
        "v": 1,
        "exe_size": laenge,
        "exe_sha256": hashlib.sha256(ganz).hexdigest(),
        "teile": [[m, n, *(orte[m] if m else (0, 0))] for m, n, _, _ in teile],
    }
    with open(os.path.join(ziel, build + ".liste"), "wb") as aus:
        aus.write(zlib.compress(json.dumps(liste, separators=(",", ":")).encode(), 9))
    print("Update-Paket: %d Teile, %.1f MB Daten, Liste %.0f KB" % (
        len(teile), gesamt / 1e6, os.path.getsize(os.path.join(ziel, build + ".liste")) / 1e3))


if __name__ == "__main__":
    main(*sys.argv[1:4])
