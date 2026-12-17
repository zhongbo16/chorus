// Canvas-generated textures: facades, neon signs, screens, posters. No image assets needed.
import * as THREE from 'three';

export const FONT = '"PingFang SC","Hiragino Sans GB","Noto Sans CJK SC","Noto Sans SC","Microsoft YaHei",sans-serif';

export function rng(seed) {
  let s = (Math.imul(seed | 0, 2654435761) >>> 0) || 1;
  return () => { s ^= s << 13; s >>>= 0; s ^= s >>> 17; s ^= s << 5; s >>>= 0; return s / 4294967296; };
}

function cv(w, h) { const c = document.createElement('canvas'); c.width = w; c.height = h; return [c, c.getContext('2d')]; }
function tx(c) { const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 8; return t; }
function fit(g, text, weight, size, maxW) {
  let s = size;
  for (;;) { g.font = `${weight} ${s}px ${FONT}`; if (g.measureText(text).width <= maxW || s <= 10) return s; s -= 2; }
}

// Old HDB facade. Black = no emission; lit windows glow via emissiveMap.
export function windowTexture({ cols = 12, rows = 14, seed = 1, lit = 0.4, corridor = false } = {}) {
  const [c, g] = cv(512, 512);
  g.fillStyle = '#000'; g.fillRect(0, 0, 512, 512);
  const r = rng(seed), cw = 512 / cols, ch = 512 / rows;
  for (let y = 0; y < rows; y++) {
    if (corridor) {
      g.globalAlpha = 0.16; g.fillStyle = '#9fe8d8'; g.fillRect(0, y * ch + ch * 0.18, 512, ch * 0.57);
      g.globalAlpha = 1;
      for (let x = 0; x < cols; x++) {
        if (r() < 0.8) { g.fillStyle = '#eafff6'; g.fillRect(x * cw + cw * 0.38, y * ch + ch * 0.17, cw * 0.24, ch * 0.05); }
        if (r() < 0.22) { g.globalAlpha = 0.55; g.fillStyle = '#ffcf8a'; g.fillRect(x * cw + cw * 0.12, y * ch + ch * 0.3, cw * 0.2, ch * 0.42); g.globalAlpha = 1; }
      }
      g.fillStyle = '#000'; g.fillRect(0, y * ch + ch * 0.75, 512, ch * 0.25);
      continue;
    }
    for (let x = 0; x < cols; x++) {
      const v = r();
      let col = null;
      if (v < lit * 0.5) col = '#ffc677'; else if (v < lit * 0.82) col = '#e6f2ff'; else if (v < lit) col = '#62cfff';
      if (col) {
        g.globalAlpha = 0.35 + r() * 0.65; g.fillStyle = col;
        g.fillRect(x * cw + cw * 0.16, y * ch + ch * 0.22, cw * 0.68, ch * 0.5);
        if (r() < 0.4) { g.globalAlpha = 0.6; g.fillStyle = '#000'; g.fillRect(x * cw + cw * 0.16, y * ch + ch * 0.22, cw * 0.68, ch * (0.1 + r() * 0.3)); }
      }
      // AC compressor under some windows (shows up hot in thermal as texture detail only)
      if (r() < 0.15) { g.globalAlpha = 0.12; g.fillStyle = '#ffffff'; g.fillRect(x * cw + cw * 0.6, y * ch + ch * 0.78, cw * 0.25, ch * 0.12); }
    }
  }
  g.globalAlpha = 1;
  return tx(c);
}

// 托管新城: every window evenly lit, green sky-garden bands every few floors.
export function newtownTexture({ cols = 10, rows = 36, seed = 1 } = {}) {
  const [c, g] = cv(256, 1024);
  g.fillStyle = '#000'; g.fillRect(0, 0, 256, 1024);
  const r = rng(seed), cw = 256 / cols, ch = 1024 / rows;
  for (let y = 0; y < rows; y++) {
    if (y % 9 === 4) { g.fillStyle = '#2bd38a'; g.globalAlpha = 0.55; g.fillRect(0, y * ch, 256, ch); g.globalAlpha = 1; continue; }
    for (let x = 0; x < cols; x++) {
      g.globalAlpha = 0.55 + r() * 0.1; g.fillStyle = '#dfeeff';
      g.fillRect(x * cw + 2, y * ch + ch * 0.2, cw - 4, ch * 0.6);
    }
  }
  g.globalAlpha = 1;
  return tx(c);
}

