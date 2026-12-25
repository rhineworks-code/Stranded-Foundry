# Dedizierter Stranded-Foundry-Server (Godot headless)
#   docker compose up -d --build
# Die Godot-Version muss zu der passen, mit der das Spiel gebaut wurde.
FROM debian:bookworm-slim

ARG GODOT_VERSION=4.8-stable
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates wget unzip libfontconfig1 \
 && wget -q "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_linux.x86_64.zip" -O /tmp/godot.zip \
 && unzip -q /tmp/godot.zip -d /tmp/godot \
 && mv /tmp/godot/Godot_v${GODOT_VERSION}_linux.x86_64 /usr/local/bin/godot \
 && chmod +x /usr/local/bin/godot \
 && rm -rf /tmp/godot /tmp/godot.zip \
 && apt-get purge -y wget unzip && apt-get autoremove -y && rm -rf /var/lib/apt/lists/*

RUN useradd -m -u 1000 factory && mkdir -p /data /game && chown factory:factory /data /game
WORKDIR /game
COPY --chown=factory:factory . /game
USER factory
# Ressourcen einmalig importieren (Texturen, Sounds). Godot bricht den ersten Import manchmal
# vorzeitig ab, daher bis zu dreimal versuchen und prüfen, ob alles da ist.
RUN for i in 1 2 3; do \
      godot --headless --path /game --import 2>&1 | grep -vE "^\[ *[0-9]+% \]" | tail -n 20; \
      n=$(ls /game/.godot/imported 2>/dev/null | wc -l); echo "Importiert: $n Dateien"; \
      [ "$n" -ge 300 ] && break; \
    done; \
    test "$(ls /game/.godot/imported | wc -l)" -ge 300
USER root
COPY --chmod=755 docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh

ENV FG_PORT=24600 \
    FG_PASSWORD="" \
    FG_MAX_PLAYERS=4 \
    FG_SERVER_NAME="Stranded-Foundry-Server" \
    FG_AUTOSAVE_MIN=5 \
    FG_BACKUPS=10 \
    FG_HTTP_PORT=8080 \
    FG_DATA_DIR=/data \
    FG_SEED=0 \
    FG_MODE=normal \
    FG_MAP=endless \
    FG_RESOURCES=normal

EXPOSE 24600/udp 24600/tcp 8080/tcp
VOLUME ["/data"]
STOPSIGNAL SIGINT
# Der Einstieg korrigiert die Rechte von /data (z. B. ./server-data vom Host) und startet dann als Benutzer "factory".
ENTRYPOINT ["docker-entrypoint.sh"]
CMD ["godot", "--headless", "--path", "/game", "res://server.tscn"]
