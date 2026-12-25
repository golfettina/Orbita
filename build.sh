#!/bin/bash
set -eu
cd "$(dirname "$0")"
bundle=${BUNDLE:-Orbita.app}
if ! command -v go >/dev/null 2>&1; then
  echo "Install Go 1.26 (https://go.dev/dl/) to build the bundled monitor." >&2
  exit 1
fi
app="$bundle/Contents"
sign_identity=${ORBITA_CODESIGN_IDENTITY:--}
sparkle_archive=${ORBITA_SPARKLE_ARCHIVE:-}
update_key=${ORBITA_UPDATE_PUBLIC_KEY:-}
personal_update=${ORBITA_PERSONAL_UPDATE:-0}
[[ "$personal_update" == 0 || "$personal_update" == 1 || "$personal_update" == 2 ]] || exit 1
# Mode 2 is a separate, manually enrolled local-use profile. No unsigned
# update archives, no trust in arbitrary feeds, and no package updates.
if [[ "$personal_update" == 2 ]]; then
  [[ -n "$update_key" && -n "$sparkle_archive" && "$sign_identity" == "-" ]] || {
    echo "Local personal updates require the verified Sparkle archive, a release public key, and ad-hoc local code signing." >&2
    exit 1
  }
fi
if [[ "$personal_update" == 1 ]]; then
  [[ -n "$update_key" && -n "$sparkle_archive" && "$sign_identity" == "Apple Development: "* ]] || {
    echo "Personal updates require the verified Sparkle archive, a release public key, and a local Apple Development identity." >&2
    exit 1
  }
fi
if [[ -n "$update_key" ]]; then
  [[ -n "$sparkle_archive" && ( "$personal_update" == 1 || "$personal_update" == 2 || "$sign_identity" == "Developer ID Application: "* ) ]] || {
    echo "Public automatic updates require the verified Sparkle archive and a Developer ID Application identity." >&2
    exit 1
  }
  python3 - "$update_key" <<'PYKEY'
import base64, sys
key = sys.argv[1]
decoded = base64.b64decode(key, validate=True)
assert len(decoded) == 32 and any(decoded) and base64.b64encode(decoded).decode() == key, "Invalid Sparkle public key"
PYKEY
fi
swift_flags=()
sign_options=()
[[ "$sign_identity" == "-" ]] || sign_options=(--options runtime --timestamp)
if [[ "$personal_update" == 1 ]]; then sign_options=(--options runtime --timestamp=none); fi
if [[ -n "$sparkle_archive" ]]; then
  sparkle_sha=34940e60a4f8a0b1c3bcbb8a6ecc15a0708b55d0b667e9a3bfc732df354bb89e
  [[ "$(shasum -a 256 "$sparkle_archive" | awk '{print $1}')" == "$sparkle_sha" ]] || {
    echo "Sparkle archive does not match the pinned official 2.11.0 SHA-256." >&2
    exit 1
  }
  extraction=$(mktemp -d)
  trap 'rm -rf "$extraction"' EXIT
  tar -xf "$sparkle_archive" -C "$extraction"
  framework="$app/Frameworks/Sparkle.framework"
  [[ ! -e "$framework" ]] || { echo "Use a fresh BUNDLE for a Sparkle build." >&2; exit 1; }
  mkdir -p "$app/Frameworks" "$app/Resources"
  ditto "$extraction/Sparkle.framework" "$framework"
  cp "$extraction/LICENSE" "$app/Resources/Sparkle-LICENSE.txt"
  swift_flags=(-F "$app/Frameworks" -framework Sparkle -Xlinker -rpath -Xlinker '@executable_path/../Frameworks')
fi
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
<key>CFBundleShortVersionString</key><string>0.26.0</string>
<key>CFBundleVersion</key><string>26</string>
<key>OrbitaMoleVersion</key><string>1.78.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
if [[ -n "$update_key" ]]; then
  plist="$app/Info.plist"
  feed=https://github.com/golfettina/Orbita/releases/latest/download/appcast.xml
  if [[ "$personal_update" == 2 ]]; then
    feed=https://github.com/golfettina/Orbita/releases/download/personal-updates/appcast-personal.xml
  fi
  /usr/libexec/PlistBuddy -c "Add :SUFeedURL string $feed" "$plist"
  /usr/libexec/PlistBuddy -c "Add :SUPublicEDKey string $update_key" "$plist"
  /usr/libexec/PlistBuddy -c 'Add :SUVerifyUpdateBeforeExtraction bool true' "$plist"
  /usr/libexec/PlistBuddy -c 'Add :SURequireSignedFeed bool true' "$plist"
  /usr/libexec/PlistBuddy -c 'Add :SURequireFeedBundleIdentifier bool true' "$plist"
  /usr/libexec/PlistBuddy -c 'Add :SUSignedFeedFailureExpirationInterval integer 0' "$plist"
  /usr/libexec/PlistBuddy -c 'Add :SUAllowsPackageUpdates bool false' "$plist"
  /usr/libexec/PlistBuddy -c 'Add :SUEnableAutomaticChecks bool true' "$plist"
  /usr/libexec/PlistBuddy -c 'Add :SUAllowsAutomaticUpdates bool true' "$plist"
  if [[ "$personal_update" != 0 ]]; then
    /usr/libexec/PlistBuddy -c 'Add :SUAutomaticallyUpdate bool true' "$plist"
  else
    /usr/libexec/PlistBuddy -c 'Add :SUAutomaticallyUpdate bool false' "$plist"
  fi
fi
clang -fobjc-arc -c Sensors.m -o Sensors.o
swiftc "$@" ${swift_flags[@]+"${swift_flags[@]}"} -module-cache-path /private/tmp/moleSwift main.swift Activity.swift Files.swift Monitor.swift DiskIndex.swift UpdateChecker.swift MenuBar.swift PageSwipe.swift Sensors.o -o "$app/MacOS/Orbita"
if test -f Orbita.icns; then cp Orbita.icns "$app/Resources/"; fi
if [[ -n "$sparkle_archive" && "$sign_identity" != "-" ]]; then
  current="$framework/Versions/Current"
  for component in "$current/Autoupdate" "$current/Updater.app" "$current"/XPCServices/*.xpc; do
    codesign --force --sign "$sign_identity" "${sign_options[@]}" --preserve-metadata=entitlements "$component"
  done
  codesign --force --sign "$sign_identity" "${sign_options[@]}" "$framework/Versions/B"
fi
codesign --force --sign "$sign_identity" ${sign_options[@]+"${sign_options[@]}"} "$bundle"
codesign --verify --deep --strict "$bundle"
