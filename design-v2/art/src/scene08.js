'use strict';
/* ===================== 8 · 机器珊瑚与北岸 ===================== */
function coral(P, o) {
  // topology-optimised branching structure: thick root, smooth tapering limbs, cross-braces
  const R = RNG(o.seed);
  const limbs = [], nodes = [];
  function grow(x, y, ang, len, wd, d) {
    const ex = x + Math.cos(ang) * len, ey = y + Math.sin(ang) * len;
    const cx = (x + ex) / 2 + R.gauss() * len * 0.15, cy = (y + ey) / 2 + R.gauss() * len * 0.1;
    limbs.push([x, y, cx, cy, ex, ey, wd, wd * 0.72]);
    nodes.push([ex, ey, wd * 0.55, d]);
    if (d >= o.depth) return;
    const n = d < 2 ? 3 : 2;
    for (let i = 0; i < n; i++) {
      const a = ang + (i - (n - 1) / 2) * R.range(0.55, 0.85) + R.gauss() * 0.1;
      grow(ex, ey, a, len * R.range(0.62, 0.76), wd * 0.62, d + 1);
    }
  }
  for (const r of o.roots) grow(o.x + r[0] * o.s, o.y, -Math.PI / 2 + r[1], o.s * r[2], o.s * r[3], 0);
  const braces = [];
  for (let i = 0; i < nodes.length; i++) for (let j = i + 1; j < nodes.length; j++) {
    const a = nodes[i], b = nodes[j];
    if (a[3] === b[3] && a[3] >= 1 && Math.hypot(a[0] - b[0], a[1] - b[1]) < o.s * 0.3 && R() < 0.4) braces.push([a, b]);
  }
  const drawAll = (g, H, col, dx, dy) => {
    g.strokeStyle = col; g.fillStyle = col; g.lineCap = 'round';
    for (const [x0, y0, cx, cy, x1, y1, w0, w1] of limbs) {
      const n = 6; for (let i = 0; i < n; i++) {
        const t0 = i / n, t1 = (i + 1) / n;
        const p = t => [(1 - t) * (1 - t) * x0 + 2 * (1 - t) * t * cx + t * t * x1, (1 - t) * (1 - t) * y0 + 2 * (1 - t) * t * cy + t * t * y1];
        const a = p(t0), b = p(t1);
        g.lineWidth = lerp(w0, w1, (t0 + t1) / 2);
        g.beginPath(); g.moveTo(a[0] + dx, a[1] + dy); g.lineTo(b[0] + dx, b[1] + dy); g.stroke();
      }
    }
    for (const [a, b] of braces) { g.lineWidth = Math.max(1.2, a[2] * 0.5); g.beginPath(); g.moveTo(a[0] + dx, a[1] + dy); g.quadraticCurveTo((a[0] + b[0]) / 2 + dx, (a[1] + b[1]) / 2 + 10 + dy, b[0] + dx, b[1] + dy); g.stroke(); }
    for (const [x, y, r] of nodes) { g.beginPath(); g.arc(x + dx, y + dy, r * 1.05, 0, 7); g.fill(); }
  };
  P.do((g0, H) => {
    const L = mk(P.w, P.h), g = L.getContext('2d');
    if (!H) { g.save(); g.globalAlpha = 0.25; g.translate(0, o.y * 2); g.scale(1, -1); drawAll(g, H, '#2a3844', 0, 0); g.restore(); }
    drawAll(g, H, H ? tc(30.6) : '#1c232c', o.s * 0.01, 0);           // shadow side
    drawAll(g, H, H ? tc(30.8) : '#3c4852', 0, 0);                    // body
    if (!H) {
      g.save(); g.globalCompositeOperation = 'source-atop';
      g.save(); g.globalAlpha = 0.22; g.translate(o.s * 0.008, -o.s * 0.004); g.globalCompositeOperation = 'source-atop'; drawAll(g, H, '#7fd8e0', o.s * 0.006, -o.s * 0.003); g.restore();
      g.fillStyle = 'rgba(28,52,46,.85)'; g.fillRect(o.x - o.s * 2, o.y - o.s * 0.16, o.s * 4, o.s * 0.16); // wet, algae-dark tide band
      g.restore();
    } else {
      for (const [x, y, r, d] of nodes) if (d >= 1) { g.fillStyle = tc(33); g.beginPath(); g.arc(x, y, r * 0.5, 0, 7); g.fill(); }
    }
    g0.drawImage(L, 0, 0);
  });
  // version mark and service lights
  P.vis(g => {
    const fs = Math.round(o.s * 0.075), tx = o.x + o.verDx * o.s, ty = o.y - o.s * 0.3;
    g.font = '600 ' + fs + 'px ' + FONT; g.textAlign = 'center'; g.textBaseline = 'middle';
    g.fillStyle = 'rgba(20,26,32,.75)'; g.fillText(o.ver, tx + 1, ty + 1);
    g.fillStyle = 'rgba(200,214,222,.8)'; g.fillText(o.ver, tx, ty);
  });
  const R2 = RNG(o.seed + 9);
  for (const [x, y, r, d] of nodes) if (d >= 2 && R2() < 0.45) {
    P.do((g, H) => { g.fillStyle = H ? tc(34) : '#9ff6ff'; g.beginPath(); g.arc(x, y, Math.max(1.2, r * 0.35), 0, 7); g.fill(); });
    glow(P, x, y, Math.max(10, r * 5), '#5cf2ff', 0.45, 0);
  }
}
function scene08(P) {
  const W = P.w, VY = 470;
  sky(P, 0, VY + 2, [[0, '#04070f'], [0.6, '#0e1626'], [1, '#22304a']], -20, 24);
  P.vis((g, H, R) => { for (let i = 0; i < 420; i++) { g.fillStyle = 'rgba(230,236,255,' + (R() * 0.6).toFixed(2) + ')'; g.fillRect(R() * W, R() * 330, R() < 0.1 ? 1.6 : 1, R() < 0.1 ? 1.6 : 1); } });
  clouds(P, { n: 16, y0: 120, y1: 380, r0: 160, r1: 340, a: 0.14, lowCol: '#3a4660', highCol: '#2a3450' });
  // new moon, spring tide: no moon, no moonlight
  // the north shore: "desalination plant" with stacks
  const stx = [880, 930, 980];
  P.do((g, H) => {
    g.fillStyle = H ? tc(32) : '#0c1018';
    g.beginPath(); g.moveTo(560, VY); g.lineTo(600, VY - 12); g.lineTo(760, VY - 14); g.lineTo(770, VY - 40); g.lineTo(1080, VY - 40); g.lineTo(1090, VY - 18); g.lineTo(1300, VY - 16); g.lineTo(1340, VY); g.fill();
    g.fillStyle = H ? tc(46) : '#121722'; g.fillRect(770, VY - 40, 310, 38);
    g.fillStyle = H ? tc(41) : '#101420'; g.fillRect(1090, VY - 18, 210, 16);
    for (const x of stx) { g.fillStyle = H ? tc(44) : '#141924'; g.fillRect(x - 5, VY - 190, 10, 152); }
    if (H) for (let i = 0; i < 30; i++) { g.fillStyle = tc(34); g.fillRect(780 + i * 10, VY - 22, 1.6, 1.6); }
    
  });
  P.vis(g => { g.fillStyle = '#ff5a4a'; g.beginPath(); g.arc(stx[1], VY - 192, 2.2, 0, 7); g.fill(); });
  glow(P, stx[1], VY - 192, 22, '#ff5a4a', 0.8, 0);
  // exhaust plume (visible: unlit smoke; thermal: hot gas column)
  P.do((g, H, R) => {
    for (const sx of stx) for (let i = 0; i < 46; i++) {
      const k = i / 46, x = sx - k * 330 - k * k * 120 + R.gauss() * 6, y = VY - 196 - k * 120 + k * k * 40, r = 6 + k * 46;
      const gr = g.createRadialGradient(x, y, 0, x, y, r);
      if (H) { const t = lerp(150, 36, Math.pow(k, 0.45)); gr.addColorStop(0, tc(t, 0.55 * (1 - k * 0.6))); gr.addColorStop(1, tc(t, 0)); }
      else { gr.addColorStop(0, 'rgba(120,130,150,' + (0.06 * (1 - k * 0.8)).toFixed(3) + ')'); gr.addColorStop(1, 'rgba(120,130,150,0)'); }
      g.fillStyle = gr; g.beginPath(); g.arc(x, y, r, 0, 7); g.fill();
    }
  });
  P.heat(g => { g.fillStyle = tc(312); for (const x of stx) g.fillRect(x - 4, VY - 194, 8, 5); });
  haze(P, VY - 60, VY + 4, '#1a2234', 0.0, 0.35, null);
  // water
  P.do((g, H) => {
    g.fillStyle = H ? lgrad(g, H, 0, VY, 0, 900, [[0, '', 29.6], [1, '', 30.2]]) : lgrad(g, H, 0, VY, 0, 900, [[0, '#1a2434'], [1, '#070b12']]);
    g.fillRect(0, VY, W, 900 - VY);
  });
  reflect(P, VY, 900, { alpha: 0.55, heatAlpha: 0, jitter: 5, stretch: 1, puddles: 0, base: 0.75, seed: 21, fall: 0.8 });
  
  // the warm tongue from the outfall, spreading toward us
  P.heat((g, H, R) => {
    for (let i = 0; i < 60; i++) {
      const k = i / 59;
      const x = 980 - 220 * k - 120 * k * k + Math.sin(k * 5) * 25, y = VY + 2 + 330 * k * k + 40 * k;
      const rx = 30 + 300 * k, ry = 4 + 40 * k;
      const t = lerp(44, 32, Math.pow(k, 0.7));
      const gr = g.createRadialGradient(x, y, 0, x, y, rx);
      gr.addColorStop(0, tc(t, 0.5)); gr.addColorStop(0.6, tc(t, 0.25)); gr.addColorStop(1, tc(t, 0));
      g.save(); g.translate(x, y); g.scale(1, ry / rx); g.translate(-x, -y); g.fillStyle = gr; g.beginPath(); g.arc(x, y, rx, 0, 7); g.fill(); g.restore();
    }
  });
  // faint vapour over the warm water
  P.vis((g, H, R) => { for (let i = 0; i < 40; i++) { const x = R.range(760, 1100), y = R.range(VY + 4, VY + 90), r = R.range(30, 90); const gr = g.createRadialGradient(x, y, 0, x, y, r); gr.addColorStop(0, 'rgba(170,185,210,.05)'); gr.addColorStop(1, 'rgba(170,185,210,0)'); g.fillStyle = gr; g.save(); g.translate(x, y); g.scale(1, 0.3); g.translate(-x, -y); g.beginPath(); g.arc(x, y, r, 0, 7); g.fill(); g.restore(); } });
  // exposed tidal flats with wet sheen
  P.do((g, H, R) => {
    for (const [x, y, rx, ry] of [[260, 700, 420, 34], [820, 610, 260, 16], [1300, 760, 380, 30], [560, 560, 160, 8]]) {
      g.fillStyle = H ? tc(29.4) : 'rgba(18,22,26,.7)'; g.beginPath(); g.ellipse(x, y, rx, ry * 0.5, 0, 0, 7); g.fill();
      if (!H) { g.strokeStyle = 'rgba(190,205,230,.18)'; g.lineWidth = 1.5; g.beginPath(); g.ellipse(x, y, rx, ry * 0.5, 0, Math.PI * 1.05, Math.PI * 1.95); g.stroke(); }
    }
  });
  // coral structures: small far, medium right, big left foreground
  coral(P, { x: 640, y: 560, s: 90, seed: 81, depth: 3, roots: [[-0.1, -0.1, 0.35, 0.05], [0.1, 0.15, 0.3, 0.045]], ver: 'v5', verDx: 0 });
  coral(P, { x: 1290, y: 700, s: 240, seed: 82, depth: 4, roots: [[-0.2, -0.25, 0.34, 0.055], [0.02, 0.02, 0.4, 0.065], [0.22, 0.3, 0.3, 0.05]], ver: 'v9', verDx: 0.02 });
  coral(P, { x: 290, y: 800, s: 380, seed: 83, depth: 4, roots: [[-0.22, -0.3, 0.32, 0.055], [0, -0.02, 0.4, 0.07], [0.2, 0.32, 0.3, 0.055]], ver: 'v7', verDx: -0.02 });
  crabBot(P, { x: 1180, y: 640, s: 80, eye: 'cyan', ver: 'v9.3' });
  haze(P, VY, 900, '#0a1018', 0, 0.12, null);
  P.reads.push({ x: 930, y: VY - 191, mode: 'max', fmt: t => t.toFixed(0) + ' °C ±40', label: '烟囱口', dx: 30, dy: -60 });
  P.notes.push({ text: '水是热的。从这里出来。', x: 420, y: 560, size: 28, seed: 21, only: 'heat', underline: true });
  P.labels.push({ text: '淡化厂 · 余热利用 · 合规 ✓', x: 1040, y: 520, ax: 1000, ay: 470, size: 13, only: 'vis' });
}
