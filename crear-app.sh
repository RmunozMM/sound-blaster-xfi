#!/bin/bash
# Compila y arma "build/XFi Sonido.app".
set -euo pipefail
cd "$(dirname "$0")"
swift build -c release
app="build/XFi Sonido.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "$(swift build -c release --show-bin-path)/XFiSonido" "$app/Contents/MacOS/"
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>XFi Sonido</string>
  <key>CFBundleIdentifier</key><string>cl.rmunoz.xfisonido</string>
  <key>CFBundleExecutable</key><string>XFiSonido</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.3</string>
  <key>LSMinimumSystemVersion</key><string>14.4</string>
  <key>LSUIElement</key><true/>
  <key>NSAudioCaptureUsageDescription</key>
  <string>XFi Sonido toma el audio del Mac para mejorarlo y enviarlo a la X-Fi. No graba ni guarda nada.</string>
</dict></plist>
PLIST
# Con un certificado propio macOS recuerda los permisos entre compilaciones.
identidad=$(security find-identity -v -p codesigning | awk '/Apple Development/{print $2; exit}')
codesign --force --sign "${identidad:--}" "$app"
echo "Lista: $app"

# "./crear-app.sh instalar" la deja en Aplicaciones, donde la encuentra Spotlight.
if [ "${1:-}" = "instalar" ]; then
  rm -rf "/Applications/XFi Sonido.app"
  cp -R "$app" "/Applications/XFi Sonido.app"
  echo "Instalada en /Applications"
fi
