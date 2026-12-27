#!/bin/bash
# Laver Resources/Baymow.icns, programmets ikon, ud fra tegningen i Sources/BaymowKit/Features/AppIcon/GooseLogo.swift.
# Kør den kun, når tegningen er ændret.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ -z "${DEVELOPER_DIR:-}" ] && [ -d /Applications/Xcode.app/Contents/Developer ]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
swift build
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
"$(swift build --show-bin-path)/Baymow" --render-icon "$work/Baymow.iconset"
iconutil --convert icns --output Resources/Baymow.icns "$work/Baymow.iconset"
echo "Lavet: Resources/Baymow.icns ($(du -h Resources/Baymow.icns | cut -f1))"
