// Généré par tool/sync_assistant_js.py depuis PadelUp Neo (ios/App/ProviderWeb.swift) : ne pas modifier à la main.
// Les gestes de l'assistant de réservation sur les pages Playtomic et Anybuddy : il s'arrête toujours au paiement.
// ignore_for_file: prefer_single_quotes, lines_longer_than_80_chars

const String commonJS = r'''
function visible(el) {
  if (!el || !el.getBoundingClientRect) return false;
  var r = el.getBoundingClientRect();
  if (r.width < 2 || r.height < 2) return false;
  var st = window.getComputedStyle(el);
  return st.visibility !== 'hidden' && st.display !== 'none' && parseFloat(st.opacity || '1') > 0.05;
}
function label(el) {
  if (!el || !el.tagName) return '';
  if (el.tagName === 'INPUT') {
    var ty = (el.type || '').toLowerCase();
    return ((ty === 'submit' || ty === 'button') ? el.value : el.getAttribute('aria-label')) || '';
  }
  return (el.getAttribute('aria-label') || el.innerText || '').replace(/\s+/g, ' ').trim();
}
function buttonish(el) {
  if (!el || !el.tagName) return false;
  var role = el.getAttribute('role') || '';
  return el.tagName === 'BUTTON' || el.tagName === 'A' || el.tagName === 'INPUT' || role === 'button' || role === 'link';
}
// Le bouton qui paie ou confirme définitivement : jamais touché.
function isFinalPay(t, el) {
  if (!buttonish(el) || !t || t.length > 70) return false;
  if (/^payer (ma|ta|sa) part|^payer la totalit/i.test(t)) return false;   // choix du mode de paiement, pas le paiement
  return /^(payer|pay|pagar)\b|^(valider|réserver|confirmer) et payer|^confirmer (la |ma )?réservation|^confirm (booking|reservation)|^place order|^finaliser/i.test(t)
    || (/\b(payer|pay now|pagar)\b/i.test(t) && /\d/.test(t));
}
function findPay(scope) {
  var els = (scope || document).querySelectorAll('button, a, input[type="submit"], [role="button"]');
  for (var i = 0; i < els.length; i++) { var e = els[i]; if (visible(e) && isFinalPay(label(e), e)) return e; }
  return null;
}
function topLayer() {
  var ds = document.querySelectorAll('[role="dialog"], [role="alertdialog"], [aria-modal="true"], dialog[open]');
  var best = null;
  for (var i = 0; i < ds.length; i++) if (visible(ds[i]) && label(ds[i]).length > 2) best = ds[i];
  return best;
}
function onPayPath() { return /(^|\/)(payments?|paiement|checkout|cart|panier|commande|order|summary|recap|booking-summary)(\/|$)/.test(location.pathname.toLowerCase()); }
function pageState() {
  var text = document.body ? document.body.innerText.replace(/\s+/g, ' ') : '';
  var path = location.pathname.toLowerCase();
  var price = /\d+([.,]\d{1,2})?\s*(€|eur\b|chf|mad|dh\b|dzd|tnd)|€\s*\d+/i.test(text);
  var pw = document.querySelector('input[type="password"]');
  if ((pw && visible(pw)) || /(^|\/)(login|signin|sign-in|signup|register|auth|connexion|inscription)(\/|$)/.test(path)) return { state: 'login' };
  var iframe = document.querySelector('iframe[src*="stripe"], iframe[name^="__privateStripe"], iframe[src*="adyen"], iframe[src*="checkout"], iframe[src*="payment"], iframe[src*="mangopay"]');
  var btn = findPay(document);
  if (btn || (onPayPath() && (price || iframe)) || (iframe && price)) return { state: 'payment', label: btn ? label(btn).slice(0, 40) : '' };
  if (!price && /(n'est plus disponible|plus disponible|indisponible|not available|no longer available|introuvable|page not found|une erreur|something went wrong|expiré|expired)/i.test(text)) return { state: 'error' };
  if (text.length < 60 || onPayPath()) return { state: 'loading' };
  return { state: 'page' };
}
''';

