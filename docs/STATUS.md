# Status

Opdateres af den, der sidst har arbejdet på projektet. Kort og faktuelt.
Sidst opdateret: 2027-01-02 af udfører (Claude Opus 5.6).

## Lige nu

- **AP-107 Forsiden linker til de andre sider (brugerens ønske 2. januar 2027):** knappen "Flere stemmer" under stemmerne, et link til Spørgsmål
  og svar ved eksamen og et nyt afsnit, "Vil du prøve Baymow?", med store knapper. Udgivet og kontrolleret på
  baymow.com 2. januar 2027 efter brugerens ja. Se `afleveringer/AP-107.md`.
- **AP-106 Flere stemmer fra hjemmesiden (brugerens ønske 2. januar 2027):** appen viser kun de stemmer, man har, og et link. På
  baymow.com/stemmer trykker man "Tilføj til Baymow", og Baymow spørger, før den henter. Mærkerne er blevet rolig grå tekst. Udgivet og
  kontrolleret 2. januar 2027 efter brugerens ja: prøveudgave 0.3.0 på GitHub og siden på baymow.com. Knappen virker ikke i 0.2.0 og ældre.
  Afventer brugerens afprøvning. Se `afleveringer/AP-106.md`.
- **AP-105 Freja og Søren (brugerens ja 2. januar 2027):** to danske AI-stemmer, man selv tilføjer. De viser skaber og licens og er spærret i
  eksamenstilstand (`ExamFeature.aiVoice`). Sara er stadig hovedstemmen og vælges aldrig fra automatisk. Stemmefilen ligger i udgivelsen
  `stemmer-1` på GitHub. Afventer brugerens afprøvning. Se `afleveringer/AP-105.md`.
- **AP-102 Undersiderne kan læses højt (brugerens ja 29. december):** Oversigt, Hent og Spørgsmål og svar har fået "Hør hele siden" og Stop. De bruger
  `site/js/baymow.js` ligesom forsiden; den tåler nu, at forsidens dele mangler.
  Ny tekst på en underside skal stå i `<span class="s">`, ellers bliver den ikke læst. Udgivet og kontrolleret på baymow.com.
  Se `afleveringer/AP-102.md`.
- **AP-101 To nye sider på hjemmesiden (brugerens ja 28. december):** `site/hent.html` (vejledningen fra `HENT.md`) og `site/spoergsmaal.html`
  (otte spørgsmål med korte svar). Hent-knappen på forsiden åbner nu `/hent`. Vejledningen til at hente står både i `HENT.md` og
  `site/hent.html`: ændres den ene, skal den anden også. Udgivet og kontrolleret på baymow.com. Se `afleveringer/AP-101.md`.
- **AP-100 baymow.com skal kunne findes (brugerens ønske 28. december):** sitemap.xml, siden Oversigt, robots.txt (alle må læse siden, også
  AI-tjenester), llms.txt og fakta til søgemaskiner. Ordet "ordblindhed" stod ikke i den danske tekst på forsiden; nu gør det. Er en side ændret eller ny,
  så kør `./Scripts/lav-sitemap.sh`; `udgiv-side.sh` stopper, hvis listen er forældet, og giver Bing og andre besked. Udgivet
  28. december efter brugerens ja og kontrolleret på baymow.com. Afventer, at brugeren tilmelder siden hos Google (`TJEKLISTE.md`). Se `afleveringer/AP-100.md`.
- **AP-87 Kun det, du skal bruge (26. december):** afløst af AP-98. Tilbage er, at Stavning, Mail, AI og nøgler og genvejene kun vises,
  når de bruges, og at eksamenstilstand står øverst i menulinjen, når den er til.
- **AP-88 Bedre stemmer:** lytteside med 11 nye danske stemmer ved siden af Sara (`tools/lytteprove/nye-stemmer.html`).
  Brugeren lyttede 26. december: ingen er bedre end Sara. Intet er hentet. Brugeren overvejer nu stemmer via internettet som et
  alternativ ved siden af Sara (ElevenLabs, Google eller Microsoft) med egen nøgle. Noteret som mulig videreudvikling (I18); nu holder vi os til kernen.
  **2. januar 2027:** en ny fri dansk stemme, Plapre 4 nano (Freja og Søren), er målt uden for appen. Den består stemmeportens krav 1–3 og gentager ikke ord.
  Brugeren: bedre at høre på end Sara, men kun lidt. **Sara forbliver hovedstemmen** (brugerens valg). Brugerens idé: stemmer og
  funktioner, man selv kan hente, med kredit til skaberne (I19). Drøftes. Et forsøg samme dag viste, at Freja og Søren kan køre med Baymows eget
  stemmebibliotek uden Python (`tools/plapre4/`). Bygget ind i AP-105. Se `TEKNISK-VURDERING.md`.
