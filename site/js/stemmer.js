// Siden Flere stemmer: afspiller stemmernes korte prøver. Én ad gangen, og aldrig oven i "Hør hele siden" (js/baymow.js).
(() => {
  'use strict';
  const knapper = [...document.querySelectorAll('[data-proeve]')], stop = document.querySelector('#stop');
  let lyd = null, nu = null;

  function stille() {
    lyd?.pause();
    if (nu) { delete nu.dataset.laeser; nu.setAttribute('aria-label', nu.dataset.navn); }
    lyd = nu = null;
  }

  for (const k of knapper) {
    k.dataset.navn = k.getAttribute('aria-label');
    k.closest('.stemme').addEventListener('click', e => {
      e.stopPropagation();                                  // js/baymow.js tror ellers, at kortet er en af forsidens stemmer
      if (!k.contains(e.target) && !getSelection().isCollapsed) return;   // teksten på kortet kan stadig markeres
      const igen = nu === k;
      stille();
      if (igen) return;
      if (!stop.hidden) stop.click();
      const ny = lyd = new Audio(k.dataset.proeve);
      nu = k;
      k.dataset.laeser = 'true';
      k.setAttribute('aria-label', 'Stop');
      ny.addEventListener('ended', () => { if (lyd === ny) stille(); });
      ny.play().catch(() => { if (lyd === ny) stille(); });
    });
  }
  document.querySelector('#hoer-alt')?.addEventListener('click', stille);
  addEventListener('pagehide', stille);
})();
