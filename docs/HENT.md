# Hent Baymow

Du kan hente en **prøveudgave**. Den er ikke færdig, og den kan have fejl. Fortæl os gerne om dem.

**Du skal bruge** en Mac med M1 eller nyere og macOS 14 eller nyere.

## Sådan gør du

1. Gå til [Baymows udgaver](https://github.com/JensPhillip/baymow/releases), og hent den øverste fil, der slutter på **.dmg**.
2. Åbn filen, og træk **Baymow** over på **Programmer**.
3. Åbn Baymow i Programmer. Din Mac siger nu nej. Det er, som det skal være. Luk beskeden – tryk ikke på "Flyt til papirkurv".
4. Åbn **Systemindstillinger**, og vælg **Anonymitet & sikkerhed**.
5. Rul ned til **Sikkerhed**, og tryk på **Åbn alligevel** ud for Baymow. Knappen er der i cirka en time, efter du prøvede at åbne den.
6. Skriv koden til din Mac.

Nu åbner Baymow og viser dig resten. Næste gang åbner den som alle andre programmer.

## Hvorfor siger min Mac nej?

Apple har ikke kontrolleret Baymow. Det kræver et betalt medlemskab, som projektet ikke har endnu.

Apple råder dig til kun at gøre det her med programmer, du stoler på. Det er et godt råd. Du kan
[se hele koden](https://github.com/JensPhillip/baymow), og du kan
[bygge Baymow selv](../README.md#byg-selv), hvis du hellere vil det. Er det skolens eller arbejdets Mac, så spørg dem først.

## Når der kommer en ny udgave

Træk den nye over den gamle. Din Mac beder dig så om at give lov igen:

1. Gør trin 3 til 6 igen.
2. Åbn **Systemindstillinger → Anonymitet & sikkerhed → Tilgængelighed**. Fjern Baymow med minus, og tilføj den igen med plus.

## Slet Baymow

Træk Baymow fra Programmer til papirkurven.

## For den nysgerrige

Ved siden af filen ligger dens fingeraftryk (`.sha256`). Du kan kontrollere, at din fil er den rigtige:

```bash
shasum -a 256 ~/Downloads/Baymow-*.dmg
```

Apples egen vejledning: [Åbn en Mac-app fra en ukendt udvikler](https://support.apple.com/da-dk/guide/mac-help/mh40616/mac).