- **AP-90 Baymow mod Macens egen oplæsning (målt):** på almindelige sætninger læser Macen lige så rigtigt som Baymow med samme
  stemme (29 mod 27 af 36 uden fejl). På svær tekst (brøker, §, romertal, valuta, links) laver Baymow omkring halvt så mange
  fejl. Sig derfor ikke, at Baymow læser bedre end Macen. Se `TEKNISK-VURDERING.md`.
- **AP-92 Tydelige tal (brugerens ja 26. december):** Sara og Magnus sagde tal fra 21 til 99 utydeligt, fordi Baymow skrev dem som ét
  langt ord ("1927" blev hørt som 1907). Nu får de cifre. 20 nye sætninger: 6 → 19 rigtige. Gælder også "Hør"-knapper og
  stavehjælp. Rettet uden at ændre kernen; Piper er uberørt. Brugeren har lyttet og fandt, at "8.37." blev
  sagt som et ordenstal ved dobbelt fart; det er rettet og målt. Godkendt af brugeren 26. december. 255 tests.
- **AP-93 Pausen efter "kr." og "osv." (brugerens ja 26. december):** sluttede en sætning med en forkortelse, forsvandt punktummet, og
  stemmen læste videre uden pause. Rettet i kernen og målt i lyden. 257 tests. Godkendt af brugeren efter lytning 26. december. Fundet
  undervejs og ikke rettet: navnet "Mia." sidst i en sætning læses som "milliarder" (se `afleveringer/AP-93.md`).
- **AP-99 Prøveudgave 0.2.0 (brugerens ja 27. december):** ny prøveudgave på GitHub med gåsen og de frie valg. Hjemmesiden fik
  kontakter som i appen, men brugeren fandt dem unødvendige, så kortene fra før er tilbage samme dag. Mangler at blive prøvet på en anden Mac. Se `afleveringer/AP-99.md`.
- **AP-98 Brugeren bestemmer selv (brugerens ønske 27. december):** Baymow vælger ikke længere for nogen. Ikonet har sit eget trin i
  velkomsten, og Funktioner og Ikon er faner under Indstillinger. Alle dele kan ses og slås til og fra i enhver blanding, også alle på én
  gang. Skole, Studie, Arbejde og Bare læse op er kun eksempler, der sætter kontakterne. Det afløser reglen fra AP-87 om, at en elev aldrig
  ser mail og internet: de er slået fra i alle eksempler, men man kan selv slå dem til. Godkendt af brugeren 27. december. Samme dag kom et
  tredje ikon til, den store gås; den enkle er stadig standard. Film og billeder på GitHub er lavet på ny. Se `afleveringer/AP-98.md`.
- **AP-97 Gåsen og det diskrete ikon i appen (brugerens ja 27. december):** gåsen er nu programmets ikon og står i menulinjen, i Dock, på
  knapperne og i velkomsten. Man kan vælge et gråt ikon, der kun viser tekst med en afspil-knap. Når Baymow er lukket, og i Finder, vises
  altid gåsen. Brugeren har set, at ikonerne skifter rigtigt. Gåsen er med fra prøveudgave 0.2.0. Se `afleveringer/AP-97.md`.
- **AP-96 Hjemmesiden på baymow.com og logo-forslag (brugerens ja 27. december):** siden ligger på https://baymow.com hos Vercel og
  har fået knappen "Hent prøveudgaven". Ret siden i `site/`, og læg den ud med `./Scripts/udgiv-side.sh` efter brugerens ja; den er
  ikke koblet til GitHub. Brugeren har valgt idéen med gåsen (citationstegn hedder også
  gåseøjne), men den skal være rolig nok til en arbejdsplads, og man skal kunne vælge et diskret ikon i stedet. Gåsen er på
  hjemmesiden efter brugerens ja 27. december. Begge ikoner er bygget ind i appen i AP-97. Se `afleveringer/AP-96.md`.
