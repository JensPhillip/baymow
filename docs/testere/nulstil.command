#!/bin/bash
# Nulstiller Baymow mellem to testere, så velkomsten starter forfra. Virker kun på Mac-brugeren "test", så
# ejerens egne valg i Baymow aldrig kan blive slettet ved en fejl.
if [ "$(id -un)" != "test" ]; then
  echo "Denne fil virker kun, når du er logget ind som brugeren test. Intet er ændret."
  exit 1
fi
killall Baymow 2>/dev/null
sleep 1
defaults delete dk.jpmag.baymow 2>/dev/null
open -a Baymow
echo "Baymow er nulstillet. Du kan lukke dette vindue."
