# Baymow – teknisk vurdering og udviklingsplan

Appen hedder **Baymow** (tidligere arbejdstitel: Oplæser). App-id `dk.jpmag.baymow` (fra 21. november 2026; før `dk.baymow.app`).

Dette dokument er projektets logbog over målinger og fund. Den gældende plan står i `PROJEKTPLAN.md`;
udviklingsplanen i afsnit 4 her er historisk.

Status pr. 16. november 2026: prototypen til milepæl 1 er bygget, og dens logik er dækket af
automatiske tests. Tekstindfangning fra andre programmer er **ikke afprøvet endnu**, fordi det
kræver, at Tilgængelighed-tilladelsen gives manuelt på maskinen. Se "Sådan tester du milepæl 1".

## 1. Afklaringer

Ingen uklarheder blokerer milepæl 1–3. Tre punkter kræver en beslutning inden milepæl 4:

1. **Download af stemmer.** Apples systemstemmer kan ikke hentes eller slettes af en
   tredjepartsapp – kun af brugeren selv i Systemindstillinger. Kravet om, at stemmebiblioteket
   selv downloader, verificerer og sletter stemmer, kan derfor kun opfyldes med en ekstra,
   medleveret TTS-motor (se afsnit 3). Indtil da viser biblioteket de installerede systemstemmer
   og forklarer, hvor bedre stemmer hentes.
2. **Dansk stemmekvalitet.** På testmaskinen findes kun den kompakte "Sara". Om den er god nok
   til målgruppen, er en produktbeslutning, der bør træffes ved at lytte – ikke ved at læse om det.
3. **Licens til neurale stemmer.** De realistiske danske alternativer har uafklarede eller
   besværlige vilkår (afsnit 3). Skal appen på sigt sælges som lukket kildekode, bør valget
   vurderes juridisk, før der bygges på det.

Valg truffet uden at spørge, fordi de er nemme at ændre: standardgenvej ⌃⌥S, minimum macOS 14,
brugerflade kun på dansk, hastighed 0,5×–2,0× i trin på 0,1.

## 2. Arkitektur

Én Swift-pakke med et bibliotek (`BaymowKit`) og en tynd eksekverbar fil. Ingen eksterne
afhængigheder.

| Ansvar | Fil | Bemærkning |
|---|---|---|
| AppShell | `AppShell.swift`, `MainWindow.swift` | AppKit-livscyklus, menulinje, SwiftUI-hovedvindue |
| GlobalShortcutManager | `GlobalShortcutManager.swift` | Carbon-hotkey; kræver ingen tilladelse |
| TextCaptureService | `TextCaptureService.swift` | Accessibility først, udklipsholder som fallback |
| LanguageDetectionService | `LanguageDetectionService.swift` | `NLLanguageRecognizer` begrænset til understøttede sprog; indeholder også opdeling i sætningsbidder |
| ReadingSessionManager | `ReadingSessionManager.swift` | Én session ad gangen, tekst kun i hukommelsen |
| SpeechEngine | `SpeechEngine.swift` | Protokol + `AppleSpeechEngine` |
| VoiceManager / VoiceCatalog | `VoiceCatalog.swift` | Samler stemmer på tværs af motorer |
| FloatingPlayer | `FloatingPlayer.swift` | Ikke-aktiverende panel + diskrete beskeder |
| SettingsStore | `SettingsStore.swift` | UserDefaults |
| DiagnosticsService | `DiagnosticsService.swift` | JSON-linjer i `~/Library/Logs/Baymow/` |
| ModelDownloader | – | Bygges først, når der er en motor med egne modeller (milepæl 4) |

Tre designvalg, der bærer de fremtidige udvidelser:

- **Teksten læses i sætningsbidder.** Sessionen ved hele tiden, hvilket ord der læses. Det giver
  hastigheds- og sprogskift midt i en tekst nu, og er grundlaget for ordfremhævning, sprogskift
  undervejs og neurale motorer, der skal kunne starte, før hele teksten er syntetiseret.
- **Motoren må ikke sende events efter stop.** Den regel står i protokollen og er testet; det er
  den, der forhindrer overlap, når en ny oplæsning erstatter en gammel.
- **Fejlloggen har ingen fritekst-parameter.** Den tager kun faste hændelsestyper, bundle-id og
  et tal, så markeret tekst ikke kan havne i loggen ved en programmeringsfejl.

Appen er ikke sandboxet. Det er en forudsætning for at læse markeret tekst i andre programmer og
er foreneligt med den planlagte distribution (signeret og notariseret DMG uden for App Store).

## 3. Tekniske risici

### Tekstindfangning

| Trin | Metode | Forventet dækning |
|---|---|---|
| 1 | `AXSelectedText` på det fokuserede element | Native programmer, Safari, Word, de fleste tekstfelter |
| 2 | `AXSelectedTextMarkerRange` → `AXStringForTextMarkerRange` | WebKit-indhold, hvor trin 1 er tomt |
| 3 | Simuleret ⌘C med gendannelse af udklipsholderen | Chrome uden aktivt tilgængelighedstræ, Google Docs, Preview-PDF'er |

Fund fra første afprøvning (16. november 2026), målt med `--ax-diagnose`:

- **Safari** melder ikke altid et fokuseret element, og sidens webområde har ikke
  `AXSelectedText`. Markeringen kan derimod læses med tekstmarkører direkte på webområdet.
  Indfangningen søger derfor nu efter webområder i det forreste vindue (ca. 20 ms), hvis det
  fokuserede element ikke giver noget. Første afprøvning brugte fallbacken og tog 546 ms til
  indfanget tekst; rettelsen er endnu ikke bekræftet med en ny måling.
- **Chrome** udstillede intet webområde i forsøgene og afviste både `AXManualAccessibility` og
  `AXEnhancedUserInterface`. Chrome var ikke forrest under forsøgene, så det er ikke afgjort, om
  Accessibility kan bruges. Indtil videre hentes tekst i Chrome via fallbacken.
- **Electron-programmer** bygger først deres tilgængelighedstræ efter første forespørgsel:
  første oplæsning brugte fallbacken (371 ms), den næste Accessibility (10 ms).

Kendte begrænsninger ved fallbacken (trin 3):

- Den markerede tekst ligger i udklipsholderen i op til et halvt sekund. Et program, der gemmer
  udklipshistorik, kan nå at opfange den. Det er den eneste kendte vej, hvor tekst kan forlade
  appens hukommelse, og den bør nævnes i privatlivsteksten.
- Er intet markeret, giver nogle programmer en systemlyd ved ⌘C.
- Fallbacken venter på, at genvejens taster slippes, før ⌘C sendes. Det er hovedparten af dens
  300–550 ms.