export function neonSign(text, { color = '#ff4fa3', sub = '', w = 512, h = 140, size = 70 } = {}) {
  const [c, g] = cv(w, h);
  g.fillStyle = 'rgba(12,8,16,0.95)'; g.fillRect(0, 0, w, h);
  g.save(); g.strokeStyle = color; g.lineWidth = 5; g.shadowColor = color; g.shadowBlur = 16; g.strokeRect(9, 9, w - 18, h - 18); g.restore();
  g.textAlign = 'center'; g.textBaseline = 'middle';
  fit(g, text, 700, size, w * 0.86);
  const ty = sub ? h * 0.42 : h * 0.52;
  g.shadowColor = color; g.shadowBlur = 22; g.fillStyle = color; g.fillText(text, w / 2, ty);
  g.shadowBlur = 4; g.fillStyle = '#fff4fa'; g.fillText(text, w / 2, ty);
  if (sub) { fit(g, sub, 500, Math.round(size * 0.32), w * 0.86); g.shadowBlur = 8; g.fillStyle = color; g.fillText(sub, w / 2, h * 0.8); }
  return tx(c);
}

export function paintedText(main, small = 'BLK') {
  const [c, g] = cv(256, 256);
  g.clearRect(0, 0, 256, 256);
  g.textAlign = 'center'; g.textBaseline = 'middle'; g.fillStyle = '#e9eef5';
  g.font = `600 44px ${FONT}`; g.fillText(small, 128, 52);
  g.font = `800 150px ${FONT}`; g.fillText(main, 128, 160);
  return tx(c);
}

// lines: [{t, s, c, b}] text, size, color, bold
export function screenTexture(lines, { w = 512, h = 640, bg = '#0c1016', border = '#9aa6b2', pad = 34 } = {}) {
  const [c, g] = cv(w, h);
  g.fillStyle = bg; g.fillRect(0, 0, w, h);
  g.strokeStyle = border; g.lineWidth = 3; g.strokeRect(6, 6, w - 12, h - 12);
  g.textBaseline = 'top'; g.textAlign = 'left';
  let y = pad;
  for (const L of lines) {
    if (L.t === '---') { g.fillStyle = border; g.globalAlpha = 0.4; g.fillRect(pad, y + 6, w - pad * 2, 2); g.globalAlpha = 1; y += 20; continue; }
    const s = L.s ?? 28;
    fit(g, L.t, L.b ? 700 : 500, s, w - pad * 2);
    g.fillStyle = L.c ?? '#dfe6ee'; g.fillText(L.t, pad, y);
    y += s * 1.45;
  }
  return tx(c);
}

export function posterTexture({ title, sub, foot, c1 = '#f6f1e7', c2 = '#cfe9df', ink = '#36504a', accent = '#5b9c88' }) {
  const [c, g] = cv(1200, 320);
  const gr = g.createLinearGradient(0, 0, 1200, 320); gr.addColorStop(0, c1); gr.addColorStop(1, c2);
  g.fillStyle = gr; g.fillRect(0, 0, 1200, 320);
  g.fillStyle = 'rgba(255,214,150,0.65)'; g.beginPath(); g.arc(1030, 160, 110, 0, Math.PI * 2); g.fill();
  g.fillStyle = 'rgba(91,156,136,0.35)'; for (let i = 0; i < 5; i++) { g.beginPath(); g.ellipse(880 + i * 70, 300, 60, 120, 0, Math.PI, 0); g.fill(); }
  g.textBaseline = 'alphabetic'; g.textAlign = 'left';
  g.fillStyle = accent; g.font = `600 34px ${FONT}`; g.fillText(title, 60, 90);
  g.fillStyle = ink; g.font = `700 92px ${FONT}`; g.fillText(sub, 56, 200);
  g.fillStyle = ink; g.globalAlpha = 0.7; g.font = `500 26px ${FONT}`; g.fillText(foot, 60, 270); g.globalAlpha = 1;
  return tx(c);
}
