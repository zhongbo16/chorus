'use strict';
/* ===== 齐声 CHORUS 概念美术 · 共享画笔库 =====
 * 每个画面同时画两份：可见光画布 (v) 与温度画布 (t)。
 * 温度画布把 °C 编码进颜色：R = 14..80 °C 线性，G = 80..400 °C 线性（极热部分）。
 * 热读输出时再解码温度，经铁虹色板映射，加模糊、传感器噪声、扫描线、暗角与高温泛光。
 */
const FONT = '"PingFang SC","Noto Sans CJK SC","Microsoft YaHei",sans-serif';
const TLO = 14, TSPAN = 66, THI = 80, HSPAN = 320;

function RNG(seed) {
  let a = (seed >>> 0) || 1;
  const f = () => {
    a = a + 0x6D2B79F5 | 0;
    let t = Math.imul(a ^ a >>> 15, 1 | a);
    t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t;
    return ((t ^ t >>> 14) >>> 0) / 4294967296;
  };
  f.range = (lo, hi) => lo + (hi - lo) * f();
  f.int = (lo, hi) => Math.floor(lo + (hi - lo + 1) * f());
  f.pick = arr => arr[Math.floor(f() * arr.length)];
  f.chance = p => f() < p;
  f.gauss = () => (f() + f() + f() + f() - 2) * 0.866;
  return f;
}

function mk(w, h) { const c = document.createElement('canvas'); c.width = w; c.height = h; return c; }
const clamp = (x, a, b) => x < a ? a : x > b ? b : x;
const lerp = (a, b, k) => a + (b - a) * k;

/* temperature -> encoded colour */
function tc(t, a) {
  if (a == null) a = 1;
  const r = Math.round(clamp((t - TLO) / TSPAN * 255, 0, 255));
  const g = Math.round(clamp((t - THI) / HSPAN * 255, 0, 255));
  return 'rgba(' + r + ',' + g + ',0,' + a + ')';
}
/* additive temperature delta (use with 'lighter') */
function td(dt, a) {
  if (a == null) a = 1;
  return 'rgba(' + Math.round(clamp(dt / TSPAN * 255, 0, 255)) + ',0,0,' + a + ')';
}
/* choose style by pass */
function C(H, vis, temp, a) {
  if (!H) return vis;
  if (typeof temp === 'number') return tc(temp, a);
  return temp;
}
/* gradient helper that works for both passes: stops = [[pos, visColour, temp], ...] */
function lgrad(g, H, x0, y0, x1, y1, stops) {
  const gr = g.createLinearGradient(x0, y0, x1, y1);
  for (const s of stops) gr.addColorStop(s[0], H ? (typeof s[2] === 'number' ? tc(s[2], s[3] == null ? 1 : s[3]) : s[2]) : s[1]);
  return gr;
}
function rgrad(g, H, x, y, r0, r1, stops) {
  const gr = g.createRadialGradient(x, y, r0, x, y, r1);
  for (const s of stops) gr.addColorStop(s[0], H ? (typeof s[2] === 'number' ? tc(s[2], s[3] == null ? 1 : s[3]) : s[2]) : s[1]);
  return gr;
}
function hexA(hex, a) {
  const n = parseInt(hex.slice(1), 16);
  return 'rgba(' + (n >> 16 & 255) + ',' + (n >> 8 & 255) + ',' + (n & 255) + ',' + a + ')';
}

class Dual {
  constructor(w, h, seed, ambient) {
    this.w = w; this.h = h;
    this.V = mk(w, h); this.T = mk(w, h);
    this.v = this.V.getContext('2d');
    this.t = this.T.getContext('2d', { willReadFrequently: true });
    this.r = RNG(seed || 1);
    this.t.fillStyle = tc(ambient == null ? 28 : ambient);
    this.t.fillRect(0, 0, w, h);
    this.v.fillStyle = '#000'; this.v.fillRect(0, 0, w, h);
    this.labels = [];   // AR labels drawn after post on both
    this.reads = [];    // thermal crosshair readouts
    this.notes = [];    // heroine's handwriting
  }
  /* run fn on both canvases with an identical RNG stream */
  do(fn) {
    const s = (this.r() * 4294967296) >>> 0;
    for (let p = 0; p < 2; p++) {
      const H = p === 1, g = H ? this.t : this.v;
      g.save(); fn(g, H, RNG(s)); g.restore();
    }
  }
  vis(fn) { const s = (this.r() * 4294967296) >>> 0; this.v.save(); fn(this.v, false, RNG(s)); this.v.restore(); }
  heat(fn) { const s = (this.r() * 4294967296) >>> 0; this.t.save(); fn(this.t, true, RNG(s)); this.t.restore(); }
}

