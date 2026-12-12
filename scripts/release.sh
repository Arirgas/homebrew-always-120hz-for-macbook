#!/bin/bash
# Only --submit contacts Apple's submission API. Never publish to a Git remote.
set -euo pipefail
if [[ $# != 2 || ( "$1" != --submit && "$1" != --stage ) ]]; then
    echo "Usage: $0 --submit|--stage path/to/signed.zip" >&2
    exit 2
fi
input="$(cd "$(dirname "$2")" && pwd)/$(basename "$2")"
cd "$(dirname "$0")/.."
version="$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
name="Always-120Hz-for-MacBook-$version-macOS.zip"
if [[ -f "Archives/$name" ]]; then
    echo "A binary for $version already exists. Verify it or increment the version." >&2
    exit 1
fi
mkdir -p build Archives Casks
tmp="$(mktemp -d "$PWD/build/release.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
cp "$input" "$tmp/$name"
mkdir -p "$tmp/input" "$tmp/output"
ditto -x -k "$tmp/$name" "$tmp/input"
app="$tmp/input/Always 120Hz for MacBook.app"
./scripts/check-app.sh "$app" --before-notarization
if [[ "$1" == --submit ]]; then
    : "${NOTARY_PROFILE:?Set NOTARY_PROFILE to your notarytool keychain profile name}"
    hash="$(shasum -a 256 "$tmp/$name" | cut -d' ' -f1)"
    run="build/notary/$hash"
    mkdir -p "$run"
    if [[ ! -s "$run/submission.json" ]]; then
        xcrun notarytool submit "$tmp/$name" --keychain-profile "$NOTARY_PROFILE" --no-wait \
            --output-format json > "$tmp/submission.json"
        mv "$tmp/submission.json" "$run/submission.json"
    fi
    id="$(plutil -extract id raw "$run/submission.json")"
    echo "Apple submission $id"
    xcrun notarytool wait "$id" --keychain-profile "$NOTARY_PROFILE" --timeout 20m
    xcrun notarytool log "$id" --keychain-profile "$NOTARY_PROFILE" > "$run/log.json"
    status="$(plutil -extract status raw "$run/log.json")"
    echo "Apple status $status. See $run/log.json"
    [[ "$status" == Accepted ]] || exit 1
    [[ "$(plutil -extract sha256 raw "$run/log.json" | tr '[:upper:]' '[:lower:]')" == "$hash" ]] || {
        echo "Apple log and submitted ZIP do not match." >&2; exit 1
    }
    xcrun stapler staple "$app"
fi
./scripts/check-app.sh "$app"
ditto -c -k --keepParent "$app" "$tmp/output/$name"
ditto -x -k "$tmp/output/$name" "$tmp/unpacked"
./scripts/check-app.sh "$tmp/unpacked/Always 120Hz for MacBook.app"
checksum="$(shasum -a 256 "$tmp/output/$name" | cut -d' ' -f1)"
sed -e "s/@VERSION@/$version/g" -e "s/@SHA256@/$checksum/g" scripts/binary-cask.template > "$tmp/always-120hz.rb"
mv "$tmp/output/$name" "Archives/$name"
mv "$tmp/always-120hz.rb" Casks/always-120hz.rb
echo "Prepared Archives/$name and Casks/always-120hz.rb locally."
