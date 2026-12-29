// Baymows hjemmeside: Hør-knapper, gult ord, Stop, valg af stemme og eksamenskontakten.
// Læser kun efter et tryk og kun med en dansk stemme, som ligger på enheden, eller med sidens egen lydprøve.
// Intet gemmes, og teksten sendes ingen steder. js/proev.js styrer eksemplerne under Funktioner.
// Undersiderne bruger den samme fil, men har kun "Hør hele siden" og Stop. Pladen, stemmerne, gåsen, eksemplerne og eksamenskontakten
// findes kun på forsiden, så koden her skal altid tåle, at de mangler.
(() => {
  'use strict';

  // ---- Kan ændres (behold anførselstegn og kommaer) ---------------------------------------------
  const STATUS = {
    'klar': '',
    'leder': 'Finder en stemme …',
    'vaagner': 'Stemmen vågner …',
    'laeser': 'Læser op.',
    'uden-ord': 'Hører du ikke noget? Vent lidt, eller se, om lyden er slået fra.',
    'stille': 'Jeg kan ikke finde en dansk stemme. Her er det uden lyd.',
    'fejl': 'Stemmen svarer ikke. Prøv igen.',
    'lydfejl': 'Lyden kunne ikke hentes. Prøv igen.',
    'tryk': 'Tryk på Hør igen.',
    'slut': 'Færdig.',
    'stoppet': 'Stoppet.',
  };
  const EKSAMEN_TIL = 'Eksamenstilstand er slået til. Hjælp til mail er spærret.';
  const EKSAMEN_FRA = 'Eksamenstilstand er slået fra.';
  const LAESER_SIDEN = 'Læser siden', MANGLER = 'Ikke i din browser', OPTAGELSE = 'Lyder ens i alle browsere', EGEN = 'Fra din egen enhed. Ikke med i Baymow.';
  // Hvornår hvert ord begynder i lyd/talesyntese.m4a, i sekunder (målt). Skal passe til teksten i #proeve
  const ORDTID = [0, .46, .66, 1, 1.3, 1.44, 1.82, 1.9, 2.04, 2.2, 2.5, 2.66, 2.94, 3.1, 3.2];
  const STOP = 'Stop', IGEN = 'Hør igen', STILLE = 'Se det uden lyd', STILLE_ALT = 'Se hele siden uden lyd';
  // Tider i millisekunder
  const MS = {
    ord: 380,          // pr. ord uden lyd
    vaagner: 700,      // før vi siger "Stemmen vågner"
    udenOrd: 3000,     // før vi spørger, om lyden er slået fra
    svar: 6000,        // stemmen må være om at begynde
    vent: 2500,        // et tryk venter på, at der dukker en stemme op
    led: 3000,         // før knapperne siger "uden lyd"
    opgiv: 60000,      // vi holder øje med en sen stemme
    laesetid: 5000,    // beskeden om ingen stemme står mindst
    rul: 450,          // stemmen venter, mens siden ruller
    besked: 8000,      // beskeden ved Stop står højst
  };
  const LUFT = 24;     // luft over overskriften, når siden ruller, i px
  const BUND = 104;    // så meget fylder Stop nederst, i px

  // ---- Sidens dele -----------------------------------------------------------------------------
  const find = v => document.querySelector(v), alle = v => [...document.querySelectorAll(v)];
  const html = document.documentElement, status = find('#lydstatus'), stop = find('#stop'), plade = find('#plade'), besked = find('#lydbesked');
  const hoerAlt = find('#hoer-alt'), hoer = find('#hoer') || hoerAlt, gaas = find('#gaas'), knapper = alle('[data-laes]');
  const navneskilt = k => k.querySelector('.knap-tekst');
  const skrevet = new Map(knapper.map(k => [k, navneskilt(k)?.textContent]));
  const roligt = matchMedia('(prefers-reduced-motion: reduce)');
  const tale = 'SpeechSynthesisUtterance' in window ? window.speechSynthesis : null;

  // Under hele besøget
  let stemme = null, valgt = '', optagelse = null, harLedt = !tale, harSetOrd = false, giverIkkeOrd = false, udenLyd = false, hoert = false;
  // Under én oplæsning. "ytring" er løbenummeret: hændelser fra enhver anden ytring er forældede og ignoreres.
  let laeser = false, ytring = null, medOptagelse = false, koe = [], knap = null, afsnit, foelg = false, ordNu = false, sentKald = false;
  let rullet = { y: 0, til: 0 }, beskedUr = 0;
  let venter = false, stilleFra = 0, ure = [], vagt = 0, vaekkeure = [];

  const ur = (f, ms) => { const u = setTimeout(f, ms); ure.push(u); return u; };
  const ren = e => e.textContent.replace(/\u00AD/g, '').trim();
  const synlig = e => e.checkVisibility ? e.checkVisibility({ visibilityProperty: true }) : e.getClientRects().length > 0;

  function melding(navn) {
    if (status.dataset.tilstand === navn) return;
    status.dataset.tilstand = navn;
    status.textContent = STATUS[navn];
    // Kan linjen under Hør ikke ses, står den samme besked ved Stop. På undersiderne er linjen kun til skærmlæsere
    const kasse = status.getBoundingClientRect(), vigtig = !/^(klar|laeser|slut|stoppet)$/.test(navn);
    besked.textContent = STATUS[navn];
    besked.hidden = !vigtig || (kasse.height > 1 && kasse.top >= 0 && kasse.top + 54 <= innerHeight - 80);
    clearTimeout(beskedUr);
    beskedUr = setTimeout(() => { besked.hidden = true; }, MS.besked);
  }

  // ---- Stemmen ---------------------------------------------------------------------------------
  // Kun dansk, kun lokal, aldrig en netstemme. Den, den besøgende har valgt, ellers Sara og de forbedrede udgaver først.
  const god = v => /enhanced|forbedret|premium/i.test(v.name + v.voiceURI);
  const point = v => (v.voiceURI === valgt ? 9 : 0) + (/sara/i.test(v.name) ? 2 : 0) + (god(v) ? 1 : 0);
  const danske = () => (tale?.getVoices() || [])
    .filter(v => /^dan?([-_]|$)/i.test(v.lang) && v.localService === true && !/online|-network/i.test(v.name + v.voiceURI))
    .sort((a, b) => point(b) - point(a));
  const findStemme = () => stemme = danske()[0] || stemme;

  const slags = v => /sara/i.test(v.name) ? (god(v) ? 'sara-god' : 'sara') : /magnus/i.test(v.name) ? 'magnus' : 'anden';
  const kortNavn = v => v.name.replace(/^(Microsoft|Google|Apple)\s+/i, '').replace(/\s*[-(].*$/, '');

  // Kortene under "Hør stemmerne": hvilke stemmer har browseren, og hvilken læser siden?
  function opdaterStemmer() {
    const fundne = danske(), liste = find('#stemmeliste');
    if (!liste) return;
    fundne.filter(v => slags(v) === 'anden').slice(0, 2).forEach(v => {
      if (alle('.stemme').some(k => k.dataset.uri === v.voiceURI)) return;
      const kort = liste.lastElementChild.cloneNode(true), knappen = kort.querySelector('button');
      delete kort.dataset.lyd;
      Object.assign(kort.dataset, { stemme: 'anden', uri: v.voiceURI });
      knappen.className = 'kugle k-lilla';
      knappen.setAttribute('aria-label', 'Hør ' + (kort.querySelector('h3').textContent = kortNavn(v)));
      kort.querySelector('p').textContent = EGEN;
      liste.append(kort);
      knapper.push(knappen);
    });
    for (const kort of alle('.stemme')) {
      const { stemme: s, uri, lyd } = kort.dataset, v = fundne.find(v => uri ? v.voiceURI === uri : slags(v) === s);
      const mangler = !lyd && !v && harLedt, bruges = !!v && v.voiceURI === stemme?.voiceURI;
      kort.stemme = v;
      kort.classList.toggle('mangler', mangler);
      kort.classList.toggle('valgt', bruges);
      kort.querySelector('button').disabled = mangler;
      kort.querySelector('.stemme-status').textContent = lyd ? OPTAGELSE : bruges ? '✓ ' + LAESER_SIDEN : mangler ? MANGLER : '';
    }
    find('#stemmenavn').textContent = stemme ? `Du hører ${kortNavn(stemme)} fra din browser.` : '';
  }

  // Listen kan være tom i mange sekunder. Dukker stemmen op midt i en visning uden lyd, venter knapperne til bagefter.
  function kigEfterStemme() {
    const foer = stemme;
    findStemme();
    opdaterStemmer();
    if (foer || !stemme) return;
    if (venter) { venter = false; ryd(); sentKald = true; naeste(0); }
    else if (!laeser) { ryd(); opdaterKnapper(); melding('klar'); }
  }

  // ---- Tekst til tale --------------------------------------------------------------------------
  // Bogstav nr. i i talen svarer til et sted på skærmen. Et felt med data-say er ét stykke, som bliver gult på én gang.
  // Tekst i en knap skal stå i sin egen <span>, ellers farver Safari den ikke.
  function byg(s) {
    const dele = [];
    let ord = '';
    const tag = (node, fra, tekst, helt) => { dele.push({ node, fra, ved: ord.length, helt }); ord += tekst; };
    const gaa = n => {
      if (n.nodeType === 3) for (const m of n.data.matchAll(/[^\u00AD]+/g)) tag(n, m.index, m[0].replace(/\s/g, ' '));
      if (n.nodeType !== 1 || (n !== s && n.matches('button:not(.ord),[aria-hidden="true"]'))) return;
      n.dataset.say ? tag(n, 0, n.dataset.say, true) : n.childNodes.forEach(gaa);
    };
    gaa(s);
    const del = i => dele.findLast(d => d.ved <= i) || dele[0];
    const felt = (i, laengde) => {
      const r = new Range(), a = del(i), b = del(i + laengde - 1);
      r.setStart(a.node, a.helt ? 0 : a.fra + i - a.ved);
      r.setEnd(b.node, b.helt ? b.node.childNodes.length : Math.min(b.fra + i + laengde - b.ved, b.node.length));
      return r;
    };
    return { ord, felt };
  }

  // ---- Det gule --------------------------------------------------------------------------------
  const farver = {};
  if (window.Highlight && CSS.highlights) ['saetning', 'ord'].forEach((navn, i) => {
    CSS.highlights.set(navn, farver[navn] = new Highlight());
    farver[navn].priority = i;
  });
  function mal(navn, felt) {
    farver[navn]?.clear();
    if (felt) farver[navn]?.add(felt);
  }
  function aktivtPar(node) {
    const navn = (node?.nodeType === 3 ? node.parentElement : node)?.closest('[data-par]')?.dataset.par;
    alle('.par').forEach(p => {
      p.classList.toggle('aktiv', p.dataset.par === navn);
      if (navn) p.classList.toggle('vis', p.dataset.par === navn);   // det sidste par bliver stående
    });
  }
  function malOrd(tekst, i, laengde) {
    const felt = tekst.felt(i, laengde);
    mal('ord', felt);
    aktivtPar(felt.startContainer);
  }

  // ---- Knapper og fokus ------------------------------------------------------------------------
  function opdaterKnapper() {
    if (!laeser) udenLyd = harLedt && !stemme;
    for (const k of knapper) {
      const slags = k.dataset.laes, felt = navneskilt(k);
      k.dataset.laeser = k === knap;
      if (!felt) {                                        // en stemme eller et gult ord
        if (slags !== 'stemme') continue;
        const navn = k.closest('.stemme').querySelector('h3').textContent;
        k.setAttribute('aria-label', k === knap ? STOP : 'Hør ' + navn);
        continue;
      }
      let tekst = skrevet.get(k), navn = '';
      if (slags === 'overskrift' && hoert) tekst = IGEN;
      if (udenLyd) tekst = slags === 'alt' ? STILLE_ALT : /linje|skaerm/.test(slags) ? tekst : STILLE;
      if (slags === 'afsnit') navn = (udenLyd ? STILLE : 'Hør afsnittet') + ': ' + ren(k.closest('section').querySelector('h2'));
      if (k === knap) tekst = navn = STOP;
      if (navn) k.setAttribute('aria-label', navn); else k.removeAttribute('aria-label');
      k.querySelector('.ikon-hoer use')?.setAttribute('href', udenLyd ? '#i-oeje' : '#i-hoer');
      if (felt.textContent !== tekst) felt.textContent = tekst;
    }
    html.classList.toggle('laeser-linje', knap?.dataset.laes === 'linje');
    find('#skrivefelt')?.classList.toggle('laeses', knap?.dataset.laes === 'skrevet');
  }

  // Stop-knappen forsvinder, når der er stille. Stod fokus på den, flyttes det til den nærmeste Hør-knap.
  function gemStop() {
    if (document.activeElement === stop) {
      const naer = afsnit?.querySelector('[data-laes="afsnit"]');
      const maal = [knap !== hoerAlt && knap, naer, knap, hoer].find(k => k && synlig(k));
      maal?.focus({ preventScroll: !stop.matches(':focus-visible') });   // siden hopper kun for tastaturet
    }
    stop.hidden = true;
  }

  // ---- Oplæsningen -----------------------------------------------------------------------------
  function ryd() {
    if (ytring) { ytring = null; optagelse?.pause(); tale?.cancel(); }
    medScene(() => scene?.taler(false));
    gaas?.classList.remove('taler');
    venter = sentKald = ordNu = false;
    ure.forEach(clearTimeout); ure = []; vaekkeure = [];
    mal('saetning'); mal('ord'); aktivtPar();
  }

  function slut(navn) {
    const varStille = status.dataset.tilstand === 'stille';
    ryd();
    gemStop();
    laeser = false; knap = null;
    html.classList.remove('laeser', 'laeser-overskrift');
    opdaterKnapper();
    const rest = stilleFra + MS.laesetid - performance.now();
    if (navn === 'slut' && varStille && rest > 0) ur(() => melding(navn), rest); else melding(navn);
  }

  // Kaldes direkte fra et tryk, så browseren tillader lyd.
  function laes(saetninger, fraKnap, foelgMed, medLyd = false) {
    if (!saetninger.length) return;
    ryd();
    medOptagelse = medLyd;
    koe = saetninger; knap = fraKnap; foelg = foelgMed; afsnit = undefined; laeser = true;
    getSelection().removeAllRanges();                     // ellers ligger det blå oven på det gule
    html.classList.add('laeser');
    html.classList.toggle('laeser-overskrift', koe.some(s => s.closest('h1')));
    stop.hidden = fraKnap?.dataset.laes === 'par';        // en kort række stoppes på sin egen knap
    findStemme();
    udenLyd = harLedt && !stemme;
    opdaterKnapper();
    if (stemme || udenLyd || medLyd) { melding('klar'); return naeste(0); }
    venter = true;
    melding('leder');
    mal('saetning', hele(byg(koe[0])));
    ur(() => { venter = false; harLedt = udenLyd = true; naeste(0); }, MS.vent);
  }

  const hele = tekst => tekst.felt(0, tekst.ord.length);

  function naeste(i) {
    let tekst;
    if (koe[i]) aabn(koe[i].closest('.panel'));           // står sætningen under en anden funktion, vises den først
    while (koe[i] && !(synlig(koe[i]) && (tekst = byg(koe[i])).ord.trim())) aabn(koe[++i]?.closest('.panel'));
    if (!koe[i]) return slut('slut');
    const fold = koe[i].closest('summary')?.parentElement;
    if (fold?.contains(koe[i + 1])) fold.open = true;     // læses overskriften, foldes afsnittet ud, så resten også kan høres
    const ruller = rul(koe[i]);
    mal('ord'); mal('saetning', hele(tekst)); aktivtPar(koe[i]);
    const begynd = () => { medScene(() => scene?.taler(true)); gaas?.classList.toggle('taler', afsnit === gaas); medOptagelse ? spil(tekst, i) : udenLyd ? vis(tekst, i) : sig(tekst, i); };
    if (ruller && i) ur(begynd, MS.rul); else begynd();   // den første sætning skal siges direkte i trykket
  }

  const ordI = tekst => [...tekst.ord.matchAll(/[\p{L}\p{N}]+(?:[-.,:'’][\p{L}\p{N}]+)*/gu)];

  // Sidens egen lydprøve. Hentes først, når nogen trykker på den.
  function spil(tekst, i) {
    const lyd = optagelse ||= new Audio(knap.closest('.stemme').dataset.lyd), min = ytring = {}, ord = ordI(tekst);
    let sidst = -1;
    const gammel = () => ytring !== min;
    const fejl = e => { if (!gammel()) slut(e?.name === 'NotAllowedError' ? 'tryk' : 'lydfejl'); };
    const foelgLyden = () => {
      if (gammel()) return;
      const nu = ORDTID.findLastIndex(t => t <= lyd.currentTime);
      if (nu !== sidst && ord[nu] && !lyd.paused) malOrd(tekst, ord[sidst = nu].index, ord[nu][0].length);
      ur(foelgLyden, 30);
    };
    lyd.onended = () => { if (!gammel()) { ytring = null; naeste(i + 1); } };
    lyd.onplaying = () => { clearTimeout(vagt); lyd.onplaying = null; foelgLyden(); };
    lyd.onerror = () => { optagelse = null; fejl(); };
    vagt = ur(fejl, MS.svar);
    lyd.currentTime = 0;
    lyd.play().catch(e => { if (e.name !== 'AbortError') fejl(e); });
  }

  // Én sætning er ét kald til stemmen.
  function sig(tekst, i) {
    const u = ytring = new SpeechSynthesisUtterance(tekst.ord), forsent = sentKald;
    const gammel = () => ytring !== u;
    const holdOeje = (ms, navn) => { clearTimeout(vagt); vagt = ur(() => slut(navn), ms); };
    const iGang = () => holdOeje(10000 + 300 * tekst.ord.length, 'fejl');   // også hvis slutningen aldrig meldes
    u.voice = stemme;
    u.lang = stemme.lang.replace('_', '-');
    u.onstart = () => {
      if (gammel()) return;
      iGang();
      if (giverIkkeOrd) melding('laeser');
    };
    u.onboundary = e => {
      if (gammel() || (e.name && e.name !== 'word')) return;
      // Chrome tæller tegnet efter ordet med ("dig."). Det må ikke blive gult. Nogle browsere sender slet ingen længde.
      const rest = tekst.ord.slice(e.charIndex, e.charLength ? e.charIndex + e.charLength : undefined);
      const laengde = rest.match(e.charLength ? /^.*[\p{L}\p{N}]/u : /^[\p{L}\p{N}]+/u)?.[0].length;
      if (!laengde) return;
      iGang();
      if (!ordNu) { ordNu = harSetOrd = true; vaekkeure.forEach(clearTimeout); melding('laeser'); }
      malOrd(tekst, e.charIndex, laengde);
    };
    u.onend = () => {
      if (gammel()) return;
      ytring = null;
      clearTimeout(vagt);
      if (!harSetOrd) { giverIkkeOrd = true; vaekkeure.forEach(clearTimeout); }
      naeste(i + 1);
    };
    u.onerror = e => {
      if (gammel()) return;
      slut(e.error === 'not-allowed' ? 'tryk' : /interrupted|canceled/.test(e.error) ? 'stoppet' : 'fejl');
    };
    holdOeje(MS.svar, forsent ? 'tryk' : 'fejl');
    if (!ordNu && !giverIkkeOrd && !vaekkeure.length) vaekkeure = [ur(() => melding('vaagner'), MS.vaagner), ur(() => melding('uden-ord'), MS.udenOrd)];
    if (knap === hoer) hoert = true;
    tale.speak(u);
  }

  // Uden stemme: ét ord ad gangen i fast takt.
  function vis(tekst, i) {
    if (status.dataset.tilstand !== 'stille') { stilleFra = performance.now(); melding('stille'); }
    const ord = ordI(tekst);
    const skridt = k => {
      if (k === ord.length) return naeste(i + 1);
      malOrd(tekst, ord[k].index, ord[k][0].length);
      ur(() => skridt(k + 1), MS.ord);
    };
    skridt(0);
  }

  // Siden ruller kun mellem to sætninger: når "Hør hele siden" når til et nyt afsnit, eller når den næste sætning ellers
  // ikke kan ses. Flytter den besøgende sig selv, følger siden ikke længere med.
  function rul(s) {
    const nyt = s.closest('main > section'), skifter = nyt !== afsnit;
    afsnit = nyt;
    if (!foelg) return;
    // Er siden stadig på vej, regnes der ud fra der, hvor den ender
    const brat = roligt.matches || document.hidden, nu = performance.now(), y = nu < rullet.til ? rullet.y : scrollY, flyt = scrollY - y;
    const ses = e => { const k = e.getBoundingClientRect(); return k.top + flyt >= 0 && k.bottom + flyt <= innerHeight - (k.left < stop.getBoundingClientRect().right ? BUND : 0); };
    const h = nyt?.querySelector('.status,h2');
    let maal = skifter && knap === hoerAlt && h && !(nyt.id === 'top' && ses(h)) ? h : null, luft = LUFT;
    if (!maal && !ses(s)) { maal = s; luft = Math.min(innerHeight * .2, 160); }   // lidt af det foregående kan stadig ses
    if (!maal) return;
    const top = Math.max(0, Math.min(maal.getBoundingClientRect().top + scrollY - luft, html.scrollHeight - innerHeight));
    rullet = { y: top, til: nu + 900 };
    scrollTo({ top, behavior: brat ? 'instant' : 'smooth' });
    return !brat;
  }

  // ---- Hvad der skal læses ---------------------------------------------------------------------
  const saetningerTil = {
    overskrift: () => alle('h1 .s'),
    alt: () => alle('.s'),
    afsnit: k => [...k.closest('section').querySelectorAll('.s')],
    brev: () => alle('#tal .s').filter(s => s.querySelector('[data-par]')),
    par: k => alle(`.par[data-par="${k.dataset.par}"] .par-sagt`),
    stemme: () => [find('#proeve')],
    demo: k => alle(k.dataset.tekst),
    linje: k => [...k.closest('.panel').querySelectorAll('.linje[aria-pressed="true"] .d')],
    skaerm: () => window.BaymowProev?.fang() || [],
    skrevet: () => window.BaymowProev?.skrevet() || [],
  };

  function tryk(k) {
    if (k === knap) return slut('stoppet');
    const slags = k.dataset.laes, kort = slags === 'stemme' && k.closest('.stemme');
    if (kort?.stemme) { stemme = kort.stemme; valgt = stemme.voiceURI; opdaterStemmer(); }
    if (slags === 'par') { mal('ord'); aktivtPar(k); }
    laes(saetningerTil[slags](k), k, /^(alt|afsnit|brev)$/.test(slags), !!kort && !kort.stemme);
    if (k === hoer || k === hoerAlt) trykPladen();
  }

  // De sætninger, den besøgende selv har markeret noget i.
  function markerede() {
    const g = getSelection();
    if (g.isCollapsed) return [];
    const valgt = g.getRangeAt(0);
    return alle('.s,.d,.par-sagt,.fod p').filter(s => {
      if (!valgt.intersectsNode(s) || !synlig(s)) return false;
      const r = valgt.cloneRange();
      if (!s.contains(r.startContainer)) r.setStart(s, 0);
      if (!s.contains(r.endContainer)) r.setEnd(s, s.childNodes.length);
      return r.toString().trim();
    });
  }

  // ---- Funktionerne: én er åben ad gangen --------------------------------------------------------
  function aabn(panel, fane) {
    if (!panel || panel.hidden || panel.previousElementSibling.getAttribute('aria-expanded') === 'true') return;
    const foer = fane?.getBoundingClientRect().top;
    if (laeser && knap && !panel.contains(knap) && knap.closest('.panel')) slut('stoppet');
    alle('.fane').forEach(f => f.setAttribute('aria-expanded', f.nextElementSibling === panel));
    if (fane) scrollBy({ top: fane.getBoundingClientRect().top - foer, behavior: 'instant' });   // knappen bliver under fingeren
  }

  // ---- Pladen ----------------------------------------------------------------------------------
  let scene = null;
  function medScene(f) {                                  // siden virker også, når scenen mangler eller fejler
    try { f(); } catch { scene = null; plade?.classList.remove('har-3d'); }
  }
  function trykPladen() {
    if (!plade) return;
    plade.dataset.billede = 'lyd';
    medScene(() => scene?.tryk());
  }
  function startScene() {
    if (!plade) return;
    medScene(() => {
      scene = window.BaymowScene?.start(plade) || null;
      if (plade.dataset.billede === 'lyd') scene?.tilLyd();
    });
  }

  // ---- Tryk og taster --------------------------------------------------------------------------
  document.addEventListener('click', e => {
    if (e.detail > 1) return e.preventDefault();          // et dobbeltklik er ét tryk, også under Stop
    if (e.target.closest('a,summary,#eksamen-kontakt,.fane')) foelg = false;
    if (e.target.closest('#stop')) return laeser && slut('stoppet');
    if (e.target.closest('#plade')) return tryk(hoer);
    const k = e.target.closest('[data-laes]');
    if (k) return tryk(k);
    const fane = e.target.closest('.fane');
    if (fane) return aabn(fane.nextElementSibling, fane);
    const kort = e.target.closest('.stemme:not(.mangler)');   // hele kortet kan trykkes, men tekst kan stadig markeres
    if (kort && getSelection().isCollapsed) tryk(kort.querySelector('button'));
  });

  document.addEventListener('keydown', e => {
    if (e.repeat && e.key === 'Enter' && e.target.closest('button')) return e.preventDefault();
    if (e.key === 'Escape' && laeser) return slut('stoppet');
    if (/^(Tab|Arrow(Up|Down)|Page(Up|Down)|Home|End)$/.test(e.key) || (e.key === ' ' && !e.target.closest('button,summary'))) foelg = false;
    // ⌃⌥S som i appen. AltGraph er AltGr på andre tastaturer og hører til skrivning.
    if (!e.repeat) medScene(() => scene?.tast(e.key === 'Control' ? 0 : e.key === 'Alt' ? 1 : e.code === 'KeyS' && e.ctrlKey ? 2 : -1, true));
    if (e.code !== 'KeyS' || !e.ctrlKey || !e.altKey || e.metaKey || e.shiftKey || e.repeat || e.getModifierState('AltGraph')) return;
    const valgt = markerede(), ses = e => { const k = e?.getBoundingClientRect(); return k && k.height && k.bottom > 0 && k.top < innerHeight; };
    const linje = alle('[data-laes="linje"]').find(ses);
    if (valgt.length) { laes(valgt, null, false); trykPladen(); }
    else if (laeser) slut('stoppet');
    else if (getSelection().isCollapsed && ses(find('h1'))) tryk(hoer);
    else if (getSelection().isCollapsed && linje) tryk(linje);
    else return;                                          // siden svarer ikke, så tasterne røres ikke
    e.preventDefault();
  });

  const slip = () => medScene(() => [0, 1, 2].forEach(i => scene?.tast(i, false)));
  document.addEventListener('keyup', slip);
  addEventListener('blur', slip);
  addEventListener('wheel', e => { if (e.deltaY && !e.ctrlKey) foelg = false; }, { passive: true });
  addEventListener('touchmove', () => { foelg = false; }, { passive: true });
  addEventListener('focusin', () => { besked.hidden = true; });   // må ikke dække det, der får fokus
  addEventListener('pagehide', () => slut('klar'));

  // ---- Eksamenskontakten -----------------------------------------------------------------------
  const kontakt = find('#eksamen-kontakt');
  kontakt?.addEventListener('click', e => {
    if (e.detail > 1) return;
    const til = kontakt.getAttribute('aria-checked') !== 'true';
    kontakt.setAttribute('aria-checked', til);
    kontakt.querySelector('.kontakt-ord').textContent = til ? 'Til' : 'Fra';
    find('#eksamen').classList.toggle('til', til);
    find('#eksamen-status').textContent = kontakt.querySelector('[data-say]').dataset.say = til ? EKSAMEN_TIL : EKSAMEN_FRA;
  });

  // ---- Start: gør klar, men sig ingenting ------------------------------------------------------
  if (plade) plade.dataset.billede = 'tekst';
  findStemme();
  opdaterKnapper();
  opdaterStemmer();
  melding('klar');
  tale?.addEventListener?.('voiceschanged', kigEfterStemme);
  if (tale && !stemme) {
    const leder = setInterval(() => { kigEfterStemme(); if (stemme || performance.now() > MS.opgiv) clearInterval(leder); }, 250);
    setTimeout(() => { harLedt = true; opdaterStemmer(); if (!laeser) opdaterKnapper(); }, MS.led);
  } else harLedt = true;
  opdaterStemmer();
  if (document.readyState === 'complete') startScene(); else addEventListener('load', startScene);
  setTimeout(() => html.classList.add('klar'), 400);      // først nu må knapperne bevæge sig
  window.Baymow = { aabn, stop: () => laeser && slut('stoppet'), tryk };
  window.BaymowKlar = true;                               // ellers skjuler js/start.js knapperne igen
})();
