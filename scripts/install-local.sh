#!/bin/bash
# Keep an offline tap with just this cask and its versioned archive. No GitHub remote.
set -euo pipefail
cd "$(dirname "$0")/.."
command -v brew >/dev/null || { echo "Homebrew is required." >&2; exit 1; }
export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 HOMEBREW_NO_ANALYTICS=1
tap="always-120hz-local/always-120hz"
local_repo="$HOME/Library/Application Support/Always 120Hz for MacBook/LocalTap"
target="$HOME/Applications"
version="$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)"
archive="Archives/always-120hz-$version.tar.gz"
if grep -q 'macOS.zip' Casks/always-120hz.rb; then
    archive="Archives/Always-120Hz-for-MacBook-$version-macOS.zip"
fi
test -f "$archive"
expected="$(awk -F'"' '/^  sha256 /{print $2}' Casks/always-120hz.rb)"
actual="$(shasum -a 256 "$archive" | cut -d' ' -f1)"
[[ "$expected" = "$actual" ]] || { echo "The archive checksum does not match the cask." >&2; exit 1; }
if [[ -e "$target/Always 120Hz for MacBook.app" ]] && ! brew list --cask --versions always-120hz >/dev/null 2>&1; then
    echo "An unmanaged copy exists in $target. Quit it and move it aside first." >&2
    exit 1
fi
if [[ -L "$local_repo" || ( -e "$local_repo" && ! -f "$local_repo/.git/always-120hz-local" ) ]]; then
    echo "Refusing to overwrite an unrelated local repository." >&2
    exit 1
fi
mkdir -p "$local_repo/Archives" "$local_repo/Casks" "$target"
if [[ ! -d "$local_repo/.git" ]]; then
    git -C "$local_repo" init -q -b main
    touch "$local_repo/.git/always-120hz-local"
fi
cp "$archive" "$local_repo/$archive"
cp Casks/always-120hz.rb "$local_repo/Casks/"
git -C "$local_repo" add "$archive" Casks/always-120hz.rb
if ! git -C "$local_repo" diff --cached --quiet; then
    git -C "$local_repo" -c user.name="Always 120Hz for MacBook local build" -c user.email=build@always-120hz.invalid \
        -c commit.gpgsign=false commit -qm "Always 120Hz for MacBook $version"
fi
if brew tap | grep -Fxq "$tap"; then
    folder="$(brew --repository "$tap")"
    [[ "$(git -C "$folder" remote get-url origin)" = "$local_repo" ]] || {
        echo "This tap name already points to another repository." >&2; exit 1
    }
    git -C "$folder" pull --ff-only
else
    brew tap "$tap" "$local_repo"
fi
brew install --cask --appdir="$target" "$tap/always-120hz"
codesign --verify --strict "$target/Always 120Hz for MacBook.app"
echo "Installed $target/Always 120Hz for MacBook.app"
