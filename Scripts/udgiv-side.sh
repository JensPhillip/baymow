#!/bin/bash
# Lægger hjemmesiden (site/) på https://baymow.com. Kræver brugerens ja og en konto på Vercel, som er logget ind på denne Mac.
# Kun filer, der er med i git, bliver sendt. Der er ingen kobling til GitHub: et bidrag fra andre kan aldrig ændre siden af sig selv.
set -euo pipefail
cd "$(dirname "$0")/.."
# Kontoens navn ligger kun på denne Mac: git config baymow.vercelkonto <navn>
KONTO=$(git config --get baymow.vercelkonto || true)
[ -n "$KONTO" ] || { echo "FEJL: kontoen på Vercel er ikke valgt. Skriv: git config baymow.vercelkonto <navn>"; exit 1; }
mappe=$(mktemp -d); trap 'rm -rf "$mappe"' EXIT
git ls-files site | while read -r fil; do mkdir -p "$mappe/$(dirname "$fil")"; cp "$fil" "$mappe/$fil"; done
export NO_COLOR=1
if ! svar=$(vercel link --yes --cwd "$mappe/site" --project baymow --scope "$KONTO" 2>&1); then
  echo "$svar"; echo "FEJL: kunne ikke finde projektet på Vercel. Siden er ikke ændret."; exit 1
fi
vercel deploy --prod --yes --cwd "$mappe/site" --scope "$KONTO"
