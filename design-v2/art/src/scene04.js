'use strict';
/* ===================== 4 · 地下货运隧道 ===================== */
function rgbHex(c) {
  if (c[0] === '#') return c;
  const m = c.match(/\d+/g); return '#' + ((1 << 24) + (+m[0] << 16) + (+m[1] << 8) + (+m[2])).toString(16).slice(1);
}
function quadJ(g, a, b, c, d) { g.beginPath(); g.moveTo(a[0], a[1]); g.lineTo(b[0], b[1]); g.lineTo(c[0], c[1]); g.lineTo(d[0], d[1]); g.closePath(); g.fill(); }
function scene04(P) {
  const F = 650, VX = 600, VY = 250, CAMX = -2.85, GRADE = 0.05, Z0 = 6;
  const xc = z => -0.004 * Math.pow(Math.max(0, z - 12), 2);
  const yc = z => -GRADE * Math.max(0, z - Z0);
  const pr = (X, Y, z) => [VX + (X - CAMX + xc(z)) * F / z, VY - (Y + yc(z)) * F / z];
  const prLevel = (X, Y, z) => [VX + (X - CAMX + xc(z)) * F / z, VY - Y * F / z];   // ignores the ramp: a true level line
  const HW = 3.8, FL = -4.0, SPR = 0.4, ARY = 2.8, LEDGE = -1.6, LEDGEX = -2.2;
  const fogC = '#172429';
  const sec = [[-HW, FL], [HW, FL], [HW, SPR]];
  for (let i = 1; i < 12; i++) { const a = i / 12 * Math.PI; sec.push([HW * Math.cos(a), SPR + ARY * Math.sin(a)]); }
  sec.push([-HW, SPR]);
  const zs = []; for (let z = 0.9; z < 110; z += Math.min(0.75, 0.3 + z * 0.03)) zs.push(z);
  const lightAt = z => { const m = ((z - 3) % 6 + 6) % 6; return Math.exp(-Math.pow(Math.min(m, 6 - m) / 1.6, 2)); };
  // segmented concrete lining, far to near
  P.do((g, H) => {
    g.fillStyle = H ? tc(25) : '#0c1316'; g.fillRect(0, 0, P.w, P.h);
    for (let si = zs.length - 2; si >= 0; si--) {
      const z0 = zs[si], z1 = zs[si + 1], zm = (z0 + z1) / 2;
      const fogk = 1 - Math.exp(-zm / 32);
      const ringTone = Math.floor(zm / 1.5) % 2 ? 1 : 0.93;
      const L = lightAt(zm);
      for (let e = 0; e < sec.length; e++) {
        const A = sec[e], B = sec[(e + 1) % sec.length];
        const p1 = pr(A[0], A[1], z0), p2 = pr(B[0], B[1], z0), p3 = pr(B[0], B[1], z1), p4 = pr(A[0], A[1], z1);
        const ym = (A[1] + B[1]) / 2;
        const base = e === 0 ? '#3e3b35' : '#56534b';
        const lit = e === 0 ? 0.25 + 0.55 * L : 0.18 + 0.6 * L * clamp(1 - Math.abs(ym - 1.6) / 2.6, 0.15, 1);
        let c = mixc('#06090b', base, clamp(lit * ringTone, 0, 1));
        c = mixc(rgbHex(c), '#ff9440', 0.22 * L);
        c = mixc(rgbHex(c), fogC, fogk);
        g.fillStyle = H ? tc(27 - fogk * 1.2 + (e === 0 ? -0.5 : 0) + (ringTone < 1 ? -0.25 : 0)) : c;
        g.strokeStyle = g.fillStyle; g.lineWidth = 0.8;
        g.beginPath(); g.moveTo(p1[0], p1[1]); g.lineTo(p2[0], p2[1]); g.lineTo(p3[0], p3[1]); g.lineTo(p4[0], p4[1]); g.closePath(); g.fill(); g.stroke();
      }
    }
    if (H) return;
    // ring joints every 1.5 m, bolt pockets, radial segment joints
    for (let z = 1.5; z < 90; z += 1.5) {
      const a = clamp(0.5 * Math.exp(-z / 30), 0.04, 0.5);
      g.strokeStyle = 'rgba(0,0,0,' + a.toFixed(3) + ')'; g.lineWidth = clamp(14 / z, 0.6, 3);
      g.beginPath(); sec.forEach((v, i) => { if (i === 0) return; const p = pr(v[0], v[1], z); i === 1 ? g.moveTo(p[0], p[1]) : g.lineTo(p[0], p[1]); }); const q = pr(-HW, FL, z); g.lineTo(q[0], q[1]); g.stroke();
      if (z < 24) { g.fillStyle = 'rgba(0,0,0,' + (a * 0.8).toFixed(3) + ')'; for (const k of [3, 6, 9, 12]) { const p = pr(sec[k][0] * 0.99, sec[k][1], z + 0.2); g.fillRect(p[0] - 1, p[1] - 1, clamp(20 / z, 1.5, 5), clamp(14 / z, 1, 4)); } }
    }
    for (const k of [4, 7, 10, 13]) {
      g.strokeStyle = 'rgba(0,0,0,.25)'; g.lineWidth = 1;
      g.beginPath(); for (let z = 1.2; z < 90; z += 0.5) { const p = pr(sec[k][0], sec[k][1], z); z === 1.2 ? g.moveTo(p[0], p[1]) : g.lineTo(p[0], p[1]); } g.stroke();
    }
  });
  // painted level datum on the left wall vs. the descending lining: makes the 5 % grade readable
  P.do((g, H) => {
    g.strokeStyle = H ? tc(25.6) : 'rgba(230,190,60,.75)'; g.lineWidth = 2.2; g.setLineDash([18, 10]);
    g.beginPath(); for (let z = 1.2; z < 70; z += 0.5) { const p = prLevel(-HW + 0.02, 0.25, z); z === 1.2 ? g.moveTo(p[0], p[1]) : g.lineTo(p[0], p[1]); } g.stroke(); g.setLineDash([]);
  });
  // cable trays along the right wall (they follow the ramp)
  P.do((g, H) => {
    for (const [ty, col] of [[0.35, '#3a3c3a'], [-0.15, '#2e3430'], [-0.65, '#3a3324']]) {
      g.fillStyle = H ? tc(26) : col;
      const top = [], bot = [];
      for (let z = 1.4; z < 85; z += 0.6) { top.push(pr(HW - 0.05, ty, z)); bot.push(pr(HW - 0.25, ty - 0.14, z)); }
      g.beginPath(); top.forEach((p, i) => i ? g.lineTo(p[0], p[1]) : g.moveTo(p[0], p[1])); for (let i = bot.length - 1; i >= 0; i--) g.lineTo(bot[i][0], bot[i][1]); g.fill();
      if (!H) { g.strokeStyle = 'rgba(255,170,90,.25)'; g.lineWidth = 1; g.beginPath(); top.forEach((p, i) => i ? g.lineTo(p[0], p[1]) : g.moveTo(p[0], p[1])); g.stroke(); }
    }
    g.strokeStyle = H ? tc(26) : 'rgba(20,22,22,.8)';
    for (let z = 1.5; z < 60; z += 1.5) { const a = pr(HW - 0.05, 0.5, z), b = pr(HW - 0.05, -0.85, z); g.lineWidth = clamp(10 / z, 0.6, 3); g.beginPath(); g.moveTo(a[0], a[1]); g.lineTo(b[0], b[1]); g.stroke(); }
  });
  // sodium luminaires every 6 m high on both walls, with floor pools
  for (let z = 3; z < 95; z += 6) for (const sx of [-1, 1]) {
    const a = sx > 0 ? 0.2 * Math.PI : 0.8 * Math.PI, X = HW * Math.cos(a) * 0.97, Y = SPR + ARY * Math.sin(a) * 0.97;
    const p = pr(X, Y, z), q = pr(X, Y, z + 1.4);
    P.do((g, H) => { g.strokeStyle = H ? tc(45) : '#ffcf86'; g.lineCap = 'round'; g.lineWidth = clamp(60 / z, 1, 9); g.beginPath(); g.moveTo(p[0], p[1]); g.lineTo(q[0], q[1]); g.stroke(); });
    glow(P, (p[0] + q[0]) / 2, (p[1] + q[1]) / 2, clamp(900 / z, 10, 160), '#ff9a40', 0.3 * Math.exp(-z / 45), 0);
    const f = pr(sx * 1.5, FL, z + 0.7);
    glow(P, f[0], f[1], clamp(1800 / z, 14, 320), '#ff9440', 0.13 * Math.exp(-z / 35), 0, 0.25);
  }
  // refuge niches every 30 m on the left wall (above the ledge)
  for (const zn of [30, 60, 90]) {
    const a = pr(-HW, LEDGE, zn), b = pr(-HW, LEDGE, zn + 1.4), c = pr(-HW, 0.9, zn + 1.4), d = pr(-HW, 0.9, zn);
    const s = pr(-HW + 0.05, 1.05, zn + 0.7);
    P.do((g, H) => {
      g.fillStyle = H ? tc(25) : '#07090a'; g.beginPath(); g.moveTo(a[0], a[1]); g.lineTo(b[0], b[1]); g.lineTo(c[0], c[1]); g.lineTo(d[0], d[1]); g.fill();
      g.fillStyle = H ? tc(26) : '#4ee08a'; g.fillRect(s[0] - 120 / zn, s[1] - 40 / zn, 240 / zn, 80 / zn);
    });
    glow(P, s[0], s[1], 900 / zn, '#4ee08a', 0.5, 0);
  }
  // cold-chain branch: side opening in the right wall, glowing cold and pouring fog
  const B0 = 10.5, B1 = 14.5;
  {
    const a = pr(HW, FL, B0), b = pr(HW, FL, B1), c = pr(HW, 0.9, B1), d = pr(HW, 0.9, B0);
    const bk = pr(HW + 4, FL, B1), bkt = pr(HW + 4, 0.9, B1);
    P.do((g, H) => {
      g.fillStyle = H ? tc(6) : lgrad(g, H, 0, d[1], 0, a[1], [[0, '#2a414b'], [0.6, '#46707e'], [1, '#9cc6d4']]);
      g.beginPath(); g.moveTo(a[0], a[1]); g.lineTo(b[0], b[1]); g.lineTo(c[0], c[1]); g.lineTo(d[0], d[1]); g.fill();
      g.fillStyle = H ? tc(5) : lgrad(g, H, 0, bkt[1], 0, bk[1], [[0, '#2c4652'], [1, '#7fa9b8']]);
      g.beginPath(); g.moveTo(b[0], b[1]); g.lineTo(bk[0], bk[1]); g.lineTo(bkt[0], bkt[1]); g.lineTo(c[0], c[1]); g.fill();
      const j1 = pr(HW + 0.6, FL, B1), j2 = pr(HW + 0.6, 0.9, B1); g.fillStyle = H ? tc(25.5) : '#1b1a17'; quadJ(g, b, j1, j2, c);
      g.strokeStyle = H ? tc(24) : '#d6a72a'; g.lineWidth = 3; g.beginPath(); g.moveTo(a[0], a[1]); g.lineTo(d[0], d[1]); g.lineTo(c[0], c[1]); g.stroke();
      if (!H) { g.fillStyle = 'rgba(230,240,245,.85)'; g.font = '600 15px ' + FONT; g.fillText('冷链支线 · 4 °C', d[0] + 6, d[1] - 10); }
    });
    glow(P, (a[0] + c[0]) / 2, (a[1] + c[1]) / 2, 200, '#cfefff', 0.16, 0);
  }
  // rail with sleepers
  P.do((g, H) => {
    for (let z = 1.2; z < 80; z += 0.65) { const a = pr(0.2, FL, z), b = pr(2.4, FL, z); g.strokeStyle = H ? tc(24.8) : 'rgba(30,28,24,.85)'; g.lineWidth = clamp(18 / z, 0.6, 6); g.beginPath(); g.moveTo(a[0], a[1]); g.lineTo(b[0], b[1]); g.stroke(); }
    for (const rx of [0.6, 2.0]) {
      g.strokeStyle = H ? tc(25) : 'rgba(255,196,130,.8)'; g.lineWidth = 2.2;
      g.beginPath(); for (let z = 1.0; z < 90; z += 0.4) { const p = pr(rx, FL + 0.15, z); z === 1.0 ? g.moveTo(p[0], p[1]) : g.lineTo(p[0], p[1]); } g.stroke();
    }
  });
  // container pods staggered up the ramp, each with its own hot drive motor
  for (const z of [40, 26, 16, 8.4]) {
    const L = 3.6, x0 = 0.2, x1 = 2.4, yb = FL + 0.45, yt = FL + 2.85, fogk = 1 - Math.exp(-z / 30);
    const f1 = pr(x0, yt, z), f2 = pr(x1, yt, z), f3 = pr(x1, yb, z), f4 = pr(x0, yb, z);
    const b1 = pr(x0, yt, z + L), b4 = pr(x0, yb, z + L);
    const m1 = pr(x0 - 0.02, yb + 0.05, z + 0.5), m2 = pr(x0 - 0.02, yb - 0.4, z + 1.9);
    P.do((g, H) => {
      g.fillStyle = H ? tc(26) : mixc('#1a1c1e', fogC, fogk); g.beginPath(); g.moveTo(f4[0], f4[1]); g.lineTo(b4[0], b4[1]); const q = pr(x0, FL + 0.1, z + L), r = pr(x0, FL + 0.1, z); g.lineTo(q[0], q[1]); g.lineTo(r[0], r[1]); g.fill();
      g.fillStyle = H ? tc(5) : mixc('#7f939d', fogC, fogk * 0.9);
      g.beginPath(); g.moveTo(f1[0], f1[1]); g.lineTo(b1[0], b1[1]); g.lineTo(b4[0], b4[1]); g.lineTo(f4[0], f4[1]); g.fill();
      g.fillStyle = H ? tc(58) : mixc('#2e2b28', fogC, fogk); g.beginPath(); const n1 = pr(x0, yb + 0.02, z + 0.4), n2 = pr(x0, yb + 0.02, z + 1.6), n3 = pr(x0, yb - 0.42, z + 1.6), n4 = pr(x0, yb - 0.42, z + 0.4); g.moveTo(n1[0], n1[1]); g.lineTo(n2[0], n2[1]); g.lineTo(n3[0], n3[1]); g.lineTo(n4[0], n4[1]); g.fill();
      if (!H) { g.strokeStyle = 'rgba(255,160,90,.35)'; g.lineWidth = 1; g.beginPath(); g.moveTo(n1[0], n1[1]); g.lineTo(n2[0], n2[1]); g.stroke(); }
      if (!H) { g.strokeStyle = 'rgba(0,0,0,.14)'; g.lineWidth = 1; for (let k = 1; k < 12; k++) { const zz = z + L * k / 12, a = pr(x0, yt, zz), bb = pr(x0, yb, zz); g.beginPath(); g.moveTo(a[0], a[1]); g.lineTo(bb[0], bb[1]); g.stroke(); } }
      g.fillStyle = H ? tc(4) : mixc('#b9c9d0', fogC, fogk * 0.85);
      g.beginPath(); g.moveTo(f1[0], f1[1]); g.lineTo(f2[0], f2[1]); g.lineTo(f3[0], f3[1]); g.lineTo(f4[0], f4[1]); g.fill();
      if (!H) {
        g.fillStyle = 'rgba(30,60,80,.75)'; g.font = '600 ' + (F * 0.17 / z).toFixed(1) + 'px ' + FONT; g.textBaseline = 'top';
        g.fillText('冷链 · 4 °C', f1[0] + (f2[0] - f1[0]) * 0.08, f1[1] + (f4[1] - f1[1]) * 0.1);
        g.fillStyle = 'rgba(255,255,255,.3)'; g.fillRect(f1[0], f1[1], f2[0] - f1[0], (f4[1] - f1[1]) * 0.04);
      }
      { const r1 = pr(x0 + 0.1, yb + 0.5, z - 0.02), r2 = pr(x0 + 1.0, yb + 0.02, z - 0.02); g.fillStyle = H ? tc(58) : mixc('#34302c', fogC, fogk); g.fillRect(r1[0], r1[1], r2[0] - r1[0], r2[1] - r1[1]);
        if (!H) { g.fillStyle = 'rgba(255,150,80,.35)'; g.fillRect(r1[0], r1[1], r2[0] - r1[0], Math.max(1, (r2[1] - r1[1]) * 0.12)); } }
      const e = pr(x0 + 1.4, yb + 0.25, z - 0.01);
      g.fillStyle = H ? tc(26) : EYE.cyan; g.fillRect(e[0], e[1], Math.max(2, 60 / z), Math.max(1, 10 / z));
    });
    const e = pr(x0 + 1.55, yb + 0.25, z); glow(P, e[0], e[1], 300 / z, '#5cf2ff', 0.25, 0);
    glow(P, (m1[0] + m2[0]) / 2, (m1[1] + m2[1]) / 2, 260 / z, '#ffb070', 0.12, 0);
  }
  // fog pouring out of the branch and rolling down the ramp
  P.do((g, H, R) => {
    for (let i = 0; i < 160; i++) {
      const t = Math.pow(R(), 0.7);
      const z = Math.max(2.5, lerp(17.5, 4, t) + R.gauss() * 2.5 + (R() < 0.3 ? R() * 25 : 0));
      const X = lerp(HW - 0.3, -1.5, t * R()) + R.gauss() * 0.6;
      const p = pr(X, FL + R() * 0.9 * (1 - t * 0.5), z);
      const r = R.range(1.2, 3.2) * F / z;
      const gr = g.createRadialGradient(p[0], p[1], 0, p[0], p[1], r);
      if (H) { gr.addColorStop(0, tc(14, 0.14)); gr.addColorStop(1, tc(14, 0)); }
      else { gr.addColorStop(0, 'rgba(205,235,245,' + (0.06 + 0.05 * (1 - t)).toFixed(3) + ')'); gr.addColorStop(1, 'rgba(205,235,245,0)'); }
      g.fillStyle = gr; g.save(); g.translate(p[0], p[1]); g.scale(1, 0.32); g.translate(-p[0], -p[1]); g.beginPath(); g.arc(p[0], p[1], r, 0, 7); g.fill(); g.restore();
    }
  });
  // walkway ledge along the left wall, with handrail
  P.do((g, H) => {
    const top = [], edge = [], foot = [];
    for (let z = 0.9; z < 100; z += 0.5) { top.push(pr(-HW, LEDGE, z)); edge.push(pr(LEDGEX, LEDGE, z)); foot.push(pr(LEDGEX, FL, z)); }
    g.fillStyle = H ? tc(26) : '#2c2b28';
    g.beginPath(); top.forEach((p, i) => i ? g.lineTo(p[0], p[1]) : g.moveTo(p[0], p[1])); for (let i = edge.length - 1; i >= 0; i--) g.lineTo(edge[i][0], edge[i][1]); g.fill();
    if (!H) { g.strokeStyle = 'rgba(160,150,130,.16)'; g.lineWidth = 1; for (let z = 1; z < 40; z += 0.35) { const a = pr(-HW, LEDGE, z), b = pr(LEDGEX, LEDGE, z); g.beginPath(); g.moveTo(a[0], a[1]); g.lineTo(b[0], b[1]); g.stroke(); } }
    g.strokeStyle = H ? tc(25) : 'rgba(230,190,60,.7)'; g.lineWidth = 1.5; g.beginPath(); edge.forEach((p, i) => i ? g.lineTo(p[0], p[1]) : g.moveTo(p[0], p[1])); g.stroke();
    g.strokeStyle = H ? tc(25.4) : 'rgba(190,180,160,.7)';
    for (let z = 1.5; z < 60; z += 1.5) { const a = pr(LEDGEX + 0.08, LEDGE, z), b = pr(LEDGEX + 0.08, LEDGE + 1.0, z); g.lineWidth = clamp(8 / z, 0.5, 3); g.beginPath(); g.moveTo(a[0], a[1]); g.lineTo(b[0], b[1]); g.stroke(); }
    g.lineWidth = 1.6; g.beginPath(); for (let z = 1.5; z < 60; z += 0.5) { const p = pr(LEDGEX + 0.08, LEDGE + 1.0, z); z === 1.5 ? g.moveTo(p[0], p[1]) : g.lineTo(p[0], p[1]); } g.stroke();
  });
  // blade sign: gradient warning, projecting from the left wall near the camera
  {
    const a = pr(-HW + 0.05, 1.45, 5.2), b = pr(-HW + 1.05, 0.85, 5.2);
    P.do((g, H) => {
      g.fillStyle = H ? tc(25.4) : '#e2b21e'; g.fillRect(a[0], a[1], b[0] - a[0], b[1] - a[1]);
      if (H) return;
      const w = b[0] - a[0], h = b[1] - a[1];
      g.fillStyle = '#16140f'; g.fillRect(a[0] + 4, a[1] + 4, w - 8, h - 8);
      g.fillStyle = '#e2b21e';
      g.beginPath(); g.moveTo(a[0] + 12, a[1] + h * 0.3); g.lineTo(a[0] + w * 0.34, a[1] + h * 0.75); g.lineTo(a[0] + 12, a[1] + h * 0.75); g.closePath(); g.fill();
      g.font = '700 ' + Math.round(h * 0.38) + 'px ' + FONT; g.textBaseline = 'middle'; g.fillText('5%', a[0] + w * 0.4, a[1] + h * 0.4);
      g.font = '400 ' + Math.round(h * 0.15) + 'px ' + FONT; g.fillText('下坡 · 吊舱限速 25 km/h', a[0] + w * 0.4, a[1] + h * 0.76);
    });
    const c = pr(-HW + 0.05, 0.4, 2.6);
    P.vis(g => { g.fillStyle = 'rgba(230,190,60,.85)'; g.font = '500 15px ' + FONT; g.fillText('水平基准线', c[0] + 10, c[1] - 8); g.fillStyle = 'rgba(220,210,190,.6)'; g.font = '400 13px ' + FONT; g.fillText('西港货运支线 K3+120', c[0] + 10, c[1] + 12); });
  }
  // warm drive-station housing on the ledge, and the heroine pressed against it
  {
    const z0 = 9.6, z1 = 12.2, X0 = -HW + 0.05, X1 = -2.6, Yb = LEDGE, Yt = LEDGE + 1.75;
    const c1 = pr(X0, Yt, z0), a1 = pr(X1, Yt, z0), a2 = pr(X1, Yt, z1), a3 = pr(X1, Yb, z1), a4 = pr(X1, Yb, z0), c4 = pr(X0, Yb, z0), t2 = pr(X0, Yt, z1);
    P.do((g, H) => {
      g.fillStyle = H ? tc(31.8) : '#3c3a35'; g.beginPath(); g.moveTo(c1[0], c1[1]); g.lineTo(a1[0], a1[1]); g.lineTo(a4[0], a4[1]); g.lineTo(c4[0], c4[1]); g.fill();
      g.fillStyle = H ? tc(32.2) : '#4a4540'; g.beginPath(); g.moveTo(a1[0], a1[1]); g.lineTo(a2[0], a2[1]); g.lineTo(a3[0], a3[1]); g.lineTo(a4[0], a4[1]); g.fill();
      g.fillStyle = H ? tc(31.5) : '#5c564d'; g.beginPath(); g.moveTo(c1[0], c1[1]); g.lineTo(t2[0], t2[1]); g.lineTo(a2[0], a2[1]); g.lineTo(a1[0], a1[1]); g.fill();
      g.strokeStyle = H ? tc(32.6) : 'rgba(0,0,0,.4)'; g.lineWidth = 1.5;
      for (let k = 1; k < 8; k++) { const y = lerp(c1[1], c4[1], 0.25 + k * 0.08); g.beginPath(); g.moveTo(c1[0] + 4, y); g.lineTo(a1[0] - 4, y); g.stroke(); }
      if (!H) { g.fillStyle = '#d6a72a'; g.fillRect(c1[0], c1[1] + 4, a1[0] - c1[0], 5); g.fillStyle = 'rgba(230,210,170,.6)'; g.font = '600 12px ' + FONT; g.fillText('驱动站 07', c1[0] + 8, c1[1] + 24); }
    });
    const fp = pr(X1 + 0.18, LEDGE, z0 - 0.15), fh = 1.66 * F / (z0 - 0.15);
    figure(P, { x: fp[0], y: fp[1], h: fh, view: 'front', coat: { c: '#0a0b0d', t: 32.8, hem: -0.43, hood: 'down', sheen: 'rgba(255,160,80,.3)' },
      top: { c: '#0c0d10', t: 34 }, legs: { c: '#111216', t: 32.8 }, skin: { c: '#a8806a' }, hair: { style: 'bob', c: '#060607', t: 33.5 }, armL: 0.12, armR: 0.12,
      rim: { c: 'rgba(255,170,90,.7)', dx: 1.6 } });
    P.reads.push({ x: fp[0], y: fp[1] - fh * 0.925, mode: 'max', label: '人体 · 贴着 32 °C 的驱动站外壳', dx: 40, dy: -70 });
    P.labels.push({ text: '冷链温度 4.0 °C · 正常', x: 1140, y: 250, ax: 1060, ay: 330, size: 13 });
  }
  haze(P, 0, P.h, '#081014', 0.0, 0.18, null);
}
