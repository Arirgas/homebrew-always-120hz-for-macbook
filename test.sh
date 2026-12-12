#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
flags=(-swift-version 5 -target arm64-apple-macos14.0 -warnings-as-errors)
xcrun swiftc "${flags[@]}" Sources/Cadence.swift Tests/LogicTest.swift -o "$tmp/LogicTest"
"$tmp/LogicTest"
xcrun swiftc "${flags[@]}" Sources/{Language,Power}.swift Tests/PowerTest.swift -o "$tmp/PowerTest"
"$tmp/PowerTest"
xcrun swiftc "${flags[@]}" Sources/{Cadence,Display,RefreshModel,Language,Power}.swift Tests/LifecycleTest.swift -o "$tmp/LifecycleTest"
"$tmp/LifecycleTest"
if [[ "${1:-}" == "--display" ]]; then
    xcrun swiftc "${flags[@]}" -O Sources/{Cadence,Display}.swift Tests/DisplayTest.swift -o "$tmp/DisplayTest"
    "$tmp/DisplayTest"
fi

if [[ "${1:-}" == "--power" ]]; then
    xcrun swiftc "${flags[@]}" -O Sources/{Cadence,Display,Power}.swift Tests/PowerDisplayTest.swift -o "$tmp/PowerDisplayTest"
    "$tmp/PowerDisplayTest"
fi
