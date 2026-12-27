# Sådan hjælper du

Tak, fordi du vil gøre Baymow bedre. Baymow er lavet til mennesker med ordblindhed, og den bliver bedst, når de, der
bruger den, er med til at forme den.

**Stavefejl er velkomne.** Mange, der bruger Baymow, er ordblinde. Skriv, som du plejer – også her på siden. Hold
tonen venlig, og brug et almindeligt sprog uden fagord.

Der er to måder at hjælpe på. Du behøver ikke kunne programmere.

---

## 1. Uden at programmere

### Prøv Baymow, og fortæl, hvad du oplever
Det er det vigtigste af alt. Du kan [hente en prøveudgave](docs/HENT.md) uden at programmere. Er noget svært at finde? Læses noget forkert? Mangler du noget? Skriv det.

### Meld en fejl
Brug skemaet [Meld en fejl](https://github.com/JensPhillip/baymow/issues/new?template=fejl.yml). Skriv:

- hvad du gjorde (fx "markerede en tekst i Word og trykkede ⌃⌥S"),
- hvad der skete,
- hvad du havde ventet.

**Skriv aldrig den tekst, du fik læst op, hvis den er privat.** Skriv i stedet et lignende eksempel.

Du må gerne vedhæfte Baymows logfil. Den indeholder ikke din tekst – kun hvad Baymow gjorde, fx "teksten blev hentet"
eller "stemmen startede". Du finder den i Finder: tryk ⇧⌘G, og skriv `~/Library/Logs/Baymow/`.

### Et ord læses forkert
Det er en af de vigtigste fejl at finde. En stemme, der lyder godt, men siger noget forkert, er en fejl. Meld ordet
med skemaet [Meld en fejl](https://github.com/JensPhillip/baymow/issues/new?template=fejl.yml), og vælg "Et ord
eller tal læses forkert". Skriv, hvad der stod, hvad stemmen sagde, og hvordan det skulle lyde.

### Foreslå en idé
Brug skemaet [Foreslå en idé](https://github.com/JensPhillip/baymow/issues/new?template=ide.yml). Det bedste forslag
fortæller, hvad du gerne vil kunne, og hvorfor – ikke nødvendigvis hvordan det skal bygges.

### Andre ting, du kan gøre
- **Afprøv Baymow i et program, der ikke står på listen** (fx Slack eller Pages), og fortæl, om det virker.
- **Fortæl om Baymow** til andre, der har glæde af at få tekst læst op.

---

## 2. Med kode

Baymow er en Mac-app skrevet i Swift. Appen, koden og projektets dokumenter er på dansk.

### Kom i gang
Du skal bruge en Mac med Apple Silicon, macOS 14 eller nyere og Xcode.

```bash
./Scripts/fetch-vendor.sh
```

```bash
./Scripts/check.sh
```

```bash
./Scripts/build-app.sh --install
```

`check.sh` bygger, kører alle tests og kontrollerer reglerne nedenfor. **Den skal slutte med "ALT GRØNT"**, før du
sender en ændring.

### Sådan er Baymow bygget op

| Del | Mappe | Hvad den gør |
|---|---|---|
| **Kernen** | `Sources/BaymowCore/` | Genvej → markeret tekst → oplæsning. Ændres kun med vilje. |
| **Stemmer** | `Sources/BaymowKit/Engines/` | Stemmerne, der læser op. |
| **Funktioner** | `Sources/BaymowKit/Features/<Navn>/` | Alt det ekstra: stavehjælp, mail, tekst fra skærmen … |
| **Brugerflade** | `Sources/BaymowKit/UI/` | Hovedvinduet, afspilleren, velkomsten. |
| **Tests** | `Tests/` | `BaymowCoreTests` er kernens kontrakt. `BaymowKitTests` resten. |

Læs mere i [docs/PROJEKTPLAN.md](docs/PROJEKTPLAN.md), afsnit 1–4. Hvad der er færdigt, og hvad der er i gang, står i
[docs/STATUS.md](docs/STATUS.md).

### En ny funktion
1. **Skriv først en idé** med skemaet, før du bygger noget stort, så vi kan aftale det. Baymow skal forblive enkel.
2. **Egen mappe** under `Sources/BaymowKit/Features/`, med egne tests.
3. **Slået fra som standard.** Med funktionen slået fra opfører Baymow sig nøjagtigt som før – skriv en test, der
   viser det.
4. **Rør ikke kernen**, hvis det kan undgås. Skal kernen ændres, kræver det et nyt afsnit i
   [docs/KERNEAENDRINGER.md](docs/KERNEAENDRINGER.md) – ellers afviser `check.sh` ændringen. Fejler en test i
   `Tests/BaymowCoreTests/`, er ændringen forkert; ret ikke testen.

### Regler, der ikke må brydes
`check.sh` kontrollerer de fleste af dem.

- **Brugerens tekst bliver i hukommelsen.** Den må aldrig skrives til disk, logfiler, `print` eller fejlbeskeder.
- **Intet internet uden et bevidst tryk.** Kun filer på `Scripts/network-allowlist.txt` må bruge netværk. En ny
  linje dér skal aftales. Hjælp via internet er et tilvalg, aldrig en stille reserve.
- **Eksamenstilstand gælder alt.** Al AI og alt internet – også i nye funktioner – skal spørge
  `ExamGate.permits(...)` lige før kaldet og have sin egen `ExamFeature`.
- **Ingen lyd efter stop.** Efter `stop()` eller et nyt `speak()` må en stemme ikke sende flere hændelser fra det
  forrige kald.
- **Dansk tekst forberedes først.** Al dansk tekst går gennem `DanishTextNormalizer`, før den når en stemme.
- **Hovedtråden er til brugerfladen.** Tilgængelighed, oplæsning og hentning kører ved siden af.
- **Brugerfladen er på dansk** og følger designprincipperne i planens afsnit 3: billede før ord, flag ved sprog,
  "Hør"-knapper, korte sætninger.
- **Ingen ny afhængighed** uden aftale.

### Færdig betyder målt
At koden kompilerer, betyder ikke, at den virker.

- **Logik:** tests. Se `FakeEngine` i `Tests/BaymowCoreTests/CoreContractTests.swift`.
- **Oplæsning:** stemmetesten i `tools/stemmetest/` (36 sætninger kontrolleret med talegenkendelse).
- **Udseende:** `swift run Baymow --render-ui <mappe>` laver skærmbilleder af vinduerne i lyst og mørkt.
- **Lyd:** skriv, hvordan andre kan lytte efter det, du har ændret.

### Send din ændring
1. Lav din egen kopi af projektet på GitHub ("Fork"), og lav en gren til ændringen.
2. Kør `./Scripts/check.sh` til "ALT GRØNT".
3. Send en "Pull request". Skriv kort, hvad du har ændret, hvordan du har kontrolleret det, og hvad du ikke har kunnet
   kontrollere.
4. Sæt kryds ved [vilkårene for bidrag](docs/BIDRAGSVILKAAR.md). Uden det kan ændringen ikke komme med.

Bruger du en AI-assistent til at kode, så lad den læse [CLAUDE.md](CLAUDE.md) først. Den samler reglerne.

### Gode første opgaver

Opgaverne ligger på GitHub. Hver af dem viser, hvad der sker i dag, hvad der skal ske, og hvor du begynder.

- [Små opgaver med kode](https://github.com/JensPhillip/baymow/issues?q=is%3Aissue+is%3Aopen+label%3A%22good+first+issue%22): lær Baymow
  at læse "10 min.", "s. 14", "5. jan." og "2 dl" rigtigt, eller gør velkomsten bedre.
- [Opgaver uden kode](https://github.com/JensPhillip/baymow/issues?q=is%3Aissue+is%3Aopen+label%3A%22help+wanted%22): find ord, der læses
  forkert, eller prøv Baymow i et nyt program.

Skriv en kommentar på opgaven, hvis du tager den, så to ikke laver det samme.

Vil du bygge noget større? "Læs en hel fil" (idé I5) og "egne udtaleord" (idé I10) står i
[planen](docs/PROJEKTPLAN.md). Skriv en idé først, så vi kan aftale det.

---

## In English

Contributions in English are welcome. The app's interface is Danish (it is made for Danish readers with dyslexia),
and so are the code comments and documents, but you can write issues and pull requests in English.

- **No coding needed:** try Baymow, report bugs (especially words or numbers read aloud incorrectly), suggest ideas.
  Never paste private text you had read aloud – use a similar example. The log file in `~/Library/Logs/Baymow/`
  contains no user text and can be attached.
- **Code:** run `./Scripts/check.sh` until it ends with "ALT GRØNT" (all green). New features go in their own folder
  under `Sources/BaymowKit/Features/`, are off by default and have their own tests. The core (`Sources/BaymowCore/`)
  changes only deliberately, with an entry in `docs/KERNEAENDRINGER.md`.
- **Hard rules:** the user's text never touches disk, logs or error messages; no network access without a deliberate
  click (and only from files in `Scripts/network-allowlist.txt`); every AI or internet call asks `ExamGate.permits`
  first (exam mode); no events from a speech engine after `stop()`.
- Please open an idea issue before building something large. AI coding assistants should read
  [CLAUDE.md](CLAUDE.md) first.
- **Terms:** you transfer the rights in your contribution to Baymow's owner, who may also sell it, and you may still use it yourself. You must be 18. Please read the
  [contributor terms](docs/BIDRAGSVILKAAR.md#contributor-terms-for-baymow) and accept them in your pull request.

## Vilkår

Baymow tilhører Jens Phillip Magnussen og er åben under **GNU General Public License version 3 eller senere**. [Se, hvad det betyder](COPYRIGHT.md).

Kommer din kode, tekst eller tegning med i Baymow, får Baymows ejer rettighederne til den og må også sælge den. Du må stadig selv
bruge det, du har lavet, og du bliver nævnt, hvis du vil. Du får ikke penge for det, heller ikke hvis Baymow en dag tjener penge. For et
logo gælder noget særligt. Du skal være fyldt 18 år. [Læs vilkårene](docs/BIDRAGSVILKAAR.md), og sig ja til dem, før du sender noget.

Fejl og idéer, du skriver til os, må vi bruge frit, og dem må alle sende. Er der kode, tegninger eller længere tekst med, gælder vilkårene.

Navnet Baymow og logoet må ikke bruges til andre udgaver. [Se, hvad du må](docs/NAVN-OG-LOGO.md).