const String stepJS = r'''
var P = window.__padelup || (window.__padelup = { tried: {}, picked: '', pickedAt: 0, dur: false, row: false, rowAt: 0 });
var now = Date.now();
function seen(k) { return P.tried[k] || 0; }
function bump(k) { P.tried[k] = seen(k) + 1; return P.tried[k]; }
function mark(el) { try { el.scrollIntoView({ block: 'center' }); el.style.outline = '3px solid #D6F04A'; el.style.outlineOffset = '2px'; } catch (e) {} }
function modal(el) { return el.getAttribute('role') === 'dialog' || el.getAttribute('aria-modal') === 'true' || el.tagName === 'DIALOG'; }
function clickable(el) {
  var hops = 0;
  while (el && el !== document.body && hops < 8) {
    var role = el.getAttribute('role') || '';
    if (el.tagName === 'BUTTON' || el.tagName === 'A' || /^(button|option|radio|tab|link|menuitem|gridcell|checkbox)$/.test(role)
        || el.onclick || el.getAttribute('tabindex') === '0') return el;
    if (window.getComputedStyle(el).cursor === 'pointer') {
      // Le curseur « main » se transmet aux enfants : on remonte jusqu'à l'élément qui le porte vraiment.
      var top = el, up = el.parentElement, k = 0;
      while (up && up !== document.body && k < 6 && !modal(up) && window.getComputedStyle(up).cursor === 'pointer') {
        top = up;
        if (up.tagName === 'BUTTON' || up.tagName === 'A' || /^(button|option|radio|tab|link)$/.test(up.getAttribute('role') || '')) break;
        up = up.parentElement; k++;
      }
      return top;
    }
    el = el.parentElement; hops++;
  }
  return null;
}
// Un vrai toucher : certains sites réagissent à l'appui (pointerdown), d'autres au clic. Au 2e essai, les deux.
function press(el, hard) {
  mark(el);
  if (hard) {
    var r = el.getBoundingClientRect();
    var o = { bubbles: true, cancelable: true, view: window, clientX: r.left + r.width / 2, clientY: r.top + r.height / 2, pointerId: 1, isPrimary: true, pointerType: 'touch' };
    try { el.dispatchEvent(new PointerEvent('pointerdown', o)); } catch (e) {}
    try { el.dispatchEvent(new MouseEvent('mousedown', o)); } catch (e) {}
    try { el.dispatchEvent(new PointerEvent('pointerup', o)); } catch (e) {}
    try { el.dispatchEvent(new MouseEvent('mouseup', o)); } catch (e) {}
  }
  el.click();
}
function selectedish(el) {
  for (var i = 0, x = el; i < 3 && x && x.getAttribute; i++, x = x.parentElement) {
    if (x.getAttribute('aria-selected') === 'true' || x.getAttribute('aria-pressed') === 'true' || x.getAttribute('aria-checked') === 'true'
        || x.getAttribute('data-state') === 'checked' || x.getAttribute('data-selected') === 'true') return true;
  }
  return false;
}
function off(el) { return el.disabled || el.getAttribute('aria-disabled') === 'true'; }
function minutes(h, m) { return parseInt(h, 10) * 60 + parseInt(m, 10); }
// La première heure du jour dans un texte (« 19:30 », « 19h30 »), pas une durée (« 1h30 »).
function firstTime(t) {
  var m = t.match(/(\d{1,2}):(\d{2})|(?:^|\D)([5-9]|1\d|2[0-3])\s*h\s*(\d{2})/);
  if (!m) return null;
  return m[1] ? minutes(m[1], m[2]) : minutes(m[3], m[4]);
}
function out(state, did, note) { return { state: state, did: did || '', note: note || '' }; }

var tp = time.split(':'), H = parseInt(tp[0], 10), M = tp[1], target = minutes(tp[0], tp[1]);
var reStart = new RegExp('^\\D{0,3}0?' + H + '\\s*[:hH]\\s*' + M + '(?!\\d)');
var reAny = new RegExp('(^|\\D)0?' + H + '\\s*[:hH]\\s*' + M + '(?!\\d)');
var reDur = null;
if (duration) {
  var dh = Math.floor(duration / 60), dm = duration % 60;
  reDur = new RegExp('(^|\\D)(' + duration + '\\s*min|' + (dm === 0 ? (dh + '\\s*h(?!\\s*\\d)|' + dh + '\\s*heures?') : (dh + '\\s*h\\s*' + dm + '|' + dh + ':' + dm + '\\s*h')) + ')', 'i');
}
var NOT_SLOT = /(\d+\s*options?\b|partir de|jusqu|ouvert|horaires|opening|fermé)/i;
var SEL = 'button, a, input[type="submit"], input[type="button"], [role="button"], [role="option"], [role="radio"], [role="tab"], [role="link"], [role="gridcell"], [role="menuitem"], label, li, [tabindex]';

// 0) Bandeau cookies.
var sels = ['#didomi-notice-agree-button', '#axeptio_btn_acceptAll', '#onetrust-accept-btn-handler', '[data-testid="uc-accept-all-button"]', '#tarteaucitronPersonalize2'];
for (var k = 0; k < sels.length; k++) {
  var cb = document.querySelector(sels[k]);
  if (cb && visible(cb) && bump('consent' + k) < 3) { cb.click(); return out('act', 'consent', 'cookies acceptés'); }
}
var cbs = document.querySelectorAll('button, [role="button"]');
for (var q = 0; q < cbs.length; q++) {
  var ct = label(cbs[q]);
  if (/^(tout accepter|accepter tout|accepter et fermer|accept all|j'accepte|ok, j'accepte|autoriser tous les cookies)$/i.test(ct) && visible(cbs[q]) && bump('consent:' + ct) < 3) {
    cbs[q].click(); return out('act', 'consent', 'cookies : ' + ct);
  }
}

// 1) Arrivé ? Paiement ou connexion : on s'arrête là.
var ps = pageState();
if (ps.state === 'payment') {
  // Anybuddy : « Payer ma part » plutôt que « Payer la totalité » (réglage du joueur). C'est un choix sur la page,
  // pas le paiement : le bouton « Payer » reste au joueur.
  if (share && !P.share) {
    var opts0 = document.querySelectorAll('button, [role="radio"], [role="button"], label, li, div'), so = null;
    for (var i0 = 0; i0 < opts0.length; i0++) {
      var st0 = label(opts0[i0]);
      if (/^payer ma part\b/i.test(st0) && st0.length < 160 && visible(opts0[i0])) { so = clickable(opts0[i0]) || opts0[i0]; break; }
    }
    P.share = true;
    if (so && !selectedish(so)) { press(so, false); return out('act', 'share', 'paiement : ma part'); }
  }
  var pb = findPay(document); if (pb) mark(pb);
  return out('payment', '', ps.label || '');
}
if (ps.state === 'login') return out('login', '', 'connexion demandée');
if (onPayPath()) return out('idle', '', 'page de paiement en chargement');

var dlg = topLayer();
var root = dlg || document.body;

// Nom du terrain voulu (lu dans les données de la page à partir de son identifiant), s'il est connu.
if (P.court === undefined) {
  P.court = '';
  if (resource) {
    var html = document.documentElement.innerHTML.replace(/\\"/g, '"');
    var at = html.indexOf(resource);
    while (at >= 0 && !P.court) {
      var aft = html.slice(at, at + 900).match(/"name"\s*:\s*"([^"]{2,80})"/);
      if (aft) P.court = aft[1];
      at = html.indexOf(resource, at + 1);
    }
  }
}
var court = P.court || '';

// 2) Les heures à l'écran (dans la fenêtre ouverte s'il y en a une).
function slotCands() {
  var els = root.querySelectorAll(SEL + ', div, span, p, time');
  var got = [], res = [];
  for (var i = 0; i < els.length; i++) {
    var e = els[i];
    var al = e.getAttribute('aria-label') || '', raw = e.textContent || '';
    if (!((al && reAny.test(al)) || (raw.length <= 200 && reAny.test(raw)))) continue;
    if (!visible(e)) continue;
    var t = label(e);
    if (!t || t.length > 90 || !reAny.test(t) || NOT_SLOT.test(t)) continue;
    var c = clickable(e);
    if (!c || got.indexOf(c) >= 0) continue;
    got.push(c);
    var ctl = label(c);
    if (ctl.length > 140 || NOT_SLOT.test(ctl) || isFinalPay(ctl, c) || off(c)) continue;
    var score = 0;
    if (reStart.test(ctl) || reStart.test(t)) score += 3;
    var first = firstTime(ctl);
    if (first !== null && first !== target) score -= 6;   // « 18:00 - 19:30 » : finit à l'heure voulue
    if (reDur && reDur.test(ctl)) score += 3;
    if (court && ctl.indexOf(court) >= 0) score += 2;
    if (dlg) score += 1;
    // Indisponible : un mot du libellé, ou une classe qui le dit vraiment (pas « disabled:opacity-50 » de Tailwind,
    // posé sur tous les boutons et actif seulement quand ils sont désactivés).
    var tokens = String(c.className || '').split(/\s+/);
    if (/(indisponible|complet|unavailable)/i.test(ctl) || tokens.some(function (k) { return /^(is-)?(disabled|unavailable|full|booked|complet)$/i.test(k); })) score -= 8;
    res.push({ el: c, t: ctl, score: score, sel: selectedish(c) });
  }
  res.sort(function (a, b) { return b.score - a.score || a.t.length - b.t.length; });
  return res;
}
function findShort(re, maxLen) {
  var els = root.querySelectorAll(SEL + ', div, span');
  var best = null, bl = 1e9;
  for (var i = 0; i < els.length; i++) {
    var e = els[i], raw = e.textContent || '';
    if (raw.length > 120 && !(e.getAttribute('aria-label') || '')) continue;
    var t = label(e);
    if (!t || t.length > maxLen || !re.test(t) || NOT_SLOT.test(t) || !visible(e)) continue;
    var ft = firstTime(t);
    if (ft !== null && ft !== target) continue;   // la durée d'un AUTRE créneau
    var c = clickable(e);
    if (!c || off(c) || isFinalPay(label(c), c) || selectedish(c)) continue;
    // Une puce qui COMMENCE par la durée (« 90min dès 27 € ») plutôt qu'une carte de terrain qui la contient.
    var lc = label(c), rank = (/^\s*(\d+\s*min|\d\s*h)/i.test(lc) ? 0 : 1000) + lc.length;
    if (rank < bl) { best = c; bl = rank; }
  }
  return best;
}
// Le bouton qui fait avancer vers le paiement (jamais celui qui paie, jamais un lien vers une autre partie du site).
function findCTA() {
  // Tout le document (la barre du bas peut être hors de la fenêtre), en préférant la fenêtre ouverte.
  var els = document.querySelectorAll('button, a, [role="button"], input[type="submit"]');
  var best = null, bs = -1e9;
  for (var i = 0; i < els.length; i++) {
    var e = els[i];
    if (!visible(e) || off(e)) continue;
    var t = label(e);
    if (!t || t.length > 60 || isFinalPay(t, e)) continue;
    // « Valider 54 € » (Anybuddy, après le choix du terrain) mène à la page « Payer » : seulement sur la page d'un club.
    var verbs = /^(réserver|reserver|continuer|suivant|book|reserve|continue|next|choisir|sélectionner|select)\b/i;
    if (!verbs.test(t) && !(/^valider\b/i.test(t) && /\/clubs?\//.test(location.pathname))) continue;
    if (e.tagName === 'A') {
      var href = e.getAttribute('href') || '';
      if (href && href !== '#' && !/(payment|paiement|checkout|book|reserv|cart|panier)/i.test(href)) continue;
    }
    var n = seen('cta:' + t);
    if (n >= 3) continue;
    var s = (dlg && dlg.contains(e) ? 5 : 0) + (/\d/.test(t) ? 2 : 0) - n * 4;
    if (s > bs) { best = e; bs = s; }
  }
  return best;
}

var cands = slotCands();
// Fenêtre du créneau déjà ouverte à la bonne heure (lien direct Anybuddy) : on continue dedans, sans la fermer.
if (dlg && !P.picked && !cands.length && firstTime(label(dlg).slice(0, 300)) === target) { P.picked = time; P.pickedAt = now - 3000; P.prefilled = true; }
// Prix d'un bouton (« Valider 54 € ») : il doit être celui du créneau visé.
function priceOK(t) {
  if (!price) return true;
  var m = t.match(/(\d+(?:[.,]\d+)?)\s*€/);
  return !!m && Math.abs(parseFloat(m[1].replace(',', '.')) - price) < 0.51;
}
var isSel = cands.some(function (c) { return c.sel; });
var waited = P.pickedAt ? now - P.pickedAt : 1e9;   // ms depuis l'heure touchée

// 3) Heure déjà choisie : la durée, puis le bouton pour avancer.
if (P.picked || isSel) {
  // Fenêtre préremplie par le lien direct : « Valider » tout de suite si son prix est celui du créneau visé.
  if (P.prefilled && !P.prefTried) {
    P.prefTried = true;
    var g0 = findCTA();
    if (g0 && priceOK(label(g0))) { bump('cta:' + label(g0)); press(g0, false); return out('act', 'next', 'bouton : ' + label(g0).slice(0, 40)); }
  }
  if (reDur && !P.dur) {
    var d = findShort(reDur, 60);
    if (d) { P.dur = true; press(d, false); return out('act', 'duration', 'durée : ' + label(d).slice(0, 40)); }
  }
  // Format (Anybuddy : « Double · 2 contre 2 » ou « Simple ») : le padel se joue à quatre.
  if (!P.fmt) {
    var fmts = root.querySelectorAll('button, [role="button"], [role="radio"], [role="option"], div, li, label'), fmt = null;
    for (var f = 0; f < fmts.length; f++) {
      var ft2 = label(fmts[f]);
      if (!/^(double|2 contre 2)\b/i.test(ft2) || ft2.length > 50 || /disponible/i.test(ft2) || !visible(fmts[f])) continue;
      var fc = clickable(fmts[f]);
      if (fc && !off(fc) && /^(double|2 contre 2)\b/i.test(label(fc))) { fmt = fc; break; }
    }
    if (fmt) { P.fmt = true; if (!selectedish(fmt)) { press(fmt, false); return out('act', 'duration', 'format : ' + label(fmt).slice(0, 30)); } }
  }
  var go = findCTA();
  if (go) { var gn = bump('cta:' + label(go)); press(go, gn > 1); return out('act', 'next', 'bouton : ' + label(go).slice(0, 40)); }
  // Terrain touché : le site valide le choix auprès de son serveur avant d'activer « Réserver ». On attend
  // (le retoucher le désélectionnerait).
  if (P.courtAt && now - P.courtAt < 6000) return out('idle', '', '');
  // Choisir un terrain dans la liste (« 2 · Double · Intérieur · 90min · 36 € ») : la durée voulue, un prix,
  // et pas une puce de durée ou de format (« 90min dès 27 € », « Double · dès 36 € »).
  var opts = root.querySelectorAll('button, [role="button"], [role="radio"], [role="option"], li, label, div'), court2 = null, cl = 1e9;
  for (var o = 0; o < opts.length; o++) {
    var oe = opts[o], ot = label(oe);
    if (!ot || ot.length > 140 || ot.length < 6 || /dès|from/i.test(ot) || /^\s*\d+\s*min/i.test(ot)) continue;
    if (!/\d+([.,]\d+)?\s*€/.test(ot) || (reDur && !reDur.test(ot)) || !visible(oe)) continue;
    var oc = clickable(oe);
    if (!oc || off(oc) || isFinalPay(label(oc), oc) || seen('court:' + label(oc)) >= 1) continue;
    if (ot.length < cl) { court2 = oc; cl = ot.length; }
  }
  if (court2) { bump('court:' + label(court2)); P.courtAt = now; press(court2, false); return out('act', 'next', 'terrain : ' + label(court2).slice(0, 50)); }
  // Coincé : on note les boutons visibles (une fois) pour le journal.
  if (!P.dumped && P.courtAt) {
    P.dumped = true;
    var bl2 = [], bb = Array.prototype.slice.call(root.querySelectorAll('button, [role="button"]'));
    for (var q2 = 0; q2 < bb.length && bl2.length < 14; q2++) {
      var bt = label(bb[q2]);
      if (!bt || bt.length > 50 || !visible(bb[q2]) || /^\d{1,2}:\d{2},/.test(bt)) continue;
      bl2.push(bt + (off(bb[q2]) ? ' (inactif)' : '') + (dlg && dlg.contains(bb[q2]) ? '' : ' [hors fenêtre]'));
    }
    return out('idle', '', 'boutons : ' + bl2.join(' | '));
  }
  if (waited < 2500) return out('idle', '', '');
}

// 4) Toucher l'heure.
var fresh = cands.filter(function (c) {
  return c.score >= 0 && !c.sel && seen('t:' + c.t) < 2 && (c.t !== P.picked || waited >= 2500);
});
if (fresh.length) {
  var c = fresh[0];
  var tn = bump('t:' + c.t);
  press(c.el, tn > 1);
  P.picked = c.t; P.pickedAt = now; P.dur = !!(reDur && reDur.test(c.t));
  return out('act', 'time', 'heure : ' + c.t.slice(0, 50));
}

function closeLayer(d) {
  var xs = d.querySelectorAll('button, [role="button"]'), x = null;
  for (var j = 0; j < xs.length; j++) {
    var xl = (xs[j].getAttribute('aria-label') || xs[j].innerText || '').trim();
    if (/^(fermer|close|retour|back|annuler|cancel|plus tard|non merci|×|✕)$/i.test(xl) && visible(xs[j])) { x = xs[j]; break; }
  }
  if (x) x.click(); else document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', code: 'Escape', keyCode: 27, bubbles: true }));
}
// 5) Fenêtre d'un terrain ouverte sans l'heure voulue : la refermer pour essayer le suivant.
if (dlg && P.row && now - P.rowAt >= 2500) {
  P.row = false;
  if (P.rowKey) P.tried[P.rowKey] = 9;
  closeLayer(dlg);
  return out('act', 'close', 'ce terrain n\'a pas ' + time);
}
if (dlg && P.row) return out('idle', '', '');
// Une fenêtre qui n'est pas celle d'un terrain (publicité, « télécharge l'app ») : la fermer.
if (dlg && !P.row && !P.picked && seen('popup') < 2) { bump('popup'); closeLayer(dlg); return out('act', 'close', 'fenêtre fermée'); }

// 6) Playtomic liste d'abord les terrains (« 12 options · À partir de 04:30 jusqu'à 21:00 ») : ouvrir le bon.
var rows = document.querySelectorAll('button, a, [role="button"], li, div');
var best = null, bscore = -1e9, bkey = '', keys = {};
for (var i = 0; i < rows.length; i++) {
  var r = rows[i], rraw = r.textContent || '';
  if (rraw.length > 400 || !/\d+\s*options?/i.test(rraw) || !visible(r)) continue;
  if ((rraw.match(/\d+\s*options?/gi) || []).length > 1) continue;   // la liste entière, pas une ligne
  var cl = clickable(r), cr = cl || r;
  var rt = label(cr);
  if (rt.length > 300 || !/\d+\s*options?/i.test(rt)) continue;
  // Clé stable : le nom et la plage horaire (le texte change quand la ligne se déplie).
  var head = rt.match(/^.*?\d+\s*options?.*?\d{1,2}[:h]\d{2}\D+?\d{1,2}[:h]\d{2}/i);
  var key = 'row:' + (head ? head[0] : rt).slice(0, 120);
  keys[key] = 1;
  var rn = seen(key);
  if (rn >= 2) continue;
  var rr = rt.match(/(\d{1,2})[:h](\d{2})\D+?(\d{1,2})[:h](\d{2})/);
  var covers = rr ? (minutes(rr[1], rr[2]) <= target && target <= minutes(rr[3], rr[4])) : true;
  var sc = (covers ? 10 : 0) + (court && rt.indexOf(court) >= 0 ? 20 : 0) + (cl ? 0 : -5) - rn * 15 - rt.length / 1000;
  if (sc > bscore) { best = cr; bscore = sc; bkey = key; }
}
if (best) {
  var bn = bump(bkey);
  P.row = true; P.rowAt = now; P.rowKey = bkey;
  press(best, bn > 1);
  return out('act', 'row', 'terrain : ' + label(best).slice(0, 60));
}

// Tous les terrains ouverts, l'heure n'y est pas : elle vient sans doute d'être prise.
var nrows = Object.keys(keys).length;
if (nrows > 0 && !cands.length) return out('missing', '', time + ' introuvable sur les ' + nrows + ' terrain(s)');

// 7) Rien de tout ça : un bouton « Réserver » ou « Voir les créneaux » de temps en temps, sinon descendre.
if (attempt === 6 || attempt === 18) {
  var els2 = document.querySelectorAll('button, [role="button"], a');
  for (var z = 0; z < els2.length; z++) {
    var zt = label(els2[z]);
    if (/^(réserver|reserver|book|voir les créneaux|disponibilités)/i.test(zt) && zt.length < 40 && visible(els2[z]) && !isFinalPay(zt, els2[z])
        && !(els2[z].tagName === 'A' && /^\/(search|clubs\/?$)/.test(els2[z].getAttribute('href') || ''))) {
      press(els2[z], false); return out('act', 'cta', 'bouton : ' + zt);
    }
  }
}
window.scrollBy(0, 500);
return out('idle', 'scroll', cands.length ? (cands.length + ' heure(s) vues, aucune utilisable') : '');
''';

