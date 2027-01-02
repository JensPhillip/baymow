# Baymow – projektplan

Version 2 · 16. november 2026. Projektet hed tidligere "Oplæser".

**Ny på projektet? Start her:**

1. Læs afsnit 1–4 i denne plan (ca. 10 minutter).
2. Læs `docs/STATUS.md`: hvad er færdigt, hvad er i gang, hvad venter på brugeren.
3. Kør `./Scripts/fetch-vendor.sh` og derefter `./Scripts/check.sh`. Alt skal være grønt, før du ændrer noget.
4. Tag den arbejdspakke, du har fået – eller den første ledige i tabellen i afsnit 6 – og læs kun den.
5. Løs pakken, kør `./Scripts/check.sh`, skriv en aflevering (afsnit 4), og opdatér `docs/STATUS.md`.

Planen er skrevet, så en udfører kan løse én arbejdspakke uden at kende projektets historie.
Målinger, fund og kilder bag beslutningerne står i `TEKNISK-VURDERING.md`. Ved tvivl gælder
brugerens seneste besked.

---

## 1. Målet

Baymow er en native macOS-app til mennesker med ordblindhed. Brugeren markerer tekst i et
vilkårligt program, trykker en global genvej (⌃⌥S), og teksten bliver læst højt af en stemme, der
er **til at forstå og siger det, der står**.

Prioritering, når hensyn kolliderer (øverst vinder):

1. **Korrekt og forståelig oplæsning.** En flot stemme, der siger noget forkert, er værre end en
   kedelig stemme, der siger det rigtige. Brugeren kan ikke selv kontrollere teksten – det er hele
   grunden til, at de bruger appen.
2. **Pålidelighed.** Genvejen virker hver gang, appen crasher ikke, tilstanden er aldrig uklar.
3. **Hastighed.** Ca. ét sekund fra tastetryk til første lyd for korte tekster.
4. **Privatliv.** Markeret tekst forlader ikke computeren, medmindre brugeren udtrykkeligt har
   valgt en cloud-stemme. Tekst gemmes aldrig på disk og skrives aldrig i logs.
5. **Enkelhed** for brugeren og i koden.

Brugerens seneste retningslinje (16. november 2026): *kernefunktionen skal være meget fleksibel,
men produktet vægter højest.* Fleksibilitet betyder her, at stemmemotoren kan skiftes ud – også
med en cloud-tjeneste – uden at røre resten af appen.

### Ikke en del af MVP'en

Oplæsningskø, ordfremhævning, stavehjælp, opsummeringer, mail/kalender, læsehistorik, login,
synkronisering, App Store, Intel-Macs, automatisk start ved login, pluginsystem.

---

## 2. Hvor projektet står

### Virker og er bekræftet

| Område | Status |
|---|---|
| Global genvej ⌃⌥S | Bekræftet af brugeren |
| Tekstindfangning i Safari og Electron-apps | Bekræftet af brugeren; 10–550 ms |
| Session: start, pause, stop, genstart, erstatning uden overlap | Automatiske tests; grundforløb bekræftet af brugeren |
| Flydende afspiller, menulinje, hovedvindue, indstillinger | Bygget; kun delvist set af brugeren |
| Dansk tekstforberedelse (tal, datoer, klokkeslæt, forkortelser) | 36 testsætninger består |
| Stemme-download med kontrolsum | Kørt for alvor |
| Signering med Apple Development-certifikat, installation i Programmer | Virker |

### Stemmen (løst 17. november 2026: Sara (Enhanced), se AP-19)

| Stemme | Brugerens dom | Maskinmåling (36 sætninger) | Andet |
|---|---|---|---|
| Apple Sara (kompakt) | "Fin fallback, men ikke menneskelig" | 23 fejlfri, 2,5 % tegnfejl | Øjeblikkelig, ingen licens |
| **Apple Sara (Enhanced)** | **Valgt som hovedstemme (17. november)** | 27 fejlfri, 1,7 % tegnfejl | Øjeblikkelig, ingen licens; skal hentes |
| Apple Magnus (Enhanced) | Hørt; ikke valgt | 21 fejlfri, 4,1 % tegnfejl | Bestod ikke krav 1 |
| Piper talesyntese | "For mange fejl, næsten uforståelig" | 26 fejlfri, 1,9 % tegnfejl | Meget hurtig; GPL via espeak-ng |
| Plapre 3 (ONNX) | "God stemme, men fejl og langsom" | 9–15 fejlfri, 10–23 % tegnfejl | Gentager sætningsstumper |
| Røst v3 500m | "Den bedste" | Ikke målt | 2–7× for langsom på M3 |

**Vigtig lære:** Piper bestod maskinmålingen, men brugeren kan næsten ikke forstå den.
Talegenkendelse fanger forkerte og gentagne ord, men ikke om et menneske kan forstå stemmen.
Derfor er maskinmålingen et *nødvendigt* krav, mens brugerens lytning er det *afgørende*.

### Kendte mangler i den nuværende kode

- Chrome, Word, Google Docs og Preview er ikke afprøvet.
- Pause/fortsæt med en backend-stemme er kun afprøvet lydløst (`--player-selftest`), ikke af brugeren.
- Appen er i sin nuværende form bundet af GPL (espeak-ng er linket ind).
- Engelske ord i dansk tekst læses forkert af alle afprøvede lokale stemmer. Omstavning (AP-24) hjalp
  kun lidt; en stemme, der selv kan skifte sprog, er den realistiske løsning.

---

## 3. Arkitektur

Swift-pakke uden eksterne Swift-afhængigheder. `BaymowKit` indeholder al logik og UI;
`Baymow` er en tynd eksekverbar fil; `CSherpaOnnx` gør et C-bibliotek synligt for Swift.

```
Genvej ─▶ TextCaptureService ─▶ ReadingSessionManager ─▶ SpeechEngine ─▶ lyd
                                   │        ▲
                                   │        └── events: started / progress / finished / failed
                                   ├── LanguageDetectionService (dansk/engelsk)
                                   ├── TextChunker (sætningsbidder)
                                   ├── DanishTextNormalizer (tal → ord)
                                   └── VoiceCatalog ◀── SettingsStore, ModelDownloader
FloatingPlayer og MainWindow observerer ReadingSessionManager / SettingsStore.
DiagnosticsService logger hændelser uden tekst.
```

| Mappe | Fil | Ansvar |
|---|---|---|
| `Sources/BaymowCore/` | `ReadingSessionManager.swift` | Den ene aktive session og dens tilstand |
| `Sources/BaymowCore/` | `TextCaptureService.swift` | Markeret tekst via Accessibility, ellers ⌘C med gendannelse |
| `Sources/BaymowCore/` | `GlobalShortcutManager.swift` | Carbon-hotkey |
| `Sources/BaymowCore/` | `SpeechEngine.swift` | Protokollen, alle stemmemotorer opfylder |
| `Sources/BaymowCore/` | `VoiceCatalog.swift` | Installerede stemmer og valg af stemme |
| `Sources/BaymowCore/` | `LanguageDetectionService.swift` | Sproggenkendelse og `TextChunker` |
| `Sources/BaymowCore/` | `DanishTextNormalizer.swift` | Skriver dansk tekst, som den siges |
| `Sources/BaymowCore/` | `SettingsStore.swift`, `Models.swift` | Indstillinger (UserDefaults) og fælles typer |
| `Sources/BaymowCore/` | `DiagnosticsService.swift` | Lokal log uden brugerindhold |
| `Sources/BaymowCore/` | `PronunciationOverrides.swift` | Udskifter ord med en stavemåde, motoren udtaler rigtigt |
| `Sources/BaymowKit/Engines/` | `AppleSpeechEngine.swift` | macOS' egne stemmer |
| `Sources/BaymowKit/Engines/` | `SynthesisBackend.swift` | `SynthesisBackend`, `PCMOutput` og `BackendSpeechEngine` |
| `Sources/BaymowKit/Engines/` | `PCMPlayer.swift` | Fælles lydafspiller for alle backends |
| `Sources/BaymowKit/Engines/` | `PiperBackend.swift` | Piper via sherpa-onnx (laver kun lyd) |
| `Sources/BaymowKit/Engines/` | `ModelDownloader.swift` | Stemmer, der kan hentes; `VoiceStore` |
| `Sources/BaymowKit/UI/` | `AppShell.swift` | Livscyklus, menulinje, kobler tjenesterne sammen |
| `Sources/BaymowKit/UI/` | `FloatingPlayer.swift`, `MainWindow.swift` | Afspiller, beskeder, indstillinger, stemmebibliotek |
| `Sources/BaymowKit/Tools/` | `AccessibilityDiagnostics.swift`, `DeveloperTools.swift`, `LatencyProbe.swift` | Kommandolinjeværktøjer |
| `Sources/BaymowKit/Features/` | (findes ikke endnu) | Fremtidige funktioner, én undermappe pr. funktion |

### Kernen

**Kernen er MVP'en:** genvej → markeret tekst → session → stemme. Den er SwiftPM-målet `BaymowCore`
(`Sources/BaymowCore/`) med testmålet `BaymowCoreTests` (`Tests/BaymowCoreTests/`).

Afhængigheder må kun pege indad:

```
BaymowKit: Tools ─┐
           UI ────┼──▶ Engines ──▶ BaymowCore        Features ──▶ BaymowCore
                  └──────────────▶ BaymowCore        UI ──▶ Features
```

`BaymowCore` afhænger ikke af `BaymowKit`, og **compileren afviser det**: en kernefil, der importerer
`BaymowKit` eller bruger en type derfra, kan ikke bygges. Har kernen brug for noget udefra, defineres en
protokol i kernen, som `BaymowKit` opfylder – sådan som `SpeechEngine` gør for stemmemotorerne.

**Kernekontrakten** er den adfærd, der ikke må ændre sig ved et uheld. Hvert punkt har tests i
`Tests/BaymowCoreTests/` (K7 også i `DanishTextNormalizerTests.swift`):

| # | Kontrakt |
|---|---|
| K1 | Der er højst én session. En ny oplæsning erstatter den gamle uden overlap, og forsinkede events fra den gamle ignoreres |
| K2 | Pause, fortsæt, stop og start forfra virker fra enhver tilstand; efter stop og efter endt oplæsning kan teksten genstartes |
| K3 | Luk frigiver teksten: ingen session, intet sprog, ingen position |
| K4 | Tekst læses i hele sætningsbidder, i rækkefølge, uden at ord går tabt |
| K5 | Hastighed kan ændres undervejs og fortsætter fra det ord eller den sætning, der var nået; hastigheden holdes inden for 0,5–3,0 (hævet fra 2,0 med I3, 21. november 2026) |
| K6 | Sproget genkendes automatisk, kan tvinges i indstillingerne og kan skiftes for den aktuelle tekst |
| K7 | Dansk tekst forberedes, før den når motoren; engelsk tekst ændres ikke |
| K8 | Kun godkendte stemmer vælges automatisk; brugerens eget valg gælder altid; mangler der en stemme, får brugeren besked |
| K9 | Indstillinger overlever en genstart; standarderne er dansk, automatisk sprog, hastighed 1,0 og ⌃⌥S |
| K10 | Loggen indeholder aldrig oplæst tekst |

Fejler en test i `Tests/BaymowCoreTests/` efter din ændring, er det ændringen, der er forkert. Ret ikke testen.

**Bevidst kerneændring.** Kernen må gerne ændres – men kun med vilje. En ændring i en kernefil
kræver et nyt afsnit i `docs/KERNEAENDRINGER.md` (hvad, hvorfor, hvilke kontrakter, godkendt af).
`Scripts/check.sh` afviser kerneændringer uden sådan et afsnit. En arbejdspakke, der forventes at
røre kernen, siger det udtrykkeligt under "Kerne".

### Sådan tilføjes en ny funktion uden at røre kernen

Brug de faste udvidelsespunkter. Passer funktionen ikke i et af dem, så stop og spørg arkitekten.

| Du vil tilføje | Gør sådan | Rører kernen? |
|---|---|---|
| En ny stemme eller stemmemotor | Ny `SynthesisBackend` (efter AP-10) eller `SpeechEngine` i `Engines/`; registrér den i `AppShell` | Nej |
| En stemme, der kan hentes | Ny post i `DownloadableVoice.catalog` med SHA-256; `isApprovedDefault: false`, indtil stemmeporten er bestået | Nej |
| En cloud-tjeneste | Som stemmemotor, med `requiresNetwork = true`, filen tilføjet til `Scripts/network-allowlist.txt`, slået fra som standard | Nej |
| Noget, der følger oplæsningen (fx ordfremhævning, statistik) | Ny mappe i `Sources/BaymowKit/Features/`, som observerer `ReadingSessionManager`s `@Published`-felter (`state`, `progress`, `language`, `sourceAppName`) | Nej |
| En ny indstilling | Nyt felt i `SettingsStore` med en standardværdi, der giver uændret adfærd | Ja, lille – begrund i `KERNEAENDRINGER.md` |
| Et nyt sprog | Ny `case` i `Language` + regler for stemmevalg; evt. en tekstforberedelse for sproget | Ja – begrund |
| En ny måde at hente tekst på | Ny strategi i `TextCaptureService`, efter de eksisterende | Ja – begrund |
| En ny loghændelse | Ny `case` i `DiagnosticsService.Event`; aldrig en fritekst-parameter | Ja, lille – begrund |
| Noget, der bruger selve teksten (opsummering, stavehjælp) | Ny mappe i `Sources/BaymowKit/Features/`. Teksten må kun hentes fra en ny, udtrykkelig metode på sessionen, og funktionen skal være slået fra som standard | Ja – kræver arkitektens ja |

