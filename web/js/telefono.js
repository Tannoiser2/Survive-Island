// Il telefono di un esploratore: si entra con il QR code, si vedono le proprie tessere abilità (e, se la partita lo
// permette, i valori dei propri tesori) e si fanno le mosse toccando una piccola mappa. Il tabellone vero resta sulla TV.
import { creaRete, RADICE, unisci } from './rete.js';
import { sbloccaAudio, suona } from './suoni.js';

const q = new URLSearchParams(location.search);
const app = document.getElementById('app');
const logo = '<img class="logo" src="img/logo.png" alt="Survive the Island">';
const NOMI_COL = { rosso: 'Rosso', arancio: 'Arancio', giallo: 'Giallo', viola: 'Viola', blu: 'Azzurro' };
const TINTE = { rosso: '#e8423f', arancio: '#f28a5e', giallo: '#f7d93a', viola: '#7a55b0', blu: '#5fb8e8' };
const RETRI = {
  remi: 'Remi', delfino: 'Delfino', tuffo: 'Tuffo', dado: 'Dado delle creature', repellente: 'Repellente', piranha_verde: 'Piranha',
};
const CREATURE = { serpente: 'Serpente marino', kraken: 'Kraken', squalo: 'Squalo', pterodattilo: 'Pterodattilo', kaiju: 'Kaiju', balena: 'Balena' };

// ------------------------------------------------------------------ geometria (uguale a scripts/dati.gd)
const CELLE = [];
for (let r = -6; r <= 6; r++) {
  const lim = Math.abs(r) === 6 ? 6 : (r % 2 === 0 ? 10 : 9);
  for (let dc = -lim; dc <= lim; dc += 2) CELLE.push([dc, r]);
}
const N = CELLE.length;
const PX = 58.5 / 1400, PY = 101.3 / 1400;
const ANGOLI_UV = [[0.075, 0.09], [0.925, 0.09], [0.075, 0.91], [0.925, 0.91]];
function uv(c) {
  if (c >= N) return ANGOLI_UV[c - N];
  const [dc, r] = CELLE[c];
  return [0.5 + dc * PX, 0.5 + r * PY];
}

let rete = null;
let uid = '';
let codice = (q.get('s') || '').toUpperCase().slice(0, 4);
let nome = '';
try { nome = localStorage.getItem('sti_nome') || ''; } catch (e) { /* ok */ }
let pacco = null;           // {s, ops, titolo}
let errore = '';
let sel = '';               // pezzo scelto (prima metà della mossa)
let chip = -1;
let inviato = -1;           // numero della mossa a cui ho già risposto
let zoom = 1, ox = 0, oy = 0;
const img = {};
for (const n of ['tabellone', 'tessere/fronte_spiaggia', 'tessere/fronte_foresta', 'tessere/fronte_montagna', 'tessere/retro_vulcano', 'tessere/retro_piranha', 'uovo']) {
  img[n] = new Image(); img[n].src = 'img/' + n + (n === 'tabellone' ? '.jpg' : '.png');
}
for (const t of Object.keys(CREATURE)) { img[t] = new Image(); img[t].src = 'img/ritratti/gettone_' + t + '.png'; }
for (const c of Object.keys(TINTE)) { img['e_' + c] = new Image(); img['e_' + c].src = 'img/esploratore_' + c + '.png'; }

const esc = (s) => String(s ?? '').replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));

// ------------------------------------------------------------------ ingresso
function ingresso() {
  app.innerHTML = `${logo}<p class="sotto">Il tuo telefono da esploratore: il tabellone resta sulla TV</p>
    <div class="box">
      <label for="cod">Codice della stanza</label>
      <input id="cod" class="codice" maxlength="4" autocomplete="off" autocapitalize="characters" value="${esc(codice)}">
      <label for="nom" style="margin-top:10px">Il tuo nome</label>
      <input id="nom" maxlength="14" autocomplete="off" value="${esc(nome)}">
      <div class="errore">${esc(errore)}</div>
      <button id="entra">Entra nella spedizione</button>
    </div>`;
  document.getElementById('entra').onclick = entra;
}

