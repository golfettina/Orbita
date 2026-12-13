#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -f "$tmp/Store.swift" "$tmp/check"; rmdir "$tmp"' EXIT
sed '/^extension Controller/,$d' Activity.swift > "$tmp/Store.swift"
swiftc -module-cache-path /private/tmp/moleSwift "$tmp/Store.swift" Tests/ActivityTests.swift -o "$tmp/check"
"$tmp/check"