const String snapshotJS = r'''
var dlg = topLayer(), root = dlg || document.body, lines = [];
lines.push('URL ' + location.host + location.pathname + (dlg ? ' · fenêtre ouverte' : ''));
var els = root.querySelectorAll('button, a, [role], label, li, [tabindex]');
for (var i = 0; i < els.length && lines.length < 70; i++) {
  var e = els[i];
  if (!visible(e)) continue;
  var t = label(e).replace(/\S+@\S+/g, '<e-mail>').replace(/\d{6,}/g, '<n>').slice(0, 80);
  if (!t) continue;
  var role = e.getAttribute('role');
  lines.push(e.tagName.toLowerCase() + (role ? '[' + role + ']' : '') + (window.getComputedStyle(e).cursor === 'pointer' ? '*' : '') + ' ' + t);
}
return lines.join('\n');
''';

const String confirmJS = r'''
var text = document.body ? document.body.innerText.replace(/\s+/g, ' ').slice(0, 6000) : '';
var path = location.pathname.toLowerCase();
var net = (window.__padelupNet || []).join('\n');
var api = /POST \S*payment_intents\/[^\/\s]+\/confirmation\S* → 2\d\d/i.test(net);
var words = /(réservation (est |a été |bien )?confirmée|réservation réussie|paiement (réussi|confirmé|accepté|validé)|booking (is )?confirmed|reservation confirmed|payment (successful|confirmed|complete)|c'est réservé|tu as réservé|vous avez réservé|merci pour (ta|votre) réservation|match (est )?confirmé|reserva confirmada|ta part (est |a été )?payée|part payée|invite tes (partenaires|amis|coéquipiers|joueurs))/i.test(text);
var page = /(success|succes|thank|merci|confirmed|confirmee)/.test(path) || /\/matches?\/[0-9a-z-]{8,}/.test(path);
var pay = pageState().state === 'payment';
var ok = api || ((words || page) && !findPay(document));
return { confirmed: ok, api: api, pay: pay, how: api ? 'paiement confirmé par la plateforme' : (words ? 'message de confirmation' : (page ? 'page de confirmation' : '')) };
''';

