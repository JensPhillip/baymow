# Tjekliste: det, du skal teste eller beslutte

Opdateret 2. januar 2027.

## Flere stemmer fra hjemmesiden (AP-105 og AP-106)
Freja og Søren er allerede på din Mac. Den nye side på hjemmesiden er ikke på nettet endnu.
- [x] Stemmefilen må ligge på GitHub (2. januar).
- [ ] Se den nye side **Flere stemmer**. Er den let at forstå? Må den komme på nettet?
- [ ] Åbn Baymow → **Indstillinger** → **Stemmer**. Er teksten ved Freja og Søren rolig nok nu?
- [ ] Tryk på afspil ved dem begge. Tryk **Vælg** ved en af dem, markér en tekst, og tryk ⌃⌥S. Starter den hurtigt nok?
- [ ] Fjern dem med skraldespanden, og tilføj dem igen fra siden **Flere stemmer**. Var det let?
- [ ] Slå **eksamenstilstand** til. Læser Sara i stedet? Slå den fra igen.
- [ ] Sig ja til en ny prøveudgave af Baymow. Den skal ud før hjemmesiden, ellers virker knappen ikke for andre.

## Godkendt: Undersiderne kan læses højt (AP-102)
- [x] Hør-knapperne må komme på nettet (29. december).
- [ ] Åbn https://baymow.com/hent i Safari, og tryk **Hør hele siden**. Lyder det rigtigt dér?

## Godkendt: De to nye sider (AP-101)
- [x] Siderne Hent og Spørgsmål og svar må komme på nettet (28. december).
- [ ] Åbn https://baymow.com i Safari, og tryk **Hent prøveudgaven**. Ser den nye side rigtig ud?

## Bliv fundet på nettet (AP-100)
Den nye udgave af hjemmesiden er på nettet siden 28. december.
- [ ] Åbn https://baymow.com/oversigt. Er det let at finde det, du leder efter?
- [ ] **Google:** gå til https://search.google.com/search-console, og log ind med din Google-konto.
  1. Vælg **Domæne**, og skriv `baymow.com`.
  2. Google viser en kode, der begynder med `google-site-verification`. Kopiér den.
  3. Åbn Vercel → Domains → baymow.com. Tilføj en DNS-post af typen **TXT**, og sæt koden ind som værdi. Lad navnet være tomt.
  4. Gå tilbage til Google, og tryk **Bekræft**. Der kan gå lidt tid, før det virker.
  5. Vælg **Sitemaps**, skriv `https://baymow.com/sitemap.xml`, og tryk **Send**.
  6. Skriv `https://baymow.com/` i feltet øverst, og bed Google om at indeksere siden.
  7. Se efter i indstillingerne, at siden er med i Googles AI-svar ("Search generative AI features").
- [ ] **Bing:** gå til https://www.bing.com/webmasters, og vælg at hente siden fra Google Search Console.
- [ ] Vent et par uger. Søg på "baymow". Kommer siden frem?

## Du bestemmer selv (AP-98)
- [x] Det er let nok at vælge præcis det, man vil have (27. december).
- [ ] Åbn baymow.com på din telefon uden wifi. Kommer siden frem?
- [ ] Vælg **Den store gås** under Indstillinger → Ikon. Er den, som du vil have den, i Dock?

## Gør klar til de første testere (AP-89)
- [ ] Læs de tre sider igennem. Passer de?

  ```bash
  open ~/baymow/docs/testere/skole-og-arbejdsplads.pdf ~/baymow/docs/testere/testplan.pdf ~/baymow/docs/testere/samtykke.pdf
  ```
- [ ] Vælg, hvordan folk kan få fat i dig: `docs/testere/kontakt.md`. Jeg anbefaler en mailadresse kun til Baymow.
- [ ] Læg den nyeste Baymow i Programmer:

  ```bash
  cd ~/baymow && ./Scripts/build-app.sh --install
  ```
- [ ] Tryk på Baymow øverst på skærmen → **Om Baymow** → **Vis licensteksterne**. Åbner der en mappe med tekster?
- [ ] Lav brugeren **test** i Systemindstillinger → Brugere og grupper. Vælg typen Standard.
- [ ] Læg øveteksten og nulstil-filen i mappen Delt:

  ```bash
  cp ~/baymow/docs/testere/oevetekst.html ~/baymow/docs/testere/nulstil.command /Users/Shared/
  ```