async function entra() {
  sbloccaAudio();
  const ec = document.getElementById('cod');
  if (ec) {
    codice = ec.value.trim().toUpperCase();
    nome = document.getElementById('nom').value.trim().slice(0, 14);
  }
  if (codice.length !== 4) { errore = 'Il codice ha 4 lettere'; ingresso(); return; }
  if (!nome) { errore = 'Scrivi il tuo nome'; ingresso(); return; }
  try { localStorage.setItem('sti_nome', nome); } catch (e) { /* ok */ }
  app.innerHTML = `${logo}<p class="sotto">Mi collego...</p>`;
  try {
    if (!rete) { const r = creaRete(); uid = await r.init(); rete = r; }
    const h = await rete.get(`${RADICE}/${codice}/host`);
    if (!h) { errore = `La stanza ${codice} non esiste`; ingresso(); return; }
    await rete.set(`${RADICE}/${codice}/seats/${uid}`, { uid, name: nome });
    rete.on(`${RADICE}/${codice}/game`, (v) => {
      const j = unisci(v);
      if (!j) return;
      try { pacco = JSON.parse(j); } catch (e) { return; }
      disegna();
    });
    try { if ('wakeLock' in navigator) await navigator.wakeLock.request('screen'); } catch (e) { /* ok */ }
    if (!pacco) aspetta();
  } catch (e) {
    console.error(e);
    errore = 'Non riesco a collegarmi: ' + (e?.message || e);
    ingresso();
  }
}

function aspetta() {
  app.innerHTML = `${logo}<div class="box"><h2>Ciao ${esc(nome)}!</h2>
    <p>Sei nella stanza <b>${esc(codice)}</b>. Aspetta che sulla TV inizi la partita: ti verrà dato un posto da esploratore.</p></div>`;
}

// ------------------------------------------------------------------ stato
function mioPosto() {
  if (!pacco || !pacco.s) return -1;
  const g = pacco.s.giocatori;
  for (let i = 0; i < g.length; i++) if (g[i].uid === uid) return i;
  return -1;
}
function giocatoreDi(col) {
  const g = pacco.s.giocatori;
  for (let i = 0; i < g.length; i++) if (g[i].colori.includes(col)) return i;
  return -1;
}
const decidoIo = () => { const p = mioPosto(); return p >= 0 && pacco.s.dec && pacco.s.dec.chi === p && !pacco.s.fine; };

function mappa(o) {
  const s = pacco.s;
  switch (o.k) {
    case 'schiera': return ['chip' + o.id, o.a];
    case 'posa_zattera': case 'rimuovi': case 'posa_uovo': case 'spingi': case 'piranha': return ['', o.a];
    case 'muovi': case 'delfino': return ['a' + o.id, o.a];
    case 'zattera': case 'remi': return ['z' + o.z, o.a];
    case 'tuffo': case 'muovi_cre': return ['c' + o.cr, o.a];
    case 'kraken': return ['', s.avv[o.id].pos];
    case 'quale': return ['', s.cre[o.cr].pos];
    case 'quale_zattera': return ['', s.zat[o.z].pos];
    case 'repellente': return s.dec.k === 'abil' ? ['', s.cre[o.cr].pos] : ['', -1];
    default: return ['', -1];
  }
}
function posPezzo(k) {
  const s = pacco.s;
  const id = +k.slice(1);
  if (k[0] === 'a') return s.avv[id].pos;
  if (k[0] === 'z') return s.zat[id].pos;
  if (k[0] === 'c') return s.cre[id].pos;
  return -1;
}
function nomePezzo(k) {
  const s = pacco.s;
  const id = +k.slice(1);
  if (k[0] === 'a') {
    const a = s.avv[id];
    const st = { isola: 'sulla terra', acqua: 'in acqua', zattera: 'a bordo' }[a.st] || '';
    const v = a.v === 0 ? ' (cuore)' : (valoriVisibili() ? ' da ' + a.v : '');
    return `Esploratore ${NOMI_COL[a.col].toLowerCase()}${v} ${st}${a.nu ? ' (ha già nuotato)' : ''}`;
  }
  if (k[0] === 'z') return 'Zattera';
  if (k[0] === 'c') return CREATURE[s.cre[id].tipo];
  return k;
}
function gruppo(k) {
  if (k[0] !== 'a') return k;
  const a = pacco.s.avv[+k.slice(1)];
  return `a_${a.col}_${a.st}_${a.z}_${a.nu ? 1 : 0}_${valoriVisibili() || a.v === 0 ? a.v : ''}`;
}
function valoriVisibili() {
  const s = pacco.s;
  return !!(s.cfg && s.cfg.visibili) || s.fase === 'schieramento';
}

