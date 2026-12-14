#!/bin/sh
# Aggiorna il sito web sul Raspberry.
# Lo chiama cron ogni 5 minuti: scarica l'archivio nuovo dalla release GitHub.
set -e

URL="https://github.com/GiuseppePastena23/dispensabile-app/releases/download/web-latest/web.tar.gz"
DIR="/home/peppe/spesa/flutter-web"
ETAG_FILE="/home/peppe/spesa/flutter-web.etag"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# Prima leggo solo l'ETag: se non è cambiato, non scarico 14 MB.
new_etag="$(curl -fsSIL "$URL" | tr -d '\r' | grep -i '^etag:' | tail -1 | cut -d' ' -f2 || true)"
old_etag="$(cat "$ETAG_FILE" 2>/dev/null || true)"
if [ -n "$new_etag" ] && [ "$new_etag" = "$old_etag" ]; then
  echo "Nessuna modifica al sito."
  exit 0
fi

curl -fsSL "$URL" -o "$tmp/web.tar.gz"
tar -tzf "$tmp/web.tar.gz" >/dev/null

mkdir "$tmp/site"
tar -xzf "$tmp/web.tar.gz" -C "$tmp/site"
if [ ! -f "$tmp/site/index.html" ]; then
  echo "Archivio senza index.html: non aggiorno."
  exit 1
fi

rm -rf "$DIR"/*
cp -a "$tmp/site/." "$DIR/"
if [ -n "$new_etag" ]; then
  echo "$new_etag" > "$ETAG_FILE"
fi
echo "Sito aggiornato: $(date)"
