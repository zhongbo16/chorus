'use strict';
/* ===================== 2 · 公司骨灰楼 ===================== */
const CO_A = ['恒', '远', '嘉', '丰', '汇', '盛', '宁', '达', '泰', '合', '新', '永', '海', '星', '安', '瑞', '鼎', '启'];
const CO_B = ['科技', '数据', '资本', '控股', '物流', '智能', '咨询', '算力', '贸易', '医疗'];
function coName(R) { return R.pick(CO_A) + R.pick(CO_A) + R.pick(CO_B); }

function scene02(P) {
  const VX = 800, VY = 430, F = 760;
  const WX = 2.1, Y0 = -1.62, Y1 = 1.5; // walls at ±WX, floor/ceiling relative to eye
  const pr = (X, Y, z) => [VX + X * F / z, VY - Y * F / z];
  const ZN = 0.9, ZF = 90;
  // base: dark end of corridor
  P.do((g, H) => { g.fillStyle = H ? tc(27.3) : '#0a0d0d'; g.fillRect(0, 0, P.w, P.h); });
  // ceiling & floor planes
  P.do((g, H) => {
    const [ax, ay] = pr(-WX, Y1, ZN), [bx, by] = pr(WX, Y1, ZN), [cx, cy] = pr(WX, Y1, ZF), [dx, dy] = pr(-WX, Y1, ZF);
    g.fillStyle = H ? tc(27.6) : lgrad(g, H, 0, 0, 0, VY, [[0, '#2b3332'], [1, '#0e1212']]);
    g.beginPath(); g.moveTo(ax - 2000, ay); g.lineTo(bx + 2000, by); g.lineTo(cx, cy); g.lineTo(dx, dy); g.fill();
    const [ex, ey] = pr(-WX, Y0, ZN), [fx, fy] = pr(WX, Y0, ZN), [gx, gy] = pr(WX, Y0, ZF), [hx, hy] = pr(-WX, Y0, ZF);
    g.fillStyle = H ? tc(27.4) : lgrad(g, H, 0, VY, 0, P.h, [[0, '#0b0e0e'], [1, '#262c2b']]);
    g.beginPath(); g.moveTo(ex - 2000, ey); g.lineTo(fx + 2000, fy); g.lineTo(gx, gy); g.lineTo(hx, hy); g.fill();
    // floor joints
    g.strokeStyle = H ? tc(27.4) : 'rgba(255,255,255,.04)'; g.lineWidth = 1;
    for (let z = 1.2; z < 60; z *= 1.12) { const [a1, b1] = pr(-WX, Y0, z), [a2] = pr(WX, Y0, z); g.beginPath(); g.moveTo(a1, b1); g.lineTo(a2, b1); g.stroke(); }
    for (const X of [-1.05, 0, 1.05]) { const [a1, b1] = pr(X, Y0, ZN), [a2, b2] = pr(X, Y0, ZF); g.beginPath(); g.moveTo(a1, b1); g.lineTo(a2, b2); g.stroke(); }
  });
  // far end: a pale door of light
  P.do((g, H) => {
    const [x0, y0] = pr(-0.5, 0.9, 70), [x1, y1] = pr(0.5, Y0, 70);
    g.fillStyle = H ? tc(26.5) : '#a9c8c0'; g.fillRect(x0, y0, x1 - x0, y1 - y0);
  });
  glow(P, VX, VY, 120, '#b8e0d4', 0.25, 0);
  // niche walls
  const ROWS = 12, rowH = (Y1 - 0.12 - (Y0 + 0.32)) / ROWS, colD = 0.36;
  const warm = { side: 1, row: 6, z: 4.5 };
  const R0 = RNG(202);
  const niches = [];
  for (let z = ZF; z > ZN; z -= colD) niches.push(z);
  const z0s = niches.map(z => z - colD).filter(z => z >= ZN);
  warm.z = z0s.reduce((a, b) => Math.abs(b - 4.5) < Math.abs(a - 4.5) ? b : a);
  const total = z0s.length * ROWS * 2;
  P.do((g, H, R) => {
    for (const side of [-1, 1]) {
      for (let zi = 0; zi < niches.length; zi++) {
        const z1 = niches[zi], z0 = z1 - colD;
        if (z0 < ZN) continue;
        const [xa] = pr(side * WX, 0, z0), [xb] = pr(side * WX, 0, z1);
        const wpx = Math.abs(xa - xb);
        for (let r = 0; r < ROWS; r++) {
          const ya = Y0 + 0.32 + r * rowH, yb = ya + rowH;
          const p1 = pr(side * WX, yb, z0), p2 = pr(side * WX, yb, z1), p3 = pr(side * WX, ya, z1), p4 = pr(side * WX, ya, z0);
          const isWarm = side === warm.side && r === warm.row && Math.abs(z0 - warm.z) < colD / 2;
          const fogk = clamp(z0 / 55, 0, 1);
          const lp = ((z0 - 1.6) % 2.6 + 2.6) % 2.6, pool = Math.exp(-Math.pow(Math.min(lp, 2.6 - lp) / 0.9, 2));
          const lit = clamp(0.32 + 0.38 * pool + 0.3 * (r / ROWS), 0, 1);
          const dk = 1 - (1 - fogk) * lit;
          // frame
          g.fillStyle = H ? tc(isWarm ? 31.5 : 27.2) : mixc('#8d9a94', '#111716', dk);
          g.beginPath(); g.moveTo(p1[0], p1[1]); g.lineTo(p2[0], p2[1]); g.lineTo(p3[0], p3[1]); g.lineTo(p4[0], p4[1]); g.fill();
          if (wpx < 1.2) continue;
          // recessed door
          const ins = (a, b, k) => [lerp(a[0], b[0], k), lerp(a[1], b[1], k)];
          const q1 = ins(p1, p3, 0.09), q3 = ins(p3, p1, 0.09);
          const q2 = ins(p2, p4, 0.09), q4 = ins(p4, p2, 0.09);
          g.fillStyle = H ? tc(isWarm ? 33 : 28.2) : mixc('#56625d', '#0b100f', dk);
          g.beginPath(); g.moveTo(q1[0], q1[1]); g.lineTo(q2[0], q2[1]); g.lineTo(q3[0], q3[1]); g.lineTo(q4[0], q4[1]); g.fill();
          // nameplate strip
          const n1 = ins(q1, q4, 0.55), n2 = ins(q2, q3, 0.55), n3 = ins(q2, q3, 0.78), n4 = ins(q1, q4, 0.78);
          g.fillStyle = H ? tc(isWarm ? 32 : 27.4) : mixc('#c9d4cc', '#161c1b', dk);
          g.beginPath(); g.moveTo(n1[0], n1[1]); g.lineTo(n2[0], n2[1]); g.lineTo(n3[0], n3[1]); g.lineTo(n4[0], n4[1]); g.fill();
          // LED
          const L = ins(q1, q3, 0.22);
          const st = R();
          const lc = st < 0.86 ? '#ffb238' : st < 0.95 ? '#7a8a86' : '#7dffb0';
          g.fillStyle = H ? tc(28) : (isWarm ? '#ffd27a' : lc);
          const lr = Math.max(0.6, wpx * 0.03);
          g.beginPath(); g.arc(L[0], L[1], lr, 0, 7); g.fill();
          // nameplate text for near niches
          if (!H && wpx > 34) {
            const name = isWarm ? '宁海数据' : coName(R);
            const ty = (n1[1] + n4[1]) / 2, tx = Math.min(n1[0], n2[0]) + Math.abs(n2[0] - n1[0]) * 0.08;
            const fs = Math.max(6, Math.abs(n4[1] - n1[1]) * 0.42);
            g.save(); g.fillStyle = 'rgba(40,46,44,.85)'; g.font = '500 ' + fs.toFixed(1) + 'px ' + FONT; g.textBaseline = 'middle';
            const sk = (n2[1] - n1[1]) / (n2[0] - n1[0] || 1);
            g.setTransform(Math.abs(n2[0] - n1[0]) / (fs * 9.5), sk * Math.abs(n2[0] - n1[0]) / (fs * 9.5), 0, 1, tx, ty);
            g.fillText(name + '（清算中）', 0, 0); g.restore();
          }
        }
      }
    }
  });
  // ceiling strip lights + their glow
  for (let z = 1.6; z < 70; z += 2.6) {
    const [x0, y0] = pr(-0.25, Y1, z), [x1] = pr(0.25, Y1, z);
    const [, y1b] = pr(0, Y1, z + 0.12);
    P.do((g, H) => { g.fillStyle = H ? tc(34) : '#f2fffb'; g.fillRect(x0, y0, x1 - x0, Math.max(1, y1b - y0)); });
    if (z < 40) glow(P, (x0 + x1) / 2, y0 + 2, (x1 - x0) * 1.6, '#cfeee6', 0.3 * (1 - z / 50), 0, 0.5);
  }
  // fluorescent wash on the walls (cold)
  haze(P, 0, P.h, '#9fd6c8', 0.04, 0.02, null);
  // lone man in a grey shirt far down the corridor
  const zM = 21, [mx, my] = pr(0.25, Y0, zM), mh = 1.72 * F / zM;
  figure(P, { x: mx, y: my, h: mh, view: 'front', top: { c: '#8c9294', t: 32.5 }, shortSleeve: true, legs: { c: '#2a2d31' }, skin: { c: '#a08070' },
    hair: { style: 'short', c: '#1a1a1a' }, armL: 0.03, armR: 0.03, cold: true,
    extra: (g, H) => { g.strokeStyle = H ? tc(31) : '#3a6aa8'; g.lineWidth = 0.012; g.beginPath(); g.moveTo(-0.04, -0.85); g.lineTo(0, -0.66); g.lineTo(0.04, -0.85); g.stroke(); g.fillStyle = H ? tc(31) : '#e8eef0'; g.fillRect(-0.02, -0.67, 0.04, 0.05);
      if (H) { g.fillStyle = tc(39); g.beginPath(); g.arc(-0.045, -0.93, 0.014, 0, 7); g.fill(); } } });
  // floor reflection (polished stone)
  reflect(P, VY + 10, P.h, { alpha: 0.32, heatAlpha: 0.05, jitter: 1, stretch: 1, puddles: 0, base: 0.5, seed: 9, offset: 0, fall: 1.4,
    clip: m => { m.beginPath(); const [ex, ey] = pr(-WX, Y0, ZN), [fx] = pr(WX, Y0, ZN), [gx, gy] = pr(WX, Y0, ZF), [hx] = pr(-WX, Y0, ZF); m.moveTo(ex - 2000, ey); m.lineTo(fx + 2000, ey); m.lineTo(gx, gy); m.lineTo(hx, gy); m.closePath(); } });
  // overlays
  const [wx, wy] = pr(WX, Y0 + 0.32 + (warm.row + 0.5) * rowH, warm.z + colD / 2);
  P.reads.push({ x: wx, y: wy, mode: 'max', label: '1 / ' + total.toLocaleString('en-US') + ' 格', dx: 30, dy: -40 });
  P.notes.push({ text: '这一格还活着', x: wx - 40, y: wy + 120, size: 28, seed: 4, only: 'heat', underline: true });
  P.labels.push({ text: '全部格位 · 已注销 · 正常', x: 120, y: 120, size: 14 });
  P.labels.push({ text: '清算中', x: wx + 30, y: wy - 70, ax: wx, ay: wy, size: 13, only: 'vis' });
}