/* ===== box blur on Float32 field ===== */
function boxBlur(src, w, h, r) {
  if (r < 1) return src;
  const tmp = new Float32Array(src.length);
  const inv = 1 / (2 * r + 1);
  for (let y = 0; y < h; y++) {
    const o = y * w; let acc = 0;
    for (let x = -r; x <= r; x++) acc += src[o + clamp(x, 0, w - 1)];
    for (let x = 0; x < w; x++) {
      tmp[o + x] = acc * inv;
      acc += src[o + Math.min(x + r + 1, w - 1)] - src[o + Math.max(x - r, 0)];
    }
  }
  for (let x = 0; x < w; x++) {
    let acc = 0;
    for (let y = -r; y <= r; y++) acc += tmp[clamp(y, 0, h - 1) * w + x];
    for (let y = 0; y < h; y++) {
      src[y * w + x] = acc * inv;
      acc += tmp[Math.min(y + r + 1, h - 1) * w + x] - tmp[Math.max(y - r, 0) * w + x];
    }
  }
  return src;
}

/* ===== ironbow LUT keyed to temperature (24..60 °C) ===== */
const IRON_STOPS = [
  [24, [0, 0, 0]], [26.5, [10, 3, 34]], [28.5, [30, 6, 78]], [30, [56, 10, 108]], [31.5, [96, 16, 134]],
  [33, [158, 28, 132]], [34.5, [214, 58, 92]], [36.5, [240, 100, 46]], [40, [250, 146, 28]],
  [45, [253, 192, 44]], [51, [255, 226, 100]], [56, [255, 246, 188]], [60, [255, 255, 255]]
];
const LUTN = 1024;
const LUT = (() => {
  const a = new Uint8ClampedArray(LUTN * 3);
  for (let i = 0; i < LUTN; i++) {
    const t = 24 + 36 * i / (LUTN - 1);
    let k = 0; while (k < IRON_STOPS.length - 2 && t > IRON_STOPS[k + 1][0]) k++;
    const [t0, c0] = IRON_STOPS[k], [t1, c1] = IRON_STOPS[k + 1];
    const f = clamp((t - t0) / (t1 - t0), 0, 1);
    for (let j = 0; j < 3; j++) a[i * 3 + j] = c0[j] + (c1[j] - c0[j]) * f;
  }
  return a;
})();
function ironCss(t) {
  const i = Math.round(clamp((t - 24) / 36, 0, 1) * (LUTN - 1)) * 3;
  return 'rgb(' + LUT[i] + ',' + LUT[i + 1] + ',' + LUT[i + 2] + ')';
}