- **AP-95 Ejerskab og vilkår for bidrag (brugerens ja 27. december):** brugeren vil beholde mest mulig kontrol, når andre bidrager.
  `docs/BIDRAGSVILKAAR.md` (dansk og engelsk), `docs/NAVN-OG-LOGO.md`, felt i skemaet til ændringer og `Scripts/bidrag-klar.sh`, der ser
  efter, om alle har sagt ja. `COPYRIGHT.md` siger, hvem der ejer Baymow. Logoet kom i AP-96. Se `afleveringer/AP-95.md`.
- **AP-94 Klar til bidragydere (brugerens ja til at gøre det klar, 27. december):** film og billede på forsiden, `docs/HENT.md`, en
  prøveudgave uden brugerens navn og mail (`make-dmg.sh --deling`), 8 små opgaver og tekster til opslag. Brugeren sagde ja til at udgive samme dag.
  Udkastene ligger i `build/deling/` (følger ikke med på GitHub). Mangler: at `docs/HENT.md` prøves på en anden Mac. Se `afleveringer/AP-94.md`.
- **AP-89 Klar til de første testere:** i `docs/testere/` ligger en side til skole og arbejdsplads, en testplan og et samtykke (ét
  ark hver, klar til print), en øvetekst, en fil, der nulstiller Baymow mellem testerne, og tre veje til kontakt uden GitHub.
  Licensteksterne for alle ni indbyggede dele ligger nu i appen, og "Om Baymow" linker til dem (hentet 26. december med brugerens
  ja). Testet (249 tests) og kontrolleret i `build/Baymow.app`. Afventer brugerens gennemlæsning, valg af kontakt og selve testene.
  Del kun installationsfilen fra `make-dmg.sh --deling` (AP-94). Den almindelige viser brugerens mailadresse.
- **AP-91 (andre platforme):** plan i `PROJEKTPLAN.md`, "Vejen videre". Ikke startet.
- **Optagelser af Apples stemmer (26. december):** de 13 filer i `stemmeproever/` er fjernet fra kodearkivet efter brugerens ja
  og ligger nu kun på brugerens Mac. De findes stadig i ældre versioner på GitHub. At fjerne dem dér er en særskilt beslutning.
- **AP-86 Hjemmesiden (brugerens ønske 24. december), anden udgave 26. december:** bygget i `site/`, offentlig siden 27. december (AP-96). Brugeren
  er tilfreds med retningen (26. december).
  Brugeren så første udgave og bad om hvid bund, mindre rod, mere at prøve og mulighed for at høre stemmerne. Nu er bunden
  helt hvid, de syv funktioner er eksempler, man kan prøve, og afsnittet "Hør stemmerne" viser, hvilke stemmer browseren har.
  Safari giver kun den lille Sara; Chrome giver også den forbedrede og Magnus. Afventer brugerens gennemsyn af
  detaljerne i `TJEKLISTE.md`.
- **AP-85 Siden Funktioner (17. december):** ny side lige under Start: de tre valg fra velkomsten (studie, arbejde,
  bare læse op) og en kontakt for hver del; "Læs op" står altid som slået til. Stavning og Mail forsvinder fra
  sidebjælken, når de er slået fra (men bliver stående, mens man er på siden). Knappen "Vælg funktioner" på Start.
  Bygget og testet (231 tests) – udvidet og afprøves i AP-87.
- **AP-84 "Hvad skal du bruge Baymow til?" (brugerens ønske 17. december):** nyt trin 3 i velkomsten. Studie og skole
  (tekst fra skærmen, skrivehjælp, stavning – ingen mail), Arbejde (skrivehjælp, stavning, mail-svar, sparring) eller
  Bare læse op. Valget forvælger; kontakter lader brugeren rette til, før "Videre". Brugere, der allerede har
  gennemført velkomsten, spørges ikke, og deres valg røres ikke. Bygget og testet (228 tests) – udvidet og afprøves i AP-87.
