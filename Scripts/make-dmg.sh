#!/bin/bash
# Bygger installationsfilen build/Baymow-<version>.dmg: Baymow.app og en genvej til Programmer.
#
#   ./Scripts/make-dmg.sh
#
# Med et "Developer ID Application"-certifikat og en gemt notariseringsprofil notariseres filen også, så den kan
# åbnes på enhver Mac uden advarsel:
#
#   xcrun notarytool store-credentials baymow-notary --apple-id <apple-id> --team-id <team-id>
#   NOTARY_PROFILE=baymow-notary ./Scripts/make-dmg.sh
#
# Uden det virker filen kun på Mac'er, der kender udviklercertifikatet (fx din egen).
#
#   ./Scripts/make-dmg.sh --deling
#
# Laver build/deling/Baymow-<version>.dmg til at dele uden et Apple-medlemskab. Appen signeres ad hoc, så udviklerens
# mailadresse ikke står i den. Navnet står kun som ejer ("© 2026 …") i "Om Baymow" og COPYRIGHT.txt (AP-95). Modtageren skal selv tillade den (docs/HENT.md). Stopper, hvis der er
# personlige spor i filen.
set -euo pipefail
cd "$(dirname "$0")/.."

./Scripts/build-app.sh >/dev/null
VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" Resources/Info.plist)

if [ "${1:-}" = "--deling" ]; then
  DMG="build/deling/Baymow-$VERSION.dmg"
  mkdir -p build/deling
  staging=$(mktemp -d)
  trap 'rm -rf "$staging"' EXIT
  ditto --noextattr --norsrc build/Baymow.app "$staging/Baymow.app"
  # Brug programmet, som det kom fra compileren. En ny signatur oven på den gamle lader udviklerens navn og mail stå skjult
  # i filen. strip -S fjerner compilerens noter, som indeholder stien til udviklerens mappe.
  export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
  rm -rf "$staging/Baymow.app/Contents/_CodeSignature"
  cp "$(swift build -c release --arch arm64 --show-bin-path)/Baymow" "$staging/Baymow.app/Contents/MacOS/Baymow"
  strip -S "$staging/Baymow.app/Contents/MacOS/Baymow"
  codesign --force --sign - "$staging/Baymow.app"
  codesign --verify --strict --deep "$staging/Baymow.app"
  if codesign -dvv "$staging/Baymow.app" 2>&1 | grep -q '^Authority='; then
    echo "Stoppet: appen er stadig signeret med et navn." >&2; exit 1
  fi
  # Udviklerens navn, mail (fra certifikatet og git) og brugermappe må ikke stå nogen steder i det, der deles.
  traces=("$HOME" "$(git config user.email || true)" "$(git config user.name || true)")
  while read -r mail; do traces+=("$mail"); done < <(security find-identity -v -p codesigning | grep -oE '[^" ]+@[^" ]+' | sort -u || true)
  for trace in "${traces[@]}"; do
    [ -n "$trace" ] || continue
    if ! TRACE="$trace" python3 - "$staging/Baymow.app" <<'PY'
import os, sys
spor, ejer = os.environ["TRACE"], "© 2026 Jens Phillip Magnussen"
for mappe, _, filer in os.walk(sys.argv[1]):
    for fil in filer:
        data = open(os.path.join(mappe, fil), "rb").read()
        for kode in ("utf-8", "utf-16-le", "utf-16-be"):  # ejerlinjen er tilladt, alt andet ikke
            if spor.encode(kode) in data.replace(ejer.encode(kode), b""): sys.exit(1)
PY
    then echo "Stoppet: der er personlige spor i appen." >&2; exit 1; fi
  done
  ln -s /Applications "$staging/Programmer"
  cp LICENSE "$staging/LICENSE.txt"; cp COPYRIGHT.md "$staging/COPYRIGHT.txt"
  rm -f "$DMG"
  hdiutil create -quiet -volname "Baymow $VERSION" -srcfolder "$staging" -fs HFS+ -format UDZO "$DMG"
  (cd build/deling && shasum -a 256 "$(basename "$DMG")" > "$(basename "$DMG").sha256")
  echo "Bygget: $DMG ($(du -h "$DMG" | cut -f1)) · uden mailadresse · IKKE godkendt af Apple"
  cat "$DMG.sha256"
  exit 0
fi
DMG="build/Baymow-$VERSION.dmg"
IDENTITY=$(codesign -dvv build/Baymow.app 2>&1 | sed -n 's/^Authority=//p' | head -1 || true)
# Certifikatets SHA-1 er entydigt, også når navnet er det samme i flere nøgleringe.
HASH=$(security find-identity -v -p codesigning | grep -F "\"$IDENTITY\"" | awk '{print $2}' | head -1)

staging=$(mktemp -d)
ditto build/Baymow.app "$staging/Baymow.app"
ln -s /Applications "$staging/Programmer"
cp LICENSE "$staging/LICENSE.txt"
rm -f "$DMG"
hdiutil create -quiet -volname "Baymow $VERSION" -srcfolder "$staging" -fs HFS+ -format UDZO "$DMG"
rm -rf "$staging"
timestamp="--timestamp=none"; [[ "$IDENTITY" == Developer\ ID\ Application* ]] && timestamp="--timestamp"
codesign --force "$timestamp" --sign "${HASH:-$IDENTITY}" "$DMG"
echo "Bygget: $DMG ($(du -h "$DMG" | cut -f1)) · signeret med: $IDENTITY"

if [[ "$IDENTITY" == Developer\ ID\ Application* ]] && [ -n "${NOTARY_PROFILE:-}" ]; then
  xcrun notarytool submit "$DMG" --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple "$DMG"
  spctl --assess --type open --context context:primary-signature --verbose "$DMG"
  echo "Notariseret og klar til udgivelse."
else
  echo "IKKE notariseret: kræver et Developer ID-certifikat og NOTARY_PROFILE. Filen er kun til test på egne Mac'er."
fi