function invia(o) {
  if (!decidoIo() || inviato === pacco.s.n) return;
  inviato = pacco.s.n;
  sel = '';
  chip = -1;
  const pulito = {};
  for (const k of Object.keys(o)) if (k !== 'testo') pulito[k] = o[k];
  rete.push(`${RADICE}/${codice}/acts`, { s: uid, k: 'opz', v: { o: pulito, n: pacco.s.n } });
  suona('carta');
  disegna();
}

// ------------------------------------------------------------------ disegno
let ultimaMossa = -1;
let opsCorrenti = [];
function disegna() {
  if (!pacco || !pacco.s) { aspetta(); return; }
  const s = pacco.s;
  const p = mioPosto();
  if (p < 0) {
    app.innerHTML = `${logo}<div class="box"><h2>Partita in corso</h2><p>Non hai un posto in questa partita: guardala sulla TV.</p></div>`;
    return;
  }
  const g = s.giocatori[p];
  if (s.n !== ultimaMossa) { ultimaMossa = s.n; if (decidoIo()) { suona('tocca'); try { navigator.vibrate?.(80); } catch (e) { /* ok */ } } }
  const tocca = decidoIo() && inviato !== s.n;
  const ops = tocca ? (pacco.ops || []) : [];
  let h = `<div class="testa" style="border-color:${TINTE[g.colori[0]]}">
      ${g.colori.map((c) => `<img src="img/esploratore_${c}.png" class="io">`).join('')}
      <div><b>${esc(g.nome)}</b><br><small>in salvo ${conta(p, 'salvo')} · persi ${conta(p, 'morto')} · in gioco ${vivi(p)}</small></div>
      <div class="vulc">Vulcani ${s.vulcani}/3</div></div>`;
  h += `<div class="titolo ${tocca ? 'mio' : ''}">${esc(pacco.titolo || '')}</div>`;
  if (s.fine) {
    h += `<div class="box"><h2>${esc(s.motivo)}</h2>${s.giocatori.map((x, i) => `<p>${s.vincitori.includes(i) ? '<b>VINCE</b> ' : ''}${esc(x.nome)}: ${s.punti[i]} punti</p>`).join('')}</div>`;
  }
  h += '<canvas id="mappa"></canvas>';
  // gettoni dello schieramento
  if (tocca && s.dec.k === 'schiera') {
    const visti = new Set();
    h += '<div class="chips">';
    for (const o of ops) {
      if (visti.has(o.id)) continue;
      visti.add(o.id);
      if (chip < 0) chip = o.id;
      const a = s.avv[o.id];
      h += `<button class="chip ${o.id === chip ? 'on' : ''}" data-chip="${o.id}"><img src="img/esploratore_${a.col}.png">${a.v === 0 ? 'BFF' : a.v}</button>`;
    }
    h += '</div>';
  }
  // tessere abilità in mano (sono i comandi)
  if (g.abil.length) {
    h += '<div class="tessere">';
    g.abil.forEach((b, i) => {
      const o = ops.find((x) => x.k === 'abilita' && x.i === i);
      h += `<img class="tessera ${o ? 'usa' : ''}" data-abil="${i}" src="img/tessere/retro_${b}.png" alt="${esc(RETRI[b] || b)}">`;
    });
    h += '</div>';
  }
  // pulsanti per le scelte senza casella
  const pul = ops.filter((o) => mappa(o)[1] < 0 && o.k !== 'abilita');
  if (pul.length || sel) {
    h += '<div class="pulsanti">';
    for (const o of pul) h += `<button data-op="${ops.indexOf(o)}" class="${o.k === 'annulla' || o.k === 'rinuncia' ? 'legno' : ''}">${esc(o.testo || o.k)}</button>`;
    if (sel) h += '<button class="legno" id="lascia">Lascia</button>';
    h += '</div>';
  }
  if (tocca && s.dec.k === 'azione') h += `<p class="mosse">Movimenti rimasti: ${s.mosse} di 3</p>`;
  if (valoriVisibili() && s.fase !== 'schieramento') {
    const val = s.avv.filter((a) => g.colori.includes(a.col) && ['isola', 'acqua', 'zattera'].includes(a.st)).map((a) => (a.v === 0 ? 'cuore' : a.v));
    h += `<p class="valori">I tuoi tesori ancora in gioco: ${val.join(', ') || 'nessuno'}</p>`;
  }
  h += `<div class="diario">${(s.log || []).slice(-4).map(esc).join('<br>')}</div>`;
  app.innerHTML = h;
  for (const b of app.querySelectorAll('[data-chip]')) b.onclick = () => { chip = +b.dataset.chip; disegna(); };
  for (const b of app.querySelectorAll('[data-op]')) b.onclick = () => invia(ops[+b.dataset.op]);
  for (const b of app.querySelectorAll('[data-abil]')) {
    b.onclick = () => { const o = ops.find((x) => x.k === 'abilita' && x.i === +b.dataset.abil); if (o) invia(o); };
  }
  const l = document.getElementById('lascia');
  if (l) l.onclick = () => { sel = ''; disegna(); };
  opsCorrenti = ops;
  mappaCanvas(ops);
}
function conta(p, st) { return pacco.s.avv.filter((a) => pacco.s.giocatori[p].colori.includes(a.col) && a.st === st).length; }
function vivi(p) { return pacco.s.avv.filter((a) => pacco.s.giocatori[p].colori.includes(a.col) && ['isola', 'acqua', 'zattera'].includes(a.st)).length; }

