#!/bin/sh
# Aggiorna il sito web sul Raspberry.
# Lo chiama cron ogni 5 minuti: scarica l'archivio nuovo dalla release GitHub.
set -e

URL="https://github.com/GiuseppePastena23/dispensabile-app/releases/download/web-latest/web.tar.gz"
DIR="/home/peppe/spesa/flutter-web"
SUM_FILE="/home/peppe/spesa/flutter-web.sha"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

curl -fsSL "$URL" -o "$tmp/web.tar.gz"
tar -tzf "$tmp/web.tar.gz" >/dev/null

new_sum="$(sha256sum "$tmp/web.tar.gz" | awk '{print $1}')"
old_sum="$(cat "$SUM_FILE" 2>/dev/null || true)"
if [ "$new_sum" = "$old_sum" ]; then
  echo "Nessuna modifica al sito."
  exit 0
fi

mkdir "$tmp/site"
tar -xzf "$tmp/web.tar.gz" -C "$tmp/site"
if [ ! -f "$tmp/site/index.html" ]; then
  echo "Archivio senza index.html: non aggiorno."
  exit 1
fi

rm -rf "$DIR"/*
cp -a "$tmp/site/." "$DIR/"
echo "$new_sum" > "$SUM_FILE"
echo "Sito aggiornato: $(date)"
