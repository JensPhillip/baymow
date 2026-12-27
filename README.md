<img src="site/img/ikon-180.png" width="96" alt="Baymows logo: gåsen. To hvide citationstegn som øjne og et orange næb.">

# Baymow

Baymow læser tekst højt på din Mac. Den er lavet til mennesker med ordblindhed og til alle, der har lettere ved at
lytte end at læse. Den er gratis, og alle må se og ændre koden.

![Kort film uden lyd: En tekst bliver markeret, man trykker på tasterne kontrol, alternativ og S, og Baymow læser teksten op. Det ord, der læses, bliver gult, og Baymows gås taler med.](docs/billeder/baymow.gif)

**Markér → tryk ⌃⌥S → lyt.** Det virker i næsten alle programmer: Safari, Chrome, Mail, Word, Noter, PDF'er og
mange flere. En lille afspiller lader dig sætte på pause, skifte hastighed og starte forfra.

> Se og hør mere på [baymow.com](https://baymow.com).
>
> Baymow er under udvikling. Du kan [hente en prøveudgave](docs/HENT.md) eller bygge den selv.
> **Vi mangler folk, der vil finde ord, den læser forkert.** Du behøver ikke kunne programmere:
> [Sådan hjælper du](CONTRIBUTING.md).

## Det, Baymow kan

Du bestemmer selv, hvad Baymow skal kunne. Slå hver del til eller fra, lige som du vil. Er du i tvivl, kan du starte med et
eksempel: Skole, Studie, Arbejde eller Bare læse op. Du kan altid ændre det under Indstillinger.

<img src="docs/billeder/velkomst.png" width="520" alt="Baymows velkomst med spørgsmålet Hvad skal Baymow kunne? Øverst fire eksempler: Skole, Studie, Arbejde og Bare læse op. Nedenunder en kontakt til hver del.">

Du vælger også selv, hvordan Baymow ser ud. Den enkle gås er standard.

<img src="docs/billeder/ikoner.png" width="420" alt="De tre ikoner, du kan vælge mellem: Gåsen, Den store gås og Diskret.">

Oplæsningen er altid slået til. Resten kan slås til og fra.

| Funktion | Sådan | Bruger internet? |
|---|---|---|
| 🔊 **Læs op** – markeret tekst, dansk og engelsk | ⌃⌥S | Nej |
| 👁️ **Følg med** – vindue med stor skrift, eller et gult felt i teksten | Visning | Nej |
| 📷 **Tekst fra skærmen** – træk en firkant om tekst i billeder og PDF'er | ⌃⌥T | Nej |
| ✏️ **Skrivehjælp** – hør den sætning, du lige har skrevet | ⌃⌥L | Nej |
| 🔤 **Stavehjælp** – ret din egen tekst | ⌃⌥R | Kun hvis du vælger det |
| ✉️ **Mail-svar og sparring** – forslag til svar i Apple Mail | ⌃⌥M, ⌃⌥K | Ja, med din egen nøgle |
| 🎓 **Eksamenstilstand** – spærrer al AI og alt internet | Indstillinger | – |
| 🖱️ **Knapper på skærmen** – brug Baymow med musen i stedet for tasterne | Indstillinger | Nej |
| ⏻ **Åbn, når Macen starter** | Start | Nej |

Alle tasterne kan skiftes.

## Det, Baymow lover

- **Rigtig oplæsning før flot stemme.** Tal, datoer, beløb, forkortelser og webadresser bliver læst, som man siger
  dem ("kl. 14.30" → "klokken fjorten tredive"). Oplæsningen kontrolleres med 36 faste testsætninger.
- **Din tekst bliver på din Mac.** Den tekst, du får læst op, sendes ingen steder hen og gemmes ikke – heller ikke i
  logfiler.
- **Intet internet uden dit valg.** Baymow bruger kun internettet, når du selv trykker "Hent" på en stemme, eller når
  du selv har slået hjælp via internet til (stavning eller mail) med din egen nøgle til ChatGPT eller Claude. Så står
  det tydeligt, hvad der sendes.
- **Eksamen er eksamen.** Med eksamenstilstand slået til bruger Baymow hverken AI eller internet. Spørg din skole, hvad du må bruge.

## Krav

- macOS 14 eller nyere på en Mac med Apple Silicon (M1 eller nyere).
- Lov under Systemindstillinger → Anonymitet & sikkerhed → Tilgængelighed, så Baymow kan se det, du markerer.
  Baymow viser dig vejen, første gang du starter den.
- Den bedste danske stemme er Apples **Sara (forbedret)**. Den er gratis, og Baymow hjælper dig med at hente den.

## Byg selv

Kræver Xcode. Kør disse tre kommandoer i Terminal fra projektets mappe:

```bash
./Scripts/fetch-vendor.sh
```

```bash
./Scripts/check.sh
```

```bash
./Scripts/build-app.sh --install
```

`fetch-vendor.sh` henter de færdigbyggede biblioteker (ca. 90 MB) og kontrollerer deres fingeraftryk.
`check.sh` bygger, kører alle tests og kontrollerer reglerne for privatliv og internet – den skal slutte med
"ALT GRØNT". `build-app.sh --install` lægger appen i Programmer.

## Vil du hjælpe?

Du behøver ikke kunne programmere. Afprøvning, idéer og fejlmeldinger er lige så vigtige som kode.
Læs [Sådan hjælper du](CONTRIBUTING.md).

- [Meld en fejl](https://github.com/JensPhillip/baymow/issues/new?template=fejl.yml)
- [Foreslå en idé](https://github.com/JensPhillip/baymow/issues/new?template=ide.yml)

## In English

Baymow is a free, open-source macOS app that reads selected text aloud, made for people with dyslexia. It focuses
on Danish (with English support): correct pronunciation of numbers, dates and abbreviations comes before a pretty
voice, and the text you read never leaves your Mac. Extra features (spelling help, writing help, OCR, mail replies)
are opt-in. A test build is available ([how to open it, in Danish](docs/HENT.md); not notarized by Apple). The app, the code comments and the project documents are in Danish, but contributions in English are
welcome – see [CONTRIBUTING.md](CONTRIBUTING.md#in-english).

## Licens

© 2026 Jens Phillip Magnussen. Baymow er fri software under **GNU General Public License version 3 eller senere** ([LICENSE](LICENSE)).
[Hvem ejer Baymow, og hvad må du?](COPYRIGHT.md)

Baymow bygger på andre frie projekter; de og deres licenser står i [docs/LICENSER.md](docs/LICENSER.md) og under
"Om Baymow" i appen.

Navnet Baymow og logoet hører ikke med til licensen: [Det må du bruge dem til](docs/NAVN-OG-LOGO.md). Vil du bidrage, så læs
[vilkårene for bidrag](docs/BIDRAGSVILKAAR.md).
