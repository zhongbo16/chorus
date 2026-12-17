'use strict';
/* ===================== 10 · 日出海堤 ===================== */
function scene10(P) {
  const W = P.w, VY = 470, VX = 800, F = 760, EYE = 1.75, SUNX = 690;
  const pr = (X, Y, z) => [VX + X * F / z, VY - (Y - EYE) * F / z];
  sky(P, 0, VY + 2, [[0, '#18223c'], [0.4, '#3c4566'], [0.66, '#86707f'], [0.86, '#d8977a'], [1, '#f6c48e']], -20, 22);
  clouds(P, { n: 26, y0: 170, y1: 390, r0: 140, r1: 360, a: 0.16, lowCol: '#f0a07a', highCol: '#5a5070' });
  glow(P, SUNX, VY + 8, 560, '#ffb978', 0.42, 0, 0.42);
  glow(P, SUNX, VY + 6, 110, '#fff0c8', 0.75, 0, 0.45);
  // far north shore, faint and quiet
  P.do((g, H) => {
    g.fillStyle = H ? tc(28) : '#86707c';
    g.beginPath(); g.moveTo(1040, VY); g.lineTo(1050, VY - 6); g.lineTo(1250, VY - 8); g.lineTo(1260, VY - 15); g.lineTo(1350, VY - 15); g.lineTo(1360, VY - 6); g.lineTo(1600, VY - 5); g.lineTo(1600, VY); g.fill();
    for (const x of [1290, 1306, 1322]) g.fillRect(x - 1.2, VY - 52, 2.4, 38);
  });
  // calm water reflecting the dawn
  P.do((g, H) => { g.fillStyle = H ? lgrad(g, H, 0, VY, 0, 600, [[0, '', 29.8], [1, '', 30.2]]) : lgrad(g, H, 0, VY, 0, 600, [[0, '#cf9a7e'], [0.4, '#7a6478'], [1, '#3a3a52']]); g.fillRect(0, VY, W, 600 - VY); });
  reflect(P, VY, 590, { alpha: 0.5, heatAlpha: 0, jitter: 2, stretch: 1.6, puddles: 0, base: 0.8, seed: 31, fall: 0.6 });
  glitter(P, SUNX, VY + 3, 580, 120, '#ffe2b0', 0.8);
  // seawall: parapet runs across the frame at z = 15
  const ZP = 15;
  P.do((g, H) => {
    const t = pr(0, 1.0, ZP)[1], b = pr(0, 0, ZP)[1];
    g.fillStyle = H ? tc(29.2) : lgrad(g, H, 0, t, 0, b, [[0, '#6a5a64'], [1, '#3a3240']]);
    g.fillRect(0, t, W, b - t);
    g.fillStyle = H ? tc(29.2) : 'rgba(255,200,160,.5)'; g.fillRect(0, t, W, 1.5);
    g.fillStyle = H ? tc(28.6) : lgrad(g, H, 0, b, 0, 900, [[0, '#3c3442'], [1, '#1c1a24']]);
    g.fillRect(0, b, W, 900 - b);
    g.strokeStyle = H ? tc(29.3) : 'rgba(255,220,200,.05)'; g.lineWidth = 1;
    for (let z = 2; z < ZP; z *= 1.12) { const y = pr(0, 0, z)[1]; g.beginPath(); g.moveTo(0, y); g.lineTo(W, y); g.stroke(); }
  });
  // crowd + pillars, sorted far to near
  const R = RNG(1010), items = [];
  // pillars are 60 m apart, so only one (the fifth) falls inside this view
  items.push({ type: 'pillar', z: ZP + 0.2, X: 4.1 });
  for (let i = 0; i < 460; i++) {
    const z = 5.2 + Math.pow(R(), 0.6) * (ZP - 6);
    const half = (VX + 60) * z / F;
    const X = R.range(-half, half);
    items.push({ type: 'p', z, X, h: R.range(1.5, 1.86), kid: R() < 0.07, wide: R.range(0.9, 1.22), lean: R.gauss() * 0.025,
      col: R.pick(['#15141c', '#18161e', '#1c1820', '#14161e', '#1e1a1c', '#161820']), hair: R.pick(['short', 'bob', 'pony', 'bun', 'grey', 'long', 'short']),
      arm: R.range(0.03, 0.16), sh: false, seed: R() });
  }
  items.sort((a, b) => b.z - a.z);
  for (const it of items) {
    const s = F / it.z;
    if (it.type === 'pillar') {
      const f1 = pr(it.X - 0.32, 2.7, it.z), f3 = pr(it.X + 0.32, 0, it.z);
      P.do((g, H) => {
        g.fillStyle = H ? tc(28.2) : lgrad(g, H, f1[0], 0, f3[0], 0, [[0, '#9a7a70'], [0.3, '#4e4050'], [1, '#2e2834']]);
        g.fillRect(f1[0], f1[1], f3[0] - f1[0], f3[1] - f1[1]);
        g.fillStyle = H ? tc(28.4) : 'rgba(255,250,240,.9)';
        g.fillRect((f1[0] + f3[0]) / 2 - 0.8, f1[1] + (f3[1] - f1[1]) * 0.08, 1.6, (f3[1] - f1[1]) * 0.55);
      });
      continue;
    }
    const [px, py] = pr(it.X, 0, it.z);
    const hh = it.h * s * (it.kid ? 0.6 : 1);
    figure(P, { x: px, y: py, h: hh, view: 'back', top: { c: it.col, t: 30.8 }, legs: { c: '#16151d', t: 30.2 }, skin: { c: '#3a2e34' }, hair: { style: it.hair, c: '#121018', t: 33 },
      wide: it.wide, lean: it.lean, armL: it.arm, armR: it.arm * 0.8, rim: { c: 'rgba(255,184,120,.7)', dx: -Math.max(0.7, hh * 0.006), dy: -Math.max(0.6, hh * 0.006) },
      extra: it.sh ? (g, H) => { // a child on the shoulders
        g.fillStyle = H ? tc(32.5) : it.col; g.beginPath(); g.ellipse(0, -1.12, 0.07, 0.11, 0, 0, 7); g.fill();
        g.fillStyle = H ? tc(34.5) : '#121018'; g.beginPath(); g.arc(0, -1.27, 0.045, 0, 7); g.fill();
        g.strokeStyle = H ? tc(31) : '#16151d'; g.lineWidth = 0.03; g.beginPath(); g.moveTo(-0.05, -1.04); g.lineTo(-0.1, -0.92); g.moveTo(0.05, -1.04); g.lineTo(0.1, -0.92); g.stroke(); } : null });
  }
  // the heroine: just another person in the crowd, near, slightly apart
  const hp = pr(0.9, 0, 4.3), hh0 = 1.68 * F / 4.3;
  figure(P, { x: hp[0], y: hp[1], h: hh0, view: 'back', coat: { c: '#0d0d12', t: 31.5, hem: -0.43, hood: 'down' }, top: { c: '#0d0d12' }, legs: { c: '#121218' }, skin: { c: '#3a2e34' },
    hair: { style: 'bob', c: '#08080a', t: 33.5 }, armL: 0.05, armR: 0.05, rim: { c: 'rgba(255,190,120,.85)', dx: -2.5, dy: -1.5 } });
  P.do((g, H) => { if (H) { g.fillStyle = tc(38); g.beginPath(); g.arc(hp[0] + hh0 * 0.04, hp[1] - hh0 * 0.925, 3, 0, 7); g.fill(); } });
  haze(P, VY - 40, 900, '#ffb890', 0.0, 0.04, null);
  P.labels.push({ text: '人群聚集 · 已解读', x: 1060, y: 300, ax: 1030, ay: 440, size: 14 });
  P.reads.push({ x: hp[0], y: hp[1] - hh0 * 0.87, mode: 'max', label: '其中一个人', dx: 40, dy: -40 });
}
