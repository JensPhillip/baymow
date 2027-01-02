# Licenser

**Baymow** er fri software udgivet under **GNU General Public License version 3 eller senere** (GPL-3.0-or-later).
Den fulde tekst står i `LICENSE`. Besluttet af brugeren 18. november 2026 (B8).

© 2026 Jens Phillip Magnussen, som ejer Baymow (se `COPYRIGHT.md`). Navnet og logoet hører ikke med til licensen (se `NAVN-OG-LOGO.md`).

Det betyder kort: alle må bruge, læse, ændre og videregive Baymow – også mod betaling – men den, der videregiver
Baymow eller en ændret udgave, skal give modtageren den samme frihed og kildekoden. Det er ikke juridisk rådgivning.

## Det, der bygges ind i appen

Baymow linker disse biblioteker statisk fra `Vendor/sherpa-onnx/lib` (sherpa-onnx v1.13.8, se `Scripts/fetch-vendor.sh`).
Licenserne er dem, projekterne selv oplyser. Listen er kontrolleret mod den færdige app 26. december 2026 (`nm`).

De fulde licenstekster ligger i `Resources/Licenser/`. `Scripts/build-app.sh` lægger dem i appen, og "Om Baymow" linker til dem.
De er hentet uændret 26. december 2026 fra projekternes egne sider på GitHub, i de udgaver sherpa-onnx v1.13.8 er bygget med
(står i dens mappe `cmake/`). To undtagelser: `KISS-FFT.txt` er projektets to filer sat efter
hinanden, og `GPL-3.0.txt` er Baymows egen `LICENSE` (samme tekst som eSpeak NG's, kun med https i adresserne).

| Del | Bruges til | Licens | Fuld tekst i appen | Hentet fra |
|---|---|---|---|---|
| sherpa-onnx 1.13.8 | Afvikling af Piper-stemmer og af Freja og Søren | Apache-2.0 | `Apache-2.0.txt` | k2-fsa/sherpa-onnx, `v1.13.8` |
| ONNX Runtime 1.28.2 | Kører stemmemodellen | MIT | `ONNX-Runtime.txt` og `ONNX-Runtime-dele.txt` (de dele, den selv er bygget af, bl.a. Eigen under MPL-2.0) | microsoft/onnxruntime, `v1.28.2` |
| eSpeak NG (inkl. ucd-tools) | Udtale (tekst til lyde) for Piper | GPL-3.0-or-later | `GPL-3.0.txt` og `Unicode-data.txt` (tabellerne i ucd-tools) | csukuangfj/espeak-ng, `ed530aa` |
| piper-phonemize | Bindeled mellem eSpeak NG og Piper | MIT | `piper-phonemize.txt` | csukuangfj/piper-phonemize, `f3ff95a` |
| uni-algo | Bogstaver og accenter i piper-phonemize | MIT (eller fri af ophavsret) | `uni-algo.txt` | Samme sted, `licenses/uni-algo` |
| nlohmann/json 3.12.0 | Læser indstillingsfiler i sherpa-onnx | MIT | `nlohmann-json.txt` | nlohmann/json, `v3.12.0` |
| Kaldi-komponenter (kaldi-native-fbank 1.22.3, kaldifst 1.8.0) | Hjælpebiblioteker i sherpa-onnx | Apache-2.0 | `Apache-2.0.txt` og `kaldifst.txt` (har sin egen note om ophavsret) | csukuangfj/kaldi-native-fbank, `v1.22.3`; k2-fsa/kaldifst, `v1.8.0` |
| OpenFst 1.8.5 | Hjælpebibliotek i sherpa-onnx | Apache-2.0 | `Apache-2.0.txt` og `OpenFst.txt` (ophavslinjen) | csukuangfj/openfst, `v1.8.5-2026-07-09` |
| KISS FFT | Lydberegning i sherpa-onnx | BSD-3-Clause | `KISS-FFT.txt` | mborgerding/kissfft, `febd4ca` |

Ingen af projekterne har en NOTICE-fil. eSpeak NG har også en BSD-tekst for en del,
der kun bruges på Windows; den er ikke med i Baymow. Dens Apache-tekst er den samme som `Apache-2.0.txt`.
Skiftes sherpa-onnx til en ny udgave, skal teksterne hentes igen fra de udgaver, den bruger.

Alle er forenelige med GPL-3.0. eSpeak NG er grunden til, at Baymow skal være GPL, så længe Piper er bygget ind.

`Vendor` indeholder også kaldi-decoder, simple-sentencepiece (stod her før som "SentencePiece") og PortAudio. Ingen kode fra dem
ender i den færdige app, så de kræver ingen licenstekst.

## Det, brugeren selv henter

| Del | Hentes hvor | Licens |
|---|---|---|
| Apples stemmer (Sara m.fl.) | Systemindstillinger, af brugeren | Del af macOS; distribueres ikke af Baymow |
| Freja og Søren (Plapre 4 nano fra syv.ai, bygget på Pocket TTS fra Kyutai) | "Tilføj til Baymow" på baymow.com/stemmer (pakken fra `tools/plapre4/pak.sh`, udgivelsen `stemmer-1`), og prøverne `site/lyd/freja.m4a` og `soren.m4a` | CC BY 4.0. Må bruges og ændres, når skaberne nævnes, og det fremgår, at stemmerne er ændret. Det står ved stemmen, i "Om Baymow" og i pakkens `LICENS.txt`. Pakken er data, man henter for sig, og er ikke en del af Baymows GPL-kode. Lavet med AI |
| Piper-stemmen "talesyntese" | Knappen "Hent" i Baymow (fra sherpa-onnx' udgivelser) | Stemmesamlingen er MIT; træningsdata CC0 ifølge modelkortet (kilden er dog anfægtet, se `TEKNISK-VURDERING.md`) |

## Det, der ligger på hjemmesiden

| Del | Bruges til | Licens |
|---|---|---|
| `site/lyd/talesyntese.m4a` | Lydprøve på 4 sekunder, lavet med Piper-stemmen "talesyntese" | Som Piper-stemmen ovenfor (også forbeholdet om kilden). Modelkortet oplyser desuden, at stemmen er videretrænet fra den engelske stemme "lessac" |

Apples stemmer må ikke optages og lægges på siden eller i kodearkivet (`.gitignore` holder dem ude af `stemmeproever/`). De høres kun direkte fra den besøgendes egen browser.

## Kun i udviklingsværktøjerne (følger ikke med appen)

| Del | Bruges til | Licens |
|---|---|---|
| Whisper large-v3-turbo (mlx-community) og mlx-whisper | Stemmetesten (talegenkendelse) | MIT |
| Python-pakker i `tools/stemmetest/requirements.txt` | Stemmetesten | Hver sin frie licens (MIT/BSD) |

## Før appen udgives (AP-52)

- Licensteksterne for alle indbyggede dele følger med i appen (AP-89). En test fejler, hvis en del på listen mangler sin tekst.
- Kildekoden skal være tilgængelig for den, der får appen (GPL). Det enkleste er et offentligt kodearkiv og et link i "Om Baymow".
- Bidrag fra andre kræver et ja til `BIDRAGSVILKAAR.md`, før de flettes ind. Så ejer ejeren stadig hele Baymows egen kode.
- Skal der laves en lukket udgave, skal eSpeak NG (og dermed Piper-stemmen, som den er bygget i dag) tages ud først.

## Det, andre ejer, og som ikke er bygget ind

| Del | Hvor | Vilkår |
|---|---|---|
| Apples symboler (SF Symbols) | Ikoner på knapper og i menuer | Hører til macOS. Apple forbyder dem, og noget der ligner, som app-ikon, logo eller varemærke. Baymows logo og det diskrete ikon er derfor vores egne tegninger |
| Lydprøver med Plapre 3 (syv.ai) | `stemmeproever/5-`, `6-` og `7-` | CC BY 4.0. Nr. 7 bruger en stemme udledt af Røst |
| Lydprøver med Plapre 4 nano (syv.ai, bygget på Pocket TTS fra Kyutai) | `stemmeproever/plapre-4-nano-*`, kun på udviklerens Mac | CC BY 4.0. Stemmerne er lavet af AI. "Efter" er lavet med en udgave, Baymow har omlagt (`tools/plapre4/`) |
| Lydprøver med Røst v3 (Alexandra Instituttet) | `stemmeproever/3-` og `4-` | OpenRAIL |
| Lydprøver med Piper "talesyntese" | `stemmeproever/2-`, `8-` og `piper-talesyntese/` | Som Piper-stemmen ovenfor |

Lydprøverne er til sammenligning. De er ikke en del af appen og ikke udgivet under GPL.

Baymows logo (gåsen: `site/img/ikon.svg`, `Sources/BaymowKit/Features/AppIcon/GooseLogo.swift`, `Resources/Baymow.icns`
og gåsen i billederne og filmen i `docs/billeder/`), det diskrete ikon, hjemmesidens tegninger og kode er lavet til Baymow uden dele fra andre. Logoet er ikke under GPL.