- [ ] Log ind som test, og prøv de seks opgaver i testplanen selv. Virker stemmen Sara dér?

## Godkendt: Tydelige tal (AP-92)
- [x] Sider, priser, årstal, datoer og klokkeslæt er til at forstå (26. december).
- [x] "Bussen går kl. 8.37." blev først læst forkert. Rettet, installeret igen og godkendt.
- [ ] Ikke hørt endnu: bryllupsdagen og telefonnummeret sidst i teksten her. Skriv, hvis de lyder forkert.

  > Bogen har 57 sider og koster 236 kr. Hun blev født i 1927 og fyldte 91 år den 26. februar. Bussen går kl. 8.37. Det er deres
  > 56. bryllupsdag. Ring på 28 14 56 90.

## Godkendt: Pausen efter "kr." og "osv." (AP-93)
- [x] Der er en lille pause efter "kroner" og efter "og så videre" (26. december).

  > Det koster 236 kr. Hun kom senere. Husk pas, penge osv. Vi ses i morgen.

## Godkendt: Gåsen og det diskrete ikon (AP-97)
- [x] Ikonerne skifter rigtigt (27. december). Valget skal brugeren selv tage i velkomsten: se AP-98.

## Afgjort: Baymows logo (AP-96)
- [x] Se de to første forslag (27. december: ingen af dem).
- [x] Se de fem nye forslag (27. december: gåsen, men roligere og med et diskret ikon ved siden af).
- [x] Se den rolige gås (27. december: godkendt, også til hjemmesiden). Det diskrete ikon skulle være endnu mere diskret.
- [x] Se de nye diskrete ikoner (27. december: nr. 1, tekst med afspil).

  ```bash
  open ~/baymow/build/deling/ikon-diskret.html
  ```
- [ ] Åbn https://baymow.com på din telefon. Ser siden rigtig ud?
- [ ] Gå ned til **Hvorfor en gås?**, og tryk på **Hør**. Bevæger næbbet sig, mens stemmen læser? Siger stemmen "gåseøjne" rigtigt?

## Test nu: Klar til bidragydere (AP-94)
- [x] Se det hele på én side, før noget bliver offentligt (ja den 27. december):

  ```bash
  open ~/baymow/build/deling/se-det-hele.html
  ```
- [ ] Log ind som test på din Mac, eller lån en anden, og følg `docs/HENT.md` med filen `build/deling/Baymow-0.2.0.dmg`. Passer trinnene?

## Afgjort: Hør nye stemmer (AP-88)
Ingen af de 11 er bedre end Sara (26. december). Næste: lyt til Googles og Microsofts danske stemmer på deres egne sider.
- [x] Åbn siden i Chrome, så du hører den gode Sara:

  ```bash
  open -a "Google Chrome" ~/baymow/tools/lytteprove/nye-stemmer.html
  ```
- [x] Er en af de 11 klart bedre end Sara? Nej.

## Test nu: Hjemmesiden (AP-86)
Hjemmesiden ligger på https://baymow.com siden 27. december. Sæt lyden til.
- [ ] Åbn siden i Safari:

  ```bash
  open -a Safari https://baymow.com
  ```
- [ ] Er bunden hvid nok, og er siden mindre rodet nu?
- [ ] Bevæg musen over den orange plade: den drejer lidt. Tryk **Hør**: bølgen svinger, mens stemmen læser.
- [ ] Tryk på **kl. 14.30** og de andre gule felter. Siger stemmen det rigtigt?
- [ ] Gå ned til **Vælg det, du vil bruge**. Prøv alle syv funktioner. Er det tydeligt, hvad hver af dem gør?
- [ ] Gå ned til **Hør stemmerne**. Tryk på hver stemme. Er **Talesyntese** god nok til at være med på siden?
- [ ] Åbn også siden i Chrome. Der skulle være flere stemmer at vælge mellem end i Safari:

  ```bash
  open -a "Google Chrome" https://baymow.com
  ```
- [ ] Tryk **Hør hele siden**. Er det rart eller forstyrrende, at siden ruller og selv skifter funktion?
- [x] Beslut, om siden må blive offentlig (ja den 27. december).

## Læs igennem: siderne til hjælpere (AP-83)
- [ ] Forsiden på GitHub: https://github.com/JensPhillip/baymow – passer beskrivelsen af Baymow?
- [ ] "Sådan hjælper du": tryk på CONTRIBUTING.md på forsiden. Er listen "Gode første opgaver" de rigtige opgaver?
- [ ] Skemaerne: tryk på Issues → New issue. Prøv "Meld en fejl" og "Foreslå en idé" (du behøver ikke sende dem).