- **AP-83 Gør det let at bidrage (brugerens ønske 17. december):** ny forside på GitHub (alle funktioner, hvad der
  bruger internet, kort engelsk afsnit), "Sådan hjælper du" (`CONTRIBUTING.md`, med og uden kode, gode første opgaver)
  og skemaer på GitHub til fejl (også "et ord læses forkert") og idéer. Apple-medlemskabet venter (på sigt); derefter
  evt. hjemmeside, Windows senere. Afventer brugerens gennemlæsning.
- **AP-82 Åbn ved opstart (brugerens ønske 14. december):** kontakten "Åbn, når Macen starter" nederst på Start. Slået
  fra som standard. Bruger macOS' egne log ind-emner, så valget også kan ses og ændres i Systemindstillinger. Ved
  opstart lægger Baymow sig i menulinjen uden vindue. Bygget og testet (217 tests) – afventer brugerens afprøvning.
- **AP-80 Eksamenstilstand (brugerens ønske 11. december):** siden Eksamen under Indstillinger spærrer al AI og alt
  internet; enkelte funktioner kan tillades. Slås fra med en advarsel (ingen kode – brugerens valg). Håndhævet for
  fremtidige funktioner af `check.sh`. Afprøvet og godkendt af brugeren 11. december.
- **AP-81 Word stopper ved sideskift:** rettet. Word har én tekstblok pr. side og gav kun markørens side (målt: 53 af
  101 tegn). Går markeringen over flere sider, hentes den nu med kopiering (101 tegn). Kerneændring. Afprøvet og godkendt af brugeren 11. december.
- **AP-79 Skrivehjælp (idé I11, 30. november):** ⌃⌥L, knappen "Det, jeg skrev" eller menuen læser sætningen før
  markøren – uden at markere. Slås til under Oplæsning. Målt i TextEdit, Chrome og Word. Menuen viser ikke længere
  tasterne, når de er slået fra. Afprøvet og godkendt af brugeren 30. november. Samme dag: hastighed og sprog står
  altid øverst på siden Oplæsning (brugerens ønske).
- **AP-78 (brugerens ønske 30. november):** afspilleren lukker selv 1,5 sekund efter, at teksten er læst færdig. Til som
  standard; kontakt under Visning. Bygget og testet (198 tests). Afprøvet og godkendt af brugeren 30. november.
- **I9 fravalgt af brugeren 28. november:** målt (Sara alene 19/30, med engelsk stemme 18/30), og brugeren lyttede:
  "det er bedre uden". Sara læser alt, som før. Kernen er ikke ændret.
- **AP-72 og AP-73 afprøvet og godkendt af brugeren 24. november** (én gang hilsen over signaturen). Valgfelter som "[passer / passer ikke]" vises nu som knapper i
  mail-svarets vindue; et tryk erstatter feltet i mailen, kun hvis det står uændret (ellers kopieres valget). Brugerens afprøvning samme dag: modellen gættede "13:00 works well" i stedet for
  at give valg; instruktionen kræver nu valg, når personen selv skal sige ja eller nej. Mail-testen (10 tråde): 10 af 10
  i fem kørsler. Afprøvet og godkendt af brugeren 25. november. AP-76 (oprydning 24. november): beskeden ved ingen
  markering nævner "Tekst fra skærmen" (kerneændring), testnøglerne i `baymow-test` er slettet, Outlook og Gmail parkeret som I17. – bygget, afventer brugerens afprøvning. AP-71 er afprøvet af brugeren.
- **AP-77 (knapbjælke, brugerens idé 25. november):** knapper på skærmen som alternativ til genvejene (genvejene bliver),
  valg i velkomsten (knapper / taster / begge). Skitser af fire varianter (altid synlig, prik, logo ved mus, kant) og
  velkomsttrinnet. Brugeren valgte C (logo, der folder sig ud ved musen) som standard, to valg i velkomsten (med eller
  uden knapper; tasterne virker altid) og en knap på Start til siden Knapper. Bygget samme dag: siden Knapper (fire
  måder, hvilke knapper, tasterne kan slås fra, når knapperne er til). Slået fra som standard. Rettet efter brugerens afprøvning samme dag: bjælkens vindue
  var 0 × 0 (usynligt) – nu målt i en test; kontakten "Brug tasterne" står også øverst på siden Genveje. Brugerens ønske samme dag: bløde
  overgange (knapperne glider og toner ind), logoet flytter sig ikke, når bjælken åbner (indholdet er hæftet til logoets
  hjørne; kontrolleret på skærmbilleder i begge størrelser), og forklaringen er lille, kommer efter 3 sekunder og har sin
  egen plads. Derefter: roligere animation uden fjeder, vinduets nye størrelse animeres ikke (logoet
  gled), fanen i kanten bliver stående med knapperne ud ved siden af, mindre skygger. Derefter: knapperne i tre
  størrelser og tekst under dem til/fra (med forhåndsvisning); Genveje skjuler tasterne, når de er slået fra; Start følger
  opsætningen (vejledning til den valgte knapvariant, knap og/eller taster i hvert trin, sparring med). Afprøvet og
  godkendt af brugeren 26. november.