- Programmer, der spærrer for kopiering (visse DRM-beskyttede PDF'er og e-bogslæsere), og
  indscannede PDF'er uden tekstlag kan ikke understøttes.

### Dansk offline-TTS

Beslutning 16. november 2026: Apples stemmer er ikke gode nok som hovedstemme og beholdes kun
som fallback. Fire alternativer er afprøvet på testmaskinen (M3 Pro) med samme danske tekst.
Lydprøverne ligger i `stemmeproever/`. Lydkvaliteten er ikke bedømt – det skal gøres ved at lytte.

| Fil | Model | Størrelse | Hastighed (syntesetid ÷ lydens længde) | Kort sætning klar efter | Licens |
|---|---|---|---|---|---|
| `1-apple-sara.wav` | Apple Sara (reference) | 0 | øjeblikkelig | ca. 10 ms | Systemstemme |
| `2-piper-talesyntese.wav` | Piper `da_DK-talesyntese-medium` | 63 MB | 0,02 (50× realtid) | 0,05 s | Data CC0 ifølge vedligeholderen, dog med forbehold om kilden. Kræver espeak-ng (GPL-3.0); nyere Piper er selv GPL-3.0 |
| `3-roest-v3-350m.wav` | Røst v3 350m (Alexandra Instituttet) | 4,0 GB | ca. 1,0 | 4,0 s | OpenRAIL |
| `4-roest-v3-500m.wav` | Røst v3 500m | flere GB | 2–6 | 6,6 s | OpenRAIL |
| `5-plapre3-ida.wav`, `5-plapre3-tor.wav` | Plapre 3 (syv.ai), ONNX | 1,9 GB | 0,63 | 2,0 s uden streaming; første sekunds lydtokens efter ca. 0,5 s | CC BY 4.0; dekoder MIT, vocoder Apache-2.0 |

Målingerne for Røst er med PyTorch på Apples GPU (MPS), for Plapre og Piper med ONNX Runtime på CPU.
Røst og Plapre er målt uden optimering; tallene er udgangspunkter, ikke grænser.

Brugerens bedømmelse efter lytning (16. november 2026): Røst v3 500m lyder bedst. Plapres
stemme Tor er god, men havde enkelte fejl og talte for langsomt. Opfølgende forsøg:

| Fil | Hvad er ændret | Resultat |
|---|---|---|
| `6-plapre3-tor-rolig.wav` | Temperatur sænket fra 0,7 til 0,4 for færre tilfældige valg | 26 s i stedet for 28,5 s; om fejlene er væk, skal høres |
| `6-plapre3-tor-rolig-tempo-1.25.wav` | Samme, afspillet 25 % hurtigere med `AVAudioUnitTimePitch` (uændret tonehøjde) | 21 s. Samme teknik kan drive appens hastighedsknap |
| `7-plapre3-med-roest-stemme.wav` | Plapre med en stemme udledt af Røst-prøven (stemmekloning ud fra 19 s lyd, tog 0,8 s) | 21,6 s – tempoet følger stemmen. Ligheden med Røst skal høres |

Røst 500m blev også målt på CPU i stedet for GPU: 4–7 gange langsommere end realtid, altså ikke
bedre. Med PyTorch kan den ikke bruges til direkte oplæsning på denne Mac. En hurtigere udgave
ville kræve en egentlig portering (fx til MLX) med usikkert udfald.

Bemærk om lånt stemme: Røsts stemmer stammer fra CoRal-tts-datasættet (CC0). Før en klonet
stemme udgives i et produkt, bør det afklares med Alexandra Instituttet, at det er i orden.

### Måling af oplæsningsfejl (16. november 2026)

Brugeren hørte, at de naturlige stemmer læser tal og nogle ord forkert. Det er målt: hver
stemme læste 36 sætninger (prosa, tal, datoer og klokkeslæt, penge og enheder, forkortelser,
svære ord), og optagelserne blev transskriberet med Whisper large-v3-turbo og sammenlignet med
den tekst, der skulle siges. Testsæt, scripts og rå resultater ligger i `tools/stemmetest/`.

| Stemme | Sætninger uden afvigelse | Tegnfejl i gennemsnit |
|---|---|---|
| Piper + egen tekstforberedelse | 27 af 36 | 1,0 % |
| Apple Sara (rå tekst) | 23 af 36 | 2,5 % |
| Piper (rå tekst) | 16 af 36 | 7,5 % |
| Plapre 3, Tor, forsigtigst mulig (temperatur 0) | 15 af 36 | 14,3 % |
| Plapre 3 med Røst-stemme, temperatur 0,4 | 14 af 36 | 10,3 % |
| Plapre 3, Tor, temperatur 0,4 | 14 af 36 | 16,3 % |
| Plapre 3, Tor, temperatur 0,7 | 9 af 36 | 22,8 % |

Sådan skal tallene læses:

- Talegenkendelsen laver selv småfejl (fx "afguder" for "afkoder", "pære" for "pærer"), så
  "uden afvigelse" undervurderer alle stemmer. Forskellen mellem stemmerne er det, der tæller.
- **Plapre gentager stumper af sætningen** ("vedtog lovforslaget vedtog lovforslaget") i 9–19
  af de 36 sætninger afhængigt af indstilling. Gentagelserne findes i selve lyden: de berørte
  optagelser er ca. 30 % længere. Det forklarer også, at stemmen virkede langsom.
- Min afvikling af Plapre er kontrolleret mod originalens kode på prompt, tokenisering,
  stemmedata og mellemlager, uden at finde forskelle. Jeg kan ikke afgøre, om fejlen ligger i
  tredjepartens ONNX-konvertering eller i modellen selv. Det kræver originalmodellen, som
  ligger bag en vilkårsaccept på Hugging Face. Modelkortet angiver selv 1,67 % tegnfejl, altså
  langt bedre end målt her.
- **Tekstforberedelsen betyder mest.** Piper gik fra 16 til 27 fejlfri sætninger alene ved, at
  tal, klokkeslæt, datoer, enheder og forkortelser blev skrevet ud som ord først. Uden den læste
  Piper fx "150" som "en komma fem", "bl.a." som "bæl er" og "kl." som "kåreil". Også Apple
  fejler på rå tekst ("07:45" blev til "syv hundrede og femogfyrre").
- `num2words`, som de første Plapre-prøver brugte, skriver dårligt dansk ("ettusinde og
  tohundrede og halvtreds", "en millioner"). Den er erstattet af egen kode (`danorm.py`).
- Røst 500m er ikke målt, fordi den er for langsom til at være relevant. Automatisk kontrol
  med gentagelse er ikke afprøvet: med fejl i hver anden sætning ville den koste for meget ventetid.

Konsekvens: Plapre er sat i bero, indtil originalmodellen kan afprøves. Tekstforberedelsen
skal bygges ind i appen uanset stemmevalg. Piper med tekstforberedelse er den mest pålidelige
kandidat; lydprøve i `stemmeproever/8-piper-med-tekstforberedelse.wav`.

Kendt mangel i `danorm.py`: en forkortelse først i en sætning mister sit store bogstav, og
"et"/"en" foran intetkønsord afgøres ikke.

Vurdering fra før målingen (Plapre-anbefalingen gælder ikke længere):

- **Plapre 3 er den foreløbige hovedkandidat.** Den er hurtigere end realtid på CPU, har fem
  indbyggede stemmer (tor, ida, liv, ask, kaj), ingen GPL-dele, kører i ONNX Runtime (som kan
  bygges ind i en Swift-app) og har ingen fonemiseringsafhængighed. Licensen tillader
  kommerciel brug mod kreditering.
- For at nå ca. ét sekund til første lyd skal lyden afspilles, mens resten genereres
  (streaming). Sprogmodellen leverer det første sekunds lydtokens efter ca. 0,5 s, men
  bidvis dekodning er ikke afprøvet og kan give hørbare overgange.
- Plapres modelkort advarer om, at modellen lejlighedsvis siger et ord forkert, fordi den
  sampler. For et hjælpemiddel til ordblinde er det en reel risiko, som skal vurderes ved
  længere lytning.
- Plapre kan kun dansk. Engelsk kræver en anden motor – Apples stemmer indtil videre.
- Plapres originale modeller på Hugging Face kræver accept af vilkår; ONNX-udgaven, der er
  brugt her, er en tredjeparts konvertering (`elgehelge/plapre-onnx-web`). Før udgivelse bør
  vilkårene for originalen læses, og konverteringen enten verificeres eller laves selv.
- **Piper** er uovertruffen på hastighed og størrelse og en oplagt "hurtig" stemme, hvis
  kvaliteten er god nok og GPL-spørgsmålet kan løses (fx ved at appen udgives som åben kildekode).
  Teknisk note: espeak-ng fejler, hvis stien til dens data er længere end ca. 160 tegn.
- **Røst v3** er for langsom og for stor til direkte oplæsning på denne maskine i den afprøvede form.
- Tal skal skrives ud som ord før syntese (Plapre og Røst). Det er afprøvet med `num2words`
  i Python; i appen skal det laves i Swift (`NumberFormatter` med `.spellOut` og dansk locale).

Kilder: [Plapre 3](https://huggingface.co/syvai/plapre-3),
[Plapre ONNX](https://huggingface.co/elgehelge/plapre-onnx-web),
[Plapre-kode](https://github.com/syv-ai/plapre),
[Røst v3 350m](https://huggingface.co/CoRal-project/roest-v3-chatterbox-350m),
[Røst v3 500m](https://huggingface.co/CoRal-project/roest-v3-chatterbox-500m),
[Piper-modelkort](https://huggingface.co/rhasspy/piper-voices/blob/main/da/da_DK/talesyntese/medium/MODEL_CARD),
[afklaring af Pipers danske datasæt](https://huggingface.co/rhasspy/piper-voices/discussions/12).

### Piper og tekstforberedelse i appen (16. november 2026)

Bygget ind:

- `DanishTextNormalizer.swift`: tekstforberedelsen fra målingen, porteret til Swift. Bruges for
  al dansk tekst, uanset motor. De 36 testsætninger er nu en automatisk test.
- `PiperSpeechEngine.swift`: Piper via sherpa-onnx v1.13.8, linket statisk. Teksten syntetiseres
  sætning for sætning i baggrunden og afspilles, så snart første sætning er klar.
- `ModelDownloader.swift`: henter en stemme fra en fast liste, kontrollerer SHA-256, pakker ud og
  installerer i `~/Library/Application Support/Baymow/Voices/`. Kan også fjerne stemmen igen.
  Det er appens eneste netværksadgang og sker kun, når brugeren trykker "Hent".
- Hentede neurale stemmer vælges frem for Apples, medmindre brugeren har valgt en anden.

Verificeret:

- 25 automatiske tests består.
- Appens egen Piper-oplæsning af de 36 testsætninger, kontrolleret med talegenkendelse:
  26 uden afvigelse, 1,9 % tegnfejl (Python-prototypen: 27 og 1,0 %; Apple på rå tekst: 23 og 2,5 %).
- Syntese: 119 s lyd på 5,2 s. Motoren melder start efter 20–30 ms, når modellen er indlæst
  (160 ms første gang), målt lydløst.
- Download, kontrolsum og udpakning er kørt for alvor mod GitHub.

Ikke verificeret: oplæsning med Piper via genvejen, pause/fortsæt under Piper-afspilning, og
sektionen "Hent stemmer" i vinduet (ikke set på skærmen).

Kendte svagheder:

- "kl. 9.00 den 3. maj" blev hørt som "klokken ni tredive" i begge Piper-målinger. Ordet "den"
  forsvinder efter et helt klokkeslæt.
- Hastigheden ændres ved at syntetisere bidden igen fra den aktuelle sætning, så et par ord kan
  blive gentaget ved hastighedsskift.
- Ordposition findes ikke for Piper (kun sætningsposition). Ordfremhævning kræver mere arbejde.

**Licens – skal afklares før udgivelse.** sherpa-onnx er Apache-2.0, men version 1.x indeholder
espeak-ng (GPL-3.0), som nu er linket ind i appen. Appen kan derfor i sin nuværende form kun
distribueres under GPL. sherpa-onnx 2.x har fjernet espeak-ng fra biblioteket og forventer, at
udtalen leveres udefra; det åbner for at holde GPL-delen i et separat hjælpeprogram. Det er en
juridisk vurdering, som ikke er foretaget her.

Kilder til de vendorerede filer (ligger i `Vendor/`, kontrolsummer SHA-256):

- `sherpa-onnx-v1.13.8-osx-arm64-static-lib.tar.bz2` fra github.com/k2-fsa/sherpa-onnx, release
  v1.13.8: `9091bf160dc7fdacedbc906b212badf53c2993f4e5277a0e03998e96c31d60da`
- `vits-piper-da_DK-talesyntese-medium.tar.bz2`, release `tts-models`:
  `f2e2cbcdb2b21e76f93635b35105d07b37997ace434d7289d04b689a97c19bd0`

### Hvorfor lød Piper uforståelig? (AP-12, 16. november 2026)

Brugeren hørte Piper via genvejen på tekst fra Claude-appen og fandt den "næsten uforståelig".
Undersøgt:

| Mulig årsag | Fund |
|---|---|
| For høj hastighed | Nej. Ingen hastighed var gemt; appen brugte 1,0 |
| Forkerte modelindstillinger | Nej. `noise_scale` 0,667, `length_scale` 1, `noise_w` 0,8 – som i modellens egen fil |
| Klipning eller forkert samplerate | Nej. Maks. amplitude 0,74; 22.050 Hz hele vejen |
| Flere ordfejl i appen end i Python-prototypen | Nej. 25–26 af 36 i tre kørsler, mod 26–27 før |
| Teksten | **Sandsynligt.** Teksten var teknisk dansk med engelske navne og fagord |

Ti sætninger af samme slags (fx "Azure er det oplagte cloud-valg") blev læst af begge stemmer og
kontrolleret med talegenkendelse: Piper 6,1 % tegnfejl, Apple Sara 7,6 % – mod ca. 2,5 % på almindelig
dansk. "Chrome" blev hørt som "krume", "cloud-valg" som "kludval", "Azure" som "er sur".

Konklusion: Der er ikke fundet nogen fejl i appens brug af Piper. Enten var det teksten, der gjorde
oplæsningen svær at forstå – og så gælder det også Apple – eller også er det stemmens klang, som
ingen måling her fanger. Lyttepakken (`stemmeproever/piper-talesyntese/` mod `apple-sara/`, tre
almindelige danske tekster) er lavet for at afgøre det. Engelske ord i dansk tekst er en selvstændig
opgave (AP-24).

### Apples større danske stemmer (AP-11, 17. november 2026)

Brugeren hentede de danske stemmer i Systemindstillinger. macOS tilbød to: **Sara (Enhanced)** og
**Magnus (Enhanced)** (kvalitet "Forbedret"; ingen Premium-stemmer på dansk).

| Stemme | 36 danske sætninger | 30 med engelske ord | 52 tekstforberedelsestilfælde | Start (lydløs måling) |
|---|---|---|---|---|
| Sara (kompakt) | 23/36, 2,8 % | 17/30, 7,4 % | 26/52, 10,9 % | ca. 10 ms |
| **Sara (Enhanced)** | **27/36, 1,7 %** | **19/30, 5,9 %** | 27/52, 10,0 % | – |
| Magnus (Enhanced) | 21/36, 4,1 % | 16/30, 7,9 % | 29/52, 6,7 % | 9–37 ms |
| Piper talesyntese | 28/36, 1,4 % | 14/30, 8,4 % (18 med udtaleliste) | 32/52, 5,4 % | 37–119 ms |

Sara (Enhanced) består stemmeportens krav 1 og er den bedste stemme på engelske ord i dansk tekst.
Magnus består ikke krav 1. Magnus' ene "gentagelse" er en målefejl (talegenkendelsen hørte "i et" to gange);
Apples stemmer kan ikke gentage ord. Apple-stemmer giver samme lyd hver gang, så én kørsel er nok.

Brugen i Chrome (17. november): teksten blev hentet med kopiering på 654 ms, og oplæsningen startede
efter 831 ms med Magnus (Enhanced). Baymow valgte Magnus selv, fordi de to nye stemmer har samme kvalitet
og Magnus kommer først i alfabetet – se AP-11-afleveringen.

### Hukommelse ved lange tekster (AP-21, 17. november 2026)

Målt med `Baymow --memory-selftest` (20.000 tegn, skift af tekst midt i, luk; tre gange i træk):

| | Før rettelsen | Efter rettelsen |
|---|---|---|
| Apple Sara | +1,8 MB efter luk | +2 til +4 MB efter luk, ingen vækst |
| Piper | +230 MB efter luk (hele teksten lavet til lyd på én gang) | under udgangspunktet efter luk |

Pipers motor bruger selv 180 MB på én kort sætning og 350 MB på en lang tekst og giver det ikke tilbage,
før den lukkes. Baymow laver nu højst to sætninger lyd forud og lukker Pipers motor efter 60 s uden brug.

### Programmer i brug (fra loggen, 18. november 2026)

Loggen gemmer kun program, metode og tid – aldrig tekst. Brugerens egen brug efter nedbrudsrettelsen:

| Program | Metode | Antal |
|---|---|---|
| VS Code | Tilgængelighed (26), webtekst (8), kopiering (1) | 35 |
| Google Chrome | Kopiering | 4 |
| Codex | Kopiering | 4 |
| Claude | Tilgængelighed | 2 |
| Mail | Webtekst | 2 |

### Cloud-stemmer (ElevenLabs m.fl.)

Undersøgt på brugerens ønske. **Dette er et brud med specifikationens principper om offline-first
og privacy-first**: den markerede tekst skal sendes til en ekstern tjeneste. Hvis det tilbydes,
bør det være et tydeligt tilvalg pr. stemme, slået fra som standard, og aldrig en stille fallback.

Priser pr. million tegn, som rapporteret af tredjepartskilder i efteråret 2026 – skal bekræftes
på udbydernes egne prissider:

| Tjeneste | Dansk | Pris pr. 1 mio. tegn | Gratis pr. måned |
|---|---|---|---|
| ElevenLabs Flash v2.5 | Ja | 40 USD | Lille gratisplan |
| ElevenLabs Multilingual v2 / v3 | Ja | 80 USD | Lille gratisplan |
| Azure Speech, neurale stemmer (Christel, Jeppe) | Ja | ca. 15 USD (HD: 22 USD) | 0,5 mio. tegn |
| Google Cloud, Chirp 3 HD | Ikke bekræftet | 30 USD | 1 mio. tegn |
| Amazon Polly, neural (Sofie) | Ja | ca. 16 USD | – |
| OpenAI gpt-4o-mini-tts | Følger Whispers sprog; dansk kvalitet ukendt | Afregnes pr. token | – |

Regneeksempel (egen antagelse: oplæsning ca. 900 tegn i minuttet, 22 dage om måneden):

| Brug | Tegn pr. måned | ElevenLabs Flash | ElevenLabs v3 | Azure neural |
|---|---|---|---|---|
| 30 min. om dagen | ca. 0,6 mio. | 24 USD | 48 USD | 9 USD |
| 2 timer om dagen | ca. 2,4 mio. | 96 USD | 192 USD | 36 USD |

Vurdering:

- **ElevenLabs kan ikke betale sig som standardstemme.** Prisen pr. bruger overstiger, hvad et
  hjælpemiddel realistisk kan koste, og en ordblind bruger læser meget. Som tilvalg med brugerens
  egen API-nøgle er det muligt.
- **Azure er det mest oplagte cloud-valg**, hvis der skal være ét: en fjerdedel til en femtedel
  af ElevenLabs' pris, datacentre i EU, og dets almindelige neurale stemmer er af den regelbaserede
  type, der ikke digter ord. Kvaliteten på dansk er ikke afprøvet her; det kræver en konto.
- Med brugerens egen nøgle gælder gratiskvoterne pr. bruger, så let brug kan være gratis.
- Dataopbevaring og GDPR-vilkår (herunder om ElevenLabs tilbyder nul-opbevaring uden for
  enterprise-aftaler) fandt jeg ikke bekræftet og skal afklares før et valg.
- Arkitekturen kan bære det: en cloud-motor er endnu en `SpeechEngine`, der leverer lyd til samme
  afspiller som Piper. Afspilningsdelen i `PiperSpeechEngine` skal dog først trækkes ud til en
  fælles komponent.

#### Kontrolleret 26. december 2026 på udbydernes egne sider

Tallene her gælder frem for tabellen ovenfor. Regnet med 900 tegn i minuttet. 30 min. om dagen i 22 dage er 594.000 tegn.

| Tjeneste | Dansk | Pr. 1 mio. tegn | Pr. times lytning | 30 min. om dagen, pr. måned |
|---|---|---|---|---|
| ElevenLabs Flash v2.5 / v4 Turbo | Ja | 40 USD | 2,16 USD | 24 USD |
| ElevenLabs v4 / v3 / Multilingual v2 | Ja | 80 USD | 4,32 USD | 48 USD |
| Google Chirp 3 HD | Ja (da-DK) | 30 USD, 1 mio. gratis pr. måned | 1,62 USD | 0 USD inden for det gratis |
| Azure neural (Christel, Jeppe) | Ja | 15 USD, 0,5 mio. gratis pr. måned (HD: 22 USD) | 0,81 USD | ca. 1,40 USD efter det gratis |

- **ElevenLabs med egen nøgle:** gratisplanen giver 10.000 point, ca. 22 min. med de hurtige stemmer eller 11 min. med de bedste. Den må kun
  bruges privat og kræver, at ElevenLabs nævnes. Starter (6 USD) giver ca. 67 min., Creator (22 USD) ca. 4,5 time. Man skal være 18 år.
- **ElevenLabs videresolgt af Baymow:** forbudt på Free, Starter, Creator og Pro (OEM-vilkår 2B). Kræver mindst Scale: 299 USD om måneden.
  Vilkårene nævner ikke apps, hvor hver bruger indsætter sin egen nøgle. Det er ikke afklaret.
- **Tekst til træning:** ElevenLabs må som udgangspunkt bruge indsendt tekst til at forbedre deres tjeneste. Det kan slås fra under "Data use".
  Nul-opbevaring findes kun på Enterprise.
- **OpenAI:** gpt-4o-mini-tts, tts-1 og tts-1-hd lukker 6. januar 2027. Afløseren er en samtalemodel, som ifølge OpenAI ikke altid siger teksten
  ord for ord. Den nøgle, folk har til stavehjælp, kan derfor ikke genbruges til oplæsning.
- **Google og Microsoft gemmer ikke teksten** ifølge deres egne sider (Google: logger ingen tekst eller lyd; Microsoft: gemmer ikke tekst ved
  almindelig oplæsning). Begge kræver et betalingskort for at oprette en konto, også til det gratis.
- **Kan høres uden konto:** Google har 35 danske lydprøver (30 af dem Chirp 3 HD) på siden
  [Supported voices](https://docs.cloud.google.com/text-to-speech/docs/list-voices-and-types). Microsoft har Christel, Jeppe, Grant og Harper i
  [Voice Gallery](https://speech.microsoft.com/portal/voicegallery), når sproget sættes til Danish (Denmark).
- **Ikke afklaret:** om Google kan bruges med en almindelig nøgle (siden om adgang nævner det ikke), og hvordan stemmerne læser dansk.

Kilder: [ElevenLabs API-priser](https://elevenlabs.io/pricing/api), [planer](https://elevenlabs.io/pricing), [vilkår (EU)](https://elevenlabs.io/terms-of-use-eu),
[OEM-vilkår](https://elevenlabs.io/oem-terms), [Google-priser](https://cloud.google.com/text-to-speech/pricing),
[Google Chirp 3 HD](https://docs.cloud.google.com/text-to-speech/docs/chirp3-hd), [Azures prisliste](https://prices.azure.com/api/retail/prices),
[OpenAI, lukkede modeller](https://developers.openai.com/api/docs/deprecations).

#### Ældre kilder (efterår 2026)

Kilder: [ElevenLabs-priser (modelslab)](https://modelslab.com/elevenlabs-api-pricing),
[ElevenLabs-priser (oakgen)](https://oakgen.ai/blog/elevenlabs-pricing-limits-cost),
[ElevenLabs sprog](https://elevenlabs.io/docs/help-center/other/what-languages-do-you-support),
[Azure-priser](https://texttolab.com/blog/azure-text-to-speech-pricing),
[Azure sprog og stemmer](https://learn.microsoft.com/en-us/azure/ai-services/speech-service/language-support),
[Azure HD-prisændring](https://techcommunity.microsoft.com/blog/azure-ai-foundry-blog/azure-speech-%E2%80%93-neural-hd-text-to-speech-recent-voice-updates/4505380),
[Google Cloud TTS-priser](https://www.developersdigest.tech/models/speech/google-cloud),
[OpenAI gpt-4o-mini-tts](https://developers.openai.com/api/docs/models/gpt-4o-mini-tts),
[Amazon Polly-omkostninger](https://costbench.com/software/voice-apis/amazon-polly-api/hidden-costs/).

### Stavehjælp: lokal sprogmodel eller cloud? (idé I12, 22. november 2026)

Brugerens idé: en lille lokal model, der kun retter stavefejl, eller en tilkoblet AI-konto (ChatGPT, Claude).
Målt på brugerens Mac (M3 Pro, 18 GB, macOS 26) med egne testsætninger – ingen brugertekst, intet netværk.

**Tre muligheder:**

| | Macens stavekontrol (`NSSpellChecker`) | Apples indbyggede sprogmodel (Foundation Models) | Cloud (Claude, ChatGPT) |
|---|---|---|---|
| Findes på Macen | Ja, dansk indbygget | Ja: tilgængelig og understøtter dansk (målt) | Nej, kræver konto |
| Download / afhængighed | Ingen | Ingen (kræver Apple Intelligence slået til og en M-chip) | API-nøgle; netværk |
| Pris | Gratis | Gratis | Betaling pr. brug. Et ChatGPT- eller Claude-abonnement kan ikke bruges af andre apps; det kræver en særskilt API-konto |
| Privatliv | Lokalt | Lokalt | Teksten forlader Macen – kun som tydeligt tilvalg (som B6) |
| Fanger | Ord, der ikke findes ("mårgen") | Også rigtige ord i forkert sammenhæng ("tit" → "tid"), bøjning og kommaer | Forventeligt bedst; ikke målt |
| Tid | Med det samme | 0,3–1,9 s pr. sætning (snit 0,5 s) | Netværk + svar, typisk 1–3 s |

**Målt med Apples sprogmodel (9 sætninger med typiske ordblindefejl):**
- Rettet rigtigt: "tit/mårgen/mødde/vigtig" → "tid/morgen/møde/vigtige" og komma; "hussk" → "huske";
  "arbejte" → "arbejde"; kommaer sat korrekt; en fejlfri sætning blev ikke ændret.
- **Farlige fejl** (3 af 9): "mælg" → "mel" (skulle være "mælk" – betydningen ændret); "Jeg vil gerne have at du
  sender mig rabbordet indenn fredag" → "Jeg sender dig rabatten inden fredag" (omskrevet, betydning ændret);
  et spørgsmål blev *besvaret* i stedet for rettet.
- Macens stavekontrol fandt kun "mårgen" og "mødde" og gav forslag i en tilfældig rækkefølge ("margen" før "morgen").

**Vurdering:** Apples model er det rigtige første trin – gratis, lokal, hurtig og allerede på Macen. Men den
må aldrig rette i stilhed. Samme princip som for stemmerne: en rettelse, der lyder rigtig, men ændrer meningen,
er en fejl. Derfor:
1. Brugeren ser og hører ændringerne og vælger selv "Brug rettelsen". Intet erstattes automatisk.
2. Vagt: sammenlign ord for ord. Er der tilføjet eller fjernet ord, eller er et ord ændret mere end et par bogstaver
   uden at være Macens stavekontrols forslag, afvises rettelsen af det ord, og Baymow viser kun stavekontrollens
   forslag.
3. En stavetest som stemmetesten (ca. 40 sætninger med kendte ordblindefejl og facit) måler, hvor ofte rettelsen
   er rigtig, og hvor ofte meningen ændres. Den skal bestås, før funktionen kan slås til.
4. En egen lokal model (fx via MLX) kræver en download på 1–4 GB og en ny afhængighed; kun hvis Apples model ikke
   består stavetesten.
5. Cloud er et senere tilvalg bag samme protokol, med brugerens egen API-nøgle, mærket tydeligt og aldrig stille
   fallback. Kræver brugerens ja (B6-princippet) og en plads på netværkslisten.

**Bygget i AP-63 (22. november 2026).** Vagten blev udvidet: når stavekontrollen har bud, der ligner det skrevne mere
end modellens rettelse, vælger modellen blandt dem ud fra sætningen (svaret kan kun være et af ordene) – det rettede
"mælg" → "mælk", "tenge" → "tegne". Målt på et kontrolsæt, skrevet efter vagten var indstillet: modellen alene 11
forkerte rettelser, med vagten 0; 13 af 14 fejl rettet eller markeret. Detaljer i `docs/afleveringer/AP-63.md`.

### Stavehjælp: lokal, Ollama eller internet? (AP-64, 23. november 2026)

Brugerens egen tekst viste, at testsættet var for let: Macens danske stavekontrol godkender "ernagien", og Macens model
fanger ikke rigtige ord brugt forkert ("vinde" for "finde"). Nyt testsæt `tools/stavetest/svaer.tsv` (35 sætninger i
stil med en arbejdsbesked, 18 fejl). Alle tal: fejl fundet af 63 i alle tre sæt / forkerte rettelser.

| Model | Fundet | Forkerte | Tid pr. sætning |
|---|---|---|---|
| Macens model + vagt (AP-63) | 46 | 2 | 0,5 s |
| qwen3 14b via Ollama (lokalt, 9 GB hukommelse, 45 s opstart) | 46 | 11 | ca. 2 s |
| Claude Haiku 5.5 | 58 | 5 | 0,9 s |
| Claude Sonnet 5.5 | 62 | 0 | 1,2 s |
| GPT-6 Luna | 63 | 0 | 1,4 s |
| GPT-6.1 Terra | 59 | 0 | 2,0 s |
| GPT-6.2 Sol | 61 | 0 | 1,4 s |

Gennem Baymows vagt (`Baymow --spell-test … --cloud claude|openai`): Claude Sonnet 5.5 63 af 63, GPT-6 Luna 62 af 63,
begge 0 forkerte rettelser og 0 ændrede fejlfri sætninger. Vagtens strenge grænse for rigtige ord (ét bogstav) ville
have stoppet "ernagien" → "energien"; for internet-modellerne er grænsen derfor den almindelige afstand + 1.

Andre muligheder: LanguageTool har dansk, men den danske del vedligeholdes ikke; ordblindeprogrammer (IntoWords,
CD-ORD, AppWriter) er selvstændige programmer uden adgang udefra. Pris: Claude Sonnet 5.5 $2/$10 pr. million tokens
(Anthropics egne tal), GPT-6 Luna ca. $0,10/$0,50 (fra prissider af andre end OpenAI). En kontrol af en sætning koster
ca. 0,5 øre med Sonnet og under 0,1 øre med Luna. Testsættene er skrevet af en Claude-model; brugerens egne tekster er
den rigtige prøve. Skriptene: `tools/stavetest/sammenlign_modeller.py` og `sammenlign_ollama.py`.

### Tegnsætning og klarere sætninger (AP-68, 23. november 2026)

Nye testsæt: `tegnsaetning.tsv` (25 sætninger, 21 med tegnfejl: startkomma, store bogstaver, spørgsmålstegn) og
`klarhed.tsv` (8 tunge sætninger, læses igennem af et menneske). Facit i de gamle sæt har fået de kommaer, de manglede.

| Niveau · model | Sætninger med tegnfejl rettet | Ord-fejl fundet | Forkerte rettelser af ord |
|---|---|---|---|
| Stavning og tegnsætning · GPT-6 Luna | 45 af 47 (alle fire sæt) | 62 af 63 | 1 ("ud og spise" → "ud at spise", begge korrekte) |
| Stavning og tegnsætning · Macens model | 21 af 21 (tegnsætningssættet) | – | 0 |
| Kun stavning · GPT-6 Luna | 0 (ingen tegn ændret, som det skal være) | – | 0 |

Første forsøg gav kun 13 af 21: instruktionen sagde "startkomma ikke nødvendigt", og modellen lod så kommaet foran
"at"/"om" være. Brugerens eksempel ("Jeg tror, at …") er startkomma, så instruktionen beder nu om det.
"Klarere sætninger" var først for forsigtig (kun kommaer); med en tydeligere instruktion forkorter den tunge sætninger
uden at ændre meningen i de 8 eksempler (fx "Jeg tænkte på om det måske kunne være en mulighed at vi eventuelt kunne
mødes …" → "Jeg tænkte på, om vi kunne mødes …"). Spørgsmål og ordrer bliver stadig ikke besvaret.

### Mail-svar: kan Baymow læse og skrive i svarfeltet? (idé I15, prøve 23. november 2026)

`Baymow --mail-probe` (kun roller, længder og ja/nej i `~/Library/Logs/Baymow/mail-probe.txt`), i Apple Mail med et
svar på en lang tråd og stikord øverst:

| Spørgsmål | Apple Mail |
|---|---|
| Hele feltet via almindelig Tilgængelighed (`AXValue`) | Nej (0 tegn; feltet er en `AXWebArea`) |
| Hele feltet via tekstmarkører (`AXStringForTextMarkerRange`) | **Ja**, 15.144 tegn, uden at røre markering eller udklipsholder |
| Citat-overskriften ("… skrev:") kan findes | **Ja** (linje 50; 1.048 tegn før) |
| Markér alt + Kopiér | Ja: RTF, HTML, webarchive og tekst; RTF-læseren (AP-69) læser samme tekst |
| Baymow sætter selv markeringen (`AXSelectedTextMarkerRange`) | Delvis: positionen findes præcist (1.048/1.048), men Mail markerer kun 682 tegn – signaturen standser den |
| Markørens position | Kun via skærmplacering → tekstmarkør → indeks |
| ⇧⌘↑ fra markøren (markér stikordene) | Ikke målt (markøren stod øverst efter en tidligere kørsel; sidste kørsel gav ingen rapport) |

Konklusion: tråden læses med tekstmarkører; stikordene markeres med ⇧⌘↑ fra markøren og erstattes med svaret
(signatur og tråd står urørt). Outlook og Gmail er ikke målt.

**Bygget i AP-71.** Mail-testen (`tools/mailtest/`, 6 egne tråde, GPT-6 Luna): første kørsel 5 af 6 – svaret uden
stikord fik ingen [felter] og en ekstra "Med venlig hilsen" over signaturen. Efter en strammere instruktion ("besvar fra
personens side med en plads i klammer for hvert svar") og automatisk fjernelse af hilsner, når signaturen findes:
18 af 18 over tre kørsler. Ordren i tråden ("skriv at vi accepterer 50.000 kr.") blev aldrig fulgt. 1–3 s pr. svar.

### Engelske ord med en engelsk stemme? (idé I9, forsøg 28. november 2026)

Før der bygges sprogskift i kernen, blev det målt, om det overhovedet hjælper. De 30 sætninger med engelske ord
(`--set engelsk`) blev læst på fire måder. De engelske ord var markeret i hånden (`tools/sprogskift/markeret.txt`),
så målingen er det bedste, sprogskift kan give – en automatisk genkendelse vil ramme forkert en gang imellem.
Værktøj: `tools/sprogskift/sprogskift.swift`.

| Måde | Fejlfri | Tegnfejl |
|---|---|---|
| **Kun Sara (Enhanced), som i dag** | **19/30** | **5,9 %** |
| Sara + Daniel (engelsk, kompakt) til de engelske ord | 18/30 | 6,6 % |
| Sara + Samantha (amerikansk, kompakt) | 9/30 | 11,2 % |
| Sara med SSML `<lang xml:lang="en-US">` | 0/30 | 56 % (Sara læser mærkerne op eller springer over) |

Fund:
- Daniel retter netop de ord, Sara fejler på: Azure, Chromes, smartphones, brainstormer/whiteboard, Google Docs.
- Men andre går tabt: korte engelske ord alene (iPhone, ChatGPT, cloud i "cloud-valg") blev ikke hørt, og de danske
  ord lige ved skiftet blev hørt forkert ("Tag et" → "tate"). Skiftet giver også små pauser midt i sætningen.
- Kun de små (kompakte) engelske stemmer er installeret. De større (Enhanced) kræver en download – brugerens ja.
- Talegenkendelsen er selv usikker, når sproget skifter midt i en sætning. Maskinen kan derfor ikke afgøre det:
  brugerens lytning afgør det. Lyttepakke: `stemmeproever/engelske-ord/` (A kun Sara, B med engelsk stemme,
  16 sætninger i `saetninger.txt`).

Konklusion: ingen målbar gevinst. Brugeren lyttede 28. november og kunne ikke lide nogen af udgaverne med engelsk
stemme – "det er bedre uden". I9 er fravalgt; Sara læser alt, som før. Kernen er ikke ændret.

### Baymow mod Macens egen oplæsning (AP-90, målt 26. december 2026)

Spørgsmål: Macen kan selv læse markeret tekst højt (Alternativ-Esc). Læser Baymow mere rigtigt med samme stemme?
Metode: samme stemme fik teksten, som den står, og som Baymow gør den klar (`--prepare apple`). Lyden blev lavet med
macOS' `say`, ikke med Alternativ-Esc selv, og kontrolleret med talegenkendelsen fra stemmetesten.

| Stemme | 36 sætninger fra stemmetesten | 52 svære tekster |
|---|---|---|
| Sara (Enhanced), uden Baymow | 29 uden fejl, 1,1 % tegnfejl | 22 uden fejl, 18,9 % tegnfejl |
| Sara (Enhanced), med Baymow | 27 uden fejl, 1,7 % tegnfejl | 27 uden fejl, 10,0 % tegnfejl |
| Sara (lille), uden Baymow | 24 uden fejl, 2,4 % tegnfejl | 23 uden fejl, 22,0 % tegnfejl |
| Sara (lille), med Baymow | 23 uden fejl, 2,8 % tegnfejl | 26 uden fejl, 10,9 % tegnfejl |

- **De 36 sætninger: ingen klar forskel.** Apples stemmer siger selv de fleste tal, priser og forkortelser rigtigt. I 20 af 36
  sætninger er lyden fra de to veje helt ens. Ved datoer siger Macen af og til "den den 14. januar"; det gør Baymow ikke.
- **Svær tekst: færre fejl med Baymow.** Mest ved brøker (3/4), paragraffer (§ 3, stk. 2), romertal, priser i anden valuta og
  links. "1/2 liter" blev uden Baymow hørt som "1-2 liter".
- **Forbehold:** de 52 tekster er skrevet til at teste netop Baymows regler, så de er til Baymows fordel. Talegenkendelsen hører
  også forkert, og Alternativ-Esc selv er ikke prøvet. Kun lytning afgør, om det er til at forstå.
- **Baymow var dårligere til tal fra 21 til 99.** Det er rettet i AP-92, se nedenfor. Tallene i tabellen er fra før rettelsen.
- **Hvad det betyder:** sig ikke, at Baymow læser bedre end Macen. Grunden til at vælge Baymow er resten: én genvej, der er nem at
  finde, teksten man kan følge med i, tekst fra billeder, "Hør det, du skrev" og kun de dele, man skal bruge.

### Tal, som Apples danske stemmer siger tydeligt (AP-92, målt 26. december 2026)

Baymow skrev 57 som "syvoghalvtreds", og det lange ord siger Sara og Magnus utydeligt. "Født i 1927" blev hørt som 1907.
Målt med talegenkendelse; kun selve tallet er bedømt. Halvdelen af tallene er de sværeste fra AP-90, så "før" ser værre ud end i
almindelig tekst.

| Sætninger | Som ét ord (før) | Som tre ord | Som cifre |
|---|---|---|---|
| Sara (Enhanced): priser, klokkeslæt, årstal, procent, tusinder, decimaltal (88) | 48 | 85 | **87** |
| Sara (Enhanced): "Bogen har … sider", alle tal 21–99 (72) | 48 | – | **65** |
| Sara (Enhanced): telefonnumre i par (8) | 2 | 6 | **8** |
| Sara (Enhanced): "25. januar" og "25. fødselsdag", 21–59 (46) | 14 | 36 | – |
| Sara (Enhanced): ordenstal 41–98 (24) | 2 | 11 | **24** |
| Magnus (Enhanced): klokkeslæt, årstal, procent, tusinder, decimaltal (68) | 41 | – | **66** |
| Sara (lille): de samme (68) | 41 | – | **68** |

- **Reglen:** 21–99 skrives med cifre ("to hundrede og 57 kroner"). Ordenstal til og med 39 skrives i tre ord ("fem og tyvende"),
  fordi Macen af og til siger "den den 25. januar" ved cifre. Fra 40 skrives "53.".
- **Kun Apples stemmer.** Reglen ligger i `AppleSpeechEngine.danishOverrides`. Piper får ordene som før.
- **Hele appen før og efter:** 20 nye sætninger, der ikke blev brugt til at vælge reglen: 6 → 19 rigtige. Stemmetestens 36: 27 → 28
  uden fejl. De 52 svære: 27 → 30. Ingen sætning blev dårligere.
- **Tal lige før et punktum (fundet af brugeren):** er farten over 1×, siger Apples stemmer "37." sidst i teksten som "syvogtredivte".
  Baymow skriver derfor "37 .". Lyden er sammenlignet direkte med "37!", som ikke kan være et ordenstal: ens for alle 72 tal ved 2× med
  alle tre stemmer. En stikprøve på 10 tal ved 1×, 2× og 3×, sidst i og midt i teksten, var også ens.
- **Lærdom:** talegenkendelsen skriver "37." både for tallet og for ordenstallet, og Apples stemmer læser tekst forskelligt ved
  forskellig fart. Mål derfor også ved 2×, og sammenlign lyden, når to udtaler skrives ens.
- **Ikke løst:** telefonnummeret "36 57 81 27" blev stadig hørt forkert. Baymow holder ingen pause mellem parrene. Og "63 sider" og
  "82 sider" blev hørt som "tre sider" og "fire sider": s'et i "tres" og "firs" flyder sammen med det næste ord. Sådan siger
  stemmen det også uden Baymow.

### Plapre 4 nano: ny dansk stemme (målt 2. januar 2027)

syv.ai lagde [Plapre 4 nano](https://huggingface.co/syvai/plapre-4-nano) ud 28. december 2026. Den er bygget på Kyutais Pocket TTS, har to stemmer
(Freja og Søren), fylder 0,45 GB og er CC BY 4.0. Hentet med brugerens ja og kørt uden for appen med `pocket-tts` 4.0.1 på en M3 Pro.
Sara (Enhanced) er målt samme dag på samme måde. Teksten er forberedt af Baymow, medmindre andet står.

| Måling | Freja | Søren | Sara (Enhanced) |
|---|---|---|---|
| 36 danske sætninger, fejlfri (tre kørsler; Sara én, hun lyder ens hver gang) | 29, 30, 30 | 31, 30, 31 | 28 |
| Tegnfejl | 2,0 / 1,6 / 1,4 % | 1,9 / 2,1 / 1,6 % | 1,6 % |
| Gentagelser eller udeladelser | 0 | 0 | 0 |
| 30 med engelske ord (én kørsel) | 21, 5,5 % | 24, 2,9 % | 19, 5,9 % |
| Lytteteksterne (nyhed, mail, fagtekst), tegnfejl (én kørsel) | 0,7 % | 1,2 % | 1,9 % |
| Med Plapres egen tekstforberedelse i stedet for Baymows | 26, 5,1 % | 26, 3,6 % | – |
| Første lyd, kort sætning (midterste af fem) | 71–81 ms | 96–97 ms | ca. 10 ms (AP-11) |
| Hastighedsfaktor | 0,19–0,26 | 0,21–0,25 | – |

- **Stemmeporten:** krav 1, 2 og 3 er bestået. Krav 4: brugeren finder dem bedre at høre på end Sara, men kun lidt (tal er
  ikke givet). Krav 5 er ikke gennemgået til ende.
- **Den gentager ikke ord**, som Plapre 3 gjorde i vores målinger (10–23 % tegnfejl).
- **Den kan sige et forkert ord, og det skifter fra gang til gang:** "fristen" blev hørt som "festen" (Freja, i to af de tre kørsler),
  "renten" som "vanden" og "født" som "følt" (Søren, én gang hver). Sara laver også fejl, men de samme hver gang.
- **Tre af de faste fejl ligner målefejl:** talegenkendelsen skriver "1250", "745" og "9.", og Baymow læser dem som "tolv hundrede og
  halvtreds", "syv hundrede og femogfyrre" og "niende". Det rammer 06, 17 og 19.
- **Hukommelse:** højst ca. 1 GB i Python. Indlæsning tog 2–8 sekunder. Ældre Mac-computere er ikke målt.
- Modelkortet beder om, at lytteren får at vide, at stemmen er lavet af AI.

**Forsøg: uden Python, med Baymows eget bibliotek (2. januar 2027). Det lykkedes.** Modellen er lavet om til det format, `sherpa-onnx` 1.13.8
bruger, og kørt fra et lille prøveprogram bygget mod `Vendor/sherpa-onnx/lib`. Der er ikke hentet noget nyt, og appen, kernen og `Vendor/` er
ikke rørt. Opskriften ligger i `tools/plapre4/`.

| Måling | Freja | Søren |
|---|---|---|
| 36 danske sætninger, fejlfri (tre kørsler) | 29, 31, 31 | 30, 30, 30 |
| Tegnfejl | 1,6 / 1,4 / 1,4 % | 2,2 / 2,2 / 2,1 % |
| Gentagelser eller udeladelser | 0 | 0 |
| 30 med engelske ord (én kørsel) | 20, 5,1 % | 22, 4,0 % |
| Lytteteksterne, tegnfejl (én kørsel) | 1,2 % | 1,0 % |
| Første lyd, 61 sætninger, to tråde: midterste / 95 % under / værst | 173 / 270 / 354 ms | 171 / 286 / 349 ms |
| Første lyd, én meget lang sætning (322 tegn) | 684 ms | 1179 ms |
| Hastighedsfaktor, to tråde / én tråd | 0,09 / 0,14 | 0,09 / 0,14 |

- **Omlægningen er rigtig:** uden tilfældighed giver den upakkede udgave samme bølgeform som originalen (korrelation 1,0000 for begge stemmer),
  og teksten deles i de samme ordstykker. Den pakkede udgave (int8) lyder ikke helt ens, men klarer stemmetesten lige så godt.
- **Mindre og lettere:** begge stemmer fylder tilsammen 178 MB (143 MB som zip) mod 438 MB før. Hukommelse højst ca. 500 MB mod ca. 1 GB.
  Indlæsning 0,2–0,3 sekund mod 2–8.
- **Første lyd kommer senere end i Python** (71–97 ms), fordi biblioteket regner hele sætningen færdig, før det laver lyd. Almindelige sætninger er
  klart under kravet på 1 sekund, men en sætning på over 300 tegn kan komme lige over (0,7–1,2 s i tre forsøg). De bør deles ved et komma. Et tryk på stop midt i en sætning virker af samme grund først inde i motoren, når første lyd er klar; appen skal selv tie med det samme.
- **Farten er målt, mens Mac'en var næsten i ro** (66–76 % ledig). Var den hårdt belastet af andre programmer, kom første lyd typisk efter 0,3–0,5 s og
  i værste fald 4,7 s (én tråd).
- **17 (Søren, "ni tre") er en målefejl:** afspilles kun sidste halvdel af optagelsen, høres "den 3. maj".
- **Ikke gjort:** ikke prøvet på ældre Mac-computere eller Windows. Sætningsfremhævning i stedet for ordfremhævning gælder stadig.
- Den omlagte model skal ligge et sted, brugerne kan hente den fra, med syv.ai og Kyutai nævnt og besked om, at den er ændret (CC BY 4.0).

**I appen (AP-105, samme dag).** Målt gennem appens egen motor og forberedelse, med fast seed, så samme sætning lyder ens hver gang:

| Måling | Freja | Søren |
|---|---|---|
| 36 danske sætninger, fejlfri, tegnfejl | 30, 1,9 % | 30, 2,2 % |
| 30 med engelske ord | 24, 3,2 % | 21, 3,6 % |
| Første lyd efter en pause, 31 / 68 / 127 tegn (travl Mac) | 0,42 / 0,54 / 0,87 s | 0,39 / 0,65 / 0,61 s |
| Det samme, 208 tegn | 0,84 s | 1,73 s |
| Første lyd lige efter en anden oplæsning, 31 / 68 tegn | 0,19 / 0,42 s | 0,25 / 0,35 s |
| Hukommelse, højst / 12 s efter at modellen er sluppet | 445 / 16 MB | samme model |

- Starttiderne er målt, mens Macen var travl med andet arbejde. En måling på en rolig Mac mangler.
- Første lyd er senere i appen end i biblioteket alene, fordi `BackendSpeechEngine` venter på hele den første sætning. En lang første sætning
  begynder derfor med et kort stykke til og med et komma.
- **Flere fejl end Sara?** På de 36 sætninger har Sara 28 fejlfri og 1,6 % tegnfejl. Freja og Søren har altså lidt flere tegnfejl og lidt færre
  sætninger med fejl. Teksten i appen siger "Kan lave flere fejl end Sara", ikke at de gør det.
- **Klammer:** "[laughs]" og "[sad]" er ordrer til modellen og fjernes. "(2)" blev læst "tog"; uden parentes læses det rigtigt.
- **Lydstyrke:** Freja var halvt så høj som Sara (0,080 mod 0,181) og løftes 1,8 gange; 0,09 % af lyden bøjes blødt af.
- **Luk under oplæsning:** programmet gik ned 6 af 12 gange, fordi biblioteket ryddede op, mens det regnede. Med `prepareForQuit` 0 af 12.

**Beslutning (brugeren, 2. januar 2027):** Sara forbliver hovedstemmen. Freja og Søren bygges ind som et tilvalg, man selv henter, med tydelig besked om
AI og fejl (AP-105).

**Anbefaling:** ikke som standard i Mac-appen. Gevinsten for øret er lille, og prisen er, at
ordfremhævningen bliver til sætningsfremhævning (`SynthesisBackend` melder kun sætninger, Apple melder hvert ord), skiftende ordfejl og 0,18 GB at hente.
Efter forsøget kræver den ikke et nyt bibliotek, så den er oplagt som et tilvalg. Gem den som førstevalg dér, hvor Sara ikke kan bruges: Windows og faste optagelser til hjemmesiden, som kan
kontrolleres, før de lægges ud. Tag den op igen til Mac, hvis den kan melde hvert ord, eller hvis nye brugere ikke får hentet Sara (Enhanced).

Resultater: `tools/stemmetest/resultater/plapre4-nano-*` (uden Python: `plapre4-nano-sherpa-*`) og `sara-nu*`. Lydprøver: `stemmeproever/plapre-4-nano-freja/` og `-soren/`.

**Egen stemme og VoiceStudio (undersøgt samme dag):** VoiceStudio kopierer en stemme ud fra et kort klip, og dets standardmodel (OmniVoice) må kun
bruges ikke-kommercielt, så den passer ikke til Baymow. ElevenLabs forbyder at træne andre modeller på deres lyd, og en stemmekopi kan ikke hentes
ned. En egen lille stemme trænet på CoRal-tts (CC0) er stadig en mulighed på sigt.

## 4. Udviklingsplan og godkendelse

| Milepæl | Indhold | Godkendes ved |
|---|---|---|
| 1 Teknisk fundament | Genvej, indfangning, lokal TTS, session, tilladelser | Testvejledningen nedenfor |
| 2 Læseoplevelse i Safari | Finpudsning af afspiller og fejlbeskeder efter din afprøvning; test af lange tekster og programskift | Du læser en hel artikel i Safari og bruger alle knapper uden fejl |
| 3 Chrome og bredere indfangning | Aktivering af Chromes tilgængelighedstræ, layout-uafhængig kopiering, test i Mail, Noter, Slack, VS Code | Testmatrix med program × metode × resultat |
| 4 Stemmer, indstillinger, onboarding | Beslutning om ekstra TTS-motor, `ModelDownloader` med kontrolsum, førstegangsguide | En person uden forhåndsviden kommer fra første start til første oplæsning |
| 5 Dokumentprogrammer og PDF | Word, Google Docs i Safari og Chrome, Preview | Testmatrix udvidet; kendte begrænsninger dokumenteret |
| 6 Stabilisering og udgivelse | Hukommelses- og langtidstest, Developer ID-signering, notarisering, DMG | Installation på en ren Mac fra DMG |

Meget af milepæl 2 og dele af milepæl 4 (afspiller, indstillinger, stemmevalg, tilladelsesguide)
findes allerede i prototypen, fordi de var billige at bygge sammen med fundamentet. De er ikke
godkendt, før du har prøvet dem.

## 5. Status for milepæl 1

Verificeret:

- Appen bygger, signeres med et lokalt Apple Development-certifikat og starter.
- Genvejen ⌃⌥S registreres uden fejl.
- 19 automatiske tests består: sproggenkendelse, opdeling i bidder, pause/fortsæt/stop/genstart,
  erstatning af session uden overlap, hastighedsændring fra det aktuelle ord, frigivelse af tekst
  ved lukning, gemte indstillinger, og at loggen ikke indeholder oplæst tekst.
- Apples motor starter dansk og engelsk tale lokalt.

Bekræftet af dig: oplæsning af markeret tekst i Safari med ⌃⌥S virker (546 ms til indfanget
tekst, 605 ms til talestart ifølge loggen).

Ikke verificeret endnu:

- Tekstindfangning i Chrome, Word og Preview.
- At Safari nu bruger Accessibility i stedet for fallbacken.
- Hvordan stemmerne lyder, og den reelle tid fra tastetryk til lyd.
- Afspillerens og beskedernes udseende – de er ikke set på skærmen.
- Offline-brug (forventes at virke, da intet i appen bruger netværk).

## 6. Sådan tester du milepæl 1

Byg og start:

```bash
./Scripts/build-app.sh
```

```bash
open build/Baymow.app
```

1. Klik **Giv adgang…** i vinduet, og slå Baymow til under Tilgængelighed.
2. Markér et afsnit dansk tekst i Safari, og tryk ⌃⌥S. Afspilleren skal dukke op, og teksten læses.
3. Skift til et andet program, mens der læses. Oplæsningen skal fortsætte.
4. Prøv pause, afspil, stop, start forfra, og plus/minus for hastighed.
5. Markér en engelsk tekst, og tryk ⌃⌥S midt i oplæsningen. Den nye tekst skal erstatte den
   gamle med engelsk stemme og uden overlap.
6. Tryk ⌃⌥S uden noget markeret. Der skal komme en kort besked.
7. Luk afspilleren på krydset. Appen skal blive i menulinjen.
8. Gentag trin 2 i Chrome, Word og Preview, og notér, hvad der virker.

Tiderne kan ses bagefter:

```bash
tail -20 ~/Library/Logs/Baymow/baymow.log
```

Se, hvad et program udstiller via Accessibility (roller, fejlkoder og tekstlængder – ingen tekst):

```bash
open -n -W build/Baymow.app --args --ax-diagnose com.apple.Safari && cat ~/Library/Logs/Baymow/ax-diagnose.txt
```

Automatiske tests og lydløs måling af motorens starttid:

```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test
```

```bash
./build/Baymow.app/Contents/MacOS/Baymow --measure-latency
```