function mappaCanvas(ops) {
  const cv = document.getElementById('mappa');
  const s = pacco.s;
  const W = Math.min(window.innerWidth - 16, 640);
  const dpr = window.devicePixelRatio || 1;
  cv.width = W * dpr; cv.height = W * dpr;
  cv.style.width = W + 'px'; cv.style.height = W + 'px';
  const x = cv.getContext('2d');
  x.scale(dpr, dpr);
  const L = W * zoom;
  const P = (u, v) => [W / 2 + ox + (u - 0.5) * L, W / 2 + oy + (v - 0.5) * L];
  if (img.tabellone.complete) x.drawImage(img.tabellone, W / 2 + ox - L / 2, W / 2 + oy - L / 2, L, L);
  const w = PX * 2 * L;
  const esagono = (c, riemp, bordo, spess = 2) => {
    const [cx, cy] = P(...uv(c));
    const R = w / 1.732 * 0.95;
    x.beginPath();
    for (let k = 0; k < 6; k++) { const a = (60 * k - 90) * Math.PI / 180; x.lineTo(cx + Math.cos(a) * R, cy + Math.sin(a) * R); }
    x.closePath();
    if (riemp) { x.fillStyle = riemp; x.fill(); }
    if (bordo) { x.strokeStyle = bordo; x.lineWidth = spess; x.stroke(); }
  };
  const isola = [];
  for (let c = 0; c < N; c++) if (s.tess[c] && s.tess[c].t) isola.push(c);
  const colT = { spiaggia: '#f1d9a0', foresta: '#4f9a3e', montagna: '#6d5a86' };
  for (const c of isola) esagono(c, colT[s.tess[c].t], '#3a2a10', 1);
  for (let c = 0; c < N; c++) {
    if (s.spec[c] === 'vulcano') esagono(c, '#c8401c', '#3a1005', 2);
    if (s.spec[c] === 'piranha') esagono(c, '#2bb39a', '#0b4a3e', 2);
  }
  // evidenze
  const m = ops.map(mappa);
  const ev = {};
  if (ops.length) {
    ops.forEach((o, i) => {
      if (m[i][1] < 0) return;
      if (s.dec.k === 'schiera') { if (m[i][0] === 'chip' + chip) ev[m[i][1]] = '#ffd54a'; return; }
      if (sel) { if (m[i][0] === sel) ev[m[i][1]] = '#6dff6d'; return; }
      if (!m[i][0]) ev[m[i][1]] = '#ffd54a';
      else { const c = posPezzo(m[i][0]); if (c >= 0) ev[c] = '#ffd54a'; }
    });
    if (sel) { const c = posPezzo(sel); if (c >= 0) ev[c] = '#d38cff'; }
  }
  for (const c of Object.keys(ev)) {
    if (+c >= N) { const [cx, cy] = P(...uv(+c)); x.beginPath(); x.arc(cx, cy, w * 0.7, 0, 7); x.strokeStyle = ev[c]; x.lineWidth = 4; x.stroke(); }
    else esagono(+c, ev[c] + '55', ev[c], 3);
  }
  // zattere
  for (const z of s.zat) {
    if (z.pos < 0) continue;
    const [cx, cy] = P(...uv(z.pos));
    x.fillStyle = '#8b5a2b'; x.strokeStyle = '#3e240e'; x.lineWidth = 2;
    x.fillRect(cx - w * 0.38, cy - w * 0.17, w * 0.76, w * 0.34); x.strokeRect(cx - w * 0.38, cy - w * 0.17, w * 0.76, w * 0.34);
  }
  // esploratori
  const gruppi = {};
  s.avv.forEach((a, i) => {
    if (!['isola', 'acqua', 'zattera', 'salvo'].includes(a.st)) return;
    const k = a.pos + '_' + a.st;
    (gruppi[k] = gruppi[k] || []).push(i);
  });
  const mio = mioPosto();
  for (const k of Object.keys(gruppi)) {
    const l = gruppi[k];
    l.forEach((i, j) => {
      const a = s.avv[i];
      const [u, v] = uv(a.pos);
      const ang = 2 * Math.PI * j / l.length;
      const r = l.length > 1 ? w * (a.st === 'salvo' ? 0.4 : 0.22) : 0;
      const [cx, cy] = P(u + Math.cos(ang) * r / L, v + Math.sin(ang) * r / L);
      const hh = w * (a.st === 'salvo' ? 0.3 : 0.42);
      const im = img['e_' + a.col];
      if (im.complete) x.drawImage(im, cx - hh * 0.42, cy - hh * 0.6, hh * 0.84, hh);
      const mioPezzo = s.giocatori[mio] && s.giocatori[mio].colori.includes(a.col);
      if (a.v !== 0 && mioPezzo && valoriVisibili() && a.st !== 'salvo') {
        x.font = `bold ${Math.round(hh * 0.45)}px sans-serif`; x.textAlign = 'center'; x.lineWidth = 3; x.strokeStyle = '#000'; x.fillStyle = '#fff';
        x.strokeText(a.v, cx, cy + hh * 0.3); x.fillText(a.v, cx, cy + hh * 0.3);
      }
      if (a.st === 'acqua') { x.beginPath(); x.arc(cx, cy + hh * 0.3, hh * 0.45, 0.2, Math.PI - 0.2); x.strokeStyle = '#fff'; x.lineWidth = 1.5; x.stroke(); }
    });
  }
  // creature e uova
  const cc = {};
  for (const c of s.cre) {
    if (c.pos < 0) continue;
    const n = cc[c.pos] = (cc[c.pos] || 0) + 1;
    const [cx, cy] = P(...uv(c.pos));
    const r = w * 0.3;
    if (img[c.tipo].complete) x.drawImage(img[c.tipo], cx - r + (n - 1) * r * 0.6, cy - r * 1.4, r * 2, r * 2);
  }
  for (const u of s.uova) {
    if (u.pos < 0) continue;
    const [cx, cy] = P(...uv(u.pos));
    if (img.uovo.complete) x.drawImage(img.uovo, cx - w * 0.35, cy, w * 0.3, w * 0.36);
  }
  // tocchi
  cv.onclick = (e) => {
    const r = cv.getBoundingClientRect();
    const px = e.clientX - r.left, py = e.clientY - r.top;
    const uu = (px - W / 2 - ox) / L + 0.5, vv = (py - W / 2 - oy) / L + 0.5;
    let best = -1, bd = PX * 1.15;
    for (let c = 0; c < N + 4; c++) {
      const [a, b] = uv(c);
      const d = Math.hypot(a - uu, b - vv);
      const lim = c < N ? bd : 0.09;
      if (d < lim && (best < 0 || d < Math.hypot(uv(best)[0] - uu, uv(best)[1] - vv))) best = c;
    }
    if (best >= 0) tocco(best, ops, m);
  };
  gesti(cv);
}

