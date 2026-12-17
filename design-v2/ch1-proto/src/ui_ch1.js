// Extra HUD pieces chapter 1 needs that the ch0 HUD (hud.js) does not have: the magnitude guess,
// the choice, the ticket panel, grey ping labels and the clock. New module; hud.js is unchanged.
// All text shown here comes from ch1.json; the only characters added are numbers, units, key digits,
// "✓/✗" (already used by the ch0 ledger) and "?" in the guess line.
const $ = id => document.getElementById(id);
const esc = s => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;');

export class UI1 {
  constructor() { this.modal = null; this.labelT = 0; }

  clock(chapter, hhmm) { const el = document.querySelector('#objectives .chap'); if (el) el.textContent = `${chapter} · ${hhmm}`; }

  // Magnitude guess: decades around the answer. Resolves with the chosen index via pick(i).
  guess(head, raw, unit, answer, onDone) {
    const k = Math.floor(Math.log10(answer));
    const start = k - 1 - (Math.round(answer * 7) % 3); // the right decade is not always in the same slot
    const opts = [0, 1, 2, 3].map(j => ({ lo: 10 ** (start + j), hi: 10 ** (start + j + 1) }));
    const f = v => (v >= 1 ? String(Math.round(v)) : String(+v.toFixed(3)));
    const el = $('modal');
    el.innerHTML = `<div class="h">${esc(head)}</div><div class="raw">${esc(raw)} = ? ${esc(unit)}</div>` +
      opts.map((o, i) => `<button data-i="${i}"><b>${i + 1}</b> ${f(o.lo)}–${f(o.hi)} ${esc(unit)}</button>`).join('');
    el.className = 'guess';
    this.modal = { kind: 'guess', n: opts.length, pick: i => {
      const o = opts[i], ok = answer >= o.lo && answer < o.hi;
      el.querySelectorAll('button').forEach((b, j) => { b.disabled = true; const oj = opts[j]; if (answer >= oj.lo && answer < oj.hi) b.classList.add('ok'); else if (j === i) b.classList.add('bad'); });
      el.querySelector(`button[data-i="${i}"]`).insertAdjacentHTML('beforeend', ok ? ' ✓' : ' ✗');
      this.modal = { kind: 'closing' };
      setTimeout(() => { el.className = 'hidden'; this.modal = null; onDone(i, ok); }, 1300);
    } };
    el.querySelectorAll('button').forEach(b => { b.onclick = () => this.modal?.pick?.(+b.dataset.i); });
  }

  choice(options, onDone) {
    const el = $('modal');
    el.innerHTML = options.map((o, i) => `<button data-i="${i}"><b>${i + 1}</b> ${esc(o)}</button>`).join('');
    el.className = 'choice';
    this.modal = { kind: 'choice', n: options.length, pick: i => { el.className = 'hidden'; this.modal = null; onDone(i); } };
    el.querySelectorAll('button').forEach(b => { b.onclick = () => this.modal?.pick?.(+b.dataset.i); });
  }

  // keyboard 1..n for whichever modal is open
  poll(input) {
    const m = this.modal; if (!m || !m.pick) return;
    for (let i = 0; i < m.n; i++) if (input.pressed('Digit' + (i + 1)) || input.pressed('Numpad' + (i + 1))) { m.pick(i); return; }
  }

  // ticket: {id, lines, covered, covered_hint, covered_text} (ch1); fields/reasons (NOTES) shown as rows too
  ticket(t, reveal = false) {
    const el = $('ticket');
    const rows = [...(t.lines || [])];
    if (t.fields) for (const [k, v] of Object.entries(t.fields)) rows.push(`${k}：${Array.isArray(v) ? v.join(' / ') : v}`);
    el.innerHTML = rows.map(r => `<div class="row">${esc(r)}</div>`).join('') +
      (t.covered ? `<div class="row covered">${esc(reveal && t.covered_text ? t.covered_text : t.covered)}</div>` : '') +
      (t.covered_hint && !reveal ? `<div class="hint">${esc(t.covered_hint)}</div>` : '') +
      `<div class="labels"></div>`;
    el.classList.remove('hidden');
    this.ticketData = t;
  }
  ticketExtra(text) { const el = $('ticket'); if (!el.classList.contains('hidden')) el.insertAdjacentHTML('beforeend', `<div class="hint">${esc(text)}</div>`); }

  // grey flat label (平的标签): pinned to the ticket panel when it is open, otherwise under the crosshair
  label(text) {
    const tk = $('ticket');
    if (!tk.classList.contains('hidden')) { tk.querySelector('.labels').insertAdjacentHTML('beforeend', `<span class="plabel">${esc(text)}</span>`); return; }
    const el = $('plabel'); el.textContent = text; el.classList.remove('hidden'); this.labelT = 6;
  }
  update(dt) {
    if (this.labelT > 0) { this.labelT -= dt; if (this.labelT <= 0) $('plabel').classList.add('hidden'); }
    const lg = $('ledger'), tk = $('ticket'); // keep the ticket under the ledger when both are up
    tk.style.top = (lg.classList.contains('hidden') || getComputedStyle(lg).display === 'none' ? 20 : lg.getBoundingClientRect().bottom + 10) + 'px';
  }
  hideAll() { for (const id of ['ticket', 'modal', 'plabel']) $(id).classList.add('hidden'); this.modal = null; }
}
