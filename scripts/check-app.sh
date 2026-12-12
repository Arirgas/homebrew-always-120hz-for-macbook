#!/bin/bash
# Check the bundle in place. Never launch, sign or change it.
set -euo pipefail
app="${1:?Usage: check-app.sh APP [--before-notarization]}"
info="$(dirname "$0")/../Resources/Info.plist"
test -d "$app" && test ! -L "$app" || exit 1
for key in CFBundleIdentifier CFBundleShortVersionString CFBundleVersion; do
    expected="$(plutil -extract "$key" raw "$info")"
    actual="$(plutil -extract "$key" raw "$app/Contents/Info.plist")"
    [[ "$expected" == "$actual" ]] || { echo "Unexpected $key" >&2; exit 1; }
done
lipo "$app/Contents/MacOS/Always120Hz" -verify_arch arm64
requirement='anchor apple generic and identifier "app.pulse120.macos" and certificate leaf[field.1.2.840.113635.100.6.1.13] exists and certificate 1[field.1.2.840.113635.100.6.2.6] exists'
codesign --verify --strict --verbose=2 -R="$requirement" "$app"
if [[ "${2:-}" != --before-notarization ]]; then
    xcrun stapler validate "$app"
    spctl --assess --type execute --verbose=2 "$app"
    syspolicy_check distribution "$app"
fi