- **Mail – plan aftalt 23. november:** 1) sparring på den åbne mail (færdig), 2) Outlook og Gmail – parkeret af brugeren 24. november (I17; nævnes kun ved forslag til forbedringer), 3) senere: proaktiv hjælp med
  app på telefonen, brugerens kontekst og opklarende spørgsmål (I16), og login på kontoen. Proaktiv del venter, til
  mail-svar og sparring virker godt.
- **Mail-svar (I15):** Brugerens svar 23. november: hele tråden som kontekst, udkast/stikord/intet, direkte ind i mailprogrammet, defineret menneskelig og formel tone, alle programmer (først Apple Mail). AP-64 (internet-hjælpen) er godkendt.
- **Færdige pakker:** AP-00, AP-01, AP-02, AP-10, AP-11, AP-12, AP-19 (hovedstemme: Apple Sara (Enhanced)),
  AP-20, AP-21, AP-22, AP-23, AP-30, AP-31, AP-32, AP-40, AP-50, AP-51, AP-60, AP-61, AP-62.
- **Lukket/droppet af brugeren 22. november:** AP-03 (lytteskemaet), AP-15 (Plapre).
- **Venter på brugeren:** afprøvning af AP-70, AP-41 (testperson – udskudt af brugeren 2026-11-18).
- **Delvist:** AP-24 – udtalelister pr. motor er bygget, men gav kun lidt (Piper 14 → 18 af 30, Apple uændret).
- **Parkeret eller udskudt:** AP-13/14 (cloud-stemmer, B6), AP-16 (Røst – hovedstemmen er valgt).
- **Beslutninger:** B6 cloud udskudt · B7 Sara (Enhanced) · B8 GPL-3.0-or-later · B9 Baymow, app-id
  `dk.jpmag.baymow` (21. november; Tilgængelighed givet igen og genvejen bekræftet af brugeren).
- **Kodearkiv:** https://github.com/JensPhillip/baymow (offentligt). Push kun det, der er committet og grønt.
- **AP-52 forberedt:** DMG (`Scripts/make-dmg.sh`) og README. Udgivelse afventer brugerens app-id, Developer ID og kodearkiv.
- **AP-60 færdig (idé I1, ordfremhævning):** tekstvindue og/eller gult felt direkte i teksten, hver sin kontakt i
  "Visning", slået fra som standard. I teksten virker i Noter, TextEdit, Safari og Mail; ikke i Chrome, Word og Claude.
- **AP-61 (idé I3, højere hastighed):** grænsen er 3× (var 2×). Saras tempo følger tallet (målt: 2× = 2,05×,
  3× = 2,98×). Talegenkendelse: 1× 1,7 %, 1,5× 3,5 %, 2× 7,2 % tegnfejl; over 2× kan den ikke følge med, brugeren har lyttet og godkendt 2,5× og 3×.
- **AP-62 (nyt design):** designprincipper i planens afsnit 3. Hovedvinduet har sidebjælke med fem sider, ikoner,
  flag og "Hør"-knapper; velkomsten er tegnet om. Afspilleren er igen lille (én række), efter brugerens ønske.
  Nedbrud ved genvejen (ordkoblingen, fra AP-60) rettet 21. november. Godkendt af brugeren. Skærmbilleder: `Baymow --render-ui <mappe>`.
- **MVP'en er færdig og afprøvet af brugeren** (22. november: afspilleren, Google Docs i Safari/Chrome, Outlook,
  PDF og tekstfelter i Chrome, udklipsholderen, "Hør"-knapperne). Slack er ikke prøvet.
