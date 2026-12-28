#!/bin/bash
# Skriver site/sitemap.xml: listen over hjemmesidens sider til søgemaskiner. Kør den, når en side er ændret eller ny.
#   ./Scripts/lav-sitemap.sh          skriver listen
#   ./Scripts/lav-sitemap.sh --tjek   ændrer intet, men siger til, hvis listen er forældet (bruges af udgiv-side.sh)
# Datoen er den dag, siden sidst blev ændret i git. Sider med noindex kommer ikke med.
set -euo pipefail
cd "$(dirname "$0")/.."
VAERT=https://baymow.com
TJEK=""; [ "${1:-}" = "--tjek" ] && TJEK=1
fejl=0
sig() { echo "FEJL: $1" >&2; fejl=1; }

# Nye sider tæller med, når listen skrives. Ved udgivelse tæller kun det, der er med i git, for kun det bliver sendt.
sider() { git ls-files -- 'site/*.html'; [ -n "$TJEK" ] || git ls-files --others --exclude-standard -- 'site/*.html'; }

linjer=""
while read -r fil; do
  grep -q '<meta name="robots" content="noindex">' "$fil" && continue
  sti="/${fil#site/}"; sti="${sti%.html}"; sti="${sti%index}"
  [ "$sti" = / ] || sti="${sti%/}"
  grep -q '<title>..*</title>' "$fil" || sig "$fil mangler en titel."
  grep -q '<meta name="description" content="..*">' "$fil" || sig "$fil mangler en beskrivelse."
  grep -qF "<link rel=\"canonical\" href=\"$VAERT$sti\">" "$fil" || sig "$fil mangler linjen canonical med $VAERT$sti."
  [ "$sti" = /oversigt ] || grep -qF "href=\"$sti\"" site/oversigt.html || sig "$fil mangler et punkt i site/oversigt.html."
  if [ -n "$(git status --porcelain -- "$fil")" ]; then dato=$(date +%F); else dato=$(git log -1 --format=%cs -- "$fil"); fi
  linjer="$linjer  <url><loc>$VAERT$sti</loc><lastmod>$dato</lastmod></url>"$'\n'
done < <(sider | sort -u)
[ "$fejl" = 0 ] || exit 1

liste="<?xml version=\"1.0\" encoding=\"UTF-8\"?>
<!-- Skrives af Scripts/lav-sitemap.sh. Ret den ikke i hånden -->
<urlset xmlns=\"http://www.sitemaps.org/schemas/sitemap/0.9\">
$(printf '%s' "$linjer" | LC_ALL=C sort)
</urlset>"

if [ -z "$TJEK" ]; then
  printf '%s\n' "$liste" > site/sitemap.xml; echo "Skrevet: site/sitemap.xml ($(grep -c '<loc>' site/sitemap.xml) sider)"
elif [ "$liste" != "$(cat site/sitemap.xml 2>/dev/null)" ]; then
  echo "FEJL: site/sitemap.xml er forældet. Kør ./Scripts/lav-sitemap.sh, og commit ændringen." >&2; exit 1
fi