/* ===== thermal pipeline ===== */
function thermalize(P, opt) {
  opt = opt || {};
  const w = P.w, h = P.h, N = w * h;
  const d = P.t.getImageData(0, 0, w, h).data;
  const raw = new Float32Array(N);
  for (let i = 0, j = 0; i < N; i++, j += 4) raw[i] = TLO + d[j] * (TSPAN / 255) + d[j + 1] * (HSPAN / 255);
  P.raw = raw;
  const B = Float32Array.from(raw);
  const br = opt.blur == null ? 2 : opt.blur;
  if (br > 0) { boxBlur(B, w, h, br); boxBlur(B, w, h, Math.max(1, br - 1)); }
  // hot bloom on a low-res grid
  const ds = 8, bw = Math.ceil(w / ds), bh = Math.ceil(h / ds);
  const E = new Float32Array(bw * bh);
  for (let y = 0; y < h; y++) {
    const by = (y / ds) | 0;
    for (let x = 0; x < w; x++) {
      const e = raw[y * w + x] - 58;
      if (e > 0) E[by * bw + ((x / ds) | 0)] += Math.min(e, 300);
    }
  }
  for (let i = 0; i < E.length; i++) E[i] /= ds * ds;
  const E2 = Float32Array.from(E);
  boxBlur(E, bw, bh, 2); boxBlur(E, bw, bh, 2);
  boxBlur(E2, bw, bh, 7); boxBlur(E2, bw, bh, 7);
  const gain = opt.bloom == null ? 1 : opt.bloom;
  const out = P.t.createImageData(w, h), o = out.data;
  let seed = (opt.seed || 7) >>> 0;
  const rnd = () => { seed ^= seed << 13; seed ^= seed >>> 17; seed ^= seed << 5; return (seed >>> 0) / 4294967296; };
  const colNoise = new Float32Array(w);
  for (let x = 0; x < w; x++) colNoise[x] = (rnd() - 0.5) * 0.18;
  const cx = w / 2, cy = h / 2, rr = 1 / (cx * cx + cy * cy);
  const noiseAmp = opt.noise == null ? 0.55 : opt.noise;
  for (let y = 0; y < h; y++) {
    const fy = y / ds - 0.5, y0 = clamp(fy | 0, 0, bh - 1), y1 = Math.min(y0 + 1, bh - 1), ky = clamp(fy - y0, 0, 1);
    const scan = (y % 3 === 0) ? 0.86 : 1;
    for (let x = 0; x < w; x++) {
      const i = y * w + x;
      const n = (rnd() + rnd() - 1) * noiseAmp + colNoise[x];
      const t = B[i] + n;
      const u = clamp((t - 24) / 36, 0, 1);
      const li = ((u * (LUTN - 1)) | 0) * 3;
      let r = LUT[li], g = LUT[li + 1], b = LUT[li + 2];
      const fx = x / ds - 0.5, x0 = clamp(fx | 0, 0, bw - 1), x1 = Math.min(x0 + 1, bw - 1), kx = clamp(fx - x0, 0, 1);
      const e1 = (E[y0 * bw + x0] * (1 - kx) + E[y0 * bw + x1] * kx) * (1 - ky) + (E[y1 * bw + x0] * (1 - kx) + E[y1 * bw + x1] * kx) * ky;
      const e2 = (E2[y0 * bw + x0] * (1 - kx) + E2[y0 * bw + x1] * kx) * (1 - ky) + (E2[y1 * bw + x0] * (1 - kx) + E2[y1 * bw + x1] * kx) * ky;
      if (e1 > 0.01 || e2 > 0.01) {
        const k1 = 1 - Math.exp(-e1 * 0.35 * gain), k2 = 1 - Math.exp(-e2 * 0.5 * gain);
        r += (255 - r) * k1 + 240 * k2; g += (250 - g) * k1 + 150 * k2; b += (235 - b) * k1 * 0.9 + 60 * k2;
      }
      const dx = x - cx, dy = y - cy;
      const vig = (1 - 0.55 * (dx * dx + dy * dy) * rr) * scan;
      o[i * 4] = r * vig; o[i * 4 + 1] = g * vig; o[i * 4 + 2] = b * vig; o[i * 4 + 3] = 255;
    }
  }
  const outC = mk(w, h), og = outC.getContext('2d');
  og.putImageData(out, 0, 0);
  if (!opt.bare) thermalHud(P, og, opt);
  return outC;
}
function readTemp(P, x, y, mode) {
  const w = P.w, raw = P.raw; let s = 0, n = 0, m = -1e9;
  const R = mode === 'max' ? 6 : 3;
  for (let j = -R; j <= R; j++) for (let i = -R; i <= R; i++) {
    const xx = clamp(Math.round(x + i), 0, P.w - 1), yy = clamp(Math.round(y + j), 0, P.h - 1);
    const t = raw[yy * w + xx]; s += t; n++; if (t > m) m = t;
  }
  return mode === 'max' ? m : s / n;
}
function thermalHud(P, g, opt) {
  const w = P.w, h = P.h;
  g.save();
  g.font = '500 17px ' + FONT; g.textBaseline = 'middle';
  if (!opt.noScale) {
  // scale bar
  const bx = w - 64, by = 120, bhh = h - 260;
  for (let i = 0; i < bhh; i++) { g.fillStyle = ironCss(60 - 36 * i / bhh); g.fillRect(bx, by + i, 12, 1); }
  g.strokeStyle = 'rgba(220,220,230,.5)'; g.lineWidth = 1; g.strokeRect(bx - .5, by - .5, 13, bhh + 1);
  g.fillStyle = 'rgba(225,228,235,.75)'; g.textAlign = 'right';
  for (const t of [60, 50, 40, 34.5, 30, 24]) {
    const yy = by + (60 - t) / 36 * bhh;
    g.fillRect(bx - 6, yy, 5, 1);
    g.fillText((t === 34.5 ? '34.5' : t) + '', bx - 10, yy);
  }
  }
  g.textAlign = 'left';
  g.font = '500 16px ' + FONT;
  g.fillStyle = 'rgba(225,228,235,.8)';
  g.fillText('热读 · 铁虹色板 24–60 °C', 34, 40);
  g.fillStyle = 'rgba(225,228,235,.45)';
  g.fillText('长波红外 · 雨衰减补偿', 34, 64);
  // readouts
  for (const r of P.reads) {
    let t = readTemp(P, r.x, r.y, r.mode);
    if (r.fixed != null) t = r.fixed;
    const txt = (r.fmt ? r.fmt(t) : t.toFixed(1) + ' °C');
    const s = r.size || 22;
    g.strokeStyle = 'rgba(240,244,250,.92)'; g.lineWidth = 1.5;
    g.beginPath();
    g.moveTo(r.x - s, r.y); g.lineTo(r.x - 6, r.y); g.moveTo(r.x + 6, r.y); g.lineTo(r.x + s, r.y);
    g.moveTo(r.x, r.y - s); g.lineTo(r.x, r.y - 6); g.moveTo(r.x, r.y + 6); g.lineTo(r.x, r.y + s);
    g.stroke();
    const lx = r.x + (r.dx == null ? 28 : r.dx), ly = r.y + (r.dy == null ? -26 : r.dy);
    g.font = '600 22px ' + FONT;
    const tw = g.measureText(txt).width;
    g.fillStyle = 'rgba(0,0,0,.55)'; g.fillRect(lx - 6, ly - 15, tw + 12, 30);
    g.fillStyle = '#f4f6fa'; g.fillText(txt, lx, ly);
    if (r.label) { g.font = '400 15px ' + FONT; g.fillStyle = 'rgba(230,232,238,.75)'; g.fillText(r.label, lx, ly + 26); }
  }
  g.restore();
  drawOverlays(P, g, true);
}

