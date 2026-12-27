// Eksemplerne under "Du bestemmer selv". De viser kun idéen: intet sendes, og ingen AI er med.
// js/baymow.js læser op. Her styres kun det, man kan trykke, skrive og trække i.
(() => {
  'use strict';

  // ---- Kan ændres (behold anførselstegn og kommaer) ---------------------------------------------
  const SVAR = {
    ja: 'Hej Mette. Ja, jeg kommer på torsdag kl. 14. Venlig hilsen Ali',
    nej: 'Hej Mette. Jeg kan desværre ikke komme på torsdag. Kan vi finde en anden dag? Venlig hilsen Ali',
  };
  const ANTAL = ['Ingen', 'Én', 'To', 'Tre', 'Fire'];
  const RETTET = 'Alle ord er rettet.', RET = 'Ret alle', FORFRA = 'Prøv igen';

  const find = v => document.querySelector(v), alle = v => [...document.querySelectorAll(v)];
  const roligt = matchMedia('(prefers-reduced-motion: reduce)');
  const stop = () => window.Baymow?.stop();

  // ---- Hvad skal Baymow kunne? Kortene er eksempler, der sætter kontakterne. Intet bliver skjult. ---------------
  // Samme eksempler som i appen (Purpose.swift). Ingen af dem slår internet til.
  const EKSEMPLER = {
    skole: ['skaerm', 'skriv', 'stavning', 'eksamen'], studie: ['skaerm', 'skriv', 'stavning', 'eksamen'],
    arbejde: ['skaerm', 'skriv', 'stavning'], laes: [],
  };
  const kort = alle('.formaal-kort'), dele = alle('.del'), status = find('#formaal-status');
  let eksempel = null;
  const erTil = d => d.getAttribute('aria-checked') === 'true';
  function saet(skalVaereTil) {
    stop();
    for (const d of dele) d.setAttribute('aria-checked', skalVaereTil(d));
    // Kortet er kun valgt, så længe kontakterne passer til det.
    const passer = eksempel && dele.every(d => erTil(d) === EKSEMPLER[eksempel].includes(d.dataset.del));
    for (const k of kort) k.setAttribute('aria-pressed', Boolean(passer) && k.dataset.formaal === eksempel);
    const antal = dele.filter(erTil).length;
    status.textContent = antal === dele.length ? 'Resten er også slået til.' : `${ANTAL[antal]} af de andre er slået til.`;
  }
  for (const k of kort) k.addEventListener('click', () => {
    eksempel = k.dataset.formaal;
    saet(d => EKSEMPLER[eksempel].includes(d.dataset.del));
  });
  for (const valgt of dele) valgt.addEventListener('click', () => saet(d => (d === valgt) !== erTil(d)));
  find('#alt-til').addEventListener('click', () => saet(() => true));
  find('#alt-fra').addEventListener('click', () => { eksempel = null; saet(() => false); });

  // ---- Læs op og Knapper på skærmen: vælg en linje, som så er markeret med blåt --------------------
  for (const linje of alle('.linje')) linje.addEventListener('click', () => {
    if (!getSelection().isCollapsed) return;
    stop();
    linje.closest('.panel').querySelectorAll('.linje').forEach(l => l.setAttribute('aria-pressed', l === linje));
  });
  for (const k of alle('[data-aabn]')) k.addEventListener('click', () => {
    const panel = document.getElementById(k.dataset.aabn), fane = panel.previousElementSibling;
    stop();
    window.Baymow?.aabn(panel);
    fane.focus();
  });

  // ---- Følg med: skriften kan blive større og mindre ---------------------------------------------
  const foelg = find('#d-foelg'), trin = [1, 1.35, 1.7, 2.1];
  let nu = 1;
  const skrift = d => () => {
    nu = Math.min(trin.length - 1, Math.max(0, nu + d));
    foelg.style.setProperty('--str', trin[nu]);
  };
  find('#mindre').addEventListener('click', skrift(-1));
  find('#stoerre').addEventListener('click', skrift(1));

  // ---- Tekst fra skærmen: træk en firkant, eller få den vist ---------------------------------------
  const billede = find('#billede'), firkant = find('#firkant'), fanget = find('#fanget');
  let fra = null, trukket = false, sidste = [];
  const tegnFirkant = (x, y, b, h) => {
    const r = billede.getBoundingClientRect();
    Object.assign(firkant.style, { left: x / r.width * 100 + '%', top: y / r.height * 100 + '%', width: b / r.width * 100 + '%', height: h / r.height * 100 + '%' });
    firkant.hidden = false;
  };
  const sted = e => {
    const r = billede.getBoundingClientRect(), klem = (v, max) => Math.min(max, Math.max(0, v));
    return [klem(e.clientX - r.left, r.width), klem(e.clientY - r.top, r.height)];
  };
  // Linjerne, hvis midte ligger inde i firkanten
  const inde = () => {
    const f = firkant.getBoundingClientRect();
    return alle('.b-skrift').filter(t => {
      const r = t.getBoundingClientRect(), y = r.top + r.height / 2;
      return y > f.top && y < f.bottom && Math.min(r.right, f.right) - Math.max(r.left, f.left) > r.width * .6;
    });
  };
  const visFanget = linjer => {
    fanget.replaceChildren(...linjer.flatMap((t, i) => {
      const s = document.createElement('span');
      s.textContent = t.textContent;
      s.dataset.say = t.dataset.say;
      return i ? [' ', s] : [s];
    }));
    sidste = linjer;
  };
  billede.addEventListener('pointerdown', e => {
    if (e.button || !e.isPrimary) return;
    stop();
    fra = sted(e); trukket = false;
    firkant.classList.remove('selv');
    firkant.hidden = true;
    visFanget([]);
    billede.setPointerCapture(e.pointerId);
  });
  billede.addEventListener('pointermove', e => {
    if (!fra) return;
    const [x, y] = sted(e), b = Math.abs(x - fra[0]), h = Math.abs(y - fra[1]);
    if (!trukket && b + h < 12) return;
    trukket = true;
    tegnFirkant(Math.min(x, fra[0]), Math.min(y, fra[1]), b, h);
  });
  billede.addEventListener('pointerup', () => {
    if (!fra) return;
    fra = null;
    const linjer = trukket ? inde() : [];
    if (trukket && !linjer.length) { firkant.hidden = true; return; }
    visFanget(linjer);
    window.Baymow?.tryk(find('#vis-mig'));               // et almindeligt klik viser det hele
  });
  billede.addEventListener('pointercancel', () => { fra = null; firkant.hidden = true; });

  // ---- Ret stavning --------------------------------------------------------------------------------
  const ord = alle('.fejl'), forkert = ord.map(o => o.textContent), ret = find('#ret');
  const faerdig = () => ord.every(o => o.classList.contains('rettet'));
  const ret1 = o => { o.firstElementChild.textContent = o.dataset.ret; o.classList.replace('fejl', 'rettet'); };
  const meld = () => {
    find('#ret-tekst').textContent = faerdig() ? FORFRA : RET;
    find('#stav-status').textContent = faerdig() ? RETTET : '';
  };
  ord.forEach(o => o.addEventListener('click', () => { if (!o.classList.contains('fejl')) return; stop(); ret1(o); meld(); }));
  ret.addEventListener('click', () => {
    stop();
    if (faerdig()) ord.forEach((o, i) => { o.firstElementChild.textContent = forkert[i]; o.classList.replace('rettet', 'fejl'); });
    else ord.filter(o => o.classList.contains('fejl')).forEach(ret1);
    meld();
  });

  // ---- Hjælp til mail: svaret kommer ord for ord ------------------------------------------------------
  const svar = find('#d-svar');
  let ur = 0;
  for (const v of alle('.valg')) v.addEventListener('click', () => {
    stop();
    clearInterval(ur);
    alle('.valg').forEach(k => k.setAttribute('aria-pressed', k === v));
    find('#svar').classList.add('har-svar');
    find('#hoer-svar').hidden = true;
    const dele = SVAR[v.dataset.svar].split(/(?<= )/);
    let i = 0;
    const skriv = n => {
      svar.textContent = dele.slice(0, i = Math.min(dele.length, i + n)).join('');
      if (i < dele.length) return;
      clearInterval(ur);
      find('#svar').ariaBusy = 'false';
      find('#hoer-svar').hidden = false;
    };
    svar.textContent = '';
    find('#svar').ariaBusy = 'true';                      // skærmlæseren venter, til hele svaret står der
    if (roligt.matches) skriv(dele.length); else ur = setInterval(skriv, 70, 1);
  });

  // ---- Det, js/baymow.js skal bruge ----------------------------------------------------------------
  window.BaymowProev = {
    // Er der ikke trukket noget, tegnes firkanten om det hele
    fang() {
      if (sidste.length) sidste = [];
      else {
        const r = billede.getBoundingClientRect(), t = alle('.b-skrift').map(x => x.getBoundingClientRect()), luft = r.width * .02;
        const v = Math.min(...t.map(x => x.left)) - r.left - luft, o = t[0].top - r.top - luft / 2;
        firkant.classList.add('selv');
        tegnFirkant(v, o, Math.max(...t.map(x => x.right)) - r.left + luft - v, t.at(-1).bottom - r.top + luft / 2 - o);
        visFanget(alle('.b-skrift'));
        sidste = [];
      }
      return [fanget];
    },
    // Teksten i feltet vises som almindelig tekst, mens den læses, så ordet kan blive gult
    skrevet() {
      const felt = find('#skriv'), p = find('#skrevet');
      p.textContent = felt.value;
      if (felt.value.trim()) return [p];
      felt.focus();
      return [];
    },
  };
})();
