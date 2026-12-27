/* Baymows plade i 3D: tekstlinjer bliver til lydbølgen, når tasterne trykkes ned.
   Egen kode i WebGL2, intet bibliotek. Mangler filen, eller fejler den, står stillbillederne der stadig.
   Pladen drejer efter musen, bølgen svinger, mens der læses, og ⌃ ⌥ S på tastaturet trykker på tasterne.
   Brug: const scene = BaymowScene.start(pladen);  scene.tryk();  scene.taler(true);  scene.tast(0, true); */
(() => {
  'use strict';

  // ---- Værdier, der kan skrues på ----
  const FRA = [.137, .216, .416], TIL = [.075, .125, .251];             // logoets mørkeblå, lidt lysere øverst til venstre
  const LINJER = [[-2.75, 2.6, 1.9], [-1.75, 1, 1.5, 2.4], [-.75, 1.6, 2]]; // tekstlinjer: z, så ordenes længder
  const VENSTRE = -2.95, MELLEMRUM = .5, TYK = .23;                    // venstre kant, luft mellem ord, stregens radius
  const BOELGE = [.18, .42, .72, 1, .6, .36, .16].map(h => h * 1.15);  // lydbølgens halve højder
  const MIDTE = -1.75, AFSTAND = .72;                                  // bølgens plads på pladen
  const TRYK = .36;                                                    // så langt går en tast ned
  const KAMERA = { afstand: 34, felt: .3, haeldning: .98, drejning: -.13, mod: [0, .1, .7] };
  const DREJ = [.3, .16], START = [-1.5, .9];                          // så meget følger pladen musen; stillingen, den svinger ind fra
  const SVING = .42;                                                   // så meget svinger bølgen, mens der læses
  const SLUT = 880, NED = 3.5;                                         // forløbets ms; vejen tilbage går 3,5 gange så hurtigt

  // Tegnene på tasterne er vores egne streger [x, z, x, z], så ingen skrifttype er i brug
  const TEGN = [
    [[-.29, .13, 0, -.15], [0, -.15, .29, .13]],
    [[-.34, -.215, -.16, -.215], [-.16, -.215, .13, .215], [.13, .215, .34, .215], [.1, -.215, .34, -.215]],
    kurve([.19, -.16, .175, -.245, .09, -.29, 0, -.29, -.115, -.29, -.195, -.235, -.195, -.15, -.195, -.055, -.1, -.025, 0, 0,
      .11, .027, .205, .06, .205, .155, .205, .24, .115, .29, 0, .29, -.105, .29, -.185, .24, -.2, .155]),
  ];

  // Kun ASCII inde i de to shadere; nogle browsere afviser andet
  const VS = `#version 300 es
layout(location=0) in vec3 p; layout(location=1) in vec3 n;
uniform mat4 vp; uniform vec3 sted; uniform float straek; uniform int akse;
out vec3 W, L; centroid out vec3 N;
void main() {
  vec3 q = p, m = n;
  q.y += sign(q.y) * straek;
  if (akse == 1) { q = q.yxz; m = m.yxz; }
  if (akse == 2) { q = q.xzy; m = m.xzy; }
  L = p; N = m; W = q + sted; gl_Position = vp * vec4(W, 1.);
}`;

  const FS = `#version 300 es
precision highp float;
in vec3 W, L; centroid in vec3 N; out vec4 ud;
uniform int slags, antal; uniform vec3 oeje, taster, fra, til; uniform vec2 flade; uniform float punkt;
uniform vec4 streg[7], tegn[30];
const vec3 LYS = normalize(vec3(-.52, .9, -.2));

// Afstand til kanten af en afrundet firkant (negativ indenfor) og til et linjestykke
float rund(vec2 p, float halv, float r) { vec2 q = abs(p) - halv + r; return length(max(q, 0.)) + min(max(q.x, q.y), 0.) - r; }
float linje(vec2 p, vec2 a, vec2 b) { vec2 d = b - a; return length(p - a - d * clamp(dot(p - a, d) / max(dot(d, d), 1e-6), 0., 1.)); }
float blur(float d, float s) { return smoothstep(s, -s, d); }
vec3 bund(vec2 p) { return pow(mix(fra, til, clamp((p.x + p.y) / 14. + .5, 0., 1.)), vec3(2.2)); }
// Et roligt fotostudie: lys himmel, en stor lampe bagfra til venstre og en svag fra siden
vec3 rum(vec3 r) {
  return mix(vec3(.1, .12, .17), vec3(.5, .52, .56), smoothstep(-.3, .9, r.y))
    + 1.6 * smoothstep(.6, .98, dot(r, normalize(vec3(-.5, .75, -.5)))) + .4 * smoothstep(.7, 1., dot(r, normalize(vec3(.85, .4, .35))));
}

void main() {
  if (slags == 0) { // skyggen under pladen, tonet ud inden kanten
    vec2 k = gl_FragCoord.xy / flade * 2. - 1.;
    float s = .32 * blur(rund(W.xz - vec2(.3, .6), 4., 2.4), 1.9) + .34 * blur(rund(W.xz - vec2(.14, .18), 4.05, 2.3), .5);
    s *= smoothstep(1., .5, length(k * k));
    ud = vec4(vec3(.02, .03, .06) * s, s); return;
  }
  // skygge: lampen er spærret. krog: der kommer kun lidt lys ind. genskin: farve kastet op fra pladen
  vec3 n = normalize(N), v = normalize(oeje - W), genskin = vec3(0), farve = vec3(.94, .93, .915);
  float skygge = 1., krog = 1., glans = .5;
  if (slags == 1) { // tast
    float y = clamp(W.y / .95, 0., 1.), side = 1. - smoothstep(.3, .9, n.y);
    krog = 1. - .5 * side * smoothstep(.85, -.1, y); genskin = bund(W.xz) * pow(1. - y, 1.5) * .22 * side;
    n = normalize(mix(n, normalize(vec3(L.x * -.34, 1., L.z * -.34)), blur(rund(L.xz, .72, .16) + .14, .16) * step(.9, L.y)));
    if (L.y > .3) {
      float d = 9., w = punkt * length(oeje - W);
      for (int i = 0; i < antal; i++) d = min(d, linje(L.xz, tegn[i].xy, tegn[i].zw));
      d = smoothstep(-w, w, d - .058); farve = mix(vec3(.013, .011, .009), farve, d); glans *= d * .9 + .1;
    }
  } else if (slags == 2) { // plade
    farve = bund(W.xz); glans = mix(.8, .12, smoothstep(.8, 1., n.y)); genskin = farve * .14 * (1. - n.y);
    if (n.y > .5) {
      for (int i = 0; i < 3; i++) {
        float h = taster[i]; vec2 p = W.xz - vec2((float(i) - 1.) * 2.3, 1.8);
        skygge *= (1. - .5 * blur(rund(p - vec2(.2, .09) * h, 1., .4), .1 + .16 * h)) * (1. - .45 * blur(rund(p - vec2(.42, .19) * h, 1., .5), .2 + .4 * h));
        krog *= 1. - .5 * blur(rund(p, 1., .36), .2);
      }
      for (int i = 0; i < 7; i++) {
        vec2 a = streg[i].xy - streg[i].zw, b = streg[i].xy + streg[i].zw;
        skygge *= 1. - .6 * smoothstep(.45, .12, linje(W.xz - vec2(.15, .07), a, b)); krog *= 1. - .3 * smoothstep(.4, .18, linje(W.xz, a, b));
      }
    }
  } else { // hvid streg
    float y = clamp(W.y / .36, 0., 1.);
    farve = vec3(.97, .965, .955); glans = .7; krog = mix(.68, 1.06, y); genskin = bund(W.xz) * (1. - y) * .3 * farve;
  }
  float kant = .04 + .96 * pow(1. - max(dot(n, v), 0.), 5.);
  vec3 lys = krog * mix(vec3(.40, .42, .48), vec3(.42, .43, .45), n.y * .5 + .5) + skygge * max(dot(n, LYS), 0.) * vec3(.62, .60, .57);
  vec3 c = farve * lys + genskin + kant * glans * krog * mix(.3, 1., skygge) * rum(reflect(-v, n));
  // En anelse korn, ellers kan man se trin i de bløde overgange
  ud = vec4(pow(c, vec3(1. / 2.2)) + (fract(sin(dot(gl_FragCoord.xy, vec2(12.9898, 78.233))) * 43758.5) - .5) / 255., 1.);
}`.replace(/\/\/.*/g, '');

  // ---- Former ----
  // En afrundet firkant løftes langs en profil af [indryk, højde, vinkel, skala]. Vinklen styrer lyset, så fladerne er helt jævne.
  // fyld < 1 gør hjørnerne en anelse fyldigere end en cirkel
  function form(halv, R, profil, k, fyld = 1) {
    const V = [], I = [], M = (k + 1) * 4, op = (v, e) => Math.abs(v) < 1e-9 ? 0 : Math.sign(v) * Math.abs(v) ** e;
    for (const [ind, y, v, s = 1] of profil) for (let c = 0; c < 4; c++) for (let j = 0; j <= k; j++) {
      const a = (c + j / k) * Math.PI / 2, x = Math.cos(a), z = Math.sin(a), r = Math.max(R - ind, 0);
      const nx = op(x, 2 - fyld), nz = op(z, 2 - fyld), l = Math.cos(v) / Math.hypot(nx, nz);
      V.push(((c % 3 ? -1 : 1) * (halv - R) + op(x, fyld) * r) * s, y, ((c < 2 ? 1 : -1) * (halv - R) + op(z, fyld) * r) * s, nx * l, Math.sin(v), nz * l);
    }
    for (let r = 0; r < profil.length - 1; r++) for (let j = 0; j < M; j++) {
      const a = r * M + j, b = r * M + (j + 1) % M; I.push(a, a + M, b, b, a + M, b + M);
    }
    return [new Float32Array(V), new Uint16Array(I)];
  }
  const TOP = Math.PI / 2, spejl = p => p.map(([ind, y, v]) => [ind, -y, -v]).reverse();
  // Rund kant med radius b, der ender i højden y
  const bue = (ind, y, b, fra = 0) => Array.from({ length: 11 }, (_, i) => {
    const v = fra + (TOP - fra) * i / 10; return [ind + b * (Math.cos(fra) - Math.cos(v)), y - b + b * Math.sin(v), v]; });

  function kurve(p) { // S'et: bløde kurver (Bézier) delt i korte stykker
    const ud = []; let x = p[0], z = p[1];
    for (let i = 0; i + 7 < p.length; i += 6) for (let j = 1; j <= 5; j++) {
      const t = j / 5, u = 1 - t, b = k => u * u * u * p[i + k] + 3 * u * u * t * p[i + 2 + k] + 3 * u * t * t * p[i + 4 + k] + t * t * t * p[i + 6 + k];
      ud.push([x, z, x = b(0), z = b(1)]);
    }
    return ud;
  }

  // ---- Regning ----
  const kryds = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
  const prik = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2], enhed = a => a.map(x => x / Math.hypot(...a));
  const klem = t => Math.min(1, Math.max(0, t)), blid = t => (t = klem(t), t * t * (3 - 2 * t)), mix = (a, b, t) => a + (b - a) * t;
  function kamera(oeje, mod, felt, format) {
    const z = enhed(oeje.map((e, i) => e - mod[i])), x = enhed(kryds([0, 1, 0], z)), y = kryds(z, x), f = 1 / Math.tan(felt / 2);
    const naer = 10, fjern = 120, a = (fjern + naer) / (naer - fjern), b = 2 * fjern * naer / (naer - fjern), d = [x, y, z].map(r => -prik(r, oeje)), m = [];
    for (let i = 0; i < 3; i++) m.push(x[i] * f / format, y[i] * f, z[i] * a, -z[i]);
    return [...m, d[0] * f / format, d[1] * f, d[2] * a + b, -d[2]];
  }

  // ---- Forløbet: hver streg ligger som et ord, bliver til en prik, flytter sig og rejser sig ----
  const ORD = LINJER.flatMap(([z, ...l]) => { let x = VENSTRE; return l.map(b => { x += b + MELLEMRUM; return { x: x - MELLEMRUM - b / 2, z, halv: b / 2 - TYK }; }); });
  const PLADS = ORD.map(o => ORD.filter(a => a.x < o.x).length); // ordet længst til venstre bliver bølgens første streg
  const streg = (o, p, t) => { // t: ms siden trykket. Bølgen vokser i læseretningen, og ingen streger rører hinanden
    const fra = t - 20 * p, ind = blid((fra - 180) / 160), flyt = blid((fra - 300) / 240), op = blid((fra - 500) / 260);
    return { x: mix(o.x, (p - 3) * AFSTAND, flyt), z: mix(o.z, MIDTE, flyt), halv: op ? BOELGE[p] * op : o.halv * (1 - ind), akse: op ? 2 : 1 };
  };

  function start(plade) {
    const laerred = plade.querySelector('canvas');
    const gl = laerred.getContext('webgl2', { antialias: true, powerPreference: 'low-power', failIfMajorPerformanceCaveat: true });
    if (!gl) return null;
    const rolig = matchMedia('(prefers-reduced-motion: reduce)');
    let prog, samtidig, sted, dele, klar = false, raf = 0, sidst = 0, synlig = true, del = 1, gammelt = true;
    // t: hvor langt stregerne er (0 = tekst, SLUT = bølge). vej: 1 = mod bølgen, -1 = mod teksten. ur: ms siden tryk på tasterne
    let t = plade.dataset.billede === 'lyd' ? SLUT : 0, vej = 0, igen = false, ur = Infinity, ned = [0, 0, 0];
    // vip: pladens drejning nu og hvor den skal hen (-1 til 1). lyd: hvor kraftigt bølgen svinger. tid: til bølgen
    let vip = rolig.matches ? [0, 0] : [...START], mod = [0, 0], taler = false, lyd = 0, tid = 0, holdt = [false, false, false];

    function byg() {
      gl.getError(); samtidig = gl.getExtension('KHR_parallel_shader_compile');
      prog = gl.createProgram(); sted = {};
      for (const [type, kilde] of [[gl.VERTEX_SHADER, VS], [gl.FRAGMENT_SHADER, FS]]) {
        const s = gl.createShader(type); gl.shaderSource(s, kilde); gl.compileShader(s); gl.attachShader(prog, s);
      }
      gl.linkProgram(prog);
      const net = ([V, I]) => {
        const vao = gl.createVertexArray(); gl.bindVertexArray(vao);
        gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ARRAY_BUFFER, V, gl.STATIC_DRAW);
        gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, I, gl.STATIC_DRAW);
        for (const i of [0, 1]) { gl.enableVertexAttribArray(i); gl.vertexAttribPointer(i, 3, gl.FLOAT, false, 24, i * 12); }
        return [vao, I.length];
      };
      const rundt = bue(0, TYK + 1e-4, TYK);
      dele = [
        net(form(14, 0, [[0, 0, TOP], [0, 0, TOP, 0]], 1)),
        net(form(1, .42, [[0, -.1, .12], ...bue(.102, .92, .2, .12), [.3, .92, TOP, 0]], 14, .94)),
        net(form(4.2, 2.35, [...spejl(bue(0, .8, .3)), ...bue(0, 0, .28), [.28, 0, TOP, 0]], 28, .92)),
        net(form(TYK, TYK, [...spejl(rundt), ...rundt], 9)),
      ];
      vent();
    }
    function vent() { // grafikkortet gør sig klar, uden at siden fryser
      raf = 0;
      if (gl.isContextLost()) return;
      if (samtidig && !gl.getProgramParameter(prog, samtidig.COMPLETION_STATUS_KHR)) { raf = requestAnimationFrame(vent); return; }
      if (!gl.getProgramParameter(prog, gl.LINK_STATUS)) return; // stillbilledet bliver stående
      gl.useProgram(prog); gl.enable(gl.DEPTH_TEST); gl.enable(gl.BLEND); gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
      klar = true; tegn(); bed();
    }

    function tegn() {
      const taet = Math.min(devicePixelRatio || 1, innerWidth < 700 ? 1.5 : 2), b = Math.round(plade.clientWidth * taet), h = Math.round(plade.clientHeight * taet);
      if (!b || !h) return;
      if (laerred.width !== b || laerred.height !== h) { laerred.width = b; laerred.height = h; }
      const { afstand, felt, mod } = KAMERA, p = KAMERA.haeldning - vip[1] * DREJ[1], d = KAMERA.drejning - vip[0] * DREJ[0], r = afstand / Math.min(1, b / h);
      const oeje = [mod[0] + Math.sin(d) * Math.cos(p) * r, mod[1] + Math.sin(p) * r, mod[2] + Math.cos(d) * Math.cos(p) * r];
      const til = (navn, type, ...v) => gl['uniform' + type](sted[navn] ??= gl.getUniformLocation(prog, navn), ...v);
      const saet = (slags, x, y, z, straek = 0, akse = 0) => {
        til('slags', '1i', slags); til('sted', '3f', x, y, z); til('straek', '1f', straek); til('akse', '1i', akse);
        gl.bindVertexArray(dele[slags][0]); gl.drawElements(gl.TRIANGLES, dele[slags][1], gl.UNSIGNED_SHORT, 0);
      };
      const dybde = ned.map(x => blid(x) * TRYK), streger = ORD.map((o, i) => {
        const s = streg(o, PLADS[i], t), n = PLADS[i];
        if (s.akse === 2) s.halv *= 1 + lyd * SVING * (Math.sin(tid / 90 + n * 1.9) * .6 + Math.sin(tid / 57 - n * 2.7) * .4);
        return s;
      });
      gl.viewport(0, 0, b, h); gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
      til('vp', 'Matrix4fv', false, kamera(oeje, mod, felt, b / h)); til('oeje', '3fv', oeje);
      til('flade', '2f', b, h); til('punkt', '1f', 1.4 * Math.tan(felt / 2) / h);
      til('fra', '3fv', FRA); til('til', '3fv', TIL); til('taster', '3fv', dybde.map(x => .92 - x));
      til('streg', '4fv', streger.flatMap(o => o.akse < 2 ? [o.x, o.z, o.halv, 0] : [o.x, o.z, 0, o.halv]));
      gl.depthMask(false); saet(0, 0, -.8, 0); gl.depthMask(true);
      saet(2, 0, 0, 0);
      dybde.forEach((x, i) => { til('antal', '1i', TEGN[i].length); til('tegn', '4fv', TEGN[i].flat()); saet(1, (i - 1) * 2.3, -x, 1.8); });
      streger.forEach(o => saet(3, o.x, .13, o.z, o.halv, o.akse));
      gammelt = false;
      // Først når et billede er tegnet uden fejl, tager 3D over for stillbilledet
      if (!plade.classList.contains('har-3d')) { if (gl.getError()) klar = false; else plade.classList.add('har-3d'); }
    }

    function skridt(dt) {
      ur += dt;
      if (vej > 0 && (t += dt) >= SLUT) { t = SLUT; vej = 0; }
      if (vej < 0 && (t -= dt * NED) <= 180) { t = 0; vej = igen ? 1 : 0; igen = false; }
      ned = ned.map((x, i) => { // ned på 100 ms, op på 120 ms
        const nede = holdt[i] || ur >= 70 * i && (vej < 0 || vej > 0 && t < 330 + 30 * i);
        return klem(x + (nede ? dt / 100 : -dt / 120));
      });
      vip = vip.map((x, i) => Math.abs(mod[i] - x) < .002 ? mod[i] : x + (mod[i] - x) * (1 - Math.exp(-dt / 160)));
      lyd = klem(lyd + (taler ? dt : -dt) / 220); tid += dt;
    }
    const igang = () => vej || ned.some((x, i) => x !== +holdt[i]) || vip.some((x, i) => x !== mod[i]) || taler || lyd;
    function billede(nu) {
      raf = 0;
      if (igang()) { skridt(sidst ? Math.min(33, Math.max(0, nu - sidst)) : 16); gammelt = true; }
      sidst = nu;
      if (gammelt) tegn();
      if (igang()) bed(); else sidst = 0;
    }
    // Der tegnes kun, når noget har ændret sig. Bevægelsen venter, til det meste af pladen kan ses
    function bed() { if (!raf && klar && synlig && !document.hidden && (gammelt || del > .59 && igang())) raf = requestAnimationFrame(billede); }
    // Spring direkte til der, hvor bevægelsen var på vej hen
    function hop() {
      if (vej > 0 || igen) t = SLUT; else if (vej < 0) t = 0;
      vej = 0; igen = false; ur = Infinity; ned = [0, 0, 0]; sidst = 0; vip = [...mod = [0, 0]]; lyd = 0; holdt = [false, false, false]; gammelt = true; bed();
    }
    // Reduceret bevægelse eller skjult fane: ingen mellembilleder
    function videre() {
      if (klar && (!synlig || document.hidden)) stop();
      if (igang() && (document.hidden || !klar || rolig.matches)) { const t = taler; taler = false; if (igang()) hop(); taler = t && !rolig.matches; } else bed();
    }
    function stop() { cancelAnimationFrame(raf); raf = 0; }

    laerred.addEventListener('webglcontextlost', e => { e.preventDefault(); stop(); klar = false; plade.classList.remove('har-3d'); videre(); });
    laerred.addEventListener('webglcontextrestored', () => { gammelt = true; byg(); });
    rolig.addEventListener('change', videre);
    document.addEventListener('visibilitychange', videre);
    new IntersectionObserver(l => { ({ isIntersecting: synlig, intersectionRatio: del } = l[l.length - 1]); videre(); }, { threshold: [0, .6] }).observe(plade);
    new ResizeObserver(() => { gammelt = true; bed(); }).observe(plade);
    (function taethed() { // zoom eller en anden skærm
      matchMedia(`(resolution: ${devicePixelRatio}dppx)`).addEventListener('change', () => { gammelt = true; bed(); taethed(); }, { once: true });
    })();
    // Pladen drejer lidt mod musen. Kun med mus, og kun når den besøgende gerne vil have bevægelse
    if (matchMedia('(hover: hover) and (pointer: fine)').matches) {
      const omraade = plade.closest('section') || plade;
      omraade.addEventListener('pointermove', e => {
        if (rolig.matches) return;
        const r = plade.getBoundingClientRect(), k = v => Math.max(-1, Math.min(1, v));
        mod = [k((e.clientX - r.left - r.width / 2) / innerWidth * 1.8), k((e.clientY - r.top - r.height / 2) / innerHeight * 1.8)]; bed();
      }, { passive: true });
      omraade.addEventListener('pointerleave', () => { mod = [0, 0]; bed(); });
    }
    byg();

    return {
      // Bølgen svinger, mens der læses
      taler(ja) { taler = ja && !rolig.matches; bed(); },
      // En tast holdes nede på tastaturet: 0 er control, 1 er option, 2 er S
      tast(i, ja) { if (i >= 0 && holdt[i] !== ja && !rolig.matches) { holdt[i] = ja; bed(); } },
      // Tasterne ned, og teksten bliver til lyd. Står bølgen der allerede, lægger stregerne sig først
      tryk() { ur = 0; igen = t > 180; vej = igen ? -1 : 1; videre(); },
      tilLyd() { if (vej < 0) igen = true; else if (t < SLUT) vej = 1; videre(); },
    };
  }
  window.BaymowScene = { start };
})();
