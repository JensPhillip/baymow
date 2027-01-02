#!/bin/zsh
# pak.sh <mappe fra omlaeg.py>: laver build/stemmer/plapre-4-nano-baymow-1.tar.bz2, som Baymow henter. Skriver kontrolsummen.
# Kontrolsummen skal stå i DownloadableVoice.catalog. Lægges kun på nettet efter brugerens ja.
set -euo pipefail
cd "$(dirname "$0")/../.."
name=plapre-4-nano-baymow-1; out=build/stemmer; work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
mkdir -p "$out" "$work/$name"
for f in lm_main.int8.onnx lm_flow.onnx encoder.onnx decoder.onnx text_conditioner.onnx vocab.json token_scores.json; do cp "$1/$f" "$work/$name/"; done
cp tools/plapre4/LICENS.txt "$work/$name/"
# Pakken er offentlig: ingen stier eller brugernavne fra denne Mac.
if grep -rlaE "/Users/|/private/|/var/folders|/$(id -un)/|$(id -F)" "$work/$name"; then echo "FEJL: filerne ovenfor nævner denne Mac"; exit 1; fi
find "$work" -exec touch -t 202701020000 {} +
chmod -R u=rwX,go=rX "$work/$name"
COPYFILE_DISABLE=1 tar --no-xattrs --no-mac-metadata --uid 0 --gid 0 --uname root --gname wheel -cjf "$out/$name.tar.bz2" -C "$work" "$name"
shasum -a 256 "$out/$name.tar.bz2"; echo "$(( $(stat -f %z "$out/$name.tar.bz2") / 1000000 )) MB"
