#!/bin/bash
# Sender main til GitHub – men kun når alt er committet, og ./Scripts/check.sh er grøn.
set -uo pipefail
cd "$(dirname "$0")/.."
if [ -n "$(git status --porcelain)" ]; then
  echo "Ikke sendt: der er ændringer, som ikke er committet."; git status --short | head; exit 1
fi
if ! ./Scripts/check.sh > /tmp/baymow-push-check.log 2>&1; then
  echo "Ikke sendt: check.sh er ikke grøn:"; grep -E "FEJL" /tmp/baymow-push-check.log; exit 1
fi
# Er noget lavet af andre, skal beskeden sige, at de har accepteret docs/BIDRAGSVILKAAR.md (AP-95).
EJER=$(git config user.email); mangler=0
while IFS=$'\t' read -r id navn mail; do
  andre=$(git log -1 --format=%B "$id" | grep -i '^Co-authored-by:' | grep -viE "@anthropic\.com>|$EJER|\+JensPhillip@users\.noreply\.github\.com" || true)
  case "$mail" in "$EJER"|*+JensPhillip@users.noreply.github.com) [ -z "$andre" ] && continue; navn="${andre#*: }" ;; esac
  git log -1 --format=%B "$id" | grep -qE '^Vilkaar-accepteret: .+, version [0-9]+' && continue
  echo "Ikke sendt: $navn har lavet $id, men beskeden mangler linjen \"Vilkaar-accepteret: <navn på GitHub>, version <nummer>\"."; mangler=1
done < <(git log --format='%h%x09%an%x09%ae' "${BAYMOW_FRA:-origin/main}..HEAD")
[ "$mangler" = 0 ] || exit 1
if [ -n "${BAYMOW_KUN_VIS:-}" ]; then echo "Klar til at sende."; exit 0; fi
git push
