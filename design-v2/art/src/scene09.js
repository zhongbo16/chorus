'use strict';
/* ===================== 9 · 排练厅 ===================== */
function scene09(P) {
  const W = P.w, F = 600, VX = 800, VY = 400, EYE = 5.2;
  const pr = (X, Y, z) => [VX + X * F / z, VY - (Y - EYE) * F / z];
  const HX = 20, CEIL = 27, BACK = 46, Z0 = 16, ROWS = 12, RD = 1.7, RH = 1.15;
  const rowZ = (k, X) => Z0 + k * RD - X * X / 95;          // gentle arc: risers curve around the podium
  const aisles = [-9, 0, 9], AW = 0.9;
  const inAisle = X => aisles.some(a => Math.abs(X - a) < AW);
  const quad = (g, a, b, c, d) => { g.beginPath(); g.moveTo(a[0], a[1]); g.lineTo(b[0], b[1]); g.lineTo(c[0], c[1]); g.lineTo(d[0], d[1]); g.closePath(); g.fill(); };
  P.do((g, H) => { g.fillStyle = H ? tc(27.5) : '#030406'; g.fillRect(0, 0, W, 900); });
  // back wall + ceiling + side walls (warm air pools under the roof in thermal)
  P.do((g, H) => {
    const bl = pr(-HX, 0, BACK), br = pr(HX, 0, BACK), tl = pr(-HX, CEIL, BACK), tr = pr(HX, CEIL, BACK);
    g.fillStyle = H ? tc(29) : '#07090c'; quad(g, tl, tr, br, bl);
    const n1 = pr(-HX, CEIL, 3), n2 = pr(HX, CEIL, 3);
    g.fillStyle = H ? lgrad(g, H, 0, n1[1], 0, tl[1], [[0, '', 31], [1, '', 32.5]]) : lgrad(g, H, 0, n1[1], 0, tl[1], [[0, '#020304'], [1, '#0a0d12']]);
    quad(g, n1, n2, tr, tl);
    for (const s of [-1, 1]) {
      const a = pr(s * HX, CEIL, 3), b = pr(s * HX, CEIL, BACK), c = pr(s * HX, 0, BACK), d = pr(s * HX, 0, 3);
      g.fillStyle = H ? tc(28) : lgrad(g, H, a[0], 0, b[0], 0, [[0, '#050608'], [1, '#0b0e13']]); quad(g, a, b, c, d);
      for (let z = 5; z < BACK; z += 4) {
        const p = pr(s * (HX - 0.01), CEIL, z), q = pr(s * (HX - 0.01), 0, z), p2 = pr(s * (HX - 0.01), CEIL, z + 0.8), q2 = pr(s * (HX - 0.01), 0, z + 0.8);
        g.fillStyle = H ? tc(28.2) : 'rgba(40,52,62,.35)'; quad(g, p, p2, q2, q);
      }
    }
  });
  // roof trusses spanning the hall, fading into darkness
  P.do((g, H) => {
    for (let z = 4; z < BACK; z += 4) {
      const fade = Math.exp(-z / 22);
      g.strokeStyle = H ? tc(32) : 'rgba(120,145,170,' + (0.32 * fade + 0.12).toFixed(3) + ')';
      g.lineWidth = clamp(40 / z, 0.6, 5);
      const top = CEIL - 0.3, bot = CEIL - 2.4;
      g.beginPath();
      const a = pr(-HX, top, z), b = pr(HX, top, z), c = pr(-HX, bot, z), d = pr(HX, bot, z);
      g.moveTo(a[0], a[1]); g.lineTo(b[0], b[1]); g.moveTo(c[0], c[1]); g.lineTo(d[0], d[1]);
      for (let i = 0; i <= 18; i++) { const X = -HX + i * (2 * HX / 18), X2 = X + 2 * HX / 18; const p = pr(X, i % 2 ? top : bot, z), q = pr(Math.min(X2, HX), i % 2 ? bot : top, z); g.moveTo(p[0], p[1]); g.lineTo(q[0], q[1]); }
      g.stroke();
    }
    if (!H) { const a = pr(-0.6, CEIL, 9), b = pr(0.6, CEIL, 9), c = pr(0.6, CEIL, 11), d = pr(-0.6, CEIL, 11); g.fillStyle = '#cfe4f5'; quad(g, a, b, c, d); }
  });
  // risers, racks and aisles, far rows first
  const R0 = RNG(909);
  for (let k = ROWS - 1; k >= 0; k--) {
    const yTop = (k + 1) * RH;
    P.do((g, H) => {
      const top = [], front = [], foot = [];
      for (let X = -HX + 0.2; X <= HX - 0.2; X += 0.5) { top.push(pr(X, yTop, rowZ(k, X) + RD)); front.push(pr(X, yTop, rowZ(k, X))); foot.push(pr(X, yTop - RH, rowZ(k, X))); }
      g.fillStyle = H ? tc(29) : '#101318';
      g.beginPath(); top.forEach((p, i) => i ? g.lineTo(p[0], p[1]) : g.moveTo(p[0], p[1])); for (let i = front.length - 1; i >= 0; i--) g.lineTo(front[i][0], front[i][1]); g.fill();
      g.fillStyle = H ? tc(28.5) : '#07080b';
      g.beginPath(); front.forEach((p, i) => i ? g.lineTo(p[0], p[1]) : g.moveTo(p[0], p[1])); for (let i = foot.length - 1; i >= 0; i--) g.lineTo(foot[i][0], foot[i][1]); g.fill();
      if (!H) { g.strokeStyle = 'rgba(140,170,190,.18)'; g.lineWidth = 1; g.beginPath(); front.forEach((p, i) => i ? g.lineTo(p[0], p[1]) : g.moveTo(p[0], p[1])); g.stroke(); }
    });
    const racks = [];
    for (let X = -HX + 0.9; X <= HX - 1.4; X += 0.82) if (!inAisle(X) && !inAisle(X + 0.6)) racks.push(X);
    racks.sort((a, b) => rowZ(k, b) - rowZ(k, a));
    for (const X of racks) {
      const z = rowZ(k, X) + 0.5, a = pr(X, yTop + 2.0, z), b = pr(X + 0.6, yTop, z);
      const w = b[0] - a[0], h = b[1] - a[1];
      P.do((g, H) => {
        g.fillStyle = H ? tc(38.5) : '#0b0e12'; g.fillRect(a[0], a[1], w, h);
        if (!H) { g.fillStyle = 'rgba(150,180,200,.08)'; g.fillRect(a[0], a[1], Math.max(1, w * 0.08), h); }
        const U = 42, step = h / U;   // one indicator light per rack unit
        for (let u = 0; u < U; u++) {
          const q = R0();
          if (q < 0.12) continue;
          g.fillStyle = H ? tc(39) : (q < 0.78 ? '#ffe2a8' : q < 0.95 ? '#8ff0ff' : '#ffb238');
          g.globalAlpha = H ? 1 : 0.55 + 0.45 * R0();
          g.fillRect(a[0] + w * 0.68, a[1] + u * step + step * 0.3, Math.max(0.8, w * 0.14), Math.max(0.6, step * 0.45));
        }
        g.globalAlpha = 1;
      });
    }
    for (const ax of aisles) P.do((g, H) => {
      const z = rowZ(k, ax);
      for (let s = 0; s < 2; s++) {
        const y = yTop - RH + (s + 1) * RH / 2, zz = z + s * RD / 2;
        const a = pr(ax - AW, y, zz), b = pr(ax + AW, y, zz), c = pr(ax + AW, y, zz + RD / 2), d = pr(ax - AW, y, zz + RD / 2);
        g.fillStyle = H ? tc(28.5) : (s ? '#1a1e24' : '#14181d'); quad(g, a, b, c, d);
        if (!H) { g.strokeStyle = 'rgba(230,200,120,.35)'; g.lineWidth = 1; g.beginPath(); g.moveTo(a[0], a[1]); g.lineTo(b[0], b[1]); g.stroke(); }
      }
      for (const sx of [-1, 1]) {
        const p = pr(ax + sx * AW, yTop - RH + 1.0, z), q = pr(ax + sx * AW, yTop + 1.0, z + RD), p0 = pr(ax + sx * AW, yTop - RH, z);
        g.strokeStyle = H ? tc(28.5) : 'rgba(180,190,200,.45)'; g.lineWidth = clamp(24 / z, 0.6, 2);
        g.beginPath(); g.moveTo(p[0], p[1]); g.lineTo(q[0], q[1]); g.moveTo(p0[0], p0[1]); g.lineTo(p[0], p[1]); g.stroke();
      }
    });
  }
  for (const ax of aisles) for (let k = 0; k < ROWS; k++) { const p = pr(ax, k * RH + 0.02, rowZ(k, ax) + 0.05); glow(P, p[0], p[1], 6, '#9fe8ff', 0.5, 0); }
  // a vomitory doorway in the front of the risers: a human-height frame for scale
  {
    const zf = rowZ(0, -14) - 0.05, X0 = -15.4, X1 = -12.6;
    const w1 = pr(X0, 2.9, zf), w2 = pr(X1, 0, zf), d1 = pr(-14.6, 2.3, zf - 0.01), d2 = pr(-13.4, 0, zf - 0.01);
    P.do((g, H) => {
      g.fillStyle = H ? tc(28.6) : '#15181d'; g.fillRect(w1[0], w1[1], w2[0] - w1[0], w2[1] - w1[1]);
      g.fillStyle = H ? tc(28) : lgrad(g, H, 0, d1[1], 0, d2[1], [[0, '#6f8f7e'], [1, '#c8dccd']]); g.fillRect(d1[0], d1[1], d2[0] - d1[0], d2[1] - d1[1]);
      g.strokeStyle = H ? tc(28.6) : '#2a2e33'; g.lineWidth = 2; g.strokeRect(d1[0], d1[1], d2[0] - d1[0], d2[1] - d1[1]);
      const s1 = pr(-14.4, 2.75, zf - 0.02), s2 = pr(-13.6, 2.45, zf - 0.02);
      g.fillStyle = H ? tc(28.5) : '#3ed27a'; g.fillRect(s1[0], s1[1], s2[0] - s1[0], s2[1] - s1[1]);
    });
    glow(P, (d1[0] + d2[0]) / 2, (d1[1] + d2[1]) / 2, 90, '#9fe0b8', 0.25, 0);
    P.labels.push({ text: '门高 2.3 m', x: d1[0] - 120, y: d1[1] - 40, ax: d1[0] + 2, ay: d1[1] + 2, size: 12, only: 'vis' });
  }
  // hall floor in front of the risers
  P.do((g, H) => {
    const a = pr(-HX, 0, 3), b = pr(HX, 0, 3), c = pr(HX, 0, Z0), d = pr(-HX, 0, Z0);
    g.fillStyle = H ? tc(27.5) : lgrad(g, H, 0, d[1], 0, 900, [[0, '#0a0c10'], [1, '#121519']]);
    quad(g, a, b, c, d);
    if (!H) { g.strokeStyle = 'rgba(255,255,255,.03)'; g.lineWidth = 1; for (let X = -24; X <= 24; X += 3) { const p = pr(X, 0, 3.5), q = pr(X, 0, Z0); g.beginPath(); g.moveTo(p[0], p[1]); g.lineTo(q[0], q[1]); g.stroke(); } }
  });
  // the single light: a cold shaft from the roof slot onto the empty podium
  const PZ = 10;
  {
    const t1 = pr(-0.6, CEIL, PZ), t2 = pr(0.6, CEIL, PZ), b1 = pr(-1.8, 0, PZ), b2 = pr(1.8, 0, PZ);
    P.vis(g => {
      g.globalCompositeOperation = 'lighter';
      const gr = g.createLinearGradient(0, t1[1], 0, b1[1]);
      gr.addColorStop(0, 'rgba(150,180,210,.03)'); gr.addColorStop(1, 'rgba(170,200,230,.09)');
      g.fillStyle = gr; g.beginPath(); g.moveTo(t1[0], t1[1]); g.lineTo(t2[0], t2[1]); g.lineTo(b2[0] + 30, b2[1]); g.lineTo(b1[0] - 30, b1[1]); g.fill();
    });
  }
  P.do((g, H) => {
    const c = pr(0, 0, PZ), r = 1.8 * F / PZ;
    g.fillStyle = H ? tc(27.2) : '#20252c'; g.beginPath(); g.ellipse(c[0], c[1] + 6, r, r * 0.22, 0, 0, 7); g.fill();
    g.fillStyle = H ? tc(27.4) : '#6a7480'; g.beginPath(); g.ellipse(c[0], c[1], r, r * 0.22, 0, 0, 7); g.fill();
    const s = pr(0, 1.1, PZ), s0 = pr(0, 0.05, PZ);
    g.fillStyle = H ? tc(27.4) : '#8a939d'; g.fillRect(s[0] - 2, s[1], 4, s0[1] - s[1]);
    g.beginPath(); g.moveTo(s[0] - 26, s[1] - 10); g.lineTo(s[0] + 26, s[1] - 10); g.lineTo(s[0] + 20, s[1] + 4); g.lineTo(s[0] - 20, s[1] + 4); g.fill();
  });
  { const c = pr(0, 0, PZ); glow(P, c[0], c[1], 170, '#cfe4f5', 0.22, 0, 0.3); }
  // the single console and the one human (seen from behind, facing the risers)
  const kp = pr(4.6, 0, 7.4), ks = F / 7.4;
  P.do((g, H) => {
    g.fillStyle = H ? tc(31) : '#1a1e24'; g.fillRect(kp[0] - 0.8 * ks, kp[1] - 0.9 * ks, 1.6 * ks, 0.9 * ks);
    g.fillStyle = H ? tc(33) : '#2a3038'; g.fillRect(kp[0] - 0.7 * ks, kp[1] - 1.35 * ks, 1.4 * ks, 0.42 * ks);
  });
  glow(P, kp[0], kp[1] - 1.4 * ks, 2.2 * ks, '#9fe8ff', 0.2, 0);
  const hp = pr(4.6, 0, 6.6), hh = 1.68 * F / 6.6;
  figure(P, { x: hp[0], y: hp[1], h: hh, view: 'back', coat: { c: '#0a0b0d', t: 31.5, hem: -0.43, hood: 'down' }, top: { c: '#0c0d10' }, legs: { c: '#121317' }, hair: { style: 'bob', c: '#060607', t: 33.5 },
    armL: 0.25, foreL: -0.4, armR: 0.3, foreR: -0.5, rim: { c: 'rgba(160,230,255,.6)', dx: 0, dy: -1.6 } });
  haze(P, 0, 420, '#000000', 0.25, 0, null);
  P.labels.push({ text: '模拟个体 5,000 · 排练中 · 正常', x: 1120, y: 120, ax: 1060, ay: 250, size: 14 });
  { const s = pr(0, 1.1, PZ); P.labels.push({ text: '指挥席 · 空', x: s[0] + 60, y: s[1] - 60, ax: s[0], ay: s[1] - 10, size: 13, only: 'vis' }); }
  P.reads.push({ x: hp[0], y: hp[1] - hh * 0.86, mode: 'max', label: '唯一的真人 · 比机柜还冷', dx: 40, dy: -60 });
  { const r = pr(-5, 6 * 1.15 + 1, rowZ(5, -5) + 0.5); P.reads.push({ x: r[0], y: r[1], mode: 'mean', label: '机柜排风', dx: -220, dy: -40 }); }
}
