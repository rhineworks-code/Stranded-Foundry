# Stranded Foundry – Mehrspieler & dedizierter Server

## Im Spiel
Hauptmenü → **Mehrspieler**
- **Beitreten**: Name, Server-Adresse (IP oder Hostname), Port (Standard 24600) und ggf. Passwort.
- **Neues Spiel hosten / Spielstand hosten**: Du spielst selbst mit, andere treten mit deiner IP bei.
  Der Host speichert wie gewohnt mit F5 (inkl. Inventare der Mitspieler).

Im Spiel: **Enter** öffnet den Chat, oben links steht, wer online ist.
Fabrik, Forschung und AURORA gehören allen; Inventar, Handwerk und Schnellleiste hat jeder selbst.
Bis zu 4 Spieler, auf dem dedizierten Server bis zu 8.

## Dedizierter Server (Docker)
Es reicht die Datei `docker-compose.yml` (kein Projektordner nötig) – das Image kommt fertig von GitHub:
```bash
mkdir stranded-foundry-server && cd stranded-foundry-server
# docker-compose.yml hier ablegen, dann:
docker compose up -d
docker compose logs -f    # Chat, Beitritte, Speicherungen
```

### Update auf die neueste Version
```bash
docker compose pull && docker compose up -d
```
Grafik und Ton stecken in einer eigenen Schicht des Images. Solange sich daran nichts ändert, lädt der Server nur wenige MB.
Der Spielstand in `./server-data` bleibt erhalten. Die laufende Version steht im Log („Spielversion: …“),
auf der Statusseite und in der Serverliste im Spiel. Automatisch geht es z. B. mit Watchtower
(`containrrr/watchtower`), das neue Images selbst holt.

Ist das Image auf GitHub privat, einmalig anmelden:
`echo <TOKEN mit read:packages> | docker login ghcr.io -u <github-name> --password-stdin`

Selbst bauen statt herunterladen: im Projektordner in `docker-compose.yml` die `image:`-Zeile durch
`build: .` ersetzen und `docker compose up -d --build` ausführen.
- Spiel: UDP **24600** · Serverliste im Spiel (Online-Status, Spieler): TCP **24600** · Statusseite: **http://<server>:8080/** (JSON unter `/api`)
- Spielstand: `./server-data/world.json`, ältere Stände in `./server-data/backups/`
- Gespeichert wird alle `FG_AUTOSAVE_MIN` Minuten und sobald der letzte Spieler geht.
- Neue Welt: Container stoppen, `server-data/world.json` wegschieben, starten.
- Einen Einzelspieler-Stand auf den Server bringen: die Datei `strandedfoundry_save.json`
  (Godot-Benutzerordner) als `server-data/world.json` ablegen.

### Einstellungen (Umgebungsvariablen)
| Variable | Standard | Bedeutung |
|---|---|---|
| FG_SERVER_NAME | Stranded-Foundry-Server | Name auf der Statusseite |
| FG_PASSWORD | (leer) | Passwort zum Beitreten |
| FG_ADMIN_PASSWORD | (leer) | Passwort für den Server-Manager, leer = Verwaltung aus |
| FG_MAX_PLAYERS | 4 | gleichzeitige Spieler |
| FG_PORT | 24600 | UDP-Port des Spiels |
| FG_HTTP_PORT | 8080 | Statusseite (0 = aus) |
| FG_AUTOSAVE_MIN | 5 | Autosave-Intervall in Minuten |
| FG_BACKUPS | 10 | Anzahl aufbewahrter Sicherungen |
| FG_SEED | 0 | Welt-Seed für eine neue Welt (0 = zufällig) |
| FG_SPIEL | classic | Spielmodus einer neuen Welt: classic (Bruchlandung). heimat (Neue Heimat) ist zurzeit abgeschaltet |
| FG_MODE | normal | Schwierigkeit einer neuen Welt: peaceful, normal, survival |
| FG_MAP | endless | Kartengröße: endless (ohne Rand) oder small, medium, large |
| FG_RESOURCES | normal | Rohstoffmenge: low, normal, high |
| FG_DATA_DIR | /data | Speicherort im Container |

### Server-Manager (Windows-Programm)
`StrandedFoundry-ServerManager.exe` aus dem Release „latest“ herunterladen und starten, es braucht keine Installation.
Damit verwaltest du den Server vom PC aus: Spieler (Gegenstände geben, trennen, sperren), Uhrzeit, Wetter, Schwierigkeit,
Forschung, Sicherungen und Spielstände, neue Welt, Name, Spielpasswort und Plätze, Protokoll, Neustart und Update.

Einmalig einrichten:
1. In der `docker-compose.yml` unter `environment:` eine Zeile ergänzen: `FG_ADMIN_PASSWORD: "ein-langes-passwort"`
2. `docker compose pull && docker compose up -d`
3. Im Manager die Adresse des Servers (Port 8080) und dieses Passwort eintragen.

- Der Manager benutzt den Port der Statusseite (`FG_HTTP_PORT`). Ist Port 8080 am Host schon belegt und z. B. auf 8081 gelegt,
  als Adresse `192.168.1.20:8081` eintragen.
- Das Admin-Passwort wird nie übertragen, nur eine Unterschrift. Die übrigen Daten gehen aber unverschlüsselt über die Leitung:
  Port 8080 nur im Heimnetz oder über VPN benutzen, nicht im Router weiterleiten.
- Geänderte Einstellungen stehen in `server-data/server.json` und gehen vor den Umgebungsvariablen. Datei löschen = wieder die Werte
  aus der `docker-compose.yml`.
- Update, Start und Stopp des Containers laufen über das `ssh` von Windows in einem eigenen Fenster.
- Der Quelltext liegt im Ordner `manager/` (eigenes Godot-Projekt).

### Hinweise
- `GODOT_VERSION` in `docker-compose.yml` muss zur Editor-Version passen (aktuell 4.8-stable).
- Server und Spiel sollten denselben Stand haben: Spieler laden die aktuelle `StrandedFoundry-Windows.zip`, der Server macht `docker compose pull && docker compose up -d`.
- Von außen erreichbar machen: UDP 24600 im Router/MikroTik weiterleiten (NPM hilft hier nicht, da UDP). Damit die Serverliste im Menü „Online“ und die Spieler anzeigt, zusätzlich TCP 24600 weiterleiten.
- Im Menü unter Mehrspieler kannst du Server mit „☆ Adresse merken“ speichern; die Liste zeigt Online-Status, Spielerzahl, Namen und Spielmodus.
- Ohne Docker: `godot --headless --path <Projektordner> res://server.tscn`
