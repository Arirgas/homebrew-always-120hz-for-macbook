SHELL := /bin/bash
.PHONY: app test package

# Only the Swift sources, this Makefile and resources are required in the Homebrew archive.
app:
	@set -euo pipefail; \
	out="$${ALWAYS120_BUILD_DIR:-build}"; \
	mkdir -p "$$out"; out="$$(cd "$$out" && pwd)"; \
	app="$$out/Always 120Hz for MacBook.app"; \
	tmp="$$(mktemp -d "$$out/build.XXXXXX")"; \
	trap 'rm -rf "$$tmp"' EXIT; \
	base="$$tmp/Always 120Hz for MacBook.app/Contents"; \
	mkdir -p "$$base/MacOS" "$$base/Resources" "$$tmp/Always120Hz.iconset"; \
	xcrun swiftc -swift-version 5 -target arm64-apple-macos14.0 -O -whole-module-optimization Sources/*.swift -o "$$base/MacOS/Always120Hz"; \
	xcrun swiftc -target arm64-apple-macos14.0 Tools/Icon.swift -o "$$tmp/icon"; \
	"$$tmp/icon" "$$tmp/Always120Hz.iconset"; \
	iconutil -c icns -o "$$base/Resources/Always120Hz.icns" "$$tmp/Always120Hz.iconset"; \
	cp Resources/Info.plist "$$base/Info.plist"; \
	plutil -lint "$$base/Info.plist"; \
	codesign --force --sign - --options runtime --timestamp=none "$$tmp/Always 120Hz for MacBook.app"; \
	codesign --verify --strict --verbose=2 "$$tmp/Always 120Hz for MacBook.app"; \
	if [[ -e "$$app" ]]; then \
	    if [[ -L "$$app" || ! -f "$$app/Contents/Info.plist" || "$$(plutil -extract CFBundleIdentifier raw "$$app/Contents/Info.plist")" != "app.pulse120.macos" ]]; then \
	        echo "Refusing to overwrite an unrelated file at $$app" >&2; exit 1; \
	    fi; \
	    mv "$$app" "$$tmp/previous.app"; \
	fi; \
	mv "$$tmp/Always 120Hz for MacBook.app" "$$app" || { if [[ -d "$$tmp/previous.app" ]]; then mv "$$tmp/previous.app" "$$app"; fi; exit 1; }; \
	echo "$$app"

test:
	./test.sh

package:
	./scripts/package.sh
