#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
root="$PWD"
: "${ORBITA_SPARKLE_ARCHIVE:?Set ORBITA_SPARKLE_ARCHIVE to the pinned official archive}"
: "${ORBITA_PERSONAL_OUTPUT:?Set ORBITA_PERSONAL_OUTPUT to a fresh absolute output directory}"
[[ "$ORBITA_PERSONAL_OUTPUT" == /* && ! -e "$ORBITA_PERSONAL_OUTPUT" ]]
[[ "$(git status --porcelain)" == "" ]] || { echo 'Build from a clean, committed checkout.' >&2; exit 1; }
[[ "$(shasum -a 256 "$ORBITA_SPARKLE_ARCHIVE" | awk '{print $1}')" == '34940e60a4f8a0b1c3bcbb8a6ecc15a0708b55d0b667e9a3bfc732df354bb89e' ]] || { echo 'Sparkle checksum mismatch.' >&2; exit 1; }
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$ORBITA_PERSONAL_OUTPUT"
tar -xf "$ORBITA_SPARKLE_ARCHIVE" -C "$work"
account=orbita-personal-fixed
key=$("$work/bin/generate_keys" --account "$account" -p)
ORBITA_PERSONAL_UPDATE=2 ORBITA_CODESIGN_IDENTITY=- ORBITA_UPDATE_PUBLIC_KEY="$key" BUNDLE="$work/Orbita.app" bash "$root/build.sh"
app="$work/Orbita.app"
plist="$app/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Add :OrbitaBuildCommit string $(git rev-parse HEAD)" "$plist"
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$plist")
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
archive="$ORBITA_PERSONAL_OUTPUT/Orbita-$version-personal.zip"
ditto -c -k --sequesterRsrc --keepParent "$app" "$archive"
"$work/bin/generate_appcast" --account "$account" --download-url-prefix 'https://github.com/golfettina/Orbita/releases/download/personal-updates/' --maximum-deltas 0 -o "$ORBITA_PERSONAL_OUTPUT/appcast-personal.xml" "$ORBITA_PERSONAL_OUTPUT"
sig=$("$work/bin/sign_update" --account "$account" -p "$archive")
"$work/bin/sign_update" --account "$account" --verify "$archive" "$sig"
"$work/bin/sign_update" --account "$account" --verify "$ORBITA_PERSONAL_OUTPUT/appcast-personal.xml"
(cd "$ORBITA_PERSONAL_OUTPUT" && shasum -a 256 "$(basename "$archive")" appcast-personal.xml > SHA256SUMS.txt)
echo "Reviewed source: $(git rev-parse HEAD)"
echo "Prepared signed personal artifacts: $ORBITA_PERSONAL_OUTPUT"
