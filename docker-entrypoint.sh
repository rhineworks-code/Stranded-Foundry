#!/bin/sh
# Rechte für das Datenverzeichnis setzen und den Server als Benutzer "factory" (UID 1000) starten.
set -e
DATA="${FG_DATA_DIR:-/data}"
if [ "$(id -u)" = "0" ]; then
  mkdir -p "$DATA"
  chown -R factory:factory "$DATA" 2>/dev/null || echo "Hinweis: Rechte von $DATA konnten nicht geändert werden."
  exec setpriv --reuid=1000 --regid=1000 --init-groups env HOME=/home/factory "$@"
fi
exec "$@"