/* ===== visible post: bloom, grain, vignette ===== */
function finishVisible(P, opt) {
  opt = opt || {};
  const w = P.w, h = P.h, g = P.v;
  // bloom via low-res threshold
  const sw = Math.round(w / 4), sh = Math.round(h / 4);
  const sc = mk(sw, sh), sg = sc.getContext('2d', { willReadFrequently: true });
  sg.drawImage(P.V, 0, 0, sw, sh);
  const id = sg.getImageData(0, 0, sw, sh), d = id.data;
  const th = opt.bloomThreshold == null ? 150 : opt.bloomThreshold;
  const R = new Float32Array(sw * sh), G = new Float32Array(sw * sh), Bb = new Float32Array(sw * sh);
  for (let i = 0; i < sw * sh; i++) {
    const r = d[i * 4], gg = d[i * 4 + 1], b = d[i * 4 + 2];
    const l = Math.max(r, gg, b);
    const k = l > th ? (l - th) / (255 - th) : 0;
    R[i] = r * k; G[i] = gg * k; Bb[i] = b * k;
  }
  for (const A of [R, G, Bb]) { boxBlur(A, sw, sh, 5); boxBlur(A, sw, sh, 5); boxBlur(A, sw, sh, 3); }
  for (let i = 0; i < sw * sh; i++) { d[i * 4] = R[i]; d[i * 4 + 1] = G[i]; d[i * 4 + 2] = Bb[i]; d[i * 4 + 3] = 255; }
  sg.putImageData(id, 0, 0);
  g.save();
  g.globalCompositeOperation = 'lighter';
  g.globalAlpha = opt.bloom == null ? 0.9 : opt.bloom;
  g.imageSmoothingQuality = 'high';
  g.drawImage(sc, 0, 0, w, h);
  g.restore();
  // grain + vignette
  const im = g.getImageData(0, 0, w, h), o = im.data;
  let s = (opt.seed || 99) >>> 0;
  const amp = opt.grain == null ? 9 : opt.grain;
  const vig = opt.vignette == null ? 0.5 : opt.vignette;
  const cx = w / 2, cy = h / 2, rr = 1 / (cx * cx + cy * cy);
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const i = (y * w + x) * 4;
    s ^= s << 13; s ^= s >>> 17; s ^= s << 5;
    const n = ((s >>> 0) / 4294967296 - 0.5) * amp;
    const dx = x - cx, dy = y - cy;
    const v = 1 - vig * (dx * dx + dy * dy) * rr;
    o[i] = (o[i] + n) * v; o[i + 1] = (o[i + 1] + n) * v; o[i + 2] = (o[i + 2] + n) * v;
  }
  g.putImageData(im, 0, 0);
  drawOverlays(P, g, false);
  return P.V;
}

