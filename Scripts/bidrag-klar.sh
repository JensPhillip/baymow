#!/bin/bash
# Har alle bag et bidrag sagt ja til docs/BIDRAGSVILKAAR.md? Køres, før et bidrag fra andre flettes ind. Læser kun fra GitHub.
#   ./Scripts/bidrag-klar.sh <nummer på pull request>
# BAYMOW_REPO=ejer/projekt bruger et andet projekt. BAYMOW_PR_JSON=<fil> bruger en gemt pull request (til afprøvning).
set -euo pipefail
cd "$(dirname "$0")/.."
NR="${1:?Brug: ./Scripts/bidrag-klar.sh <nummer>}"
VERSION=$(sed -n 's/^Version \([0-9]*\).*/\1/p' docs/BIDRAGSVILKAAR.md | head -1)
REPO="${BAYMOW_REPO:-JensPhillip/baymow}"
if [ -n "${BAYMOW_PR_JSON:-}" ]; then DATA=$(cat "$BAYMOW_PR_JSON"); else
  DATA=$(gh pr view "$NR" --repo "$REPO" --json author,body,comments,commits); fi
DATA="$DATA" VERSION="$VERSION" EJER="${REPO%%/*}" python3 - <<'PY'
import json, os, re, sys
d, version, ejer = json.loads(os.environ["DATA"]), os.environ["VERSION"], os.environ["EJER"].lower()
ja = re.compile(rf"(jeg accepterer bidragsvilkårene|i accept the contributor terms),? version {version}\b", re.I)
kryds = re.compile(rf"^\s*[-*] \[x\] .*?(bidragsvilkårene|contributor terms).*?version {version}\b", re.I | re.M)
forfatter = d["author"]["login"].lower()
def egne(tekst):  # ikke citater og ikke skjulte kommentarer
    return "\n".join(l for l in re.sub(r"<!--.*?-->", "", tekst or "", flags=re.S).splitlines() if not l.lstrip().startswith(">"))
sagt_ja = {forfatter} if kryds.search(egne(d["body"])) else set()
sagt_ja |= {c["author"]["login"].lower() for c in d["comments"] if c.get("author") and ja.search(egne(c["body"]))}
folk, ukendte, ai = {forfatter}, set(), set()
for commit in d["commits"]:
    for a in commit["authors"]:
        if a.get("email", "").endswith("@anthropic.com"): ai.add(a.get("name") or "AI")  # et værktøj, ikke en person
        elif a.get("login"): folk.add(a["login"].lower())
        else: ukendte.add(a.get("name") or "uden navn")
mangler = sorted(folk - sagt_ja - {ejer})
for navn in sorted(folk - {ejer}): print(("  ja      " if navn in sagt_ja else "  MANGLER ") + navn)
for navn in sorted(ai): print(f"  AI      {navn} (står der, hvad den er brugt til?)")
for navn in sorted(ukendte): print(f"  UKENDT  {navn} (har ingen GitHub-konto på ændringen – spørg, hvem det er)")
if mangler or ukendte: sys.exit(f"\nIKKE KLAR: Alle skal sige ja til bidragsvilkårene, version {version}, før bidraget må flettes ind.")
print(f"\nKLAR: Alle har sagt ja til version {version}. Skriv det i beskeden, når bidraget flettes ind.")
PY
