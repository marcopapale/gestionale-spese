#!/bin/bash
# Compila Gestionale Spese e crea "Gestionale Spese.app".
#
# Uso:
#   ./scripts/build-app.sh            # compila e installa in ~/Applications
#   ./scripts/build-app.sh --no-install   # crea solo dist/Gestionale Spese.app
#   KEEP_BUILD=1 ./scripts/build-app.sh   # non cancella la cartella .build (ricompilazioni più veloci)
#   UNIVERSAL=1 ./scripts/build-app.sh    # compila per Mac Apple Silicon e Intel (usato da make-dmg.sh)
#
# Per risparmiare spazio su disco, al termine la cartella .build viene eliminata.

set -euo pipefail

cd "$(dirname "$0")/.."
ROOT="$(pwd)"
APP_NAME="Gestionale Spese"
EXEC_NAME="GestionaleSpese"
BUNDLE_ID="local.gestionalespese.app"
VERSION="$(git describe --tags --always 2>/dev/null || echo 1.0)"
DIST="$ROOT/dist"
APP="$DIST/$APP_NAME.app"

INSTALL=1
for arg in "$@"; do
  case "$arg" in
    --no-install) INSTALL=0 ;;
  esac
done

echo "▸ Compilazione (release)…"
BUILD_ARGS=(-c release --product "$EXEC_NAME")
if [ "${UNIVERSAL:-0}" = "1" ]; then
  BUILD_ARGS+=(--arch arm64 --arch x86_64)
fi
swift build "${BUILD_ARGS[@]}"
BIN="$(swift build "${BUILD_ARGS[@]}" --show-bin-path)/$EXEC_NAME"

echo "▸ Creazione bundle .app…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/$EXEC_NAME"

# Icona
if [ -f "$ROOT/Resources/AppIcon.png" ]; then
  ICONSET="$(mktemp -d)/AppIcon.iconset"
  mkdir -p "$ICONSET"
  for size in 16 32 128 256 512; do
    sips -z $size $size "$ROOT/Resources/AppIcon.png" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
    sips -z $((size*2)) $((size*2)) "$ROOT/Resources/AppIcon.png" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
  done
  iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
  rm -rf "$(dirname "$ICONSET")"
fi

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>$APP_NAME</string>
  <key>CFBundleDisplayName</key><string>$APP_NAME</string>
  <key>CFBundleExecutable</key><string>$EXEC_NAME</string>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleDevelopmentRegion</key><string>it</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.finance</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
</dict>
</plist>
PLIST

# Firma locale (ad-hoc): basta per usarla sul proprio Mac
codesign --force --deep --sign - "$APP" >/dev/null 2>&1 || true

if [ "$INSTALL" = "1" ]; then
  mkdir -p "$HOME/Applications"
  rm -rf "$HOME/Applications/$APP_NAME.app"
  cp -R "$APP" "$HOME/Applications/"
  # Solo la .app temporanea: in dist può esserci anche il DMG.
  rm -rf "$APP"
  rmdir "$DIST" 2>/dev/null || true
  echo "✓ Installata in ~/Applications/$APP_NAME.app"
else
  echo "✓ Creata in $APP"
fi

if [ "${KEEP_BUILD:-0}" != "1" ]; then
  rm -rf "$ROOT/.build"
  echo "✓ Cartella .build rimossa per liberare spazio"
fi