## Test nu: Åbn, når Macen starter (AP-82)
- [ ] Åbn Baymow → **Start**. Nederst står "Åbn, når Macen starter". Den er slået fra.
- [ ] Slå den til. Kommer der en orange besked, så tryk "Åbn Systemindstillinger", og slå Baymow til dér.
- [ ] Tjek: Systemindstillinger → Generelt → Log ind-emner. Baymow står på listen.
- [ ] Genstart Macen (eller log ud og ind). Baymow-ikonet står i menulinjen, uden at et vindue åbner. Prøv ⌃⌥S.
- [ ] Slå kontakten fra igen. Baymow forsvinder fra listen i Systemindstillinger.

## Afklaret 22. november
- ✅ Afspilleren: alle 10 punkter virker.
- ✅ Google Docs (Safari og Chrome), Outlook, PDF og tekstfelter i Chrome, udklipsholderen. Slack ikke prøvet.
- ✅ "Hør"-knapperne og afspil ved stemmerne.
- ✅ Lytteskemaet (AP-03) er lukket. Plapre (AP-15) er droppet.
- ✅ Næste idé: stavehjælp (I12). Den er bygget og klar til at blive prøvet.

## Afklaret 23. november
- ✅ Stavehjælpen virker i programmerne (også "Brug rettelsen" og udklipsholderen).
- ✅ Bedre hjælp via internet, ChatGPT som standard, forbruget og grafen giver mening.
- ✅ Genveje og Stop.
- ✅ Kommaer: ja – Baymow skal som standard også rette tegnsætning, og man skal kunne vælge, hvor meget den retter.
- ✅ "Gem som lydfil" (I6) er droppet.

- ✅ Formateringen (også skrifttype og størrelse i Word) er godkendt 23. november.
- [ ] Siden **Stavning**: slå stavehjælpen fra. Kun kontakten står tilbage.

- ✅ Mail-svar virker i Apple Mail (23. nov.). Rettet efter din afprøvning: opfølgning på egen mail, antagelser og signatur.

## Afklaret 24. november
- ✅ Sparring om mailen virker; svarene vises nu pænt (fed skrift og punkter).
- ✅ Tekst fra skærmen virker. "Giv lov" sætter Baymow på listen, og hovedvinduet hopper ikke længere frem.
- ✅ Outlook og Gmail er parkeret (idé I17).
- ✅ Sidebjælken og menuen Indstillinger er godkendt.
- ✅ Mail-svar: navn, opfølgning på egen mail, antagelser, signatur, siden "AI og nøgler" og forbruget virker.
  Én gang kom der hilsen eller navn over signaturen. Valgfelter som "[works for us / doesn't work for us]" kunne være bedre.
- ✅ Valg som knapper i mail-svar virker (25. nov.), også når mailen spørger om et tidspunkt.
- ✅ Testnøglerne (konto `baymow-test`) er slettet. Dine egne nøgler i Baymow er urørte.

## Afklaret 26. november
- ✅ Knapper på skærmen (knapbjælken) er godkendt: varianter, størrelse, tekst, tasterne til/fra og Start.
- ✅ Den nye besked uden markering (nævner "Tekst fra skærmen") er godkendt.

## Afklaret 30. november
- ✅ Afspilleren lukker selv, når teksten er læst (AP-78).
- ✅ Skrivehjælp virker (AP-79). Hastighed og sprog står nu øverst på siden Oplæsning.

## Afklaret 11. december
- ✅ Eksamenstilstand virker (AP-80).
- ✅ Word læser videre efter sideskift (AP-81).

## Besluttet
- ✅ **AI-konto:** besluttet 23. november – begge, du vælger selv. **Standard:** ChatGPT.

## Senere (ikke nu)
- [ ] **En testperson**, der aldrig har set Baymow, prøver velkomstvinduet uden hjælp (AP-41).
- [ ] **Apple Developer Program** (koster et årligt gebyr), når du vil dele Baymow med andre (AP-52).
- Idéer, der venter: I13 hent rigtige priser og forbrug, I14 fælles nøgle mod betaling for ikke-tekniske brugere, I10 ret selv et ord,
  I5 hele filer, I17 mail i Outlook og Gmail.