Tre regler for enhver ny funktion:

1. **Slået fra som standard**, med en indstilling. Med funktionen slået fra opfører appen sig
   nøjagtigt som før – skriv en test, der viser det.
2. **Egen mappe** under `Sources/BaymowKit/Features/` og egne tests. Ingen ændringer i andre funktioners mapper.
3. **Kernekontrakten består uændret.** Hvis den ikke kan det, er det en kerneændring, og så
   gælder afsnittet ovenfor.

### Regler, der ikke må brydes

1. **Ingen events efter stop.** Efter `stop()` eller et nyt `speak()` må en motor ikke sende
   events fra det forrige kald. Det er det, der forhindrer overlap.
2. **Ingen brugertekst uden for hukommelsen.** `DiagnosticsService.record` har med vilje ingen
   fritekst-parameter. Tilføj ikke en. Skriv ikke tekst til disk, `print`, `NSLog` eller `os_log`.
3. **Netværk kun efter et bevidst tryk.** I dag: knappen "Hent". En cloud-stemme er kun tilladt
   som et tilvalg, brugeren selv har slået til, med tydelig mærkning. Aldrig som stille fallback.
4. **Dansk tekst forberedes før motoren.** Al dansk tekst går gennem `DanishTextNormalizer`.
5. **UI kører på hovedtråden; blokerende arbejde gør ikke.** Accessibility-kald, syntese,
   download og udpakning holdes væk fra hovedtråden.
6. **Brugerfladen er på dansk.** Kode, typer og kommentarer følger filens eksisterende stil.
7. **Hold dig til pakken.** Løs det, arbejdspakken beder om – ikke mere. Ser du noget andet, der
   bør rettes, så skriv det under "Fundet undervejs" i afleveringen i stedet for at rette det.

Regel 2 og 3 kontrolleres mekanisk af `Scripts/check.sh` (ingen udskrift eller logning i
app-koden, ingen filskrivning i kernen, netværk kun i filer på `Scripts/network-allowlist.txt`).

### Designprincipper for brugerfladen (indført i AP-62)

Baymow er lavet til mennesker, der hverken er glade for eller gode til at læse og skrive. Brugerfladen må derfor
ikke selv kræve, at man læser. Brugeren kan lide Apples design og udtryk; det er udgangspunktet. Gælder for alle
vinduer, afspilleren og nye funktioner.

1. **Billede før ord.** Hvert valg har et SF Symbol-ikon, der fortæller, hvad det gør. Teksten ved siden af er
   kort (helst under fem ord). Uddybende forklaring står i hjælpeteksten (vises, når musen holdes over), eller kan
   høres – ikke som afsnit på skærmen.
2. **Sprog har flag.** Overalt, hvor et sprog vises eller vælges: 🇩🇰 Dansk, 🇬🇧 Engelsk. "Automatisk" har en
   globus. Flaget kommer fra `Language.flag` i `BaymowKit` (ikke kernen).
3. **Det kan læses op.** Hver side i hovedvinduet har en "Hør"-knap (højttaler-ikon), der læser sidens forklaring
   op med den valgte stemme. Forklaringen er Baymows egen tekst, aldrig brugerens, og går gennem
   `DanishTextNormalizer` som al anden dansk tekst.
4. **Én ting pr. side.** Hovedvinduet har en sidebjælke med få sider (Start, Oplæsning, Visning, Stemmer, Genvej),
   hver med farvet ikon som i Systemindstillinger. Ingen lange rullesider.
5. **Vis, i stedet for at forklare.** Fx genvejen som tastetryk (⌃ ⌥ S) og "Markér → Tryk → Lyt" som tre billeder.
6. **Farve betyder noget, men står aldrig alene.** Grøn = klar, orange = mangler noget. Altid sammen med et ikon.
7. **Afspilleren er lille og stille.** Brugeren valgte 21. november 2026 den enkle afspiller: én række små knapper og en
   tynd fremdriftslinje, så den ikke tager fokus fra teksten. Gør den ikke større. Store mål hører til i hovedvinduet.
8. **Apples byggeklodser.** Systemets kontroller, materialer, SF Symbols og farver; virker i lyst og mørkt. Intet
   eget farvetema.
9. **Dansk, du-form, korte sætninger, ingen fagord.** Skriv "stemme", ikke "motor"; "hent", ikke "download".
10. **Brugeren bestemmer selv (AP-98).** Alle dele kan ses og slås til og fra under Indstillinger → Funktioner, i enhver blanding.
    Skole, Studie, Arbejde og Bare læse op er kun eksempler, der sætter kontakterne. Vælg aldrig på brugerens vegne, heller ikke
    ikonet. Sig aldrig "plugin". En ny funktion skal have en plads i `PurposeFeature`, så den kan slås til og fra. Kræver den
    internet eller en nøgle, må intet eksempel slå den til. Sider, genveje og knapper vises kun for det, der er slået til. Noget, der
    er slået til, må aldrig være skjult – slet ikke eksamenstilstand eller en undtagelse fra den.

Skærmbilleder af vinduerne laves med `Baymow --render-ui <mappe>` (lyst og mørkt), så designet kan kontrolleres
uden en skærm. Om brugeren forstår det, afgøres stadig af brugeren.

### Stemmearkitektur (indført i AP-10)

Der skelnes mellem to slags motorer. Typerne ligger i `Engines/SynthesisBackend.swift` og `Engines/PCMPlayer.swift`:

```swift
/// Laver lyd af tekst. Ved intet om afspilning. Piper, Plapre, Røst og cloud-tjenester.
protocol SynthesisBackend: Sendable {
    var backendID: String { get }
    var requiresNetwork: Bool { get }
    func installedVoices() -> [Voice]
    /// Én sætning ind, mono-PCM ud. Må blokere; kaldes aldrig på hovedtråden.
    func synthesize(_ sentence: String, voice: Voice, rate: Double) throws -> PCMChunk
}

/// Fælles afspiller: kø af PCM-bidder, pause, stop, lydstyrke, events.
@MainActor final class PCMPlayer { … }

/// Gør en SynthesisBackend til en SpeechEngine ved hjælp af PCMPlayer.
@MainActor final class BackendSpeechEngine: SpeechEngine { … }
```

`AppleSpeechEngine` forbliver en selvstændig `SpeechEngine`, fordi systemet selv afspiller.
En ny stemme – lokal eller cloud – er derefter kun en ny `SynthesisBackend` på 50–150 linjer.

---

## 4. Sådan arbejder du

### Byg og test

Xcode er installeret, men ikke valgt i systemet. Sæt derfor altid `DEVELOPER_DIR`:

```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift build
```

```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test
```

Den samlede kontrol, som **skal** være grøn før enhver aflevering (byg, tests, privatliv, netværk, kerne):

```bash
./Scripts/check.sh
```

Efter en frisk kopi af projektet hentes de færdigbyggede biblioteker (ca. 90 MB) med:

```bash
./Scripts/fetch-vendor.sh
```

Stemmetest (36 sætninger kontrolleret med talegenkendelse) og lyttepakke til brugeren, for Piper
eller en af macOS' stemmer:

```bash
./Scripts/test-voice.sh apple Sara
```

```bash
./Scripts/make-listening-pack.sh apple Sara
```

Byg appen, og læg den i Programmer (genstarter den kørende app):

```bash
./Scripts/build-app.sh --install
```

Nyttige værktøjer i den byggede app (`build/Baymow.app/Contents/MacOS/Baymow`):

| Argument | Gør |
|---|---|
| `--measure-latency` | Lydløs måling af tid til talestart for dansk og engelsk |
| `--synthesize <stemmemappe> <tekstfil> <ud-mappe>` | Én wav pr. linje med Piper og tekstforberedelse |
| `--normalize` | Læser linjer fra stdin, skriver den forberedte tekst |
| `--synthesize-text <stemmemappe> <tekstfil> <ud.wav>` | Hele teksten som én lydfil, som appen ville læse den |
| `--install-voice <id>` | Henter en stemme med samme kode som knappen "Hent" |
| `--capture-selftest` (via `open -n -W build/Baymow.app --args …`) | Markerer eksempelteksten i Baymows eget vindue og henter den som genvejen; resultat i `~/Library/Logs/Baymow/capture-selftest.txt` |
| `--copykey-selftest` (via `open -n -W build/Baymow.app --args …`) | Aflæser ⌘C-tasten fra en baggrundsopgave i en kørende app, som genvejen gør; fejlede med nedbrud før rettelsen 2026-11-18 |
| `./Scripts/make-dmg.sh` | Installationsfil i `build/`; notariseres med Developer ID og `NOTARY_PROFILE` |
| `./Scripts/run-selftest.sh <sek> --inplace-selftest [textedit\|safari]` | Fremhævning i teksten hele vejen i TextEdit eller Safari; bruger sit eget vindue/fane og lukker kun det |
| `./Scripts/run-selftest.sh <sek> --ax-bounds <bundle-id>` | Hvordan et program oplyser tekstens placering (kun navne og rektangler) |
| `--highlight-selftest` | Læser lydløst med Sara og kontrollerer, at fremhævningen følger ordene |
| `--synthesize-pack <stemme-id> <tekstfil> <mappe>` | Én lydfil pr. linje med Freja eller Søren, forberedt og delt som i appen |
| `--install-voice <id> [arkiv]` | Henter en stemme som knappen "Hent"; med et arkiv bruges en fil på Macen |
| `--quit-selftest` | Lukker programmet midt i en sætning med en AI-stemme; skal slutte med kode 0 |
| `--player-selftest` | Lydløs kontrol af den rigtige afspiller: events, pause, fortsæt, stop, erstatning |
| `--memory-selftest <apple\|piper\|plapre>` | Lydløs måling af hukommelse ved 20.000 tegn, tekstskift og luk, tre gange |
| `--ax-diagnose <bundle-id>` | Skal startes med `open -n -W build/Baymow.app --args …`; skriver til `~/Library/Logs/Baymow/ax-diagnose.txt` |

Loggen fra brugerens afprøvninger: `~/Library/Logs/Baymow/baymow.log`. Læs den, før du
spørger brugeren om, hvad der skete.

### Definition af færdig

En arbejdspakke er færdig, når **alle** punkter er opfyldt:

- Pakkens acceptkriterier er opfyldt, og du har selv kørt kontrollen, der står under dem.
- `./Scripts/check.sh` slutter med "ALT GRØNT".
- Ny logik har tests. Tests bruger `FakeEngine`-mønstret fra `Tests/BaymowCoreTests/CoreContractTests.swift`, ikke lyd.
- `TEKNISK-VURDERING.md` er opdateret med nye målinger og begrænsninger.
- Der ligger en aflevering i `docs/afleveringer/AP-xx.md` (skabelon: `docs/afleveringer/SKABELON.md`),
  og `docs/STATUS.md` og statuskolonnen i afsnit 6 er opdateret.
- Arbejdet er committet på en gren med navnet `ap-xx-kort-titel`. Flet ikke selv til `main`.

Skriv aldrig, at noget "virker", hvis du kun har set, at det kompilerer. Du kan ikke høre lyd og
ikke se skærmen: alt, der handler om lyd eller udseende, skal enten måles (stemmetesten) eller
overlades til brugeren med en konkret testvejledning. Statusser i denne plan:

| Status | Betyder |
|---|---|
| Ikke startet | Ingen har rørt pakken |
| I gang | En udfører arbejder på den; navn og dato står i `STATUS.md` |
| Afventer bruger | Koden er klar, men brugeren skal lytte, se, oprette konto eller beslutte |
| Færdig | Acceptkriterierne er opfyldt og kontrolleret |
| Opgivet | Sporet er lukket; begrundelsen står i afleveringen |

### Stop og spørg

Stop og spørg arkitekten eller brugeren, når:

- Et acceptkriterium ikke kan opfyldes, eller to krav er i konflikt.
- Løsningen kræver netværk, en ny afhængighed, en download eller en konto.
- Løsningen ændrer en regel i afsnit 3 eller en beslutning i afsnit 5.
- Du er ved at ændre mere end de filer, pakken nævner, for at få den til at lykkes.
- Tests fejler af en grund, du ikke forstår. Ret ikke testen for at få den til at bestå.

Spørg ikke om navne, småstrukturer og andre valg, der er nemme at lave om.

