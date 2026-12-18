#!/bin/bash
# Crea "dist/Gestionale Spese.dmg" per installare l'app su un altro Mac.
#
# Uso:
#   ./scripts/make-dmg.sh
#
# L'app nel DMG funziona su Mac Apple Silicon e Intel (macOS 14 o successivo).
# La finestra (sfondo, icone grandi) viene preparata dal Finder: per qualche secondo si apre da sola e,
# la prima volta, macOS può chiedere il permesso di controllare il Finder.
# Al termine restano solo i file del progetto e il DMG: .build e la .app temporanea vengono eliminate.

set -euo pipefail

cd "$(dirname "$0")/.."
APP_NAME="Gestionale Spese"
APP="dist/$APP_NAME.app"
DMG="dist/$APP_NAME.dmg"

UNIVERSAL=1 KEEP_BUILD=0 ./scripts/build-app.sh --no-install
codesign --verify --deep --strict "$APP"

echo "▸ Creazione DMG…"
WORK="$(mktemp -d)"
DEVICE=""
cleanup() {
  if [ -n "$DEVICE" ]; then hdiutil detach -quiet -force "$DEVICE" || true; fi
  rm -rf "$WORK"
}
trap cleanup EXIT

STAGING="$WORK/volume"
mkdir -p "$STAGING/.background"
chmod 755 "$STAGING"
swift scripts/dmg-background.swift "$WORK"
tiffutil -cathidpicheck "$WORK/background.png" "$WORK/background@2x.png" -out "$STAGING/.background/background.tiff" 2>/dev/null
mv "$APP" "$STAGING/"
ln -s /Applications "$STAGING/Applicazioni"

# Immagine scrivibile, su cui il Finder salva la disposizione della finestra.
# Il Finder riconosce i dischi dal nome: ne serve uno unico, nel caso un altro DMG dell'app sia già aperto.
TEMP_NAME="GestionaleSpese-$$"
hdiutil create -volname "$TEMP_NAME" -srcfolder "$STAGING" -fs HFS+ -format UDRW "$WORK/rw.dmg" >/dev/null 2>&1
ATTACHED="$(hdiutil attach -readwrite -noverify -noautoopen "$WORK/rw.dmg")"
DEVICE="$(echo "$ATTACHED" | awk '/^\/dev\/disk/ {print $1; exit}')"
MOUNT="/Volumes/$TEMP_NAME"
[ -d "$MOUNT" ] || { echo "✗ Volume temporaneo non montato" >&2; exit 1; }

# Contenuto 680x380 (come lo sfondo) più 28 px di barra del titolo
osascript - "$TEMP_NAME" "$APP_NAME.app" <<'APPLESCRIPT' >/dev/null
on run {diskName, appFile}
  with timeout of 60 seconds
    tell application "Finder"
      set vol to disk diskName
      open vol
      set w to container window of vol
      set current view of w to icon view
      set toolbar visible of w to false
      set statusbar visible of w to false
      set pathbar visible of w to false
      set bounds of w to {300, 160, 980, 568}
      set opts to icon view options of w
      set arrangement of opts to not arranged
      set icon size of opts to 128
      set text size of opts to 13
      set background picture of opts to file ".background:background.tiff" of vol
      set position of item appFile of vol to {180, 195}
      set position of item "Applicazioni" of vol to {500, 195}
      update vol without registering applications
      delay 2
      close w
    end tell
  end timeout
end run
APPLESCRIPT

# Il Finder scrive .DS_Store con un po' di ritardo
for _ in $(seq 1 20); do [ -s "$MOUNT/.DS_Store" ] && break; sleep 0.5; done
[ -s "$MOUNT/.DS_Store" ] || { echo "✗ Il Finder non ha salvato la disposizione della finestra" >&2; exit 1; }
# Se sul Mac che crea il DMG è attiva "Mostra barra dei pannelli", il Finder la salva nella finestra: la spegniamo.
# (Chi apre il DMG la vede comunque se ha attivato quella preferenza nel proprio Finder: un DMG non può nasconderla.)
python3 - "$MOUNT/.DS_Store" <<'PYTHON'
import plistlib, re, sys
path = sys.argv[1]
data = bytearray(open(path, "rb").read())
start = data.index(b"bwspblob") + 12
size = int.from_bytes(data[start - 4:start], "big")
plist = bytes(data[start:start + size])
settings = plistlib.loads(plist)
if settings.get("ShowTabView"):
    settings["ShowTabView"] = False
    # Stessa lunghezza: nel plist binario "vero" (0x09) diventa "falso" (0x08).
    candidates = [plist[:m.start()] + b"\x08" + plist[m.end():] for m in re.finditer(b"\x09", plist)]
    def matches(candidate):
        try:
            return plistlib.loads(candidate) == settings
        except Exception:
            return False
    data[start:start + size] = next(c for c in candidates if matches(c))
    open(path, "r+b").write(data)
PYTHON
# Icona del volume: va aggiunta ora, perché il Finder la elimina mentre prepara la finestra
cp "$MOUNT/$APP_NAME.app/Contents/Resources/AppIcon.icns" "$MOUNT/.VolumeIcon.icns"
SetFile -a C "$MOUNT"
rm -rf "$MOUNT/.fseventsd"
sync
diskutil rename "$MOUNT" "$APP_NAME" >/dev/null
for _ in 1 2 3 4 5; do hdiutil detach -quiet "$DEVICE" && { DEVICE=""; break; }; sleep 2; done
[ -z "$DEVICE" ] || { echo "✗ Impossibile espellere il volume temporaneo" >&2; exit 1; }

hdiutil convert "$WORK/rw.dmg" -format UDZO -imagekey zlib-level=9 -ov -o "$DMG" >/dev/null 2>&1
hdiutil verify -quiet "$DMG"

echo "✓ Creato $DMG ($(du -h "$DMG" | cut -f1 | tr -d ' '))"
