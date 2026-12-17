// HUD layer: subtitle queue, interaction prompt, hold-progress ring, objective list, 热账 panel,
// phone message and world-space markers. Everything ticks on game time, so pausing freezes it.
import * as THREE from 'three';

const $ = id => document.getElementById(id);
const esc = s => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;');
const RING = 113.1; // 2πr for r = 18 in the progress svg

export class HUD {
  constructor() {
    this.subs = []; // { el, t }
    this.markEls = new Map();
    this._v = new THREE.Vector3();
    this._lastPrompt = null;
    this.phoneT = 0;
  }

  // Show a line now. Returns how long it stays up (seconds), so scripts can chain on it.
  say(who, text, cls = '', dur) {
    const box = $('subs');
    const el = document.createElement('div');
    el.className = 'line ' + cls;
    el.innerHTML = (who ? `<b>${esc(who)}</b>` : '') + esc(text);
    box.appendChild(el);
    const t = dur ?? Math.max(2.8, text.length * 0.16);
    this.subs.push({ el, t });
    while (this.subs.length > 4) this.subs.shift().el.remove();
    return t;
  }

  clearSubs() { for (const s of this.subs) s.el.remove(); this.subs.length = 0; }

  update(dt) {
    for (let i = this.subs.length - 1; i >= 0; i--) {
      const s = this.subs[i];
      s.t -= dt;
      if (s.t <= 0 && !s.out) { s.out = true; s.el.classList.add('out'); }
      if (s.t <= -0.4) { s.el.remove(); this.subs.splice(i, 1); }
    }
    if (this.phoneT > 0) { this.phoneT -= dt; if (this.phoneT <= 0) $('phone').classList.add('hidden'); }
  }

  objectives(list) {
    $('obj-list').innerHTML = list.map(o => `<li class="${o.done ? 'done' : ''}">${esc(o.text)}</li>`).join('');
  }

  prompt(text) {
    if (text === this._lastPrompt) return;
    this._lastPrompt = text;
    const el = $('prompt');
    el.textContent = text || '';
    el.classList.toggle('on', !!text);
  }

  progress(frac) {
    const el = $('progress');
    el.classList.toggle('on', frac != null);
    if (frac != null) el.querySelector('.fg').style.strokeDashoffset = RING * (1 - Math.max(0, Math.min(1, frac)));
  }

  // rows: [label, value, cls?]; gap: the bottom line; note: the closing remark.
  ledger(title, rows, gap, note) {
    const el = $('ledger');
    el.innerHTML = `<div class="h">${esc(title)}</div>` +
      rows.map(([l, v, c], i) => `<div class="row" style="animation-delay:${i * 0.35}s"><span>${esc(l)}</span><b class="${c || ''}">${esc(v)}</b></div>`).join('') +
      (gap ? `<div class="row gap" style="animation-delay:${rows.length * 0.35}s"><span>${esc(gap[0])}</span><b class="bad">${esc(gap[1])}</b></div>` : '') +
      (note ? `<div class="note" style="animation-delay:${rows.length * 0.35 + 0.5}s">${esc(note)}</div>` : '');
    el.classList.remove('hidden');
  }

  phone(from, msg, hold = 14) {
    const el = $('phone');
    el.innerHTML = `<div class="from">${esc(from)}</div><div class="msg">${esc(msg)}</div>`;
    el.classList.remove('hidden');
    el.style.animation = 'none'; void el.offsetWidth; el.style.animation = '';
    this.phoneT = hold;
  }

  // list: [{ id, pos: Vector3, label, far? }]. Off-screen targets pin to the screen edge.
  markers(list, camera, playerPos) {
    const root = $('markers'), seen = new Set(), W = innerWidth, H = innerHeight, m = 48;
    for (const mk of list) {
      seen.add(mk.id);
      let el = this.markEls.get(mk.id);
      if (!el) { el = document.createElement('div'); el.className = 'mk'; root.appendChild(el); this.markEls.set(mk.id, el); }
      el.classList.toggle('far', !!mk.far);
      const d = Math.hypot(mk.pos.x - playerPos.x, mk.pos.z - playerPos.z);
      el.textContent = `${mk.label} · ${d >= 1000 ? (d / 1000).toFixed(1) + ' km' : Math.round(d) + ' m'}`;
      const v = this._v.copy(mk.pos).project(camera);
      let x = (v.x * 0.5 + 0.5) * W, y = (-v.y * 0.5 + 0.5) * H;
      const behind = v.z > 1;
      if (behind) { x = W - x; y = H - m; }
      const edge = behind || x < m || x > W - m || y < m || y > H - m;
      el.classList.toggle('edge', edge);
      el.style.left = Math.max(m, Math.min(W - m, x)) + 'px';
      el.style.top = Math.max(m + 20, Math.min(H - m, y)) + 'px';
    }
    for (const [id, el] of this.markEls) if (!seen.has(id)) { el.remove(); this.markEls.delete(id); }
  }
}
