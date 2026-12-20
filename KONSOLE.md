# Stranded Foundry – Spielkonsole

Öffnen und schließen mit **`^`** (die Taste links neben der `1`). **Esc** schließt sie ebenfalls.

- **Tab** ergänzt Befehle, Gegenstands-IDs, Forschungen und Einstellungsnamen
- **↑ / ↓** blättert durch die zuletzt eingegebenen Befehle
- Gegenstände findest du über die ID (`iron_plate`), den deutschen Namen (`Eisenplatte`) oder ein eindeutiges Teilwort (`eisenpl`). Groß- und Kleinschreibung ist egal.
- Im **Mehrspieler** dürfen nur der Host bzw. der Server Cheat-Befehle nutzen. Mitspieler können `help`, `pos`, `settings`, `set`, `seed`, `version`, `cls` und `quit` verwenden.

## Gegenstände

| Befehl | Wirkung |
|---|---|
| `give <gegenstand> [anzahl]` | Gegenstand ins Inventar legen. Ohne Anzahl gibt es 1 Stück. |
| `give all [anzahl]` | Von **jedem** Gegenstand etwas, Standard 50 Stück |
| `take <gegenstand> [anzahl]` | Gegenstand aus dem Inventar entfernen |
| `clearinv` | Inventar komplett leeren |
| `items [filter]` | Alle Gegenstände mit ID, Namen und Bestand auflisten |

Beispiele:
```
give eisenplatte 200
give iron_gear 50
give rumpfplatte 50
give all 100
items kabel
```

## Forschung & Freischaltungen

| Befehl | Wirkung |
|---|---|
| `research <tech>` | Eine Forschung sofort abschließen (ID oder Name, z. B. `research automation`) |
| `research all` | Alle Forschungen abschließen |
| `techs` | Alle Forschungen mit Status (erforscht / verfügbar / gesperrt) |
| `unlock <rezept>` | Ein einzelnes Rezept oder Gebäude freischalten |
| `unlock all` | Alle Rezepte und Gebäude freischalten |

## AURORA

| Befehl | Wirkung |
|---|---|
| `aurora` | Reparaturstand mit allen Teilen anzeigen |
| `aurora fill` | Alle Teile liefern, danach kann die AURORA starten |

## Welt

| Befehl | Wirkung |
|---|---|
| `time` | Uhrzeit und Tag anzeigen |
| `time <hh:mm>` | Uhrzeit setzen, z. B. `time 6:30` |
| `time tag` / `nacht` / `morgen` / `abend` | Kurzformen für 12:00 / 0:00 / 7:00 / 19:00 |
| `weather <clear\|sandstorm\|storm\|meteors> [sek]` | Wetter für die angegebene Zeit setzen (Standard 120 s) |
| `evolution [0–1]` | Stärke der Kreaturen anzeigen oder setzen |
| `killall` | Alle Kreaturen entfernen |
| `reveal [radius]` | Karte rund um dich aufdecken (Radius in Chunks, Standard 12) |
| `timescale [faktor]` | Spielgeschwindigkeit, 0.1 bis 10 (1 = normal). Wird beim Verlassen des Spiels zurückgesetzt. |
| `seed` | Welt-Seed anzeigen |

## Spieler

| Befehl | Wirkung |
|---|---|
| `god` | Unverwundbar an/aus |
| `heal` | Gesundheit und Schild auffüllen |
| `speed [faktor]` | Laufgeschwindigkeit, 0.1 bis 10 (1 = normal) |
| `tp <x> <y>` | Zu einer Kachel teleportieren |
| `tp ship` | Zurück zur AURORA |
| `pos` | Eigene Position in Kacheln anzeigen |

`god` und `speed` gelten bis zum Verlassen des Spiels und werden nicht gespeichert.

## Musik

| Befehl | Wirkung |
|---|---|
| `music` | Aktuellen Titel mit Laufzeit anzeigen |
| `music next` | Nächster Titel |
| `music list` | Alle 10 Titel auflisten (▶ = läuft gerade) |
| `music play <nr>` | Bestimmten Titel spielen, z. B. `music play 3` |
| `music stop` | Musik anhalten (`music next` startet wieder) |

Die Lautstärke stellst du mit `set music 0–100` ein, oder in den Einstellungen unter „Musik“.

## Einstellungen

`settings` zeigt alle Einstellungen mit ihrem aktuellen Wert. `set <einstellung> <wert>` ändert sie sofort und speichert sie dauerhaft.

| Einstellung | Werte | Bedeutung |
|---|---|---|
| `fullscreen` | `an` / `aus` | Vollbild |
| `vsync` | `an` / `aus` | VSync |
| `fps` | `an` / `aus` | FPS-Anzeige |
| `ui` | `klein`, `mittel`, `gross`, `sehrgross` oder eine Zahl 0.5–2 | Größe der Oberfläche |
| `zoomspeed` | 0.5–2 | Zoom-Geschwindigkeit |
| `daynight` | `an` / `aus` | Tag-/Nacht-Wechsel |
| `intro` | `an` / `aus` | Intro bei neuem Spiel |
| `edgescroll` | `an` / `aus` | Kamera am Bildschirmrand verschieben |
| `volume` | 0–100 | Gesamtlautstärke in % |
| `sfx` | 0–100 | Effekte & Maschinen in % |
| `ambient` | 0–100 | Umgebung (Wind, Vögel) in % |
| `music` | 0–100 | Hintergrundmusik in % (0 = aus) |

Statt `an`/`aus` gehen auch `on`/`off`, `ja`/`nein` und `1`/`0`.

Beispiele:
```
set ui gross
set fps an
set volume 40
set fullscreen aus
```

## Sonstiges

| Befehl | Wirkung |
|---|---|
| `help [befehl]` | Alle Befehle oder nur die zu einem Befehl anzeigen |
| `save` | Spiel speichern (wie F5) |
| `version` | Spielversion anzeigen |
| `cls` / `clear` | Konsole leeren |
| `quit` | Spiel beenden |
