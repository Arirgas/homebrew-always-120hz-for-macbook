#!/bin/bash
# Verify the tap without updating it. macOS may contact Apple when checking a release.
set -euo pipefail
cd "$(dirname "$0")/.."
version="$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
base="always-120hz-$version"
archive="Archives/$base.tar.gz"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
binary="Archives/Always-120Hz-for-MacBook-$version-macOS.zip"
template="scripts/cask.template"
package="$archive"
if [[ -f "$binary" ]]; then
    template="scripts/binary-cask.template"
    package="$binary"
fi
checksum="$(shasum -a 256 "$package" | cut -d' ' -f1)"
sed -e "s/@VERSION@/$version/g" -e "s/@SHA256@/$checksum/g" "$template" > "$tmp/always-120hz.rb"
diff -u Casks/always-120hz.rb "$tmp/always-120hz.rb"
if [[ -f "$binary" ]]; then
    ditto -x -k "$binary" "$tmp/release"
    ./scripts/check-app.sh "$tmp/release/Always 120Hz for MacBook.app"
fi
mkdir -p "$tmp/expected/$base" "$tmp/unpacked"
cp -R Makefile Resources LICENSE Sources Tools "$tmp/expected/$base/"
find "$tmp/expected" -type f -name '.DS_Store' -delete
tar -xzf "$archive" -C "$tmp/unpacked"
diff -rq "$tmp/expected" "$tmp/unpacked"
echo "Verified Always 120Hz for MacBook $version, the cask, SHA-256 and source files."
./test.sh