const String netRecorderJS = r'''
(function(){
  if (window.__padelupNet) return;
  window.__padelupNet = [];
  function clean(u) {
    try {
      var x = new URL(u, location.href);
      if (!/playtomic|anybuddy/.test(x.host)) return null;
      var keys = []; x.searchParams.forEach(function(v, k){ keys.push(k); });
      return x.host + x.pathname + (keys.length ? '?' + keys.join('&') : '');
    } catch (e) { return null; }
  }
  function add(m, u, s) { var c = clean(u); if (!c) return; var l = window.__padelupNet; l.push(m + ' ' + c + (s ? ' → ' + s : '')); if (l.length > 300) l.shift(); }
  var f = window.fetch;
  if (f) window.fetch = function(input, init) {
    var u = typeof input === 'string' ? input : (input && input.url) || '';
    var m = (init && init.method) || (input && input.method) || 'GET';
    return f.apply(this, arguments).then(function(r){ add(m.toUpperCase(), u, r.status); return r; });
  };
  var o = XMLHttpRequest.prototype.open, sd = XMLHttpRequest.prototype.send;
  XMLHttpRequest.prototype.open = function(m, u) { this.__p = [m, u]; return o.apply(this, arguments); };
  XMLHttpRequest.prototype.send = function() { var x = this; x.addEventListener('loadend', function(){ if (x.__p) add(String(x.__p[0]).toUpperCase(), x.__p[1], x.status); }); return sd.apply(this, arguments); };
  add('PAGE', location.href, '');
})();
''';

/// L'état de la page (paiement, connexion, erreur…).
const String stateJS = '$commonJS\nreturn pageState();';
/// Un tour de l'assistant (arguments : time, duration, resource, attempt, price, share).
const String stepScript = '$commonJS\n$stepJS';
const String snapshotScript = '$commonJS\n$snapshotJS';
const String confirmScript = '$commonJS\n$confirmJS';
