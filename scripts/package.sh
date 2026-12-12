#!/bin/bash
# Refresh the locally built source package in this tap. No account, release upload or credentials.
set -euo pipefail
cd "$(dirname "$0")/.."
version="$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
if [[ -e "Archives/Always-120Hz-for-MacBook-$version-macOS.zip" ]]; then
    echo "Binary release already prepared. Increment the version first." >&2
    exit 1
fi
mkdir -p Archives Casks
archive="Archives/always-120hz-$version.tar.gz"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
base="always-120hz-$version"
mkdir -p "$work/$base"
cp -R Makefile Resources LICENSE Sources Tools "$work/$base/"
find "$work/$base" -type f -name '.DS_Store' -delete
COPYFILE_DISABLE=1 tar -czf "$archive" -C "$work" "$base"
checksum="$(shasum -a 256 "$archive" | cut -d' ' -f1)"
sed -e "s/@VERSION@/$version/g" -e "s/@SHA256@/$checksum/g" scripts/cask.template > Casks/always-120hz.rb
echo "Prepared $archive and Casks/always-120hz.rb"
