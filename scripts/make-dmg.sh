#!/bin/bash
# Crea "dist/Gestionale Spese.dmg" per installare l'app su un altro Mac.
#
# Uso:
#   ./scripts/make-dmg.sh
#
# L'app nel DMG funziona su Mac Apple Silicon e Intel (macOS 14 o successivo).
# Al termine restano solo i file del progetto e il DMG: .build e la .app temporanea vengono eliminate.

set -euo pipefail

cd "$(dirname "$0")/.."
APP_NAME="Gestionale Spese"
APP="dist/$APP_NAME.app"
DMG="dist/$APP_NAME.dmg"

UNIVERSAL=1 KEEP_BUILD=0 ./scripts/build-app.sh --no-install
codesign --verify --deep --strict "$APP"

echo "▸ Creazione DMG…"
STAGING="$(mktemp -d)"
trap 'rm -rf "$STAGING"' EXIT
chmod 755 "$STAGING"
mv "$APP" "$STAGING/"
ln -s /Applications "$STAGING/Applications"
hdiutil create -volname "$APP_NAME" -srcfolder "$STAGING" -fs HFS+ -format UDZO -ov "$DMG" >/dev/null
hdiutil verify -quiet "$DMG"

echo "✓ Creato $DMG ($(du -h "$DMG" | cut -f1 | tr -d ' '))"