/* AR labels (「平」的 UI 声音) and the heroine's own amber handwriting */
function drawOverlays(P, g, thermal) {
  g.save();
  for (const L of P.labels) {
    if (L.only === 'vis' && thermal) continue;
    if (L.only === 'heat' && !thermal) continue;
    g.font = '300 ' + (L.size || 15) + 'px ' + FONT;
    g.textBaseline = 'middle';
    const tw = g.measureText(L.text).width;
    const x = L.x, y = L.y;
    if (L.ax != null) {
      g.strokeStyle = 'rgba(190,198,208,.55)'; g.lineWidth = 1;
      g.beginPath(); g.moveTo(L.ax, L.ay); g.lineTo(x - 4, y); g.stroke();
      g.fillStyle = 'rgba(200,206,214,.8)'; g.fillRect(L.ax - 1.5, L.ay - 1.5, 3, 3);
    }
    g.strokeStyle = 'rgba(190,198,208,.45)'; g.lineWidth = 1;
    g.strokeRect(x - 4.5, y - 11.5, tw + 13, 23);
    g.fillStyle = 'rgba(16,18,22,.35)'; g.fillRect(x - 4, y - 11, tw + 12, 22);
    g.fillStyle = 'rgba(212,218,226,.88)';
    g.fillText(L.text, x + 2, y + 0.5);
  }
  for (const N of P.notes) {
    if (N.only === 'vis' && thermal) continue;
    if (N.only === 'heat' && !thermal) continue;
    hand(g, N.text, N.x, N.y, N.size || 26, N.seed || 3, N.underline);
  }
  g.restore();
}
function hand(g, text, x, y, size, seed, underline) {
  const r = RNG(seed);
  g.save();
  g.fillStyle = '#ffb547';
  g.shadowColor = 'rgba(255,160,40,.55)'; g.shadowBlur = 8;
  let cx = x;
  for (const ch of text) {
    g.save();
    const fs = size * (0.92 + r() * 0.16);
    g.font = (r() < 0.5 ? '500 ' : '400 ') + fs.toFixed(1) + 'px ' + FONT;
    g.translate(cx, y + (r() - 0.5) * size * 0.12);
    g.rotate((r() - 0.5) * 0.16 - 0.05);
    g.transform(1, 0, -0.18, 1, 0, 0);
    g.fillText(ch, 0, 0);
    g.restore();
    cx += g.measureText(ch).width * (fs / 10) * 0 + fs * (/[\x00-\x7f]/.test(ch) ? 0.56 : 0.98);
  }
  if (underline) {
    g.strokeStyle = '#ffb547'; g.lineWidth = 2; g.lineCap = 'round';
    g.beginPath(); g.moveTo(x - 2, y + size * 0.28);
    g.bezierCurveTo(x + (cx - x) * 0.3, y + size * 0.36, x + (cx - x) * 0.7, y + size * 0.2, cx + 4, y + size * 0.32);
    g.stroke();
  }
  g.restore();
}