function tocco(c, ops, m) {
  if (!ops.length) return;
  const s = pacco.s;
  if (s.dec.k === 'schiera') {
    const i = ops.findIndex((o, j) => m[j][0] === 'chip' + chip && m[j][1] === c);
    if (i >= 0) invia(ops[i]);
    return;
  }
  if (sel) {
    const i = ops.findIndex((o, j) => m[j][0] === sel && m[j][1] === c);
    if (i >= 0) { invia(ops[i]); return; }
    sel = '';
  }
  const uno = [];
  ops.forEach((o, j) => { if (m[j][0] === '' && m[j][1] === c) uno.push(j); });
  const gr = {};
  ops.forEach((o, j) => {
    const k = m[j][0];
    if (!k || k.startsWith('chip') || posPezzo(k) !== c) return;
    const g = gruppo(k);
    if (!gr[g]) gr[g] = k;
  });
  const voci = [];
  for (const j of uno) voci.push([ops[j].k === 'kraken' ? 'Afferra: ' + nomePezzo('a' + ops[j].id) : (ops[j].testo || ops[j].k), () => invia(ops[j])]);
  for (const g of Object.keys(gr)) voci.push([nomePezzo(gr[g]), () => { sel = gr[g]; disegna(); }]);
  if (voci.length === 1) { voci[0][1](); return; }
  if (!voci.length) { disegna(); return; }
  const d = document.createElement('div');
  d.className = 'scegli';
  d.innerHTML = '<div class="box"><h3>Quale?</h3></div>';
  const box = d.firstChild;
  voci.forEach(([t, f]) => { const b = document.createElement('button'); b.textContent = t; b.onclick = () => { d.remove(); f(); }; box.appendChild(b); });
  const a = document.createElement('button'); a.textContent = 'Annulla'; a.className = 'legno'; a.onclick = () => d.remove(); box.appendChild(a);
  document.body.appendChild(d);
}

// pizzico per ingrandire, un dito per spostare (quando è ingrandita)
function gesti(cv) {
  let t0 = null;
  cv.ontouchstart = (e) => { if (e.touches.length === 2) { t0 = { d: dist(e.touches), z: zoom }; } else if (e.touches.length === 1) { t0 = { x: e.touches[0].clientX, y: e.touches[0].clientY, ox, oy }; } };
  cv.ontouchmove = (e) => {
    if (!t0) return;
    if (e.touches.length === 2 && t0.d) { zoom = Math.min(3, Math.max(1, t0.z * dist(e.touches) / t0.d)); e.preventDefault(); mappaCanvas(opsCorrenti); }
    else if (e.touches.length === 1 && t0.x !== undefined && zoom > 1) {
      ox = t0.ox + e.touches[0].clientX - t0.x; oy = t0.oy + e.touches[0].clientY - t0.y; e.preventDefault(); mappaCanvas(opsCorrenti);
    }
  };
  cv.ontouchend = () => { t0 = null; };
}
const dist = (t) => Math.hypot(t[0].clientX - t[1].clientX, t[0].clientY - t[1].clientY);

if (codice && nome) entra(); else ingresso();