- **AP-63 (idé I12, stavehjælp):** ⌃⌥R på egen markeret tekst. Macens indbyggede sprogmodel + en vagt, der kun lader
  små rettelser igennem; usikre ord markeres "tjek selv". Slået fra som standard (siden "Stavning"). Stavetest
  (`tools/stavetest/`): kontrolsæt 0 forkerte rettelser, 13 af 14 fejl rettet eller markeret, 0,5 s pr. sætning.
  Kernen: `GlobalShortcutManager` kan nu have flere genveje (`--hotkey-selftest`).
- **AP-64 (stavehjælp via internet):** tilvalg på siden "Stavning": Claude (Sonnet 5.5) eller ChatGPT (GPT-6 Luna)
  med brugerens egen nøgle i nøgleringen. Gennem vagten: 63 og 62 af 63 fejl, 0 forkerte rettelser (Macens: 46).
  Uden internet eller med en nøgle, der ikke virker: Macens egen hjælp, og vinduet siger det. Netværkslisten har en ny fil.
- **AP-65 (forbrug):** afsnittet "Forbrug" på siden Stavning: kontroller og skønnet pris pr. firma og måned
  (priser tjekket 23. november: GPT-6 Luna $0,10/$0,50, Sonnet 5.5 $2/$10; kurs 6,45 kr.). ChatGPT er standard.
  Idéer til senere: I13 rigtige priser hentet hos firmaerne, I14 fælles nøgle mod betaling for ikke-tekniske brugere.
- **AP-66 (forbrug over tid):** pris med 4 decimaler; "Vis graf over tid" (lukket som standard) med søjler pr. dag i
  30 dage og tal ved musen. Forbruget gemmes nu også pr. dag; dage før 23. november findes kun som månedstal.
- **AP-67 (genveje og Stop):** begge genveje kan skiftes på siden Genvej (stavegenvejen er nu en indstilling og vises
  ens alle steder); Start viser stavning, når den er slået til; alle "Hør"-knapper bliver til "Stop" under oplæsning.
- **AP-68 (hvor meget Baymow retter):** kun stavning / stavning og tegnsætning (standard) / også klarere sætninger
  (kun via internet). ChatGPT: tegnfejl rettet i 45 af 47 sætninger, Macens model 21 af 21 i tegnsætningstesten.
  "Brug rettelsen" bevarer formateringen (RTF/HTML), når den kan; ellers ren tekst som før.
- **AP-69 (Word):** rettelserne sættes direkte ind i programmets egen RTF, så Word beholder skrifttype og størrelse.
  HTML (Google Docs, Chrome) går stadig gennem macOS; virker skrifttypen forkert dér, er det samme rettelse for HTML.
- **AP-71 (mail-svar, Apple Mail):** stikord øverst i svaret + ⌃⌥M → ChatGPT skriver svaret, der erstatter stikordene;
  signatur og tråd står urørt. [Felter] for det ukendte. Mail-testen: 18 af 18 svar uden problemer (6 tråde × 3).
  Siden "Mail", slået fra som standard. Outlook og Gmail er ikke prøvet.
- **AP-72:** mail-svar kender brugerens navn (opfølgning på egen mail), viser antagelser og skriver aldrig hilsen/navn
  over den faste signatur. Ny side "AI og nøgler": begge nøgler, firma pr. funktion, forbrug pr. funktion med graf.
  Mail-testen: 8 af 8 i tre kørsler.
- **AP-73 (sidebjælken):** øverst Start, Oplæsning, Visning, Stavning, Mail; fast nederst "Indstillinger" med Genveje,
  Stemmer og AI og nøgler (vælger øverst på siden). Start linker til Genveje, Oplæsning til Stemmer.
  Rettet 23. november efter brugerens ønske: "Skift genveje" er en selvstændig knap nederst på Start; "Farverne" står
  lige under "Sådan gør du" på Stavning; overskriften ved fanerne i Indstillinger er fjernet.
- **AP-74 (sparring om mailen):** ⌃⌥K på en åben mail i Apple Mail → vindue med fire faste spørgsmål og eget
  spørgsmål. Sparringstesten: 40 af 40 svar (højst 68 ord, "Det står ikke i mailen" til det ukendte).
  Afprøvet af brugeren 24. november ("virker rigtig fint"); svarene vises nu formateret (fed, punkter).
