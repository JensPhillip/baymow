# Tjekliste: det, du skal teste eller beslutte

Opdateret 26. december 2026.

## Test nu: Hjemmesiden (AP-86)
Hjemmesiden er ikke slået til på nettet. Det sker først, når du siger ja. Sæt lyden til.
- [ ] Åbn siden i Safari:

  ```bash
  open -a Safari ~/baymow/site/index.html
  ```
- [ ] Er bunden hvid nok, og er siden mindre rodet nu?
- [ ] Bevæg musen over den orange plade: den drejer lidt. Tryk **Hør**: bølgen svinger, mens stemmen læser.
- [ ] Tryk på **kl. 14.30** og de andre gule felter. Siger stemmen det rigtigt?
- [ ] Gå ned til **Vælg det, du vil bruge**. Prøv alle syv funktioner. Er det tydeligt, hvad hver af dem gør?
- [ ] Gå ned til **Hør stemmerne**. Tryk på hver stemme. Er **Talesyntese** god nok til at være med på siden?
- [ ] Åbn også siden i Chrome. Der skulle være flere stemmer at vælge mellem end i Safari:

  ```bash
  open -a "Google Chrome" ~/baymow/site/index.html
  ```
- [ ] Tryk **Hør hele siden**. Er det rart eller forstyrrende, at siden ruller og selv skifter funktion?
- [ ] Beslut, om siden må blive offentlig.

## Test nu: Siden Funktioner (AP-85)
- [ ] Åbn Baymow. Lige under Start står **Funktioner**. Tryk "Hør".
- [ ] Står kontakterne, som du har dem nu (og "Læs op" med et grønt flueben)?
- [ ] Slå **Ret stavning** fra: siden Stavning forsvinder fra listen til venstre. Slå den til igen: den kommer tilbage.
- [ ] Gå til siden **Mail**, og slå både mail-svar og sparring fra dér: siden bliver stående, til du går et andet sted hen.
- [ ] På Start: knappen **Vælg funktioner** fører til siden.
- [ ] Sæt kontakterne tilbage, som du vil have dem.

## Test nu: "Hvad skal du bruge Baymow til?" (AP-84)
Du har allerede været igennem velkomsten, så den skal startes forfra. **Bemærk:** dit valg i trinnet ændrer dine
funktioner. Lige nu har du slået til: tekst fra skærmen, stavning, mail-svar og sparring (skrivehjælp er fra). Du kan
sætte dem tilbage med kontakterne i trinnet, før du trykker "Videre".
- [ ] Kør kommandoen nedenfor i Terminal (den får Baymow til at vise velkomsten igen), og åbn Baymow.

  ```bash
  defaults write dk.jpmag.baymow hasCompletedOnboarding -bool false && killall Baymow; open -a Baymow
  ```
- [ ] Trin 3 hedder "Hvad skal du bruge Baymow til?". Tryk "Hør" – passer forklaringen?
- [ ] Tryk på **Studie og skole**: tekst fra skærmen, "Hør det, du skrev" og stavning slås til; mail er fra.
- [ ] Tryk på **Arbejde**: mail kommer med, tekst fra skærmen går fra. Tryk på **Bare læse op**: alt går fra.
- [ ] Slå selv en kontakt til eller fra, og tryk **Videre**. Passer vinduet på din skærm, eller bliver det for højt?
- [ ] Åbn Baymow bagefter: står funktionerne, som du valgte dem?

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
