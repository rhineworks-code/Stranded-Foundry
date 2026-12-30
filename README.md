<p align="center"><img src="assets/branding/logo.png" alt="Stranded Foundry" width="480"></p>

# Stranded Foundry

Ein Fabrik-Abenteuer auf einem fremden Planeten – ein Fabrikbau-Spiel nach dem Vorbild von Factorio, umgesetzt in **Godot 4.8** (GDScript).
Pflanzen, Felsen, Böden und viele Oberflächen sind echte Fotoscans von [Poly Haven](https://polyhaven.com) (CC0, Liste in `assets/echt/CREDITS.txt`),
Gebäude, Gegenstände und Hallenteile entstehen beim Start als 3D-Modelle aus dem Quellcode.

## Spielen (Windows)
**[⬇ Installer: StrandedFoundry-Setup.exe](https://github.com/rhineworks-code/stranded-foundry/releases/download/latest/StrandedFoundry-Setup.exe)** – installiert ohne Adminrechte
nach `%LOCALAPPDATA%\Programs\Stranded Foundry`, mit Startmenü- und Desktop-Verknüpfung (deinstallierbar über „Apps“).

Ohne Installation: [StrandedFoundry-Windows.zip](https://github.com/rhineworks-code/stranded-foundry/releases/download/latest/StrandedFoundry-Windows.zip)
entpacken und `StrandedFoundry.exe` starten.

**Automatische Updates:** Im Hauptmenü prüft das Spiel, ob es eine neue Version gibt, lädt im Hintergrund nur die geänderten
Teile (meist wenige MB) und spielt sie beim nächsten Start bzw. über „Neu starten und aktualisieren“ ein. Unterbrochene Downloads
gehen beim nächsten Mal weiter. Die Prüfsumme der fertigen Datei wird kontrolliert; stimmt sie nicht, lädt das Spiel das ganze Paket.
Spielstände und Einstellungen bleiben erhalten. Abschaltbar unter Einstellungen → Spiel.

Meldet Windows „Der Computer wurde durch Windows geschützt“ (SmartScreen): **Weitere Informationen → Trotzdem ausführen**.
Die exe ist (noch) nicht mit einem Code-Signing-Zertifikat signiert.
Alle Versionen: [Releases](https://github.com/rhineworks-code/stranded-foundry/releases)

Eigener Server: siehe [SERVER.md](SERVER.md) – Image `ghcr.io/rhineworks-code/stranded-foundry-server:latest`.

*(Früher „FactoryGame“ – alte Spielstände werden beim ersten Start automatisch übernommen.)*

## Spielmodus
**Bruchlandung:** Die AURORA ist abgestürzt. Du baust eine Fabrik, reparierst das Schiff und fliegst nach Hause (und danach weiter mit Sonden und Raumstation).

**Neue Heimat (abgeschaltet, wird überarbeitet):** Neue Welten in diesem Modus gibt es zurzeit nicht; vorhandene Spielstände lassen sich weiter laden. Zum Einschalten `HEIMAT_AN` in `scripts/settings.gd` auf `true` setzen.
Du landest mit der HELIOS auf einem Planeten, der zu 95 % der Erde gleicht. Was fehlt, sind saubere Luft, trinkbares Wasser,
fruchtbarer Boden, ruhiges Wetter und Frieden mit den Tieren. Du baust Industrie, Wohnmodule und ein Versorgungsdepot auf, errichtest einen Landeplatz und rufst die
ersten Schiffe von der Erde. **F10** zeigt, wie bewohnbar der Planet schon ist, wie es den Bewohnern geht und was das nächste Schiff verlangt.
- **Wohnmodul:** vier Betten, braucht Strom.
- **Versorgungsdepot:** nimmt an allen vier Seiten Nahrungsrationen vom Band an, Wasser kommt über ein Rohr. Ein Mensch braucht je Tag eine Ration und 12 Liter.
- **Landeplatz:** anklicken und das Schiff rufen, sobald Betten, Essen und Wasser für alle reichen.
- **Gewächshaus:** Gemüse (für Rationen), Fasern (für Kleidung), Heilkräuter (für Medizin) oder Schnellholz (für Möbel). Braucht nur Wasser und Strom.
- **Bedarf:** Ab 7 Bewohnern gehört Kleidung ins Depot, ab 17 auch Medizin und Möbel. Was fehlt, drückt auf die Stimmung.
- **Wohnhaus** mit zehn Betten, oder **eigene Häuser** aus Hallenteilen: ringsum Wände, eine Tür, ein Dach und Betten darin (je 5 Felder). Tisch, Küchenzeile und
  Pflanzen machen sie gemütlicher. Die Bewohner ziehen von selbst in das schönste freie Bett.
- **Berufe** ([F10] → Berufe): Bauleute setzen Blaupausen und Vorgemerktes um, Technik repariert, hilft nach Blitzschlag und füllt Brennstoff nach, Fahrer bringen Waren mit
  dem Lastkarren ins Depot. Gärtner beschleunigen Gewächshäuser, Forscher die Labore, Ärzte sparen Medizin und versorgen auch dich. Gearbeitet wird tagsüber, bis 55 Felder um die Siedlung.
- **Den Planeten verändern:** Fünf Werte bringen dich von 95 auf 100 %. F10 zeigt zu jedem, wie weit er ist und wie viel am Tag dazukommt.
  - **Boden:** Äcker (Dünger und Wasser, liefern Getreide für Rationen) und Baumschulen, deren Drohne rundherum Bäume pflanzt. Von der Siedlung aus wird das Land grün, auch die Wüste.
    Ab 50 % tragen Gewächshäuser und Äcker mehr. Dünger entsteht aus Blättern oder Grünhäcksel und Stein.
  - **Wasser:** Klärwerke am Ufer (höchstens vier Felder vom Wasser) mit Filterpatronen aus Kohle und Fasern. Die Seen werden klar; ab 50 % sinkt der Bedarf aus dem Depot.
  - **Luft:** Luftwerke brauchen Strom, Wasser und Filterpatronen und saugen Smog an. Viel Smog bremst sie. Ab 50 % gehen alle ohne Helm.
  - **Wetter:** Wettertürme machen Sandstürme, Gewitter und Meteoriten seltener, Regen bleibt.
  - **Zusammenleben:** Futterstellen (Gemüse, Beeren, Getreide) locken Tiere an, und die Nester bleiben ruhiger.
  - Leute in der **Umweltpflege** beschleunigen alles um 6 % je Kopf (bis 90 %).
- **Stadt:** Ab 25 Bewohnern zählen auch Mobilität und Freizeit zur Stimmung.
  - **Straßen** legst du mit gedrückter Maustaste; sie rasten aneinander ein und bilden Kurven und Kreuzungen von selbst. Gebäude bis drei Felder daneben sind angeschlossen.
  - **Autos** auf einem **Parkplatz** nutzen die Bewohner. Mit **B** fährst du selbst: auf Straßen am schnellsten, im Gelände langsam, ganz ohne Brennstoff.
  - **Busse** aus dem **Busdepot** fahren alle **Haltestellen** eines Netzes ab. Wer weit zu laufen hätte, steigt ein.
  - **Stadtpark, Café und Marktplatz:** Nachmittags ist Feierabend, dann treffen sich dort die Leute.
  - Je mobiler die Siedlung, desto weiter kommen Bauleute, Technik und Fahrer (bis 100 Felder), und der Bonus für deine Maschinen steigt bis 25 %.
- **Handel mit der Erde:** Vom **Frachthof** pendelt eine Kapsel zu den Frachtern im Orbit. Unter F10, Reiter „Handel“, liegen immer drei Aufträge. Liefere die Waren per Band,
  Greifarm oder von Hand; ist ein Auftrag vollständig, startet die Kapsel und bringt Credits. Dafür bestellst du Module, Nachschub, Kaffee, Saatgut, ein **Denkmal** oder ein **Riesenrad**.
- **Feste und Störungen:** Stadtfeste (F10, Reiter „Leben“), Hochzeiten und der Tag der Landung mit Feuerwerk. Dazwischen auch mal eine Grippewelle, eine Trockenheit oder jemand, der sich
  verlaufen hat: Das letzte Signal steht auf Kompass und Karte, geh hin und bring die Person nach Hause.
- **Große Schiffe:** Nach den ersten drei Fähren kommen Großraumfähren mit 20 und 30 Menschen. **Wohntürme** haben je 30 Betten.
- **Die Arche:** Bei 100 % und mit der Forschung „Ruf an die Arche“ landet das größte Schiff der Erde. Es bringt 60 Menschen, einen Wald unter Glas und eigene Wohnungen mit und bleibt für immer.
  Danach gibst du dem Planeten einen Namen. Weiterspielen kannst du, so lange du willst, bis 200 Menschen hier leben.
- Zufriedene Bewohner packen mit an: Alle Maschinen laufen je Kopf 0,5 % schneller (bis 15 %).

Ist der Modus eingeschaltet, wählst du ihn im Menü bei „Neues Spiel“, auf dem Server mit `FG_SPIEL=heimat`.

## Einstieg
Ein neues Spiel beginnt mit der Karte **„Erste Schritte“** in der linken Spalte. Sie führt in kleinen Schritten vom ersten Eisenerz bis zur ersten
Montagemaschine, zeigt in der Welt, wo etwas hingehört, und rahmt in Leiste, Handwerk, Forschung und Gebäudefenstern ein, was gerade gebraucht wird.
Fehlt Material, steht dabei, wie viel und woher es kommt. „Überspringen“ schaltet die Führung ab, unter Einstellungen → Spiel kommt sie wieder.

Die Bord-KI AURA spricht zu allen wichtigen Ereignissen: erste Maschinen, Forschung, Reparatur, Start, Sonde, Raumstation, neue Gegner, Stromausfall, und in „Neue Heimat“ zu Landung, Siedlung, Schiffen und jedem Fortschritt des Planeten.

## Bodenschätze & Sonar-Roboter
Erze, Öl, Uran und Alien-Kristall liegen verborgen unter der Erde. Nur rund um die Absturzstelle hat der Bordscanner
der AURORA schon gesucht. An Bord ist ein **Sonar-Roboter**: AURORA anklicken → „Umgebung erkunden“ (oder **J**).
Er fliegt den Umkreis der AURORA ab, sendet Sonar-Pings und deckt dabei Bodenschätze dauerhaft auf – erst danach
kann man sie abbauen oder Bohrer daraufstellen.
Ist der nahe Umkreis fertig (55 Felder, beim Mk2 110), geht es Ring für Ring weiter nach außen, bis 400 Felder; der einfache Roboter fliegt dort langsamer.
Mit dem Häkchen **„Selbst erkunden“** im AURORA-Fenster starten die Roboter von allein und machen auch nach dem Laden weiter. „Alle zurückrufen“ schaltet es aus.
Weitere Roboter: Forschung **Geologie** → „Sonar-Roboter“ bauen und im AURORA-Fenster einsetzen.
**Tiefensonar** → „Sonar-Roboter Mk2“: doppelt so schnell, größerer Suchradius, doppelte Reichweite.
Spielstände von vor dem Sonar behalten ihre sichtbaren Bodenschätze.

## Landschaften, Ebenen und Wetter
Neue Welten bestehen aus fünf Landschaften mit eigenen Pflanzen und Rohstoffen:

| Landschaft | Besonderer Rohstoff | Wofür |
|---|---|---|
| Grasland (Start) | Eisen, Kupfer, Kohle, Stein | Grundausstattung |
| Wüste | Titanerz | Titanplatten (Ofen), Titanpanzerung: 40 % weniger Schaden |
| Eisregion | Kryo-Eis | Geschwindigkeitsmodule Stufe 2 und 3 |
| Vulkangebiet | Schwefel | Batterien ohne Umweg über Öl. Lava ist nicht begehbar |
| Pilzwald | Leuchtsporen | Brennstoff, fast doppelt so gut wie Kohle |

Das Land steigt in weiten, sanften Hängen von den Seen in den Senken bis ins Vorgebirge der Berge an, dazwischen stehen einzelne Klippen.
Klippen halten Rover und Gebäude auf, Figuren klettern langsam hinauf. Am Hang bekommen Gebäude von selbst einen Betonsockel,
Förderbänder, Bandteiler und Rohre folgen der Neigung.
Durch Seen kann man schwimmen (langsamer als laufen, nicht mit dem Rover), zugefrorene Seen der Eisregion tragen Figur und Rover.
Wetter: Regen mit Pfützen und nassem Metall, Bodennebel am Morgen, Polarlichter in der Nacht, Sandsturm mit ziehenden Staubschwaden, Gewitter, Meteoriten.
Meteoriten hinterlassen kleine Erzfelder. Sie zerfallen nach fünf Minuten (Alien-Kristall nach zehn), wenn sie niemand abbaut; ein Bohrer auf dem Feld hält sie. In der Nähe von Hallen gehen keine nieder, und jedes Dach (auch eine Rampe) schützt die Maschinen darunter vor Meteoriten und Blitzen.
Wegräumen geht sofort: auf das Feld zeigen und Entf drücken, oder mit „Fläche abreißen“ mehrere auf einmal. Auf Beton und in Hallen entstehen keine.

Diese Dinge gibt es nur in **neu gestarteten Welten**; ältere Spielstände behalten ihre Landschaft und ihre Gebäudegrößen.

## Tiere und Partner
In allen Landschaften leben friedliche Tiere. Welche Art auftaucht, hängt von der Region ab:

| Region | Friedliche Tiere | Partnerart | Lieblingsfutter | Fähigkeit |
|---|---|---|---|---|
| Grasland | Hüpflinge, Stelzer, Segler, Glimmkäfer | **Rako** | Purpurbeeren | springt Aliens an und hält sie fest, gräbt Rohstoffe aus |
| Wüste | Rollkäfer, Hüpflinge, Segler | **Dornrücken** | Dornfrucht | zieht Angriffe auf sich, wer neben ihm steht, nimmt weniger Schaden |
| Eisregion | Hüpflinge, Stelzer | **Frostschwinge** | Frostbeeren | warnt vor Aliens, verlangsamt sie aus der Luft |
| Vulkangebiet | Rollkäfer, Segler, Glimmkäfer | **Glutmolch** | Kohle | spuckt Glutbälle, die nachbrennen, leuchtet im Dunkeln, läuft über Lava |
| Pilzwald | Hüpflinge, Segler, Glimmkäfer | **Sporenling** | Leuchtsporen | heilt dich und betäubt Angreifer |

- **Anfreunden:** Mit gehaltener **Strg**-Taste langsam herangehen (Rennen verscheucht die Tiere) und mit **H** dreimal das Lieblingsfutter geben.
  Beeren und Früchte fallen beim Fällen der Pflanzen in der jeweiligen Region ab. Ohne Futter streichelt H das Tier.
- **Ein Partner je Spieler:** Er bekommt einen Namen, folgt dir, kämpft mit und bleibt im Spielstand. Wer eine andere Art möchte, lässt den alten Partner frei.
- **Leuchten:** Jede Art trägt ein eigenes Leuchtmuster auf dem Rücken. Es pulsiert, wird bei Freude und im Kampf heller, im Schlaf schwächer, und nachts fällt der Schein auf den Boden.
- **Verhalten:** Die Tiere sehen sich um, schnuppern, schütteln und strecken sich, setzen sich hin, gähnen und lauschen. Jede Art hat eigene Laute für Ruhe, Freude, Warnung und Schmerz.
- **Befehle:** H ohne Tier in der Nähe (oder ein Klick auf den Partner) öffnet das Fenster: Folgen, Warten, Ort bewachen, füttern, umbenennen, freilassen.
- Partner sterben nicht. Bei 0 Lebenspunkten ruhen sie sich aus, Futter hilft ihnen schneller auf die Beine. Die Bindung (5 Herzen) macht sie stärker.

## Endlose Welt
Neue Welten haben keinen Rand. Wie in Factorio besteht die Welt aus Blöcken (hier 16×16 Felder), die erst beim Erkunden aus dem
Startwert berechnet werden: Gelände, Seen, Berge mit Höhlen, Landschaften, Rohstoffe, Wrackteile und Nester. Gerechnet wird im
Hintergrund auf den übrigen Prozessorkernen. Im Speicher und im Spielstand liegt nur, was schon erkundet bzw. verändert wurde.
- Je weiter weg von der Absturzstelle, desto größer und ergiebiger die Vorkommen, desto zäher die Nester und größer die Angriffe.
- Technische Grenze ist die Rechengenauigkeit: gut 130 km in jede Richtung (rund 260 × 260 km). Dort liegt Wasser.
- Das Kompassband oben zeigt die Blickrichtung in Grad, dazu AURORA, Marker und Mitspieler mit Entfernung (abschaltbar unter Einstellungen → Anzeige).
- Die Minikarte zeigt ab einer gewissen Größe den Umkreis der Figur, die große Karte (M) wächst mit der erkundeten Fläche.
- **Ältere Spielstände** werden beim Laden von selbst endlos, solange dort noch nichts in der Nähe der Küste erkundet ist
  (bei der großen Karte: weniger als etwa 1,8 km vom Wrack). Sonst behalten sie ihre Insel.
- Wer lieber eine Insel mit Küste möchte, wählt sie beim neuen Spiel unter „Kartengröße“.

## Grafik & Leistung
Einstellungen → **Grafik**: Voreinstellungen Niedrig / Mittel / Hoch / Ultra (beim ersten Start automatisch nach Grafikkarte gewählt),
Render-Auflösung (50–100 %, mit FSR-Hochskalierung), Schatten, Kantenglättung, Gras & Pflanzen, Sichtweite, SSAO, Glow, Wolken
und der Renderer: **Vulkan** (beste Qualität) oder **OpenGL** (für ältere PCs/Onboard-Grafik, wirkt nach Neustart über `override.cfg` neben der .exe).
Einstellungen → **Anzeige**: Fenster / Vollbild (randlos) / Vollbild (exklusiv), Fenstergröße, VSync, FPS-Grenze, Oberflächengröße.

## Ladebildschirm
Vom Hauptmenü ins Spiel, beim Laden eines Spielstands und beim Beitritt zu einem Server zeigt ein Ladebildschirm Motive aus den Regionen, Tipps und den
Fortschritt. Die Welt entsteht dabei in kleinen Schritten, und die Grafikkarte bereitet ihre Shader schon hinter dem Bild vor (`scripts/lade.gd`).

## Speichern und Laden
Beliebig viele Spielstände: Pausemenü (Esc) → **Speichern …** / **Laden …** oder im Hauptmenü **Spiel laden**. Jeder Stand hat Name,
Vorschaubild, Datum und Spielzeit und lässt sich umbenennen oder löschen. **F5** speichert in den aktuellen Stand, **F9** lädt ihn wieder.
Zusätzlich speichert das Spiel alle 5 Minuten automatisch auf drei wechselnde Plätze (Einstellungen → Spiel).

## Klang
Alle Geräusche sind echte Aufnahmen, Quellen in [assets/sfx/CREDITS.txt](assets/sfx/CREDITS.txt).

## Musik
Im Hauptmenü (und schon auf den Startseiten davor) läuft immer dieselbe, fest eingebaute Titelmelodie (`tools/pack_menu_music.gd`).

Im Spiel laufen 10 ruhige „Deep Space Ambient“-Titel (gut eine Stunde) in zufälliger Reihenfolge. Unter **Einstellungen → Ton** steht die Titelliste:
Klick auf einen Titel spielt ihn an, das Häkchen nimmt ihn in die Dauerschleife auf, **Alle abspielen** schaltet alle auf einmal um.
Lautstärke: Einstellungen → „Musik“ oder in der Konsole `set music 40`; `music next` springt weiter.
Alle Titel sind CC0 oder CC-BY – Künstler und Quellen in [assets/music/CREDITS.txt](assets/music/CREDITS.txt).

## Automatische Builds
Bei jedem Push auf `main` baut GitHub Actions (`.github/workflows/build.yml`) mit Godot 4.8:
- die Windows-Version → Release **latest** (`StrandedFoundry-Windows.zip`, fester Download-Link oben)
- das Server-Image → `ghcr.io/rhineworks-code/stranded-foundry-server:latest`

Feste Versionen: Tag setzen (`git tag v0.5 && git push --tags`) → eigenes Release `v0.5` und Image `:v0.5`.
Die Versionsnummer steht im Hauptmenü unten links.

## Im Editor starten
1. Godot 4.8 öffnen → „Importieren“ → `project.godot` in diesem Ordner wählen.
2. F5 (Projekt starten).

## 3D-Darstellung
Die Spielwelt wird komplett in 3D gezeigt (`scripts/view3d/`): Gelände-Shader, prozedurale Bäume/Felsen/Erzbrocken
(MultiMesh), 3D-Modelle aller Gebäude, Spielfigur und Raumschiff, Sonnenlicht mit Schatten, Tag/Nacht mit
Lichtquellen, Rauch- und Feuerpartikel. Kamera: mittlere Maustaste ziehen = neigen/drehen, Mausrad = Zoom,
Umschalt+V = Draufsicht/Schräg, Pos1 = nach Norden ausrichten. Die Spiellogik (world.gd, buildings/) arbeitet weiter in 2D-Pixeln.

**Maßstab:** 1 Feld ≈ 2 m. Die Spielfigur ist ≈ 1,85 m groß, Laubbäume 7–10 m, Fichten ≈ 11 m, Maschinen 3–5 m.

**Ego-Ansicht (First Person): Taste V.** Maus schaut, WASD läuft, Fadenkreuz in der Bildmitte:
Linksklick baut bzw. öffnet Gebäude, Rechtsklick (halten) baut ab, Mausrad wählt Gebäude aus der Schnellleiste,
R dreht. Sobald ein Fenster offen ist, erscheint der Mauszeiger wieder. Empfindlichkeit und Y-Invertierung unter
Einstellungen → Spiel.

## Story
Dein Frachter wird von einem Asteroidenhagel getroffen und muss auf einem fremden Planeten notlanden.
Repariere das Raumschiff: 50 Rumpfplatten, 25 Hitzeschild-Kacheln, 20 Treibstoffzellen,
10 Energiezellen, 4 Triebwerke und 1 Navigationscomputer. Danach kannst du starten.

Produktionskette (⚙ = nur Montagemaschine):
- Rohr ← Eisenplatte · Batterie ← Eisen + Kupfer + 2 Kohle
- ⚙ Motoreinheit ← Stahl + Zahnrad + 2 Rohre
- ⚙ Erweiterter Schaltkreis ← 2 Schaltkreise + 4 Kabel + Stahl
- ⚙ Prozessoreinheit ← 2 erw. Schaltkreise + 10 Schaltkreise + Batterie
- Rumpfplatte ← 2 Stahl + 2 Kupfer · Hitzeschild ← 5 Ziegel + Stahl
- ⚙ Treibstoffzelle ← 10 Kohle + Batterie
- ⚙ Triebwerk ← 5 Motoreinheiten + 3 Hitzeschilde + 10 Stahl + 2 erw. Schaltkreise
- ⚙ Energiezelle ← 5 Batterien + 2 erw. Schaltkreise + 10 Kabel
- ⚙ Navigationscomputer ← 10 Prozessoren + 10 erw. Schaltkreise + 5 Rumpfplatten

## Forschung
Labore (3×3, Strom) verbrauchen Forschungspakete: rot (Kupfer + Zahnrad), grün (Greifarm + Band),
blau (⚙ 2 erw. Schaltkreise + Motoreinheit + Batterie). Der Technologiebaum hat 4 Stufen und
schaltet Gebäude, Rezepte, Stahl und Boni frei (Fenster mit **T**). Eine fünfte Stufe und die Endlos-Forschung folgen nach dem Start der AURORA.
Schneller forschen: mehr Labore · Forschungstempo 1–3 · Module im Labor (3 Plätze) ·
Labore in einer Reihe: Greifarme zwischen den Laboren verteilen die Pakete schubweise gleichmäßig; zuerst kommt, was die laufende Forschung braucht. ·
Bordcomputer-Bonus +20 % sobald das Schiff zu 50 % repariert ist.

### Nach dem Start: Orbit und Endlos-Forschung
Nach dem Start der AURORA kannst du weiterspielen. Die Orbitaltechnik bringt die **Startrampe** (5×5):
- **Forschungssonden** kehren nach kurzer Zeit mit 100 Sternen-Forschungspaketen zurück, die auf ein angeschlossenes Band laufen.
- **Raumstation MORGENROT:** fünf Module, jedes mit einem Bonus für alle Fabriken (Arbeitstempo, Solarstrom, Forschung, Gratis-Teile). In der Ich-Ansicht zieht die Station über den Himmel und wächst mit.
- **Forschung ohne Ende:** Bergbau, Forschung, Greifarme, Waffen, Drohnen und Fertigung, je 60 Stufen mit steigenden Kosten.

### Alternative Rezepte
In jedem zweiten Wrackteil steckt ein **Datenkern**. Er schaltet im Forschungsfenster eines von zwölf alternativen Rezepten frei, etwa Schaltkreise mit Ziegeln oder Kunststoff aus Pflanzen.

### Logbuch der Besatzung
In den Wrackteilen stecken 14 Einträge der Besatzung. Sie erzählen, was vor dem Absturz geschah, und geben nebenbei Hinweise zum Planeten. **F6** öffnet das Logbuch zum Nachlesen.

### Erfolge und Fotomodus
40 Erfolge (**F7**) gelten für alle Spielstände. Im Fotomodus (**F8**) steht die Zeit still, die Kamera fliegt frei; Blickwinkel, Tiefenschärfe, Neigung, Helligkeit und sechs Bildlooks lassen sich einstellen. Die Bilder landen im Bilder-Ordner unter „Stranded Foundry“.

## Logistik
| Förderband | Tempo | Tunnel | Forschung |
|---|---|---|---|
| Förderband (gelb) | 2 Felder/s, 8 Teile/s | 5 Felder | von Anfang an |
| Schnelles Förderband (rot) | 4 Felder/s, 16 Teile/s | 7 Felder | Logistik |
| Sehr schnelles Förderband (blau) | 6 Felder/s, 24 Teile/s | 9 Felder | Logistik 2 |
| Hyperspeed-Förderband (violett) | 12 Felder/s, bis 96 Teile/s in Stapeln | 13 Felder | Hyperspeed-Logistik |

Zu jeder Stufe gibt es Bandteiler und Tunnelband. **Teleportbänder** (Strom nötig) verbinden zwei Punkte im Umkreis von 24 Feldern,
mit der Forschung „Teleport-Reichweite“ 48: Eingang bauen, Ausgang bauen, fertig. Umverbinden, umdrehen und trennen im Fenster des Teleportbands.

### Baupläne, Rückgängig und Rezeptbuch

- **Rückgängig / Wiederholen:** Strg+Z und Strg+Y (oder Strg+Umschalt+Z), bis zu 120 Schritte, für Maschinen, Bänder und Hallenteile.
- **Kopieren, Ausschneiden, Einfügen:** Strg+C, Strg+X, Strg+V und eine Fläche aufziehen. Rezepte und Einstellungen kommen mit, R dreht den Plan.
- **Baupläne (F2):** eigene Sammlung für alle Spielstände, mit Vorschau und Bedarf. Pläne lassen sich als Text verschicken.
- **Baugeister:** Was beim Einfügen an Material fehlt, bleibt als blauer Umriss stehen und baut sich, sobald du mit dem Material danebenstehst.
  Von Kreaturen Zerstörtes wird genauso vorgemerkt. Umschalt+Klick mit einem Gebäude, das du nicht hast, merkt den Platz vor.
- **Fläche abreißen (Entf)** und **Fläche aufrüsten** (in F2): 1 und 2 schalten Maschinen und Hallenteile einzeln ein und aus.
- **Einstellungen übertragen:** Umschalt+Rechtsklick merkt sie, Umschalt+Linksklick überträgt sie, auch mit gedrückter Taste über viele Maschinen.
- **Forschungs-Warteschlange:** beliebig viele Technologien anklicken, fehlende Voraussetzungen reihen sich von selbst davor ein.
- **Rezeptbuch (F3):** Suche, Herstellung, Verwendung und ein Rechner, der für eine Menge je Minute alle Maschinen, Rohstoffe und den Strom ausrechnet.

### Sortieren und Überschuss
- **Bandteiler** haben je Ausgang eine Regel: alles, nur ein bestimmter Gegenstand, nur Überlauf (wenn die andere Seite steht) oder zu. Auf Wunsch hat ein Eingang Vorrang.
- **Greifarme** (alle Bauarten) filtern bis zu vier Gegenstände: „Nur diese“ oder „Alles außer“.
- **Kisten und Lagercontainer** nehmen auf Wunsch nur einen Gegenstand an, und nur bis zu einer Höchstmenge. Beim Container gilt das je Ebene.
- Schildchen über den Gebäuden zeigen, was eingestellt ist. Einstellungen lassen sich wie Rezepte übertragen und stecken auch in Bauplänen.
- **Verwerter** (Forschung „Verwertung“): Bänder laufen von jeder Seite direkt hinein. Aus dem Wert der Teile prägt er **Wertmarken**; jede weitere kostet etwas mehr Punkte.
  Sein Materialdrucker tauscht sie gegen fertige Waren: Ziegel, Stahl, Schaltkreise, Module, Uranerz, Xeno-Kristalle.

### Module

Mit der Forschung „Module“ baut die Montagemaschine Steckmodule für alle Produktionsgebäude: Bohrer, Öfen, Montagemaschine, Labor, Ölpumpe, Raffinerie, Chemiefabrik,
Zentrifuge, Häcksler, Brikettpresse und Gärkessel. Je nach Gebäude gibt es 1 bis 3 Plätze, eingesetzt wird im Fenster des Gebäudes. Ein kleiner Kasten daneben zeigt, was drinsteckt.

| Modul | Stufe 1 | Stufe 2 | Stufe 3 |
|---|---|---|---|
| Geschwindigkeit (blau) | +30 % Tempo, +40 % Verbrauch | +60 %, +70 % | +100 %, +110 % |
| Effizienz (grün) | −25 % Verbrauch | −45 % | −70 % (zusammen höchstens −80 %) |
| Produktivität (orange) | 5 % gratis, −5 % Tempo, +30 % Verbrauch | 9 %, −8 %, +50 % | 15 %, −12 %, +80 % |

„Gratis“ heißt: zusätzliche Erzeugnisse ohne weitere Zutaten, beim Bohrer ohne das Vorkommen zu verbrauchen, im Labor zusätzliche Forschung.

### Lagercontainer und Vertikalbänder

Mit der Forschung „Containerlager“ baust du **Lagercontainer** (4×3 Felder, 4800 Teile). Bis zu fünf lassen sich übereinander stapeln: einfach einen
weiteren Container auf den stehenden setzen. Jeder Container ist eine Ebene mit eigenem Lager, eigener Farbe und einer Tafel, die Inhalt und Füllstand zeigt.

- Jede Ebene hat in der Mitte der einen Stirnseite einen **Eingang** (blau) und gegenüber einen **Ausgang** (orange). Bänder docken am Boden direkt an:
  Am Eingang läuft das Band hinein, am Ausgang legt der Container von selbst auf das Band davor. Greifarme erreichen die unterste Ebene von allen Seiten.
- Container aus älteren Spielständen bleiben schmaler (3×2) und behalten ihre zwei Öffnungen je Seite, damit alle Bänder passen.
- Beim Stapeln dreht sich jeder weitere Container von selbst um: Sein Eingang liegt dann über dem Ausgang darunter. Mit R stehen alle gleich herum,
  im Fenster lässt sich jede Ebene auch später umdrehen.
- **Vertikalbänder** gehören direkt vor eine Öffnung und richten sich von selbst aus. Sie heben Teile aus dem Ausgang einer Ebene in den Eingang der Ebene
  darüber, vom Band am Boden in alle Eingänge ihrer Seite oder aus allen Ausgängen herunter aufs Band. Zwischen zwei Stapeln laden sie direkt um.
- Von selbst dockt ein Vertikalband an alle passenden Öffnungen an, im Fenster kannst du es auf eine Ebene festlegen.
- Es gibt sie in allen vier Bandstufen mit demselben Tempo wie die Förderbänder. Aufgerüstet wird durch Überbauen.
- Beim Abreißen und bei Schäden verschwindet immer nur der oberste Container.

### Hallen und Gebäude

**Y** öffnet das Baumenü mit 97 Bauteilen: Bodenplatten, Gitter- und Glasböden, Wände, Giebel, Bandwände, Fenster und Glasfassaden, Türen, Rolltore und
8 m hohe Hallentore, Flach- und Schrägdächer samt Ecken (auch aus Glas), Rampen, Treppen, Leitern, Laufstege, Geländer, Zäune, Säulen, Träger, Lampen,
Schilder, Lüfter und Regale. Wandteile gibt es in Paneel, Beton und Trapezblech, dazu 16 Farben. Gebaut wird direkt aus Ziegeln, Eisen- und Stahlplatten,
ohne Forschung; beim Abreißen kommt alles zurück.

- **Fertighallen** (Flachdach, Satteldach, offen) setzt du in einem Zug: Mit gedrückter Maustaste aufziehen und loslassen – oder erste Ecke anklicken, Größe wählen, noch einmal klicken. Danach lässt sich jedes Teil einzeln tauschen.
- Teile rasten an Platten, Wänden und Nachbarteilen ein und finden ihre Höhe selbst; Dachecken und Rampen drehen sich passend. **Bild↑/↓** wechselt das Stockwerk, **R** dreht, **Umschalt** setzt frei.
- **Höhe durch Zielen:** Das Teil kommt auf die Ebene, auf die Maus oder Fadenkreuz zeigen. Dächer setzen sich oben auf den Wandstapel oder in die offene
  Lücke darüber, Decken auf die nächste Fuge zwischen zwei Wänden, weitere Platten und Dächer neben die, auf die du zeigst. Beim Aufziehen bleibt alles auf dieser Ebene.
  Ein Klick setzt immer genau ein Teil; erst wenn du die Maus oder den Blick bei gedrückter Taste deutlich bewegst, wird eine Fläche daraus.
  Bild↑/↓ geht weiterhin für Sonderfälle. Wände stapeln sich wie bisher von selbst.
- **Schrägdächer** aufziehen ergibt ein fertiges Satteldach: Es steigt bis zur Mitte zwischen den beiden Wänden und fällt dann wieder ab (bei ungerader Breite oben mit einem flachen Stück) und endet an den Außenwänden. Auch einzeln gesetzte Stücke drehen sich hinter der Mitte von allein. Mit [R] oder [Umschalt] bestimmst du die Richtung selbst.
- Geländer an Laufstegen und Treppen halten: Hinunter geht es nur über Treppe, Leiter oder mit einem Sprung.
- Bodenplatten ebnen das Gelände (mit Stützmauer am Hang) und machen Wasser bebaubar. Bänder, Rohre und der Rover fahren über Bodenrampen.
- Wo ein Band oder Rohr eine Wand kreuzt, entsteht die Öffnung von selbst.
- Von oben öffnen sich Dächer und vordere Wände, sobald du hineingehst; **X** schaltet um. Unter einem Dach regnet es nicht, und Blitze schlagen nicht ein.
- Kreaturen kommen nicht durch Wände und Türen, greifen sie aber an.
- Maschinen stehen auf dem Boden, auf Bodenplatten und auf jedem weiteren Stockwerk (siehe unten).

### Stockwerke

Maschinen, Förderbänder, Greifarme, Rohre und Strommasten stehen auch auf Decken und Flachdächern.

- **Hinauf:** Lauf über eine Treppe, Rampe oder Leiter nach oben und baue dort weiter. In der Ansicht von oben wechselst du mit `Bild ↑` und `Bild ↓` das Stockwerk, ohne hinaufzulaufen. In der Ich-Ansicht zählt, wohin du schaust. Alles über dem gewählten Stockwerk wird ausgeblendet.
- **Förderlift** (Forschung „Stockwerk-Logistik“): unten setzen, er reicht durch die nächste Decke bis nach oben. Kommt unten ein Band an, fährt er nach oben, sonst nach unten. Heraus geht es immer vorne. Im Fenster lassen sich Laufrichtung und Zahl der Stockwerke festlegen (bis zu acht auf einmal).
- **Steigrohr:** führt Flüssigkeiten durch die Decke und schließt auf beiden Stockwerken ringsum an.
- **Strom:** Masten verbinden sich über Stockwerke hinweg und versorgen auch das Stockwerk direkt darüber und darunter.
- **Nur auf dem Boden** stehen Bohrer, Ölpumpe, Wasserpumpe, Windrad, Überlandmast, Blitzableiter, Hypertube und alles für den Fernverkehr.
- **Baupläne** nehmen alle Stockwerke mit; mit `4` gilt eine Fläche nur für das angepeilte Stockwerk.
- Eine Decke lässt sich erst abreißen, wenn nichts mehr darauf steht. Wird sie zerstört, stürzt alles darauf ab und bleibt zum Wiederaufbau vorgemerkt.

### Unterholz und Grünkraft

Der Planet ist unberührt und entsprechend zugewachsen: 17 Pflanzenarten bilden in jeder Landschaft ein eigenes Unterholz, vom Farn- und
Blütendickicht im Grasland bis zu Glutsträuchern im Vulkangebiet. Man läuft einfach hindurch, die Pflanzen weichen aus.

- **Ernten** wie bei Bäumen: Gräser und Farne geben Blätter, Sträucher auch Holz, einige tragen Früchte. Bäume geben jetzt ebenfalls Blätter.
- Beim Bauen verschwindet der Bewuchs von selbst, der Ertrag landet im Inventar.
- Die **Motorsense** (Forschung „Grünkraft“) muss nur im Inventar liegen und mäht dann einen Kreis von zwei Feldern.
- **Häcksler**: 4 Blätter oder 1 Holz → 2 Grünhäcksel. **Brikettpresse**: 4 Grünhäcksel → 1 Grünbrikett.
- **Gärkessel** (Forschung „Vergärung“): 4 Grünhäcksel + 40 Wasser → 30 Grünsprit, der vorne ins Rohr läuft.
- **Grünmeiler**: nimmt nur Pflanzliches und macht kaum Smog. 600 kW mit festem Brennstoff, 1200 kW mit Grünsprit.

| Brennstoff | Brennwert |
|---|---|
| Blätter | 0,5 MJ |
| Grünhäcksel | 1,5 MJ |
| Holz | 2 MJ |
| Kohle | 4 MJ |
| Grünbrikett | 8 MJ |

Alte Spielstände bekommen das Unterholz nachträglich; rund um bestehende Gebäude bleibt es frei.

### Windkraft

**Windkrafträder** mit senkrechter Achse (Forschung „Windkraft“, nur rote Pakete) liefern Tag und Nacht Strom ohne Brennstoff: 200 kW bei kräftigem Wind, im Mittel etwa
100 bis 130 kW. Bei Regen frischt der Wind auf, bei Gewitter und Sandsturm sind bis zu 260 kW drin. Der Standort zählt: Anhöhen bringen mehr,
Bäume im Umkreis von 5 Feldern und andere Windräder näher als 9 Felder kosten Leistung. Beim Bauen steht die Güte des Platzes gleich dabei.

### Stromnetz, Speicher und Kernkraft
- **FSR 2 (nur Vulkan):** rechnet das Bild kleiner (Qualität 67 %, Ausgewogen 59 %, Leistung 50 %) und macht daraus ein scharfes, geglättetes Bild. Einstellungen → Grafik → „Hochskalierung (FSR 2)“, Konsole: `fsr2`.
- **Lichtstrahlen (Volumetric Light, nur Vulkan):** Sonnenstrahlen im Laub und im Morgennebel, klare Lichtbahnen hinter Fenstern und Glasdächern der Hallen, Lichtkegel an Lampen, Dunst in Höhlen (`scripts/view3d/strahlen.gd`, `bau_strahl.gdshader`). Ab Stufe „Hoch“ an, eigener Schalter in den Grafikeinstellungen, Konsole: `strahlen an|aus`.
- **Farbstimmung und Leuchten:** Jede Landschaft hat eigene Farben, dazu kommen Abend, Nacht, Höhle und Wetter (`scripts/view3d/grading.gd`). Lampen, Neonkanten, Glut und Leuchtpflanzen strahlen im Dunkeln ab. Beides lässt sich in den Grafikeinstellungen abschalten.
- **Entnehmen per Rechtsklick:** Im Maschinenfenster nimmt ein Rechtsklick auf Eingang, Brennstoff oder Ausgang die Hälfte heraus, [Strg] + Rechtsklick alles. Bei Containern gilt es je Sorte und Ebene. Bänder und Greifarme füllen das Entnommene 20 Sekunden lang nicht nach; wer selbst etwas einlegt, hebt die Pause auf.
- **Greifarm drehen:** [R] dreht einen platzierten Greifarm unter der Maus oder im offenen Fenster, [Umschalt] + [R] andersherum.
- **Bildschirm:** Ziele links und Minikarte rechts neben der Schnellleiste, Maschinenfenster oben rechts. Die Minikarte ist zu 35 % sichtbar und unter der Maus ganz; der Wert steht in den Einstellungen unter „Spiel“.
- **Nachfüllen (Strg + Klick):** Öfen, Brenner-Bohrer, Kohlegeneratoren, Kessel und Geschütztürme bekommen Brennstoff oder Munition aus dem Inventar: beim ersten Klick halb voll, beim zweiten ganz. Mit gehaltener Maustaste darübergezogen füllt es eine ganze Reihe. Controller: Bauen-Taste.
- **Kabel ziehen (Kupferkabel in Schnellleiste oder Inventar anklicken, oder [C]):** Solange du Kabel ziehst, hängt das Kupferkabel am Mauszeiger und über der Schnellleiste steht, was als Nächstes dran ist. Mast oder Gebäude anklicken, dann das andere Ende. Ein Klick auf freien Boden setzt gleich den nächsten Mast und verbindet ihn (R wechselt die Mastart). Rechtsklick lässt das Kabel los oder nimmt ein verlegtes ab, das Kupferkabel kommt zurück. Ein Kabel kostet ein Kupferkabel je zwei Felder.

  | | Kabellänge | Anschlüsse |
  |---|---|---|
  | Strommast | 12 Felder | 4 |
  | Stahlmast | 20 | 8 |
  | Überlandmast | 40 | 10 |
  | Umspannwerk | 24 | 12 |
  | Gebäude zu Gebäude | 8 | 3 |

  Zwischen zwei Masten zählt die kürzere Länge, von einem Mast zu einem Gebäude reicht ein Kabel höchstens 20 Felder. Masten mit gedrückter Maustaste gezogen stehen im größten Abstand und sind gleich verkabelt.
- **Wand an Wand:** Gebäude, die sich berühren, teilen sich den Strom. Dazwischen hängt ein grün leuchtendes Kabel. Ein Anschluss genügt für die ganze Reihe. Greifarme nehmen Strom vom Nachbarn, verbinden aber keine zwei Maschinen. Im Fenster jedes Gebäudes lässt sich das Teilen abschalten.
- **Umspannwerk:** versorgt im Umkreis von 9 Feldern alles, was kein eigenes Kabel hat.
- **Statuslampe an jeder Maschine:** grün = genug Strom, gelb = etwa die Hälfte, rot = aus oder kaum Strom.
- Baupläne enthalten die Kabel, Baudrohnen ziehen sie. In älteren Spielständen werden die früheren Verbindungen beim Laden zu Kabeln.
- **Reihenfolge der Quellen:** Sonne und Wind zuerst, dann alles mit Brennstoff, zuletzt die Speicher.
- **Stromspeicher:** 20 MJ, lädt und liefert bis 400 kW. Der Ladestand steht oben bei der Stromanzeige.
- **Stromschalter:** verbindet oder trennt zwei Netze, von Hand oder von selbst nach dem Ladestand (z. B. Notstrom erst unter 20 %).
- **Flüssigkeitstank** (25 000 Einheiten) und **Tunnelrohre** (bis 10 Felder unterirdisch) gehören zum normalen Rohrnetz.
- **Kernkraft** (Forschung Stufe 3): Angereichertes Uran → Brennstäbe → Kernreaktor + Wasser → Heißdampf → vier Dampfturbinen je Reaktor (36 MW).
  Jeder laufende Nachbarreaktor bringt 50 % mehr. Der Reaktor drosselt sich selbst, wenn niemand Dampf abnimmt. Abgebrannte Stäbe bereitet die Zentrifuge auf (4 → 1 angereichertes Uran).

### Fernverkehr: LKW, Magnetbahn und Drohnen
Alle drei arbeiten gleich: zwei Stationen derselben Art bauen, an den Strom anschließen, eine auf „beladen“, die andere auf „entladen“ stellen, ein Fahrzeug einsetzen und
unter **F4** („Fernverkehr“) die Halte in den Fahrplan aufnehmen. Bänder laufen von jeder Seite direkt in die Stationen hinein und aus ihnen heraus.

| | Ladung | Weg | Forschung |
|---|---|---|---|
| **LKW** | 400 | sucht sich selbst einen Weg durchs Gelände, weicht neuen Gebäuden aus und fährt über Bänder hinweg | „Lastverkehr“ (Stufe 2) |
| **Magnetbahn** | 800 je Wagen, bis 6 Wagen | auf Stützen über Fabrik, Wasser und Berge | „Magnetbahn“ (Stufe 2) |
| **Drohnen** | 200 | Luftlinie über alles hinweg | „Frachtdrohnen“ (Stufe 3) |

- **Gleise bauen:** Bahnhof, höchstens alle 20 Felder eine Bahnstütze, am Ziel der zweite Bahnhof. Die Teile verbinden sich von selbst, der Balken hat für jede Richtung eine eigene Spur.
  An Endbahnhöfen entsteht eine Wendeschleife. Eine Stütze neben der Strecke wird zum Abzweig, eine Stütze mit drei oder vier Strecken zur Weiche.
- **Mehrere Züge** halten von selbst Abstand und warten vor belegten Weichen und Bahnhöfen. Fällt eine Stütze aus, wird der Zug geborgen und fährt weiter, sobald die Strecke wieder steht.
- **Fahrplan:** je Halt „bis voll oder leer“, höchstens 30 Sekunden, höchstens 2 Minuten oder nur 5 Sekunden. Karte und Minikarte zeigen alle Fahrzeuge.

### Hypertube

Glasröhren, durch die du mit gut 170 km/h reist (Forschung „Hypertube“): **Station** bauen, alle 16 Felder eine **Stütze**, am Ziel die zweite Station.
Die Teile verbinden sich von selbst mit dem zuletzt gebauten freien Teil; im Fenster lassen sie sich trennen und neu verbinden.
Zum Einsteigen vorne in die Röhre laufen. Nur die Station, an der du einsteigst, braucht Strom (250 kW während der Fahrt).

### Signaltechnik
Messfühler, Logikbausteine und Signalleuchten sprechen auf 26 Kanälen (A bis Z) miteinander, ganz ohne Kabel.
- **Messfühler:** misst, was vor ihm steht, zum Beispiel die Menge eines Teils in einer Kiste, den Füllstand eines Tanks oder den Stand der Stromspeicher.
- **Logikbaustein:** Vergleich, Und, Oder, Nicht, Rechnen, Speicher (mit Setzen und Löschen), Taktgeber, Verzögerung.
- **Steuern:** Fast jedes Gebäude hat im Fenster die Zeile „Signal“: Es läuft nur, wenn der Wert auf dem Kanal passt. Das gilt auch für Bänder, Greifarme und Stromschalter. Baupläne nehmen diese Einstellungen mit.

### Drohnenzentrale
Bis zu 24 Baudrohnen je Zentrale, Umkreis 40 Felder. Sie holen Material aus Kisten, Containern und Stationen, bauen vorgemerkte Gebäude und Hallenteile, reparieren Schäden und bringen Spielern, was auf ihrer Wunschliste steht.

### Abnutzung und Wartungsstation
Maschinen und Greifarme nutzen sich im Betrieb langsam ab, sichtbar an Staub und Rost. Nach etwa vier Stunden Dauerbetrieb gelten sie als abgenutzt und arbeiten 25 % langsamer. Darüber erscheint ein Schraubenschlüssel, dazu kommt eine Meldung; das Fenster zeigt den Zustand in Prozent. Kraftwerke verlieren keine Leistung.

Die **Wartungsstation** (Forschung „Wartung“, 150 kW) schickt zwei Pflegedrohnen zu den am stärksten abgenutzten Maschinen im Umkreis von 48 Feldern. Sie braucht nur Strom, kein Material. Beim Bauen und bei offenem Fenster sind der Umkreis und alle Maschinen umrandet, die Pflege brauchen.

### Störungen finden

Steht eine Maschine, schwebt darüber ein Zeichen: das fehlende Teil (gelb), das gestaute Teil (blau), Brennstoff (orange), Strom (rot),
fehlende Einstellung wie das Rezept (violett). **O** öffnet die Liste aller Störungen; ein Klick zeigt den Weg zur Maschine.
Bei gestauten Bändern sagt der Hinweis unter der Maus, wo es am Ende klemmt.

| Greifarm | Tempo | Besonderheit |
|---|---|---|
| Befeuerter Greifarm | 0,6× | braucht Kohle oder Holz statt Strom |
| Greifarm | 1× | Standard |
| Langer Greifarm | 1,25× | reicht zwei Felder weit |
| Schneller Greifarm | 2,6× | |
| Massengreifarm | 2,6× | trägt 4 Teile (mit Forschung 8) |
| Stapelgreifarm | 2,6× | trägt 8 Teile (mit Forschung 12) und legt Viererstapel aufs Band |

**Aufrüsten:** Bänder, Bandteiler, Tunnel, Greifarme und Öfen einfach mit der besseren Stufe überbauen. Inhalt und Richtung bleiben, das alte Teil kommt zurück ins Inventar.

**Öfen:** Steinofen (Kohle, 1×) · Elektroofen Stufe 1 (180 kW, 2×) · Elektroofen Stufe 2 (360 kW, 4×).

## Steuerung (Auszug)
**^** öffnet die Spielkonsole (Gegenstände geben, Forschung, Einstellungen …) – alle Befehle in [KONSOLE.md](KONSOLE.md).

WASD laufen · Leertaste tippen: springen, mit Jetpack in der Luft weiter halten: fliegen · Leertaste halten: nächstes Erz/Baum abbauen · Rechtsklick halten: Ziel unter der Maus abbauen/abreißen ·
Tab Inventar & Handwerk · T Forschung · G Statistik · L Team & Aufgaben · B Rover ein-/aussteigen · J Sonar-Roboter losschicken · O Störungen · F6 Logbuch · Y Hallen & Gebäude · X Dächer öffnen/schließen · F2 Baupläne · C Stromkabel ziehen · F3 Rezeptbuch · F4 Fernverkehr · F7 Erfolge · F8 Fotomodus · Entf Fläche abreißen · Strg+Z/Y/C/X/V ·
H Tier füttern/streicheln, sonst Partner-Fenster · Strg halten: schleichen · F1 Hilfe ·
U Handwaffe ziehen/wechseln (Linksklick halten feuert) ·
M große Karte mit Markern · Umschalt+M Minikarte · K Marker setzen/entfernen · N Ping · Q/E Karte drehen · V schräge Ansicht · F5/F9 Speichern/Laden

Alle Tasten lassen sich unter Einstellungen → Tasten ändern.

### Controller (Xbox, PlayStation und andere)
Anschließen und losspielen: Sobald du einen Knopf drückst, schaltet das Spiel um, zeigt überall die passenden Knopfsymbole und
blendet unten ein, was gerade geht. Bewegst du die Maus, geht es mit Maus und Tastatur weiter.

| Knopf | Wirkung |
|---|---|
| Linker Stick | laufen, leicht geneigt langsam · gedrückt: schleichen an/aus |
| Rechter Stick | Ziel bewegen, in der Ich-Ansicht umsehen · gedrückt: Ich-Ansicht an/aus |
| RT / LT | bauen und feuern / abbauen und abreißen (halten) |
| A | Gebäude öffnen, Wrackteil durchsuchen · halten: Gebäude in die Hand nehmen · im Laufen oder ohne Ziel: springen, in der Luft halten: Jetpack |
| B | zurück, Bauteil ablegen, Waffe wegstecken |
| X | Tier füttern, Rover · halten: vom Förderband aufheben |
| Y | Inventar & Handwerk, im Hallenbau das Baumenü |
| LB / RB | Schnellleiste blättern · halten: Ringmenü (Forschung, Hallen, Waffe, Rover, Partner, Sonar, Marker …) / ganze Leiste als Ring |
| Steuerkreuz | links/rechts drehen · hoch/runter Zoom, im Hallenbau die Höhe |
| Start / Zurück | Pause / Karte |

Das Ziel rastet von selbst auf Gebäude, Erz, Wrackteile und Tiere ein. In Fenstern wandert ein Rahmen mit Steuerkreuz oder linkem Stick
von Knopf zu Knopf, LB/RB wechseln die Reiter, Y legt Gebäude in die Schnellleiste, und für Namen gibt es eine Bildschirmtastatur.
Empfindlichkeit, Totzone, Vibration, Zielhilfe und die Belegung stehen unter Einstellungen → Controller.

## Inhalt
- Controller-Unterstützung mit Ringmenüs, Bildschirmtastatur, Vibration und frei wählbarer Belegung
- Hauptmenü mit Einstellungen, Intro-Sequenz, Abspann beim Start des Schiffs
- Spielfigur (WASD): Abbauen nur in der Nähe (ca. 3 Kacheln), Bauen bis 10 Kacheln Entfernung
- Zufällig erzeugte, endlose Welt mit Seen, Bergen, Höhlen, Landschaften und Erzfeldern
- Handabbau, Handwerk mit automatischem Herstellen von Zwischenprodukten; laufende Aufträge lassen sich abbrechen (Klick auf den Auftrag), das Material kommt zurück
- Förderbänder in vier Stufen (Ziehen zum Verlegen, Seiteneinspeisung), Teleportbänder, sechs Greifarme, Kisten, stapelbare Lagercontainer mit Vertikalbändern
- Brenner-Bohrer (3×3, 5×5 Abbaubereich), Elektro-Bohrer (3×3, 7×7 Abbaubereich), Steinöfen und Elektroöfen (Eisen, Kupfer, Ziegel, Stahl)
- Montagemaschinen in drei Stufen mit wählbarem Rezept, alternative Rezepte aus Datenkernen
- Zweiter Spielmodus „Neue Heimat“: Menschen ansiedeln, den Planeten bewohnbar machen, Stadt mit Straßen und Bussen, Handel mit der Erde, Feste, die Arche
- Endspiel: Startrampe, Forschungssonden, Raumstation MORGENROT, Forschung ohne Ende
- Drohnenzentrale (bauen, reparieren, liefern), Signaltechnik (Messfühler, Logikbausteine, Leuchten), 40 Erfolge, Fotomodus
- Stromnetz: Kohlegenerator, Grünmeiler, Dampf, Wind, Solarmodule, Kernreaktor, vier Mastgrößen, Speicher und Schalter, Unterversorgung verlangsamt Maschinen
- Tag/Nacht-Zyklus mit leuchtenden Öfen und Feuern, 22 Ziele, Speichern/Laden (F5/F9)
- Bäume und Felsen (Rechtsklick halten: Holz bzw. Stein), Holz ist Brennstoff
- Dichtes Unterholz in jeder Landschaft, daraus Grünhäcksel, Grünbriketts und Grünsprit für den Grünmeiler
- Minikarte und große Karte (M): verschieben, zoomen, Marker mit Name, Beschreibung, Symbol und Farbe; in der Welt als Lichtsäule mit Entfernung, wahlweise als verfolgtes Ziel
- Spielmodi beim Start (Friedlich / Normal / Überleben), Kartengröße, Rohstoffmenge, Seed
- Bandteiler, Tunnelbänder, Radar, Statistik-Fenster (Produktion pro Minute, Strom)
- Flüssigkeiten: Wasserpumpe, Rohre, Dampfkessel, Dampfmaschine, Ölpumpe, Raffinerie, Chemiefabrik, Zentrifuge
- Neue Rohstoffe weiter draußen: Öl, Uran, Xeno-Kristalle (für die letzten AURORA-Teile)
- Wrackteile der AURORA mit Logbuch der Besatzung (14 Einträge), Material und Bauplänen
- Geführter Einstieg vom ersten Erz bis zur ersten Montagemaschine, Bord-KI mit 64 gesprochenen Funksprüchen
- Wetter: Regen, Bodennebel, Polarlichter, Sandsturm (schwächt Solar), Gewitter (Blitzableiter!), Meteoritenschauer (bringen Erz)
- Friedliche Tiere in jeder Landschaft und fünf Partnerarten, die folgen, kämpfen, heilen oder warnen
- Smog, Alien-Nester und Kreaturen; Mauern, Geschütztürme, Lasertürme; fünf Handwaffen von der Pistole bis zum Raketenwerfer, Raketentürme und Titanmunition
- Springen und Jetpacks in drei Stufen (4, 10 und 25 Sekunden Schub): Der Tank füllt sich am Boden von selbst, landen kann man auch auf Containern, Maschinen und Dächern
- Raumanzug-Module (Exoskelett, Schild, Titanpanzerung, Nachtsicht, Greifverstärker) und ein Rover
- Mehrspieler: eigene und gemeinsame Kartenmarker, Ping, Rollen, gemeinsame Aufgabenliste

## Grafiken neu erzeugen
Nur nötig, wenn du an den Vorlagen selbst etwas ändern willst – fürs Spielen und Bauen liegt alles fertig in `assets/`.

| Was | Womit |
|---|---|
| Pflanzen, Bäume, Felsen, Klippen | `tools/echt/lade.py` (Scans holen), `pflanzen.py` (verkleinern, Entfernungsstufen), `texturen.py`, danach `bake.gd` und `importe.py` |
| Böden der fünf Landschaften | `tools/echt/boden.py`, danach `tools/bake_ground.gd` |
| Beton, Blech, Mauerwerk, Lack | `tools/echt/flaechen.py`, `tools/echt/bauten.py` |
| Berge | `tools/berge/`, danach `tools/bake_berge.gd` |
| Tiere | `tools/tiere/alle.py`, danach `tools/tiere/packen.gd` |
| Spielfigur, AURORA, Cockpit | `tools/pilot/`, `tools/aurora/`, `tools/cockpit/` |
| Symbole | `tools/render_icons.gd` und `tools/render_bau.gd` (aus den Modellen im Spiel) |

Gebäude stehen in `scripts/view3d/pack4.gd` bis `pack7.gd`, Gegenstände in `items3d.gd`, der Boden wird in `scripts/view3d/terrain3d.gdshader` gemischt.

## Leistung: worauf neuer Code achten sollte
- **Netze in Stufen:** Modelle, die über `bake.gd` laufen, bekommen gröbere Netze für die Ferne von selbst; Godot nimmt sie erst, wenn der Unterschied kleiner als ein Bildpunkt ist.
- **Nur rechnen, was im Bild liegt:** `view3d.gd` prüft Blöcke von 8 × 8 Kacheln mit `im_bild()`. Was daneben liegt, wird nur jedes achte Mal nachgeführt.
- **Viele gleiche Dinge** gehören in ein MultiMesh; den Puffer als `PackedFloat32Array` in einem Stück übergeben, nicht Teil für Teil.
- **Alles, was beim ersten Auftauchen gebaut wird,** kommt in `_warmup()`, damit es hinter dem Ladebildschirm passiert.
- **Nichts von der Grafikkarte zurücklesen, solange gespielt wird** (`get_faces()`, `generate_triangle_mesh()`, `surface_get_arrays()`): Das Bild steht, bis sie fertig ist. Netze für Maus und Kollision entstehen in `_maschinen_vorwaermen()` oder im Hintergrund.
- **Das letzte Material eines Shaders nie freigeben:** Godot verwirft sonst dessen Übersetzung und das nächste Mal hakt es. `_halten()` in `view3d.gd` behält sie.
- **Umgebung in Etappen:** Bäume, Erz und Bewuchs eines Chunks entstehen über mehrere Bilder (`_v_weiter`, `_c_weiter`), nie in einem Stück.
- **Leuchten mit Energie 0** unsichtbar schalten, sonst rechnet die Grafikkarte sie in jedem Bildpunkt mit.

## Projektstruktur
```
project.godot, main.tscn
scripts/data.gd        – Gegenstände, Rezepte, Gebäudewerte (Balancing hier)
scripts/world.gd       – Karte, Simulation, Speichern
scripts/power.gd       – Stromnetze
scripts/fern/          – Fernverkehr: Züge, LKW, Drohnen (fern.gd), Gleisverlauf (gleis.gd), Wegsuche (sucher.gd)
scripts/fluids.gd      – Rohrnetze (Flüssigkeiten)
scripts/hazards.gd     – Wrackteile, Smog, Nester, Kreaturen, Wetter
scripts/main.gd        – Kamera, Eingabe, Bauen, Handwerk
scripts/ui.gd          – Oberfläche (Schnellleiste, Inventar, Gebäudefenster, Minikarte)
scripts/map_window.gd  – große Karte und Marker-Fenster (Daten: markers.gd, Anzeige in der Welt: marker_hud.gd)
scripts/tiere/         – Tiere: Verhalten und Partner (tiere.gd), Modelle und Bewegung (modell.gd), Darstellung (ansicht.gd), Anzeigen, Fenster
tools/tiere/           – Python-Bausteine, aus denen die Tiermodelle entstehen (alle.py, danach packen.gd)
scripts/bau/           – Hallenbau: Teileliste (teile.gd), Bestand und Regeln (bauwerk.gd), Werkzeug, Fertighallen, Menü
scripts/view3d/bau_*   – 3D-Formen und Darstellung der Hallenteile
scripts/view3d/footing.gd – sichtbarer Boden unter den Figuren: Standhöhe, Hindernisse, Klettern
scripts/ui_theme.gd    – Look der Oberfläche
scripts/gfx.gd         – lädt Symbole und Geländetexturen
scripts/view3d/view3d.gd – 3D-Ansicht: Kamera, Umgebung, Bänder, Gebäude
scripts/view3d/echt.gd – gescannte Pflanzen und Felsen: Arten, Farben, Entfernungsstufen
scripts/view3d/bake.gd – fasst Modelle zusammen, vervielfältigt sie und rechnet gröbere Netze für die Ferne
scripts/buildings/*.gd – ein Skript pro Gebäudetyp
```

Spielstand: `%APPDATA%\Godot\app_userdata\Stranded Foundry\strandedfoundry_save.json`

---
Ein Spiel von **Alexander Horle** · Rhineworks GMNG · Studio-Logo in `assets/branding/studio/` (3D-Modell, erzeugt mit `tools/studio_logo/`)