- **AP-75 (tekst fra skærmen, I4):** ⌃⌥T → træk en firkant → Macens tekstgenkendelse → oplæsning. Målt på egne
  danske tekster: 0 % tegnfejl i fem udgaver af skærmtekst, 1,1 % på "indscannet" (efter æ/ø/å-rettelse; før 1,9 %).
  Kræver tilladelsen Skærmoptagelse og macOS 15.2. Intet netværk.
  Afprøvet af brugeren 24. november ("det virker"). Rettet samme dag: "Giv lov" sætter nu Baymow på listen over
  Skærmoptagelse, og firkanten og sparringsvinduet trækker ikke længere hovedvinduet frem.

## Venter på brugeren

Brugerens samlede tjekliste i almindeligt sprog: `docs/TJEKLISTE.md` (opdatér den, når noget bliver afklaret).

| Hvad | Hvorfor | Blokerer |
|---|---|---|
| Prøv stavehjælpen (⌃⌥R) i et par programmer, og godkend vinduet | Udseende, lyd og indsætning kan kun prøves af brugeren | AP-63 |
| Se afsnittet "Forbrug" på siden Stavning efter et par kontroller | Kun brugeren kan se, om tallene giver mening | AP-65 |
| Find en testperson til førstegangsopsætningen (udskudt af brugeren 2026-11-18) | Kun et nyt menneske kan vise, om den er til at forstå | AP-41 |
| Meld dig ind i Apple Developer Program (Developer ID og notarisering) | Udgivelse til andre kræver det | AP-52 |

## Senest kontrolleret (2026-11-17)

- `./Scripts/check.sh`: ALT GRØNT, 92 tests.
- `Baymow --memory-selftest apple|piper`: begge bestået (efter luk inden for 10 MB af udgangspunktet).
- `Baymow --player-selftest`: den rigtige afspiller bestod alle fem punkter, lydløst.
- `./Scripts/test-voice.sh`: Piper 28 af 36 (1,4 %), Apple Sara 23 af 36 (2,8 %) efter AP-22.
- Baymow.app er bygget, signeret, installeret i Programmer og startet.
- Automatisk dansk stemme er Apple Sara, selv om Piper er installeret (`--measure-latency`).
- En frisk kopi af arkivet bygger efter `fetch-vendor.sh`: se seneste commit-besked.

## Ikke kontrolleret

- Baymows vindue, menulinje og afspiller er ikke set på skærmen efter omdøbningen.
- Oplæsning via genvejen efter omdøbningen.
- Slack (brugeren: antages at virke).

## Kendte fælder

- Kernen ligger i `Sources/BaymowCore/` (ikke længere `Sources/BaymowKit/Core/`). Ældre afleveringer bruger de gamle stier.
- Selvtests, der skal køre som rigtig app, startes med `./Scripts/run-selftest.sh` (tidsgrænse, aldrig efter fejlet bygning).
- Kald til macOS' tastaturfunktioner (TIS) skal ske på hovedtråden – ellers lukker macOS 26 appen. En almindelig
  test fanger det ikke; `--copykey-selftest` gør.
- `check.sh` kræver siden 2026-11-21, at `swift test` afslutter uden fejl; før kunne en fejlende test give grønt.
- Brug altid scripts eller `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` – systemets `swift` er for gammel.
- espeak-ng fejler, hvis stien til dens data er over ca. 160 tegn.
- sherpa-onnx 2.x har fjernet espeak-ng; projektet bruger derfor 1.13.8.
- Bundle-id'et bestemmer Tilgængelighed-tilladelsen. Ændres det, skal brugeren give adgang igen.
- Flyttes projektmappen med appens egen flytning, følger `.git` og `Vendor/` ikke med. Hent `Vendor/` med `fetch-vendor.sh`.
- Stemmetestens miljø ligger i `tools/stemmetest/env/` (ikke i git); `setup.sh` opretter det.
- "Klokken ni den tredje maj" høres ofte som "klokken ni tredive" af talegenkendelsen. Det er ikke en tekstfejl.
- Piper giver ikke samme lyd to gange, så stemmetesten svinger ±1 sætning. Kør tre gange før en port.
