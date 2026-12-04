#!/bin/bash
# Installs (or updates) Human Typer on a Mac:
#   curl -fsSL https://raw.githubusercontent.com/luukasemil11-web/human-typer/main/install-mac.sh | bash
#
# Files downloaded with curl aren't marked as "from the internet", so macOS
# opens the app straight away without the "Open Anyway" step.
set -euo pipefail

URL="https://github.com/luukasemil11-web/human-typer/releases/download/latest/HumanTyper-mac.zip"
DEST="/Applications"
[ -w "$DEST" ] || DEST="$HOME/Applications"
mkdir -p "$DEST"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "Downloading Human Typer…"
curl -fsSL "$URL" -o "$TMP/HumanTyper.zip"
ditto -x -k "$TMP/HumanTyper.zip" "$TMP"

pkill -x HumanTyper 2>/dev/null || true
rm -rf "$DEST/Human Typer.app"
mv "$TMP/Human Typer.app" "$DEST/"

# Each build has a new signature, so an old Accessibility entry would silently
# stop working. Clear it; the app asks again the first time you press Start.
tccutil reset Accessibility io.github.luukasemil11-web.humantyper >/dev/null 2>&1 || true

echo "Installed to $DEST/Human Typer.app"
open "$DEST/Human Typer.app"
