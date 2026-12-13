#!/bin/bash
set -eu
cd "$(dirname "$0")"
bundle=${BUNDLE:-Orbita.app}
if ! command -v go >/dev/null 2>&1; then
  echo "Install Go 1.26 (https://go.dev/dl/) to build the bundled monitor." >&2
  exit 1
fi
app="$bundle/Contents"
mkdir -p "$app"/{Resources,MacOS}
cp -R Web Vendor "$app/Resources/"
engine="$PWD/$app/Resources/Vendor/bin/status-go"
case "$app" in /*) engine="$app/Resources/Vendor/bin/status-go";; esac
(cd Sources && go build -mod=readonly -trimpath -o "$engine" ./cmd/status)
python3 Localizations/build.py "$app/Resources/Web"
/bin/rm -rf "$app/Resources/Web/Textures"
/bin/rm -f "$app/Resources/Web/planet.js" "$app/Resources/Web/textures.js"
cat > "$app/Info.plist" <<PLIST
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Orbita</string>
<key>CFBundleDevelopmentRegion</key><string>it</string>
<key>CFBundleLocalizations</key><array><string>it</string><string>en</string></array>
<key>CFBundleName</key><string>Orbita</string>
<key>CFBundleDisplayName</key><string>Orbita</string>
<key>CFBundleIdentifier</key><string>local.orbita.mac</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleIconFile</key><string>Orbita</string>
<key>CFBundleVersion</key><string>22</string>
<key>OrbitaMoleVersion</key><string>1.77.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
clang -fobjc-arc -c Sensors.m -o Sensors.o
swiftc "$@" -module-cache-path /private/tmp/moleSwift main.swift Activity.swift Files.swift Monitor.swift DiskIndex.swift UpdateChecker.swift MenuBar.swift PageSwipe.swift Sensors.o -o "$app/MacOS/Orbita"
if test -f Orbita.icns; then cp Orbita.icns "$app/Resources/"; fi
codesign --force --sign - "$bundle"