### Roller

- **Bruger:** lytter og bedømmer stemmer, opretter konti, giver tilladelser, træffer
  produktbeslutninger. Kan ikke programmere.
- **Arkitekt:** ejer denne plan og beslutningerne i afsnit 5, gennemgår porte og arkitekturændringer.
- **Udfører:** løser én arbejdspakke ad gangen efter reglerne her.

---

## 5. Beslutninger

| Nr. | Beslutning | Status |
|---|---|---|
| B1 | Swift + SwiftUI/AppKit, ikke sandboxet, minimum macOS 14, kun Apple Silicon | Truffet |
| B2 | Tekst hentes via Accessibility; ⌘C med gendannelse af udklipsholderen er fallback | Truffet |
| B3 | Al dansk tekst forberedes i `DanishTextNormalizer` før enhver motor | Truffet |
| B4 | Apples stemmer er fallback og standard, indtil en bedre stemme har passeret stemmeporten | Truffet |
| B5 | En stemme bliver kun standard gennem stemmeporten (afsnit 7) | Truffet |
| B10 | Kernen (afsnit 3) ændres kun bevidst og med begrundelse; nye funktioner bygges uden om den og er slået fra som standard | Truffet af brugeren 16. november 2026 |
| B6 | Cloud-stemmer laves **ikke nu**. De kan blive en senere forbedring; hvis de kommer, er de et udtrykkeligt tilvalg, aldrig standard eller stille fallback | Truffet af brugeren 17. november 2026. AP-13 og AP-14 er udskudt |
| B7 | Baymows danske hovedstemme er **Apple Sara (Enhanced)** (`com.apple.voice.enhanced.da-DK.Sara`) | Truffet af brugeren 17. november 2026 efter lytning (AP-19). Engelsk: Apples bedste installerede stemme |
| B8 | Baymow er **open source under GPL-3.0-or-later**, med mulighed for at tjene penge senere; koden skal kunne gennemskues udefra | Truffet af brugeren 17.–18. november 2026. Licens bekræftet 18. november. Se `docs/LICENSER.md` |
| B9 | Appen hedder **Baymow**. App-id: **`dk.jpmag.baymow`** (underdomænet baymow.jpmag.dk, som brugeren ejer) – til afprøvning, mens produktet modnes; kan skiftes til et eget domæne senere | Navn truffet 16. november; app-id truffet af brugeren 21. november 2026. Indstillinger flyttes automatisk fra `dk.baymow.app` |
| B10 | Baymow er **først og fremmest gratis og åbent**, og andre skal kunne bidrage. At tjene mange penge er ikke et mål | Truffet af brugeren 26. december 2026. Brugeren overvejer bedre stemmer fra en udbyder, betalt af den enkelte (egen nøgle eller et lille beløb). De skal være et alternativ for dem, der ønsker det, og ikke erstatte Sara. Efter lytning 26. december er brugerens rækkefølge ElevenLabs, Google, Microsoft. Bygges ikke nu, se I18; se TEKNISK-VURDERING, "Kontrolleret 26. december 2026" |
| B11 | **Ejerskabet og kontrollen bliver altid hos brugeren.** Andre må bruge Baymow under licensen. Logoet laves selv, så det tilhører projektet | Truffet af brugeren 27. december 2026. Se `COPYRIGHT.md`, `docs/BIDRAGSVILKAAR.md` og `docs/NAVN-OG-LOGO.md` (AP-95) |

---

### Licens og indtjening (anbefaling til B8)

Arkitektens anbefaling, ikke juridisk rådgivning:

- **GPL-3.0-or-later for hele appen.** Piper bruger espeak-ng, som er GPL-3.0, og så længe Piper er bygget
  ind, skal den færdige app alligevel kunne udgives under GPL. GPL tillader salg, og den forhindrer, at
  andre tager koden og laver en lukket konkurrent. Koden kan læses af alle, som brugeren ønsker.
- **Indtjening, der passer med open source:** salg af den færdige, signerede app (fx i App Store eller fra
  hjemmesiden), mens koden er gratis at bygge selv; frivillige bidrag og sponsorater; betalte tilvalg, der
  kører hos en tjeneste (fx cloud-stemmer senere, jf. B6); support eller licenser til skoler og kommuner.
- **Hold døren åben for dobbeltlicens.** Vil man senere kunne sælge en lukket udgave til en virksomhed,
  skal man eje ophavsretten til al koden. Bidragydere skal derfor sige ja til `docs/BIDRAGSVILKAAR.md`, før deres
  kode flettes ind (B11, AP-95).
- Licensfilen (`LICENSE`), `docs/LICENSER.md` og "Om Baymow" er lavet i AP-50 (18. november 2026).

## 6. Arbejdspakker

Rækkefølgen er: fase 0 → fase 1 (kritisk sti) → resten. Fase 2 og 3 kan køre parallelt med
fase 1, fordi de ikke rører de samme filer – undtagen AP-10, som skal være færdig før AP-13 og AP-14.
To udførere må aldrig arbejde i de samme filer samtidig; se `docs/STATUS.md`, før du starter.

Hver pakke har felterne **Hvorfor**, **Gør**, **Acceptkriterier** og eventuelt **Filer**,
**Kontrol**, **Kerne** (om pakken må røre kernen), **Stop og spørg** og **Faldgrube**. Står der
intet under Kerne, må pakken ikke ændre kernefiler.

| Pakke | Titel | Fase | Udføres af | Afhænger af | Status |
|---|---|---|---|---|---|
| AP-00 | Permanent mappe og versionsstyring | 0 | Arkitekt | – | Færdig |
| AP-01 | Apple som standard igen | 0 | Arkitekt | – | Færdig |
| AP-02 | Reproducerbar stemmetest | 0 | Arkitekt | AP-00 | Færdig |
| AP-03 | Lyttepakke til brugeren | 0 | Arkitekt | AP-02 | Lukket af brugeren 22. november 2026 (Sara er valgt; skemaet er ikke nødvendigt) |
| AP-10 | Fælles lydafspiller og `SynthesisBackend` | 1 | Arkitekt | AP-00 | Færdig |
| AP-11 | Apples bedre danske stemmer | 1 | Bruger + udfører | AP-03 | Færdig |
| AP-12 | Hvorfor er Piper uforståelig? | 1 | Arkitekt | AP-03 | Færdig |
| AP-13 | Cloud-stemme: Azure | 1 | Udfører + bruger | AP-10, B6 | Udskudt (B6) |
| AP-14 | Cloud-stemme: ElevenLabs | 1 | Udfører + bruger | AP-13 | Udskudt (B6) |
| AP-15 | Plapre: afprøv originalmodellen | 1 | Udfører + bruger | AP-02 | Droppet af brugeren 22. november 2026 |
| AP-16 | Røst 500m: kan den gøres hurtig nok? | 1 | Arkitekt eller stærk udfører | AP-02 | Parkeret (B7 er afgjort) |
| AP-19 | Stemmeport: vælg hovedstemme | 1 | Bruger + udfører | AP-11 | Færdig – Sara (Enhanced) |
| AP-20 | Afspilleren: afprøvning og rettelser | 2 | Udfører + bruger | AP-10 | Færdig (brugeren godkendte alle 10 punkter, 22. november 2026) |
| AP-21 | Lange tekster og programskift | 2 | Udfører | AP-10 | Færdig |
| AP-22 | Tekstforberedelse, runde 2 | 2 | Udfører | AP-02 | Færdig |
| AP-23 | Kernen som eget kompileringsmål | 2 | Udfører | AP-10 | Færdig |
| AP-24 | Engelske ord i dansk tekst | 2 | Arkitekt | – | Delvist: mekanismen er bygget, målet ikke nået (se afleveringen) |
| AP-30 | Chrome | 3 | Udfører + bruger | AP-00 | Færdig |
| AP-31 | Word og Preview/PDF | 3 | Udfører + bruger | AP-30 | Færdig (indscannet side ikke prøvet) |
| AP-32 | Google Docs og testmatrix | 3 | Udfører + bruger | AP-30 | Færdig (brugeren: Google Docs i Safari og Chrome, Outlook, PDF og tekstfelt i Chrome, udklipsholderen virker; Slack ikke prøvet – antages at virke, 22. november 2026) |
| AP-40 | Stemmebibliotek færdigt | 4 | Udfører | AP-19 | Færdig |
| AP-41 | Førstegangsopsætning | 4 | Udfører + bruger | AP-40 | Afventer bruger (testperson) |
| AP-50 | Licensoprydning | 5 | Arkitekt + udfører | AP-19, B8 | Færdig (licenstekster for MIT/BSD/Apache lægges i appen i AP-52) |
| AP-51 | Stabilitet, hukommelse og privatlivskontrol | 5 | Udfører | AP-20 til AP-41 | Færdig |
| AP-60 | Ordfremhævning (idé I1): vindue og/eller direkte i teksten – hver sin kontakt, slået fra som standard | 6 | Udfører + bruger | MVP | Færdig |
| AP-61 | Højere hastighed (idé I3): op til 3×, og tallet i afspilleren svarer til det reelle tempo | 6 | Udfører + bruger | MVP | Færdig (brugeren godkendte 2,5× og 3×, 21. november 2026) |
| AP-62 | Nyt design efter designprincipperne: sidebjælke, ikoner, flag, "Hør"-knapper, nyt udseende af afspiller og velkomst | 6 | Udfører + bruger | MVP | Færdig (brugeren godkendte runde 2, 21. november 2026) |
| AP-63 | Stavehjælp (idé I12): ret egen tekst med Macens indbyggede sprogmodel, vist og læst op, aldrig rettet i stilhed | 6 | Udfører + bruger | MVP | Færdig (godkendt af brugeren 23. november) |
| AP-64 | Stavehjælp via internet: Claude eller ChatGPT med brugerens egen nøgle, tilvalg, Macens hjælp uden internet | 6 | Udfører + bruger | MVP | Færdig (brugeren har gemt begge nøgler og godkendt 23. november) |
| AP-65 | Forbrug af internet-hjælpen: kontroller og skønnet pris pr. firma og måned på siden Stavning; ChatGPT som standard | 6 | Udfører + bruger | MVP | Færdig (godkendt af brugeren 23. november) |
| AP-66 | Forbrug: pris med 4 decimaler og en graf over de seneste 30 dage (lukket som standard, hold musen over en dag) | 6 | Udfører + bruger | MVP | Færdig (godkendt af brugeren 23. november) |
| AP-67 | Genveje og Stop: stavegenvejen kan ændres på siden Genvej og vises rigtigt alle steder; stavning på Start; "Hør" bliver til "Stop"; Pris/Kontroller på grafens linje | 6 | Udfører + bruger | MVP | Færdig (godkendt af brugeren 23. november) |
| AP-68 | Hvor meget Baymow retter (kun stavning / + tegnsætning, standard / + klarere sætninger, kun via internet) og formateringen bevares ved "Brug rettelsen" | 6 | Udfører + bruger | MVP | Færdig (formateringen godkendt af brugeren 23. november) |
| AP-69 | Word: skrifttype og størrelse bevares ved "Brug rettelsen" – rettelserne sættes direkte ind i programmets egen RTF | 6 | Udfører + bruger | MVP | Færdig (godkendt af brugeren 23. november) |
| AP-70 | Siden Stavning viser kun kontakten, når stavehjælpen er slået fra | 6 | Udfører + bruger | MVP | Afventer bruger (afprøvning) |
| AP-71 | Mail-svar (idé I15), første udgave til Apple Mail: stikord + ⌃⌥M → svar i stedet for stikordene, [felter] for det ukendte | 6 | Udfører + bruger | MVP | Færdig (afprøvet af brugeren 23. november; forbedringer i AP-72) |
| AP-72 | Mail-svar bedre (opfølgning på egen mail, antagelser vises, aldrig hilsen/navn) og siden "AI og nøgler" (nøgler, firma pr. funktion, forbrug pr. funktion) | 6 | Udfører + bruger | MVP | Afventer bruger (afprøvning) |
| AP-73 | Sidebjælken: "Indstillinger" fast nederst med Genveje, Stemmer og AI og nøgler; link fra Start til Genveje og fra Oplæsning til Stemmer | 6 | Udfører + bruger | MVP | Afventer bruger (afprøvning) |
| AP-74 | Sparring om den åbne mail: faste spørgsmål, eget spørgsmål, Hør, Kopiér; intet sendes før første spørgsmål | 6 | Udfører + bruger | MVP | Afventer bruger (afprøvning) |
| AP-75 | Tekst fra skærmen (idé I4): træk en firkant, Macens tekstgenkendelse, oplæsning i afspilleren; intet netværk | 6 | Udfører + bruger | MVP | Færdig (afprøvet af brugeren 24. november 2026) |
| AP-76 | Oprydning: beskeden uden markering nævner "Tekst fra skærmen" (kerne), testnøgler slettet, Outlook/Gmail parkeret (I17) | 6 | Udfører | – | Færdig |
| AP-77 | Knapbjælke: knapper på skærmen som alternativ til genvejene; velkomsten spørger "med eller uden knapper"; siden Knapper | 6 | Udfører + bruger | MVP | Færdig (afprøvet af brugeren 26. november 2026) |
| AP-78 | Afspilleren lukker selv, når teksten er læst (til som standard; kontakt under Visning) | 6 | Udfører + bruger | MVP | Færdig (afprøvet af brugeren 30. november 2026) |
| AP-79 | Skrivehjælp: hør sætningen før markøren (idé I11); egen genvej ⌃⌥L, knap og menupunkt; slået fra som standard | 6 | Udfører + bruger | MVP | Færdig (afprøvet af brugeren 30. november 2026) |
| AP-80 | Eksamenstilstand: spærrer al AI og alt internet (også fremtidige funktioner), undtagelser pr. funktion | 6 | Udfører + bruger | MVP | Færdig (afprøvet af brugeren 11. december 2026) |
| AP-81 | Word: oplæsningen stopper ved sideskift (markering over flere sider hentes med kopiering) | 6 | Udfører + bruger | MVP | Færdig (afprøvet af brugeren 11. december 2026) |
| AP-82 | Åbn Baymow, når Macen starter: kontakt nederst på Start (macOS' egne log ind-emner); slået fra som standard | 6 | Udfører + bruger | MVP | Afventer bruger (afprøvning) |
| AP-83 | Gør det let at bidrage: ny forside (README), "Sådan hjælper du" (CONTRIBUTING), skemaer til fejl og idéer, skabelon til ændringer | 6 | Udfører + bruger | – | Afventer bruger (gennemlæsning) |
| AP-84 | "Hvad skal du bruge Baymow til?" i velkomsten: Studie og skole / Arbejde / Bare læse op forvælger funktionerne; kontakter til at rette til; intet ændres uden valg | 6 | Udfører + bruger | AP-41 | Afløst af AP-87 (afprøves dér) |
| AP-85 | Siden Funktioner (vælg efter formål eller slå hver del til/fra); Stavning og Mail skjules i sidebjælken, når de er slået fra | 6 | Udfører + bruger | AP-84 | Afløst af AP-87 (afprøves dér) |
| AP-86 | Hjemmeside i `site/`: hvid side, der læser sig selv højt, 3D-plade, syv funktioner man kan prøve, og et afsnit hvor man hører stemmerne; ingen biblioteker, cookies eller kald til andre værter | 6 | Udfører + bruger | AP-83 | Afventer bruger (gennemsyn og ja til udgivelse) |
| AP-87 | Kun det, du skal bruge: fire valg (Skole, Studie, Arbejde, Bare læse op), man kan vælge flere; resten skjules i hele appen; samme valg på hjemmesiden; eksamen vises i menulinjen | 6 | Udfører + bruger | AP-85, AP-86 | Afløst af AP-98 (brugeren vil selv kunne vælge alt frit) |
| AP-88 | Bedre stemmer: brugeren lytter til 11 nye danske stemmer på `tools/lytteprove/nye-stemmer.html`; kun en, der er klart bedre end Sara, går videre til stemmeporten | 6 | Bruger, så udfører | – | Færdig (brugeren lyttede 26. december 2026: ingen er bedre end Sara; ingen hentes) |
| AP-89 | Klar til de første testere: vej til kontakt uden GitHub, licenstekster i appen, én side til skole og arbejdsplads, kort testplan med samtykke; 3–5 voksne prøver på brugerens egen Mac | 6 | Udfører + bruger | AP-87 | Afventer bruger (siderne i `docs/testere/` og licensteksterne er klar; gennemlæsning, valg af kontakt og selve testene mangler) |
| AP-90 | Er Baymow bedre end Macens egen oplæsning? Samme stemme med og uden Baymows tekstforberedelse | 6 | Udfører | – | Færdig (målt 26. december 2026): ens på almindelig tekst, omkring halvt så mange fejl på svær tekst, og en talfejl, som er rettet i AP-92 |
| AP-92 | Tydelige tal: Sara og Magnus får tal fra 21 til 99 som cifre i stedet for ét langt ord; ordenstal på samme måde. Uden om kernen; Piper uberørt | 6 | Udfører + bruger | AP-90 | Færdig (godkendt af brugeren 26. december 2026) |
| AP-93 | Pausen bliver, når en sætning slutter med "kr.", "osv." og lignende. Kerneændring med brugerens ja | 6 | Udfører + bruger | AP-92 | Færdig (godkendt af brugeren 26. december 2026) |
| AP-94 | Klar til bidragydere: film og billede på forsiden, prøveudgave uden ejerens navn og mail, 8 små opgaver, vejledning til at hente. Udgives først efter brugerens ja | 6 | Udfører + bruger | AP-89 | Afventer bruger (brugeren sagde ja til at udgive 27. december 2026; vejledningen mangler at blive prøvet på en anden Mac) |
| AP-95 | Vilkår for bidrag: bidragydere overdrager rettighederne til ejeren, navn og logo holdes uden for licensen, og intet flettes ind uden et ja | 6 | Udfører + bruger | AP-94 | Færdig (brugerens ja til at lægge vilkårene ud 27. december 2026; ikke læst af en jurist) |
| AP-96 | Hjemmesiden på baymow.com (Vercel) med knap til prøveudgaven, og forslag til eget logo | 6 | Udfører + bruger | AP-86, AP-94 | Afventer bruger (siden er på nettet 27. december 2026 efter brugerens ja; gåsen er valgt som logo) |
| AP-97 | Gåsen og et diskret ikon i appen: menulinje, Dock, knapper og velkomst, med et valg i Baymow | 6 | Udfører + bruger | AP-96 | Færdig (brugeren har set, at ikonerne skifter rigtigt, 27. december 2026; valget er lavet om i AP-98) |
| AP-98 | Brugeren bestemmer selv: eget trin til ikonet i velkomsten, Funktioner og Ikon under Indstillinger, alle dele kan slås frit til og fra, og Skole, Studie og Arbejde er kun eksempler | 6 | Udfører + bruger | AP-87, AP-97 | Færdig (godkendt af brugeren 27. december 2026) |
| AP-99 | Prøveudgave 0.2.0 med gåsen og de frie valg, og hjemmesiden følger med | 6 | Udfører + bruger | AP-94, AP-98 | Afventer bruger (prøves på en anden Mac) |
| AP-100 | baymow.com skal kunne findes: sitemap.xml med fast fremgangsmåde, siden Oversigt, robots.txt, llms.txt, fakta til søgemaskiner og besked til Bing ved udgivelse | 6 | Udfører + bruger | AP-96 | Afventer bruger (på nettet 28. december 2026 efter brugerens ja; tilmelding hos Google mangler) |
| AP-101 | To nye sider på baymow.com: Hent (vejledningen fra `HENT.md`, trin for trin) og Spørgsmål og svar (otte korte svar til mennesker med ordblindhed, forældre og skoler) | 6 | Udfører + bruger | AP-100 | Færdig (godkendt af brugeren 28. december 2026) |
| AP-102 | Undersiderne på baymow.com kan læses højt: én knap, "Hør hele siden", og Stop på Oversigt, Hent og Spørgsmål og svar. Samme script som forsiden, og forsiden er uændret | 6 | Udfører + bruger | AP-86, AP-101 | Færdig (brugerens ja til at udgive 29. december 2026) |
| AP-105 | Freja og Søren: to AI-stemmer, man selv henter (I19, del 1). Mærket "Lavet med AI", advarsel om fejl, skaber og licens ved stemmen, spærret i eksamenstilstand. Sara er stadig hovedstemmen | 6 | Udfører + bruger | AP-10, AP-40, AP-80 | Afventer bruger (afprøvning). Pakken er på nettet efter brugerens ja 2. januar 2027 |
| AP-106 | Flere stemmer vælges på hjemmesiden: siden baymow.com/stemmer, knappen "Tilføj til Baymow", kun et link i appen og rolig tekst i stedet for mærker | 6 | Udfører + bruger | AP-105, AP-101 | Afventer bruger (afprøvning). På nettet med prøveudgave 0.3.0 efter brugerens ja 2. januar 2027 |
| AP-107 | Forsiden på baymow.com linker til de andre sider: knappen "Flere stemmer", et link til Spørgsmål og svar ved eksamen og afsnittet "Vil du prøve Baymow?" med store knapper | 6 | Udfører + bruger | AP-101, AP-106 | Færdig (på nettet 2. januar 2027 efter brugerens ja) |
| AP-91 | Flere end Mac: prøv Chromebooks og Edges egen oplæsning, før der vælges mellem en side med tekst, en udvidelse til browseren og en Windows-app | 6 | Bruger, så udfører | AP-89 | Ikke startet |
| AP-52 | Developer ID, notarisering og DMG | 5 | Udfører + bruger | AP-50, B9 | Forberedt: DMG og README; afventer certifikat, app-id og kodearkiv |

### Fase 0 – Grundlag

#### AP-00 Permanent mappe og versionsstyring — færdig

Udført af arkitekten 16. november 2026. Projektet ligger i `~/baymow` med git, `.gitignore`,
`Scripts/fetch-vendor.sh` (henter og kontrollerer de to arkiver) og `Scripts/check.sh`.
Projektet er omdøbt til Baymow, og koden er delt i `Core/`, `Engines/`, `UI/` og `Tools/`.
Se `docs/afleveringer/AP-00-01.md`.

#### AP-01 Apple som standard igen — færdig

Udført af arkitekten 16. november 2026. `Voice.isApprovedDefault` og
`DownloadableVoice.isApprovedDefault` styrer, om en stemme må vælges automatisk. Piper er mærket
som forsøgsstemme. To nye kontrakt-tests (K8). Se `docs/afleveringer/AP-00-01.md`.

#### AP-02 Reproducerbar stemmetest

**Hvorfor:** Stemmetesten er det eneste objektive mål for oplæsningsfejl, men dens Python-miljø
findes kun i en midlertidig mappe.
**Gør:** Tilføj `tools/stemmetest/requirements.txt` (mlx-whisper, soundfile, scipy, numpy,
onnxruntime, tokenizers) og `tools/stemmetest/README.md` med opsætning. Tilføj
`tools/stemmetest/run.sh <navn> <mappe-med-00.wav…35.wav>`, der transskriberer og udskriver
"fejlfri x/36, tegnfejl y %" samt alle afvigelser. Tilføj `Scripts/test-voice.sh`, der bruger
appens `--synthesize` og derefter `run.sh`. Lad `sentences.py` være den eneste kilde til
testsætninger, og generér Swift-testens liste fra den med et script i stedet for håndkopiering.
**Acceptkriterier:** På en ren maskine giver `Scripts/test-voice.sh` for Piper 26 ± 2 fejlfri.
Talegenkendelsen kører uden `ffmpeg` (se `load16k` i `bench_eval.py`).
**Stop og spørg:** Download af Whisper-modellen (ca. 1,6 GB) kræver brugerens ja.
**Faldgrube:** espeak-ng fejler, hvis stien til dens data er over ca. 160 tegn.

#### AP-03 Lyttepakke til brugeren

**Hvorfor:** Maskinmålingen fanger ikke forståelighed. Brugeren skal kunne sammenligne stemmer
på ens vilkår, og dommen skal kunne gemmes.
**Gør:** Læg tre faste tekster i `tools/lytteprove/tekster/`: en nyhedsartikel (ca. 120 ord), en
arbejdsmail med dato, klokkeslæt og beløb (ca. 80 ord) og et fagligt afsnit med lange ord
(ca. 100 ord). Skriv dem selv; brug ikke ophavsretsbeskyttet tekst. Lav
`Scripts/make-listening-pack.sh <stemmenavn>`, der lægger tre wav-filer i
`stemmeproever/<stemmenavn>/`. Lav `docs/LYTTESKEMA.md`, hvor brugeren for hver stemme giver
1–5 for forståelighed, naturlighed og fejl, plus fri kommentar.
**Acceptkriterier:** Pakker findes for Apple Sara og Piper. Skemaet er udfyldt for de fire
stemmer, brugeren allerede har hørt, med dommen fra afsnit 2.

### Fase 1 – Stemmen (kritisk sti)

Målet for fasen er at finde mindst én dansk stemme, der består stemmeporten i afsnit 7.
Sporene AP-11 til AP-16 er uafhængige forsøg. De billigste står først. Stop fasen, så snart en
stemme består, og brugeren er tilfreds – de øvrige spor kan vente.

#### AP-10 Fælles lydafspiller og `SynthesisBackend`

**Hvorfor:** Alle nye stemmer leverer rå lyd. I dag er afspilningen bygget ind i
`PiperSpeechEngine`, så hver ny motor ville kopiere 100 linjer med tråd- og annulleringslogik.
**Gør:** Indfør typerne fra "Målarkitektur" i afsnit 3. Flyt `AVAudioEngine`-delen fra
`PiperSpeechEngine` til `PCMPlayer`. Lav `BackendSpeechEngine`, der deler teksten i sætninger,
syntetiserer på en baggrundskø og sender bidder til `PCMPlayer`. Gør Piper til `PiperBackend`.
Understøt forskellige samplerates pr. bid. Lad en fejl i én sætning give `.failed`, ikke crash.
**Filer:** ny `PCMPlayer.swift`, ny `SynthesisBackend.swift`, `PiperSpeechEngine.swift` → `PiperBackend.swift`,
`AppShell.swift`, `LatencyProbe.swift`, `DeveloperTools.swift`, `MainWindow.swift` (alle uden for `Core/`).
**Acceptkriterier:** Reglen "ingen events efter stop" er testet for `BackendSpeechEngine` med en
falsk backend, herunder: stop midt i syntese, nyt `speak` midt i afspilning, pause efterfulgt af
stop, og backend der kaster fejl. `--measure-latency` giver samme størrelsesorden som før
(under 200 ms for Piper). `Scripts/test-voice.sh` giver samme resultat som før.
**Kerne:** Nej. `SynthesisBackend`, `PCMPlayer` og `BackendSpeechEngine` lægges i `Engines/`.
`SpeechEngine`-protokollen i kernen ændres ikke.
**Stop og spørg:** Hvis du mener, protokollen må ændres, så stop – det er en kerneændring.

#### AP-11 Apples bedre danske stemmer

**Hvorfor:** Det billigste forsøg. Brugeren har kun hørt den kompakte Sara. macOS tilbyder
større danske stemmer gratis, og de læser efter regler og digter ikke ord.
**Gør (bruger):** Hent alle danske stemmer i Systemindstillinger → Tilgængelighed → Oplæst
indhold → Systemstemme → Administrer stemmer → Dansk, i den højeste kvalitet, der tilbydes.
**Gør (udfører):** Kontrollér, at de dukker op i appen. Lav lyttepakke og stemmetest for hver
(`say -v <navn> -o` kan bruges til wav-filerne). Notér resultaterne.
**Acceptkriterier:** Skemaet i `LYTTESKEMA.md` er udfyldt af brugeren for hver ny stemme.

#### AP-12 Hvorfor er Piper uforståelig?

**Hvorfor:** Brugeren kommenterede ikke Piper-lydprøven fra Python, men finder appens Piper
næsten uforståelig. Det kan være modellen – eller appens indstillinger.
**Gør:** Lav samme tekst med (a) Python-Piper fra `tools/stemmetest`, (b) appens `--synthesize`,
(c) appen ved hastighed 1,0 afspillet gennem `PCMPlayer` til en fil. Sammenlign samplerate,
lydstyrke, klipning (maks. amplitude), længde og `noise_scale`/`length_scale` mod modellens
`.onnx.json`. Tjek brugerens gemte hastighed i indstillingerne: Piper-hastighed over ca. 1,3
forringer udtalen. Afprøv `num_threads` 1 mod 2.
**Acceptkriterier:** En kort rapport i `TEKNISK-VURDERING.md` med enten en fundet og rettet
fejl og ny lyttepakke til brugeren, eller konklusionen "modellen er grænsen".
**Stop:** Brug højst én arbejdsdag. Piper er ikke målet, hvis fejlen ligger i modellen.

#### AP-13 Cloud-stemme: Azure

**Forudsætning:** Brugeren har bekræftet B6 og oprettet en Azure Speech-ressource i en EU-region.
**Hvorfor:** Azure har danske neurale stemmer af den regelbaserede type til ca. en femtedel af
ElevenLabs' pris, med gratis kvote. Det er den hurtigste vej til en væsentlig bedre stemme.
**Gør:** `AzureBackend: SynthesisBackend` med `requiresNetwork = true`. Nøglen gemmes i macOS
Keychain, aldrig i UserDefaults eller filer. Indstillingsside "Cloud-stemmer" med: forklaring af,
at markeret tekst sendes til Microsoft; en kontakt, der er slået fra som standard; nøglefelt;
region. Cloud-stemmer mærkes med et sky-ikon i afspilleren og stemmelisten. Ved netværksfejl
vises en besked – der skiftes **ikke** stille til en anden stemme midt i en tekst; brugeren
tilbydes at læse videre med den lokale stemme. Timeout 5 sekunder pr. sætning.
**Acceptkriterier:** Uden nøgle eller med kontakten slået fra sker der ingen netværkskald
(test med en falsk `URLProtocol`). Stemmetest og lyttepakke er lavet. Tid til første lyd er målt
og skrevet ned. Loggen indeholder ingen tekst og ingen nøgle.
**Stop og spørg:** Opret ikke selv en konto, og indtast ikke selv en nøgle. Brugeren gør begge dele.

#### AP-14 Cloud-stemme: ElevenLabs

**Forudsætning:** AP-13 er færdig; brugeren ønsker det og har en nøgle.
**Gør:** Som AP-13, som `ElevenLabsBackend`. Mål både Flash- og den bedste flersprogede model.
Afklar og dokumentér dataopbevaring og GDPR-vilkår ud fra ElevenLabs' egne sider.
**Acceptkriterier:** Som AP-13, plus en anslået månedspris ved 30 og 120 minutters daglig brug
ud fra de faktiske priser på måletidspunktet.

#### AP-15 Plapre: afprøv originalmodellen

**Hvorfor:** Plapres egen dokumentation angiver 1,67 % tegnfejl; vi målte 10–23 % med en
tredjeparts ONNX-konvertering. Brugeren kunne lide stemmen. Hvis originalen er god, er Plapre
den bedste lokale kandidat (CC BY 4.0, ingen GPL).
**Forudsætning:** Brugeren accepterer vilkårene for `syvai/plapre-3` på Hugging Face og logger ind.
**Gør:** Kør originalen med `transformers` på CPU/MPS efter "manual path" i modelkortet (det
officielle bibliotek kræver CUDA). Kør de 36 sætninger gennem stemmetesten med Tor og med
`danorm.py` som tekstforberedelse. Sammenlign token for token med `plapre_lib.py` på samme
sætning og samme tilfældighedsfrø.
**Acceptkriterier:** Én af tre konklusioner med tal: (a) originalen gentager også → Plapre
opgives; (b) originalen er god → fejlen ligger i konverteringen, beskriv forskellen og lav en ny
konvertering eller en MLX-udgave; (c) kan ikke afgøres, og hvorfor.
**Kendt:** Vores afvikling er allerede kontrolleret for prompt, tokenisering, stemmedata og
KV-cache uden at finde fejl. Gentag ikke de kontroller.

#### AP-16 Røst 500m: kan den gøres hurtig nok?

**Hvorfor:** Det er den stemme, brugeren bedst kan lide. Med PyTorch er den 2–7× for langsom.
**Gør:** Undersøg i denne rækkefølge, og stop ved første, der virker: (1) findes der en
MLX-udgave af Chatterbox Multilingual, der kan indlæse Røsts vægte? (2) hvor bruges tiden –
sprogmodellen eller lyddekoderen – og kan dekoderens antal trin sænkes? (3) kvantisering.
Mål hastighedsfaktor og tid til første sætning på M3. Mål oplæsningsfejl med stemmetesten.
**Acceptkriterier:** Hastighedsfaktor under 0,7 **og** første sætning klar inden 1,5 s, ellers
opgives sporet med tallene dokumenteret. Licensen (OpenRAIL) og brugen af indtalernes stemmer er
afklaret skriftligt med Alexandra Instituttet, før stemmen kan komme i et udgivet produkt.
**Stop:** Brug højst tre arbejdsdage.

#### AP-19 Stemmeport: vælg hovedstemme — færdig

**Resultat 17. november 2026:** Brugeren valgte **Apple Sara (Enhanced)** efter at have hørt lyttepakken.
Hun består krav 1 (27/36, 1,7 %), 2 (start ca. 10 ms), 3 (systemstemme, ingen ventetid) og 5 (ingen licens
at afklare). Krav 4 er opfyldt ved brugerens valg; tal 1–5 er ikke givet. Hun er også bedst målt på engelske
ord i dansk tekst (19/30). Magnus (Enhanced) bestod ikke krav 1 og er mærket som ikke godkendt i
`AppleSpeechEngine.failedVoiceGate`, så han aldrig vælges automatisk. Piper forbliver forsøgsstemme.
Plapre (AP-15) og Røst (AP-16) er parkeret; fase 1 er dermed slut, som planen foreskriver.

**Vigtig følge:** Sara (Enhanced) er ikke installeret fra start på en ny Mac – brugeren skal hente hende i
Systemindstillinger. Det skal stemmebiblioteket (AP-40) og førstegangsopsætningen (AP-41) hjælpe med.

Oprindelig beskrivelse:

**Gør:** Saml resultaterne fra AP-11 til AP-16 i én tabel. Anvend porten i afsnit 7. Brugeren
vælger. Opdatér B7, sæt `isApprovedDefault` for den valgte stemme, og fjern eller mærk resten.
**Hvis ingen stemme består:** Apple forbliver standard, den bedste cloud-stemme tilbydes som
tilvalg, og arkitekten beskriver et nyt spor (fx træning af en egen regelbaseret stemme på det
frie CoRal-tts-datasæt).

### Fase 2 – Læseoplevelsen

#### AP-20 Afspilleren: afprøvning og rettelser

**Gør:** Lav en testvejledning på ti punkter til brugeren (pause, fortsæt, stop, start forfra,
hastighed op/ned, sprogskift, luk, flyt og genstart appen – står afspilleren samme sted?).
Ret det, brugeren finder. Kendt: ved hastighedsskift med en `SynthesisBackend` læses den
aktuelle sætning forfra; erstat det med `AVAudioUnitTimePitch` i `PCMPlayer`, så hastigheden
ændres uden gentagelse.
**Acceptkriterier:** Brugeren har gennemført vejledningen uden fejl for både Apple og en
backend-stemme.

#### AP-21 Lange tekster og programskift

**Gør:** Test med en tekst på 20.000 tegn: hukommelse før, under og efter; at luk frigiver
teksten; at et nyt tryk på genvejen midt i teksten skifter rent. Sæt en øvre grænse for
tekstlængde (forslag: 200.000 tegn) med en venlig besked. Backends må højst syntetisere to
sætninger forud for afspilningen, så hukommelse og cloud-forbrug ikke løber løbsk ved stop.
**Acceptkriterier:** Hukommelsen efter luk er inden for 10 MB af før start. Tests for grænsen
og for "højst to sætninger forud".

#### AP-22 Tekstforberedelse, runde 2

**Gør:** Udvid `sentences.py` med mindst 40 nye tilfælde fra rigtige tekster: telefonnumre,
CPR-lignende numre (læses ciffer for ciffer), procent med komma, intervaller ("10-15"),
ordenstal uden måned, romertal i navne, URL'er og mailadresser, "kl. 9" uden minutter, valutaer
(EUR, USD, DKK), "nr. 5", paragraffer, brøker, årstal uden kontekstord. Ret `DanishTextNormalizer`.
Ret den kendte fejl, hvor "den" forsvinder efter et helt klokkeslæt ("klokken ni den tredje maj").
Hold `danorm.py` og Swift-udgaven ens, eller fjern Python-udgaven og lad stemmetesten kalde
appens `--normalize`.
**Acceptkriterier:** Alle gamle og nye tilfælde består i Swift-testen. Ingen forberedelse af
engelsk tekst.
**Kerne:** Ja – `DanishTextNormalizer.swift` ligger i kernen. Begrund i `KERNEAENDRINGER.md`;
kontrakt K7 udvides med de nye tilfælde, ingen gamle tilfælde må ændres.
**Stop og spørg:** Hvis en regel kræver, at man kender ordets køn eller betydning, så vælg den
mest almindelige form og notér det – byg ikke en ordbog.

#### AP-23 Kernen som eget kompileringsmål

**Hvorfor:** I dag holdes kernen adskilt af mapper og `check.sh`. Hvis kernen bliver sit eget
SwiftPM-mål (`BaymowCore`), kan compileren selv afvise, at kernen kommer til at afhænge af
motorer, brugerflade eller funktioner.
**Gør:** Opret målet `BaymowCore` med indholdet af `Core/`. `BaymowKit` afhænger af det.
Gør de typer `public`, som resten bruger. `CoreContractTests` flyttes til et testmål, der kun
afhænger af `BaymowCore`. Opdatér stierne i `check.sh`, `KERNEAENDRINGER.md` og denne plan.
**Kerne:** Ja – flytning uden adfærdsændring. Ingen kontrakt-test må ændres i indhold.
**Acceptkriterier:** `BaymowCore` bygger alene (`swift build --target BaymowCore`). En prøve, hvor
en kernefil importerer en type fra `Engines/`, giver en kompileringsfejl. `check.sh` er grøn.

#### AP-24 Engelske ord i dansk tekst

**Hvorfor:** Dansk tekst er fuld af engelske navne og fagord. Både Piper og Apple læser dem forkert
("Chrome" → "krume", "cloud-valg" → "kludval"), og tegnfejlen tredobles på den slags tekst. Det var
sådan tekst, brugeren hørte, da Piper blev dømt "næsten uforståelig".
**Gør:** Vent til hovedstemmen er valgt (AP-19) – løsningen afhænger af motoren. Mål først den valgte
stemme på et nyt sæt med 30 sætninger med engelske ord (`tools/stemmetest/sentences_engelsk.py`).
Vælg derefter den enkleste løsning, der virker: (1) en lille udtaleliste for de 200 mest almindelige
engelske ord i dansk tekst, omskrevet til dansk lydskrift før motoren; eller (2) motorens egne
udtalemærker (SSML/fonemer), hvis den har dem. Byg ikke automatisk sprogskift pr. ord.
**Kerne:** Ja, hvis løsningen lægges i `DanishTextNormalizer`. Begrund i `KERNEAENDRINGER.md`.
**Acceptkriterier:** Tegnfejlen på det engelske sæt er mindst halveret, og de 36 danske sætninger
er uændrede.

### Fase 3 – Tekstindfangning

Fælles for fasen: **Kerne:** Ja – `TextCaptureService.swift` ligger i kernen; begrund hver ændring i
`KERNEAENDRINGER.md`. Løsningen skal være generel. Ingen kode pr. hjemmeside, og så lidt kode pr.
program som muligt. Brug `--ax-diagnose` til at se, hvad programmet udstiller, før du ændrer noget.
Hvert program afsluttes med en række i testmatrixen i `TEKNISK-VURDERING.md`: program, version,
metode, tid, resultat, begrænsninger.

#### AP-30 Chrome

**Kendt:** Chrome udstillede intet webområde og afviste `AXManualAccessibility` og
`AXEnhancedUserInterface`, men Chrome var ikke forrest under forsøget. Fallbacken (⌘C) forventes
at virke, men er ikke afprøvet.
**Gør:** Afprøv med Chrome forrest. Hvis Accessibility kan slås til: mål, om det gør Chrome
langsommere, og slå det kun til, hvis det er uden mærkbare bivirkninger. Ellers accepter ⌘C og
gør den hurtigere: ventetiden på, at genvejens taster slippes, er hovedparten af dens 300–550 ms.
**Acceptkriterier:** Markeret tekst læses i Chrome på en almindelig artikel, i et tekstfelt og i
en PDF vist i Chrome. Udklipsholderens tidligere indhold er uændret bagefter (test med tekst og
med et billede i udklipsholderen).

#### AP-31 Word og Preview/PDF

**Acceptkriterier:** Markeret tekst læses i et Word-dokument, i en tekstbaseret PDF i Preview
og giver en forståelig besked i en indscannet PDF uden tekstlag. Linjeskift og orddeling fra
PDF'er giver ikke pauser midt i sætninger (saml linjer, fjern bindestreg ved linjeskift).

#### AP-32 Google Docs og testmatrix

**Acceptkriterier:** Google Docs virker i Safari og Chrome, eller begrænsningen er dokumenteret.
Matrixen dækker også Mail, Noter, Slack, VS Code og Outlook.

### Fase 4 – Stemmebibliotek og opsætning

#### AP-40 Stemmebibliotek færdigt

**Gør:** Stemmebiblioteket viser for hver stemme: sprog, type (system / hentet / cloud), størrelse,
"Prøv", "Vælg som standard", og "Hent"/"Fjern" hvor det giver mening. Afbrudt download kan
gentages og efterlader ingen halve filer. Diskplads kontrolleres før download.
**Hovedstemmen (B7):** Er Sara (Enhanced) ikke installeret, skal biblioteket sige det tydeligt og vise,
hvordan hun hentes: Systemindstillinger → Tilgængelighed → Læs og tal (hed "Oplæst indhold" før macOS 26) → Systemstemme →
Administrer stemmer → Dansk → Sara (forbedret). Knappen "Åbn Systemindstillinger" skal åbne Læs og tal direkte, og
biblioteket skal opdage, når stemmen er hentet, uden at appen genstartes.
**Acceptkriterier:** Tests for afbrudt download, forkert kontrolsum og manglende diskplads. Med kun den kompakte
Sara installeret vises vejledningen; med Sara (Enhanced) installeret vises den ikke.

#### AP-41 Førstegangsopsætning

**Gør:** Tre trin ved første start: (1) giv Tilgængelighed-adgang, med knap og automatisk
registrering af, at det er sket; (2) hent hovedstemmen Sara (Enhanced), hvis den mangler (se AP-40), og hør en prøve; (3) prøv genvejen på en
indbygget eksempeltekst. Ingen tekniske ord.
**Acceptkriterier:** En person, der ikke har set appen før, kommer fra første start til første
oplæsning uden hjælp. Brugeren finder testpersonen.

### Fase 5 – Udgivelse

#### AP-50 Licensoprydning

**Gør:** Når B7 og B8 er afgjort: fjern alle motorer og biblioteker, der ikke bruges. Hvis
appen skal være lukket, og espeak-ng stadig er nødvendig, så flyt den til et separat
hjælpeprogram – først efter en juridisk vurdering, som brugeren indhenter. Lav
`docs/LICENSER.md` og en "Om"-side med kreditering af alle modeller og biblioteker.
**Acceptkriterier:** `nm` på den færdige binære fil viser ingen espeak-symboler, hvis appen er lukket.

#### AP-51 Stabilitet, hukommelse og privatlivskontrol

**Gør:** Otte timers kørsel med en oplæsning hvert femte minut. Kontrollér, at loggen aldrig
indeholder tekst (søg efter ord fra testteksterne), at ingen fil under
`~/Library/Application Support/Baymow` eller `~/Library/Caches` indeholder tekst, og at appen
uden cloud-tilvalg ikke åbner netværksforbindelser (mål med `nettop` eller en proxy).
**Acceptkriterier:** Ingen crash, hukommelsen vokser under 20 MB, de tre kontroller er rene.

#### AP-52 Developer ID, notarisering og DMG

**Forudsætning:** B9 er afgjort; brugeren har et Developer ID-certifikat.
**Gør:** Hardened runtime, signering af alle indlejrede binære filer, notarisering, DMG.
Test installation på en Mac, der aldrig har set appen, herunder at Tilgængelighed-tilladelsen
overlever en opdatering.

---

### Vejen videre: målgruppe, stemmer og udrulning (undersøgt 26. december 2026)

Seks agenter undersøgte emnerne, og tre andre prøvede at modbevise fundene. Kun det, der holdt, står her.

**Målgruppe (AP-87).** Folk vælger ud fra deres hverdag, ikke ud fra funktioner. Grunden til skellet mellem Skole og resten:
Claude-konti kræver 18 år, ChatGPT kræver en forælders ja under 18, og programmer med tekstskabende AI er forbudt ved
folkeskolens prøver ([vejledning, oktober 2025](https://uvm.dk/media/hbgnwcn3/251021-vejledning-for-saerlige-proevevilkaar-og-fritagelse-for-folkeskolens-proever-oktober-2025.pdf), side 20–21).
Forbuddet gælder programmer, der *tilbyder* AI. En skole kan derfor sige nej til Baymow, selv med eksamenstilstand slået til.
Skriv aldrig, at Baymow er godkendt til prøver. Siger skolerne nej, er næste skridt en udgave helt uden AI.

**Stemmer (AP-88).** Apple har ingen bedre dansk stemme end Sara (Enhanced) på macOS 26, og apps må ikke bruge Siris.
1. Brugeren lyttede 26. december: ingen af de 11 er bedre end Sara, så ingen hentes. Supertonic 3 (stemme 1–10; Baymows bibliotek kan allerede køre den; 129 MB; udviklingen er stoppet;
   licens med forbud, der skal følge med) og tiny-voca-da (stemme 11; 9 MB; Apache-2.0; forsøgsudgave). Kitten TTS 2 Mini
   (Apache-2.0, tre danske stemmer) er nummer tre, men har ingen færdige lydprøver.
2. Kun for en, brugeren synes er klart bedre: hent den med brugerens ja, og kør stemmeporten. Hold øje med punktummer: den
   udgave af biblioteket, vi har, deler tekst ved hvert punktum (rettet i 2.0.4, som ikke længere kan køre Piper).
3. På sigt: en egen fri stemme trænet på CoRal-tts (CC0, ca. 17 timer pr. indtaler), helst sammen med Alexandra Instituttet.
   Den kan bruges på alle platforme og på hjemmesiden, hvor Apples stemmer ikke må ligge.

**Udrulning (AP-89 og AP-91).**
1. Først 3–5 voksne på brugerens egen Mac. Så skal ingen forbi Apples advarsel. Del ikke en fil endnu: filen
   fra `make-dmg.sh` viser brugerens mailadresse. Brug `make-dmg.sh --deling` (AP-94). (Licensteksterne er på plads siden AP-89.)
2. Mindst 51 af 98 kommuner bruger Googles skoleløsning med Chrome. Men Chromebook og Edge kan allerede læse op gratis. En
   udvidelse skal altså være bedre end noget, der følger med. Prøv dem på en lånt maskine, før der bygges.
3. Windows har kun én dansk stemme på selve computeren (Helle). En Windows-app giver først mening med en egen stemme.
   Ca. 570 linjer af kernen er ren tekstlogik, som kan skrives om til andre platforme.
4. Macen kan selv læse markeret tekst højt og gør det lige så rigtigt på almindelig tekst (AP-90). Vis derfor det, Macen ikke
   har: følg med, tekst fra billeder, "Hør det, du skrev" og kun de dele, man skal bruge.
5. Sig "gratis oplæsning på din egen Mac". Baymow erstatter ikke AppWriter eller IntoWords, som også har ordforslag og
   tale-til-tekst, og som skoler ofte allerede betaler for.

### Fase 6 – Efter MVP: idékatalog

Ikke arbejdspakker endnu. Idéerne er samlet 17. november 2026, inspireret af Speechify, som brugeren ser op
til. Speechify er en cloud-tjeneste med abonnement; Baymows forskel er, at alt sker lokalt, privat, på dansk
og som åben kildekode. En idé bliver først en arbejdspakke, når MVP'en er færdig, og brugeren har valgt den.
Rækkefølgen er arkitektens bud på nytten for en ordblind bruger.

| # | Idé | Værdi for brugeren | Hvor den bygges | Rører kernen? |
|---|---|---|---|---|
| I1 | **Ordfremhævning (bygget som AP-60, 21. november 2026):** et læsevindue, der viser teksten og fremhæver ordet, der læses | Følge med i teksten, mens den læses – Speechifys kernefunktion | `Features/Highlighting/`, observerer sessionens position. Apple giver ordposition; backends kun sætningsposition | Ja: sessionen skal kunne udlevere teksten til visning (ny, udtrykkelig metode). Kræver arkitektens ja |
| I2 | **Spring en sætning frem eller tilbage** (knapper og genveje) – *senere, valgfri; brugeren fravalgte den 21. november 2026, da brugeren ikke selv vil bruge den* | Høre en sætning igen uden at starte forfra | `ReadingSessionManager` (bidderne findes allerede) + knapper i afspilleren | Ja: udvider K2 |
| I3 | **Højere hastighed (bygget som AP-61, 21. november 2026)**, op til 3× | Erfarne lyttere læser hurtigere end de læser selv; Speechify går til 4,5× | Grænsen i `SettingsStore`/sessionen; tjek, at stemmerne kan følge med | Ja: ændrer K5 (0,5–2,0) |
| I4 | **Læs tekst fra skærmen** (OCR med Apples Vision, lokalt) | Billeder, indscannede PDF'er og programmer uden markerbar tekst | Ny strategi i `TextCaptureService`, eller egen genvej i `Features/ScreenText/` | Ja, hvis den lægges i `TextCaptureService` |
| I5 | **Læs en hel fil** (PDF, Word, EPUB) via træk-og-slip på afspilleren | Lange dokumenter uden at markere | `Features/Documents/`, giver teksten til `ReadingSessionManager.start` | Nej |
| I6 | ~~Gem oplæsning som lydfil~~ – **droppet** af brugeren 23. november 2026 ("ser ingen værdi") | – | – | – |
| I7 | **Diktering** (tale til tekst) | Skrivehjælp – Speechifys nyeste Mac-funktion | Eget modul; macOS har allerede indbygget diktering, så værdien skal afklares først | Nej |
| I8 | **Opsummering og spørgsmål til teksten** | Overblik over lange tekster | Kræver en sprogmodel: lokal, eller cloud (udskudt, B6) | Ja – kræver arkitektens ja og en privatlivsvurdering |

| I9 | ~~Sprogskift undervejs~~ – **fravalgt** af brugeren 28. november 2026 efter lytning ("det er bedre uden"); målt i TEKNISK-VURDERING. Engelske ord og sætninger i dansk tekst læses med en engelsk stemme | Engelske ord er den største kilde til fejl (AP-24); stod allerede i den oprindelige specifikation som en valgfri indstilling | Kernen (sessionen deler teksten i sprogstykker) + `LanguageDetectionService` | Ja – kræver arkitektens ja |
| I10 | **Egne udtaleord:** brugeren retter et ord, der læses forkert, og Baymow husker det | Brugeren kan selv rette det, Baymow siger forkert | Liste i indstillingerne, bruges af `PronunciationOverrides` | Lille (ny indstilling) |
| I11 | **Skrivehjælp: læs det, jeg lige har skrevet (bygget som AP-79, 30. november 2026)** (egen genvej: sætningen før markøren) | Ordblinde opdager stavefejl, når de hører teksten | `Features/WritingHelp/`, henter teksten før markøren via Tilgængelighed | Ja, hvis det lægges i `TextCaptureService` |
| I12 | **Stavehjælp: ret min tekst** (brugerens idé 22. november 2026). Markér egen tekst, tryk en genvej: Baymow foreslår en rettet udgave, viser ændringerne og læser den op; brugeren vælger "Brug rettelsen". Trin 1 lokalt med Apples indbyggede sprogmodel; trin 2 eventuelt cloud (Claude/ChatGPT) som tilvalg. Se TEKNISK-VURDERING "Stavehjælp" | Ordblinde kan skrive uden frygt for stavefejl – kombineret med I11 | `Features/Spelling/`; motor bag en protokol (`SpellingCorrector`), så Apple, egen model og cloud kan skiftes | Nej, hvis den læser markeringen via den eksisterende indfangning; ellers som I11 |
| I13 | **Hent de rigtige priser og det rigtige forbrug** (brugerens note 23. november 2026). Forbruget i Baymow er i dag et skøn ud fra faste priser og en fast kurs (AP-65). Senere: hent priserne og det faktiske forbrug hos firmaerne | Tallene passer med regningen, også når priserne ændres | Kræver en administrator-nøgle hos firmaerne eller en Baymow-tjeneste (se I14); netværk | Ja: ny fil på netværkslisten |
| I14 | **Fælles nøgle mod betaling** (brugerens idé 23. november 2026). For brugere uden teknisk kendskab: brugeren (ejeren) stiller en fælles nøgle til rådighed mod et abonnement eller betaling pr. forbrug, så de slipper for selv at oprette en konto. Egen nøgle skal altid kunne bruges ved siden af | Et nemt valg for dem, der bare vil betale for et nemt setup | Kræver en lille tjeneste (server), der holder nøglen hemmelig, kender brugerne og tager betaling; nøglen må aldrig ligge i appen. Juridisk: databehandleraftale, privatlivspolitik og firmaernes vilkår for videresalg | Ja: server, betaling, konti – brugerens beslutning |
| I15 | **Mail-svar** (brugerens idé 23. november 2026, drøftes før der bygges). Hele mailkorrespondancen er kontekst; brugeren har et udkast, stikord eller intet og får et forslag til svar, der sættes direkte ind i mailprogrammet. Må ikke svare på det, den ikke ved, medmindre det er klart angivet. Tone: en defineret tone, menneskelig og formel; senere evt. lære brugerens egen tone. Alle mailprogrammer, først Apple Mail | Hurtigere og tryggere mails for ordblinde | `Features/MailReply/`; kræver hjælp via internet (hele tråden sendes til firmaet – skal stå tydeligt hver gang) | Nej, hvis den bruger den eksisterende indfangning og indsættelse |
| I16 | **Proaktiv mail-hjælp med app på telefonen** (brugerens idé 23. november 2026 – venter, til mail-svar og sparring virker godt). Størst gevinst, hvis man også kan bruge det fra telefonen og svare på farten. Skal kende brugerens kontekst (hvem man er, hvad man laver) for bedre udkast, og skal kunne stille spørgsmål og gøre det let at forstå, hvad der spørges om, og hvad der skal svares på | Svar på farten, lettere arbejdsdag | Kræver en telefon-app og sandsynligvis en server eller login på mailkontoen (se I14 og AP-71-vurderingen); mails sendes løbende til AI – bryder "intet netværk uden et tryk" og kræver brugerens bevidste valg | Ja: ny app, konti, server |
| I17 | **Mail-svar og sparring i Outlook og Gmail** – *parkeret af brugeren 24. november 2026; nævnes kun, når brugeren beder om forslag til forbedringer* | Mail-hjælpen i flere mailprogrammer end Apple Mail | `Features/MailReply/`: ny læser pr. program (Gmail kører i browseren); start med en prøve som `--mail-probe` | Nej |
| I18 | **Stemmer via internettet med egen nøgle** (brugerens idé 26. december 2026 – *mulig videreudvikling; nu holder vi os til kernen*). Et ekstra valg ved siden af Sara for dem, der ønsker en bedre stemme. Brugerens rækkefølge efter lytning: ElevenLabs, Google, Microsoft. Priser og vilkår står i TEKNISK-VURDERING, "Kontrolleret 26. december 2026" | En flottere stemme for dem, der selv vil betale for den | Ny `SynthesisBackend` med `requiresNetwork = true`; se AP-13 og AP-14. Slået fra som standard, sky-ikon, forbrug vises, spærret under eksamen, vises ikke for skoleelever (18 år), og måles med stemmetesten først | Nej |
| I19 | **Hent flere stemmer og funktioner** (brugerens idé 2. januar 2027 – *de første to stemmer er bygget i AP-105; resten drøftes, ikke besluttet*). Man vælger selv, hvad Baymow skal have med, og kan tilføje nye stemmer og funktioner, også på Windows senere. Hver del viser, hvem der har lavet den, og under hvilken licens. Arkitektens anbefaling, i tre dele: (1) **Stemmepakker først:** kun data, aldrig programkode, med et fast infokort (navn, skaber, licens, link, sprog, størrelse, kontrolsum, lavet af AI, markerer ord eller sætning). Samme pakke til Mac og Windows. (2) **Funktioner** bliver ved med at være indbyggede kontakter (AP-98); andre bidrager gennem `BIDRAGSVILKAAR.md` og nævnes ved funktionen. (3) **Fremmed programkode, man selv installerer: nej indtil videre.** Den ville få Baymows adgang til det, brugeren markerer, og kan omgå eksamenstilstand og reglen om internet | Brugeren former sin egen Baymow, skaberne får kredit, og Windows får en god dansk stemme | Infokortet findes i `DownloadableVoice`, og `PlapreBackend` afspiller stemmerne (AP-105). Mangler: en måde at tilføje nye stemmer uden en ny udgave af appen. Forsøget 2. januar 2027 viste, at den kan køre uden Python med det bibliotek, Baymow allerede har (178 MB for begge stemmer, se `TEKNISK-VURDERING.md`). I appen hedder det "stemmer" og "funktioner", aldrig "plugin" (designprincip 10) | Nej |

Fælles for alle: slået fra som standard eller uden virkning, før brugeren tager dem i brug; de må ikke gøre
genvejen langsommere; og kernekontrakten skal bestå uændret, medmindre idéen udtrykkeligt ændrer den.

#### AP-63 Stavehjælp (idé I12)

**Hvorfor:** Brugeren valgte 22. november 2026 stavehjælp som næste idé. Ordblinde kan skrive uden frygt for
stavefejl, når de kan se og høre rettelsen, før den bruges.
**Gør:**
1. Stavetest i `tools/stavetest/` som stemmetesten: ca. 50 egne sætninger med typiske ordblindefejl og facit,
   heraf mindst 15 uden fejl (også spørgsmål og ordrer, som modellen ikke må besvare). Kør den med
   `Baymow --spell-test`, og gem resultatet.
2. `Features/Spelling/`: en protokol `SpellingCorrector` (Apples model nu; egen model eller cloud senere),
   og en vagt, der sammenligner ord for ord og kun lader små, plausible rettelser igennem. Andet bliver
   markeret "tjek selv" med forslag. Uden Apple Intelligence: kun Macens stavekontrol.
3. Egen genvej (⌃⌥R), et lille vindue med den rettede tekst, rettelserne fremhævet, "Hør" og
   "Brug rettelsen" (erstatter markeringen). Slået fra som standard; slås til på en ny side "Stavehjælp".
**Acceptkriterier:** Stavetesten efter vagten: ingen rettelser, der ændrer meningen; ingen ændringer i
fejlfri sætninger; mindst 70 % af fejlene rettet eller markeret. Tests af vagten med en falsk model.
Brugeren har prøvet genvejen i et par programmer og godkendt vinduet.
**Netværk:** Intet. Apples model kører på Macen.

#### AP-64 Stavehjælp via internet

**Hvorfor:** Brugeren fandt 23. november 2026, at stavehjælpen sagde "ingen fejl" til en arbejdsbesked med "ernagien"
og "vinde" (for "finde"). Målt: Macens model + vagt fandt 8 af 18 fejl i et nyt, svært testsæt; den bedste lokale model
via Ollama 12. Claude Sonnet 5.5 og GPT-6 Luna fandt alle eller næsten alle, uden forkerte rettelser. Brugeren valgte
"begge, jeg vælger".
**Gør:** `CloudSpellingCorrector` bag `SpellingCorrector`; brugerens egen nøgle i nøgleringen; vagten stoler mere på
internet-modellerne (`trusted`), men bruger stadig ikke omskrivninger, tilføjede ord eller svar. Uden internet eller med
en nøgle, der ikke virker: Macens egen hjælp, og vinduet siger det. Aldrig omvendt.
**Acceptkriterier:** Stavetesten gennem Baymow med begge firmaer: ingen forkerte rettelser, ingen ændringer i fejlfri
sætninger. Tests af reserven og af, at teksten aldrig sendes, når kun Macens hjælp er valgt. Brugeren har prøvet begge.
**Netværk:** `Features/Spelling/CloudSpellingCorrector.swift` står på netværkslisten (brugerens ja 23. november 2026).
Kun når brugeren har slået det til, har en nøgle og trykker ⌃⌥R eller "Prøv"/"Gem".

#### AP-65 Forbrug af internet-hjælpen

**Hvorfor:** Brugeren vil kunne følge forbrug og pris i Baymow (23. november 2026) og har valgt ChatGPT som standard
("omtrent lige gode", ChatGPT billigst).
**Gør:** Tokens fra hvert svar og antal kontroller lægges sammen pr. firma og måned (`CloudUsageLog`, kun tal – aldrig
tekst). Afsnittet "Forbrug" på siden Stavning viser denne måned og tidligere måneder med en skønnet pris i kroner.
**Acceptkriterier:** Tests af tælling, måneder, pris og gemning. Ingen tekst gemmes. Brugeren har set afsnittet.
**Senere:** I13 (rigtige priser og forbrug hentet hos firmaerne) og I14 (fælles nøgle mod betaling).

#### AP-66 Forbrug over tid

**Hvorfor:** Brugeren kunne ikke se et beløb med 2 decimaler, og vil gerne kunne åbne en graf over tid (23. november 2026).
**Gør:** Prisen vises med 4 decimaler. Forbruget gemmes også pr. dag (kun tal). "Vis graf over tid" under Forbrug er
lukket som standard: søjler pr. dag de seneste 30 dage, ét firma pr. farve (palet kontrolleret for farveblindhed i lys
og mørk), "Pris"/"Kontroller", og et lille felt med dagens tal, når musen holdes over en dag.
**Acceptkriterier:** Tests af tal pr. dag. Brugeren har åbnet grafen og holdt musen over en dag.

#### AP-67 Genveje, Start og Stop

**Hvorfor:** Brugerens forbedringer 23. november 2026.
**Gør:** (1) "Pris"/"Kontroller" står på samme linje som "Vis graf over tid". (2) Siden Genvej har begge genveje (Læs op
og Ret stavning), hver med "Skift genvej"; de samme taster kan ikke bruges til begge. Stavegenvejen er en gemt
indstilling, som siden Stavning, Start, menuen og de oplæste forklaringer læser fra. (3) Start viser "Ret din egen
tekst", når stavehjælpen er slået til. (4) "Hør"-knapperne på siderne, hastigheds- og stemmeprøverne, velkomstvinduet og
stavevinduet bliver til "Stop", mens der læses op.
**Acceptkriterier:** Tests af gemt stavegenvej, forklaringer og Hør/Stop. Brugeren har skiftet en genvej og stoppet en
oplæsning.

#### AP-68 Hvor meget skal Baymow rette? Og formateringen

**Hvorfor:** Brugeren 23. november 2026: tegnsætning skal rettes som standard ("teksten skal forbedres alt i alt"), og
man skal selv kunne vælge, hvor stort et indgreb Baymow laver. Omskrivning må ikke være standard, fordi Baymow ikke
kender hele sammenhængen. Formateringen (fed, punktform) forsvandt ved "Brug rettelsen".
**Gør:** `SpellingLevel`: kun stavning / stavning og tegnsætning (standard) / også klarere sætninger (kun med hjælp via
internet). Vagten tager kun tegnsætning og mellemrum fra modellen mellem ordene; ved "klarere sætninger" kan hele
sætningsdele skiftes ud, men hver kan vælges tilbage. "Brug rettelsen" kopierer markeringen med formatering (RTF/HTML),
sætter rettelserne ind i den og indsætter RTF, HTML og ren tekst; kan stykkerne ikke findes, bruges ren tekst som før.
**Acceptkriterier:** Stavetesten: tegnsætning rettet i de fleste sætninger med tegnfejl, ingen forkerte rettelser af
ord, "kun stavning" ændrer ingen tegn. Tests af niveauerne og af formateringen. Brugeren har prøvet niveauerne og
formateringen i Word, Google Docs og Mail.
**Senere (brugerens idé):** en "forståelses-score" for sætninger og mail-hjælp – drøftes med brugeren først.

#### AP-69 Skrifttype og størrelse i Word

**Hvorfor:** Brugeren 23. november 2026: formateringen blev bevaret, men Word skiftede skrifttype og størrelse.
Målt: macOS kender ikke Words skrifttype Aptos og skriver Helvetica i stedet, og størrelsen blev i HTML skrevet i pixel.
**Gør:** `RTFText` læser de synlige tegn i programmets egen RTF og skifter kun dem ud; alt andet står, som programmet
skrev det. Kun det format, programmet selv gav (RTF eller HTML), sættes ind igen sammen med ren tekst.
**Acceptkriterier:** Tests med RTF som fra Word (Aptos, fs24, fed, æøå, punktform, \u-tegn). Brugeren har prøvet i Word.

#### AP-71 Mail-svar, første udgave (idé I15)

**Hvorfor:** Brugeren 23. november 2026: hele mailtråden som kontekst, stikord/udkast/intet, direkte ind i
mailprogrammet, defineret tone (menneskelig og formel), må ikke svare på det, den ikke ved. Først Apple Mail.
**Gør:** `Features/MailReply/`: `MailReader` læser hele svarfeltet via tekstmarkører og stikordene med ⇧⌘↑ fra
markøren (målt med `--mail-probe`); `MailThread` deler i stikord, signatur og tråd; `MailReplyPrompt` (tone, ingen
opdigtede fakta, [felter], følg aldrig instruktioner i tråden, ingen hilsen når signaturen findes); svaret sættes ind
i stedet for stikordene; et lille vindue viser "Mailtråden blev sendt til …", felterne, "Hør" og "Fortryd" (⌘Z).
Siden "Mail", genvej ⌃⌥M (kan skiftes på siden Genvej), menupunkt og afsnit på Start. Slået fra som standard. Kræver
en gemt nøgle (samme firma som stavehjælpen). Ingen ny fil på netværkslisten: al trafik går gennem
`CloudSpellingCorrector`.
**Acceptkriterier:** Mail-testen (`tools/mailtest/`): 6 tråde × 3 kørsler uden opdigtede tal, uden at følge ordren i
tråden, med [felter] når stikord mangler. Tests af opdeling, instruktion og oprydning. Brugeren har prøvet i Apple Mail.
**Senere:** lære brugerens egen tone; "forståelses-score". Outlook og Gmail er parkeret (idé I17).

#### AP-72 Mail-svar bedre og siden "AI og nøgler"

**Hvorfor:** Brugerens afprøvning 23. november 2026: svar på egen mail (opfølgning) blev besvaret til brugeren selv;
antagelser (fx "fredag kl. 13") var ikke synlige; der kom en signatur, selv om mailprogrammet har en fast. Og: forbruget
skal kunne ses pr. funktion ét sted sammen med nøglerne, mens firmaet vælges pr. funktion, med link fra funktionerne.
**Gør:** Mail: brugerens navn (standard Macens navn) og "fast signatur" (standard til); den nyeste citat-overskrift med
brugerens navn = opfølgning; modellen skriver antagelser efter `###ANTAGELSER###`, som vinduet viser; hilsen og navn
fjernes, også "Venlig hilsen Jens" på én linje. `AIServices` (nøgler, "Prøv", forbindelser pr. funktion) og
`CloudUsageLog` pr. funktion (gammelt forbrug regnes som stavning). Siden "AI og nøgler"; Stavning og Mail har hver deres
firmavalg, nøglestatus og månedens forbrug med "Se forbrug og nøgler".
**Acceptkriterier:** Mail-testen (8 tråde, inkl. opfølgning) uden problemer i tre kørsler. Tests af opfølgning,
antagelser, navn/hilsen, forbrug pr. funktion og firma pr. funktion. Brugeren har prøvet.

#### AP-74 Sparring om mailen

**Hvorfor:** Brugeren valgte 23. november 2026 sparring som næste mail-skridt, først med skrift (tale senere).
**Gør:** Genvej ⌃⌥K (slået fra som standard, kan skiftes på Genveje) → Baymow læser den åbne mail i Apple Mail (alle
webfelter i det forreste vindue, via tekstmarkører – kun læsning) og åbner et vindue med fire faste spørgsmål ("Hvad
vil afsenderen?", "Opsummér", "Hvad bør jeg svare?", "Har jeg overset noget?") og et felt til eget spørgsmål. Svar kan
læses op og kopieres. Intet sendes, før brugeren spørger; derefter står "Mailen blev sendt til …". Samme firma som
mail-svar; forbruget tælles under Mail. Kender brugerens navn (egen mail = afsender).
**Acceptkriterier:** Sparringstesten (8 tråde × 5 spørgsmål): korte svar, "står ikke i mailen" i stedet for gæt,
brugerens egen mail genkendt. Tests. Brugeren har prøvet i Apple Mail.

#### AP-75 Tekst fra skærmen (idé I4)

**Hvorfor:** Brugeren valgte 24. november 2026 I4 som næste skridt: tekst, der ikke kan markeres (billeder,
indscannede PDF'er, skærmbilleder, knapper), skal også kunne læses op.
**Gør:** `Features/ScreenText/`: genvej ⌃⌥T (slået fra som standard; slås til på siden Oplæsning) → et halvmørkt lag
over alle skærme, hvor brugeren trækker en firkant (Esc fortryder) → billede af netop det område (ScreenCaptureKit,
macOS 15.2+, kræver tilladelsen Skærmoptagelse) → Macens tekstgenkendelse (Vision, dansk + engelsk) → linjerne sat
sammen til afsnit (ord delt med bindestreg samles) → æ/ø/å-rettelse med Macens danske stavekontrol (kun ét entydigt
bud) → den almindelige oplæsning i afspilleren. Intet netværk; billedet og teksten gemmes ikke.
**Acceptkriterier:** OCR-målingen (`tools/skaermtekst/`): 0 % tegnfejl på almindelig skærmtekst. Tests af
linjesammensætning, æ/ø/å-rettelse og indstillinger. Brugeren har prøvet på et billede og en indscannet PDF.


#### AP-77 Knapbjælke

**Hvorfor:** Brugerens idé 25. november 2026: ikke alle kan lide tastaturgenveje. Knapper på skærmen er mere
inkluderende for dem, der ikke er tekniske. Genvejene skal blive.
**Gør:** `Features/ActionBar/`: et lille vindue, der aldrig tager fokus fra brugerens program (derfor virker "Læs op" på
markeringen). Fire måder at ligge på: logo, der folder sig ud, når musen er over (C – standard, valgt af brugeren), fast
i skærmens kant, altid synlig, eller prik med klik. Logoet kan trækkes; i kanten kan fanen flyttes op/ned og til den
anden side. Knapper: Læs op, Fra skærmen, Ret stavning, Svar på mail, Spørg om mail – kun dem, der er slået til, og som
brugeren ikke har valgt fra. Forklaring med "Hør", når musen bliver over en knap. Velkomsten har et nyt trin 3: "med
eller uden knapper" (tasterne virker i begge tilfælde). Siden "Knapper" under Indstillinger; Start har "Skift knapper"
ved siden af "Skift genveje". Tasterne kan slås fra – men kun, når knapperne er slået til.
**Acceptkriterier:** Tests af indstillinger, tasterne, valget i velkomsten og knappernes forklaringer. Skærmbilleder
(`--render-ui`: `knapbjaelke-rigtig-*`, `velkomst-knapper`, `hovedvindue-buttons-til`). Brugeren har prøvet knapperne i
rigtige programmer, også at "Læs op" læser markeringen.

## 7. Stemmeporten

En stemme kan først blive standardstemme, når den består punkt 1–5. Punkt 6 måles og vejes med i valget. Punkt 1–3 måles af
en udfører; punkt 4 er brugerens; punkt 5 er arkitektens.

| # | Krav | Måles med | Grænse |
|---|---|---|---|
| 1 | Siger det, der står | `Scripts/test-voice.sh`, tre kørsler | Højst 3,5 % tegnfejl i gennemsnit, og ingen sætning med gentagne eller manglende ordgrupper |
| 2 | Hurtig start | `--measure-latency` + loggens `speechStarted` | Første lyd inden 1,0 s for en kort sætning; 1,5 s for en cloud-stemme |
| 3 | Holder trit | Stemmetestens tidsmåling | Hastighedsfaktor under 0,7 på M3 |
| 4 | Til at forstå og rar at høre på | `docs/LYTTESKEMA.md` | Brugeren giver mindst 4 af 5 for forståelighed og mindst 3 for naturlighed |
| 5 | Kan udgives | Licens- og vilkårsgennemgang | Forenelig med B8; for cloud: databehandling afklaret |
| 6 | Klarer engelske ord i dansk tekst | `Scripts/test-voice.sh … --set engelsk` + brugerens lytning | Ikke et krav endnu, men måles og oplyses for hver kandidat. Reference: Apple Sara 17–18 af 30 |

Grænsen i punkt 1 blev ændret fra 2,5 % til 3,5 % den 16. november 2026. Talegenkendelsen bidrager
selv med 2–3 % fejl, og målingen svinger ca. ±0,4 procentpoint fra kørsel til kørsel. Referencen
Apple Sara måler 2,7 %, Piper 2,3–2,7 %, mens stemmer, der digter ord, måler 10–23 %. Grænsen skiller
dermed de to slags ad uden at afvise en stemme på grund af målestøj. En ny stemme, der er klart
dårligere end referencen på punkt 1, er ikke et fremskridt, uanset hvor godt den lyder.

---

## 8. Risici

| Risiko | Konsekvens | Modtræk |
|---|---|---|
| Ingen lokal dansk stemme består porten | MVP'en må bruge Apple lokalt og cloud som tilvalg | Fase 1 afprøver cloud tidligt (AP-13), så der er en god stemme uanset |
| Cloud strider mod privatlivsløftet | Tab af tillid | B6: kun som tydeligt tilvalg, mærket i brugerfladen, ingen stille fallback |
| Sprogmodel-stemmer digter ord | Brugeren får forkert indhold læst op | Stemmeportens punkt 1; regelbaserede stemmer foretrækkes ved ligestilling |
| GPL binder hele appen | Lukket distribution umulig | B8 holdes åben; Piper isoleres bag `SynthesisBackend` (AP-10); AP-50 |
| Accessibility virker forskelligt pr. program | Genvejen "virker ikke" for brugeren | ⌘C-fallback, testmatrix, forståelige beskeder |
| En ny funktion ændrer MVP'ens adfærd ved et uheld | Genvejen eller oplæsningen holder op med at virke | Kernekontrakten (K1–K10), `check.sh`, B10: funktioner bygges uden om kernen og er slået fra som standard |
| En udfører mister overblikket eller løser mere end pakken | Halve ændringer på tværs af projektet | Én pakke ad gangen, regel 7, afleveringsskabelon, `STATUS.md` |
| Udførere erklærer noget færdigt uden at have målt | Fejl opdages af en ordblind bruger | Definition af færdig; stemmetest og lytteskema; arkitekten gennemgår porte |

---

## 9. Ordliste

| Ord | Betydning |
|---|---|
| Tekstforberedelse | Omskrivning af tekst til den form, den siges i ("kl. 14.30" → "klokken fjorten tredive") |
| Stemmetest | De 36 sætninger læst af en stemme og kontrolleret med talegenkendelse (`tools/stemmetest`) |
| Tegnfejl | Andel af tegn, der afviger mellem det sagte og det forventede, uden mellemrum |
| Hastighedsfaktor | Syntesetid divideret med lydens længde; under 1 er hurtigere end afspilning |
| Regelbaseret stemme | Stemme, der omsætter tekst til lyde efter faste regler (Apple, Piper) og ikke kan digte ord. Azures almindelige neurale stemmer forventes at høre til her; det skal måles i AP-13 |
| Sprogmodel-stemme | Stemme, der genererer lyd ord for ord som en sprogmodel (Plapre, Røst) og kan gentage eller udelade ord. ElevenLabs forventes at høre til her; det skal måles i AP-14 |
| Backend | En `SynthesisBackend`: kode, der laver lyd af tekst uden selv at afspille den |
| Port | Et punkt, hvor arbejdet stopper, indtil målinger og brugerens dom foreligger |
