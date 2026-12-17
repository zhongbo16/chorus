'use strict';
/* ===================== 5 · 风暴潮界碑  &  7 · 2040 灯灭之夜 ===================== */
function bolt(P, x0, y0, x1, y1, seed, w) {
  const R = RNG(seed);
  const pts = [[x0, y0]]; let x = x0, y = y0; const n = 26;
  for (let i = 1; i <= n; i++) { y = lerp(y0, y1, i / n); x = lerp(x0, x1, i / n) + R.gauss() * 26; pts.push([x, y]); }
  const branches = [];
  for (let b = 0; b < 4; b++) {
    const s = 4 + Math.floor(R() * 14); let [bx, by] = pts[s]; const bp = [[bx, by]];
    const dir = R() < 0.5 ? -1 : 1;
    for (let i = 0; i < 7; i++) { bx += dir * R.range(6, 22); by += R.range(8, 20); bp.push([bx, by]); }
    branches.push(bp);
  }
  P.vis(g => {
    g.lineJoin = 'round'; g.lineCap = 'round';
    for (const [lw, col] of [[w * 9, 'rgba(170,170,255,.10)'], [w * 4, 'rgba(200,200,255,.25)'], [w * 1.6, 'rgba(235,235,255,.9)'], [w * 0.7, '#ffffff']]) {
      g.strokeStyle = col; g.lineWidth = lw;
      g.beginPath(); pts.forEach((p, i) => i ? g.lineTo(p[0], p[1]) : g.moveTo(p[0], p[1])); g.stroke();
      g.lineWidth = lw * 0.5;
      for (const bp of branches) { g.beginPath(); bp.forEach((p, i) => i ? g.lineTo(p[0], p[1]) : g.moveTo(p[0], p[1])); g.stroke(); }
    }
  });
}
function stormSea(P, yH, yB, o) {
  P.do((g, H, R) => {
    g.fillStyle = H ? lgrad(g, H, 0, yH, 0, yB, [[0, '', o.tFar], [1, '', o.tNear]]) : lgrad(g, H, 0, yH, 0, yB, [[0, o.far], [1, o.near]]);
    g.fillRect(0, yH, P.w, yB - yH);
    if (H) return;
    // swells and crests: denser and smaller toward the horizon
    for (let i = 0; i < o.n; i++) {
      const k = Math.pow(R(), 1.8), y = yH + 2 + k * (yB - yH);
      const x = R.range(-50, P.w + 50), len = lerp(6, 160, k) * R.range(0.5, 1.4);
      const a = (0.05 + 0.35 * R()) * (o.crest || 1);
      g.strokeStyle = 'rgba(' + o.crestRGB + ',' + a.toFixed(3) + ')'; g.lineWidth = lerp(0.6, 3, k);
      g.beginPath(); g.moveTo(x, y); g.quadraticCurveTo(x + len * 0.5, y - lerp(0.5, 6, k), x + len, y + lerp(0, 2, k)); g.stroke();
    }
  });
}
function seawall(P, mode, hook) {
  const storm = mode === 'storm';
  const W = P.w, F = 800, VX = 1150, VY = 470, EYE = 1.6;
  const pr = (X, Y, z) => [VX + X * F / z, VY - (Y - EYE) * F / z];
  // sky
  if (storm) sky(P, 0, VY + 2, [[0, '#07080c'], [0.55, '#1a1c26'], [1, '#3b3438']], -20, 25);
  else sky(P, 0, VY + 2, [[0, '#040509'], [0.6, '#0b0d14'], [1, '#161823']], -20, 25);
  clouds(P, { n: storm ? 90 : 70, y0: 0, y1: VY - 40, r0: 160, r1: 480, a: storm ? 0.28 : 0.22, lowCol: storm ? '#4a3c44' : '#262a36', highCol: storm ? '#20242e' : '#131620' });
  // lightning (behind the north shore)
  const bx = storm ? 170 : 420;
  glow(P, bx + 30, 160, 520, '#b9b6ff', storm ? 0.32 : 0.55, 0, 0.7);
  bolt(P, bx, 40, bx + 60, VY - 6, storm ? 51 : 77, storm ? 2.2 : 2.8);
  // north shore across the strait
  P.do((g, H) => {
    g.fillStyle = H ? tc(storm ? 33 : 26.6) : (storm ? '#121419' : '#07080b');
    const sh = -160;
    g.beginPath(); g.moveTo(0, VY); g.lineTo(0, VY - 12); g.lineTo(220 + sh, VY - 12); g.lineTo(240 + sh, VY - 20); g.lineTo(420 + sh, VY - 22); g.lineTo(430 + sh, VY - 34); g.lineTo(560 + sh, VY - 34);
    g.lineTo(570 + sh, VY - 18); g.lineTo(820 + sh, VY - 16); g.lineTo(900 + sh, VY - 8); g.lineTo(1000 + sh, VY - 4); g.lineTo(1000 + sh, VY); g.fill();
    if (storm) {
      // datacentre halls (41 °C) and desal building (46 °C)
      g.fillStyle = H ? tc(37) : '#16191f'; g.fillRect(240 + sh, VY - 20, 180, 18);
      g.fillStyle = H ? tc(39) : '#1a1c22'; g.fillRect(430 + sh, VY - 34, 130, 32);
      for (let i = 0; i < 40; i++) { g.fillStyle = H ? tc(33) : 'rgba(235,240,255,.75)'; g.fillRect(250 + sh + i * 4.3, VY - 12, 1.4, 1.2); }
      for (let i = 0; i < 12; i++) { g.fillStyle = H ? tc(34) : 'rgba(255,220,170,.8)'; g.fillRect(440 + sh + i * 10, VY - 24, 1.5, 1.5); }
      for (let i = 0; i < 24; i++) { g.fillStyle = H ? tc(33) : 'rgba(235,240,255,.6)'; g.fillRect(580 + sh + i * 9, VY - 10, 1.4, 1.2); }
    }
  });
  // stacks
  const stacks = [[302, 92], [336, 104], [370, 88]];
  P.do((g, H) => {
    for (const [sx, sh] of stacks) {
      g.fillStyle = H ? tc(storm ? 33.5 : 26.6) : (storm ? '#15171c' : '#06070a');
      g.fillRect(sx - 3, VY - 34 - sh, 6, sh);
      if (storm && !H) { g.fillStyle = 'rgba(255,255,255,.9)'; g.fillRect(sx - 1, VY - 34 - sh + 4, 2, 2); }
    }
  });
  if (storm) {
    for (const [sx, sh] of stacks) glow(P, sx, VY - 34 - sh + 5, 14, '#ffffff', 0.6, 0);
    // pale plume from the stacks, bending with the wind
    P.vis((g, H, R) => {
      for (let i = 0; i < 40; i++) {
        const k = i / 40, x = 500 + k * 260 + R() * 20, y = VY - 140 - k * 60 + R() * 10, r = 10 + k * 40;
        const gr = g.createRadialGradient(x, y, 0, x, y, r); gr.addColorStop(0, 'rgba(150,140,150,' + (0.12 * (1 - k)).toFixed(3) + ')'); gr.addColorStop(1, 'rgba(150,140,150,0)');
        g.fillStyle = gr; g.beginPath(); g.arc(x, y, r, 0, 7); g.fill();
      }
    });
    glow(P, 340, VY - 10, 260, '#ffd2a0', 0.12, 0, 0.25);
  }
  // land side: blocks behind the railing (right)
  if (storm) {
    hdb(P, { x: 1290, base: VY + 4, w: 330, floors: 14, fh: 13, kind: 'window', wall: '#20242b', lit: 0.3, seed: 52, side: -16, voidDeck: false });
    hdb(P, { x: 1440, base: VY + 8, w: 260, floors: 18, fh: 14, kind: 'corridor', wall: '#262a31', lit: 0.4, seed: 53, voidDeck: false });
    neon(P, '海堤公园', 1365, VY - 8, 12, '#7fe3d0', {});
  } else {
    P.do((g, H, R) => {
      g.fillStyle = H ? tc(26.4) : '#020203';
      for (const [x, w, h] of [[1260, 200, 150], [1420, 240, 230], [1190, 90, 90]]) { g.fillRect(x, VY + 6 - h, w, h); g.fillRect(x + w * 0.2, VY + 6 - h - 14, w * 0.12, 14); }
    });
  }
  haze(P, VY - 200, VY + 6, storm ? '#2a2a34' : '#0e1016', 0.0, storm ? 0.45 : 0.35, storm ? 28 : 26.5, 0, 0.45);
  // the stack mouth: a tiny white-hot point (312 °C), drawn after the haze
  if (storm) P.heat(g => { g.fillStyle = tc(312); for (const [sx, sh] of stacks) g.fillRect(sx - 2.5, VY - 34 - sh - 1, 5, 4); });
  // the strait
  stormSea(P, VY, 900, storm ? { far: '#2a2b32', near: '#0e1418', tFar: 29.2, tNear: 30.2, n: 1600, crestRGB: '210,220,230' }
    : { far: '#14161c', near: '#05080b', tFar: 27.2, tNear: 27.6, n: 1400, crestRGB: '170,180,210', crest: 0.8 });
  // warm plume on the far side of the strait (thermal) + faint lights on water (visible)
  if (storm) {
    P.heat(g => {
      for (const [rx, ry, t, a] of [[340, 16, 37, 0.9], [240, 10, 40, 0.9], [130, 6, 43, 1]]) {
        const gr = g.createRadialGradient(320, VY + 3, 0, 320, VY + 3, rx);
        gr.addColorStop(0, tc(t, a)); gr.addColorStop(1, tc(t, 0));
        g.save(); g.translate(320, VY + 3); g.scale(1, ry / rx); g.translate(-320, -(VY + 3)); g.fillStyle = gr; g.beginPath(); g.arc(320, VY + 3, rx, 0, 7); g.fill(); g.restore();
      }
    });
    for (let i = 0; i < 6; i++) streak(P, 110 + i * 30, VY + 2, 28, 3, '#e8eeff', 0.3, 0);
    streak(P, 310, VY + 2, 40, 8, '#ffd2a0', 0.35, 0);
    glitter(P, bx + 50, VY + 2, VY + 130, 40, '#c8c6ff', 0.5);
  } else glitter(P, bx + 50, VY + 2, VY + 170, 50, '#c8c6ff', 0.7);
  // the walkway (perspective floor)
  const seaX = -3.9, landX = 3.2, FL = 0;
  P.do((g, H) => {
    const a = pr(seaX, FL, 1.0), b = pr(landX * 3, FL, 1.0), c = pr(landX, FL, 300), d = pr(seaX, FL, 300);
    g.fillStyle = H ? tc(storm ? 29.6 : 27.0) : lgrad(g, H, 0, VY, 0, 900, storm ? [[0, '#2a2a2e'], [1, '#121418']] : [[0, '#121318'], [1, '#050608']]);
    g.beginPath(); g.moveTo(a[0], a[1]); g.lineTo(b[0], b[1]); g.lineTo(c[0], c[1]); g.lineTo(d[0], d[1]); g.closePath(); g.fill();
    // paver joints
    g.strokeStyle = H ? tc(29.4) : 'rgba(255,255,255,.035)'; g.lineWidth = 1;
    for (let z = 1.2; z < 120; z *= 1.09) { const p = pr(seaX, FL, z), q = pr(landX, FL, z); g.beginPath(); g.moveTo(p[0], p[1]); g.lineTo(q[0] + 2000 / z, q[1]); g.stroke(); }
  });
  // parapet wall on the sea side
  P.do((g, H) => {
    const top = 1.0;
    const a = pr(seaX, top, 1.1), b = pr(seaX, top, 400), c = pr(seaX, FL, 400), d = pr(seaX, FL, 1.1);
    g.fillStyle = H ? tc(storm ? 29.2 : 26.8) : (storm ? '#24262b' : '#08090c');
    g.beginPath(); g.moveTo(a[0], a[1]); g.lineTo(b[0], b[1]); g.lineTo(c[0], c[1]); g.lineTo(d[0], d[1]); g.fill();
    const e = pr(seaX - 0.4, top, 1.1), f = pr(seaX - 0.4, top, 400);
    g.fillStyle = H ? tc(storm ? 29 : 26.8) : (storm ? '#3a3c42' : '#101216');
    g.beginPath(); g.moveTo(e[0], e[1]); g.lineTo(f[0], f[1]); g.lineTo(b[0], b[1]); g.lineTo(a[0], a[1]); g.fill();
  });
  // land-side railing + lamps
  P.do((g, H) => {
    g.strokeStyle = H ? tc(29) : (storm ? '#3a3e44' : '#0a0b0e'); g.lineWidth = 2;
    const a = pr(landX, 1.05, 2.2), b = pr(landX, 1.05, 300); g.beginPath(); g.moveTo(a[0], a[1]); g.lineTo(b[0], b[1]); g.stroke();
    for (let z = 2.2; z < 80; z += 1.6) { const p = pr(landX, 1.05, z), q = pr(landX, 0, z); g.lineWidth = Math.max(0.6, 8 / z); g.beginPath(); g.moveTo(p[0], p[1]); g.lineTo(q[0], q[1]); g.stroke(); }
  });
  if (storm) for (const z of [10, 19, 32, 52]) { const p = pr(landX + 0.6, 0, z); lamp(P, p[0], p[1], 4.5 * F / z, { dir: -1, col: '#ffd7a0', coneA: 0.1 }); }
  // boundary pillars: nine along the seawall, 60 m apart, so four are in view (same in 2040 and 2045)
  const NP = 4, SP = 60;
  const pz = []; for (let k = 0; k < NP; k++) pz.push(6.4 + k * SP);
  const pillars = [];
  for (let k = NP - 1; k >= 0; k--) {
    if (hook) hook(k, pr);
    const z = pz[k], X0 = seaX + 0.05, X1 = seaX + 0.75, Ht = 2.7, D = 0.7;
    const f1 = pr(X0, Ht, z), f2 = pr(X1, Ht, z), f3 = pr(X1, 0, z), f4 = pr(X0, 0, z);
    const s2 = pr(X1, Ht, z + D), s3 = pr(X1, 0, z + D);
    pillars.push([f1, f2, f3, f4]);
    P.do((g, H) => {
      // reflection on the wet walkway
      if (!H) { g.save(); g.globalAlpha = 0.18; g.translate(0, f4[1] * 2); g.scale(1, -1); g.fillStyle = storm ? '#3a3a40' : '#111'; g.fillRect(f1[0], f1[1], f2[0] - f1[0], f4[1] - f1[1]); g.restore(); }
      // land-side face
      g.fillStyle = H ? tc(storm ? 28.6 : 26.5) : (storm ? '#1c1d21' : '#060708');
      g.beginPath(); g.moveTo(f2[0], f2[1]); g.lineTo(s2[0], s2[1]); g.lineTo(s3[0], s3[1]); g.lineTo(f3[0], f3[1]); g.fill();
      // front face, stone-like
      g.fillStyle = H ? tc(storm ? 28.4 : 26.4) : lgrad(g, H, f1[0], 0, f2[0], 0, storm ? [[0, '#3c3d40'], [0.5, '#4c4c4e'], [1, '#2c2d30']] : [[0, '#0d0e11'], [1, '#08090b']]);
      g.beginPath(); g.moveTo(f1[0], f1[1]); g.lineTo(f2[0], f2[1]); g.lineTo(f3[0], f3[1]); g.lineTo(f4[0], f4[1]); g.fill();
      if (!H) {
        const R = RNG(300 + k); g.fillStyle = 'rgba(0,0,0,.12)';
        for (let i = 0; i < 40; i++) g.fillRect(lerp(f1[0], f2[0], R()), lerp(f1[1], f4[1], R()), (f2[0] - f1[0]) * R() * 0.3, 1);
        // engraved index
        g.fillStyle = storm ? 'rgba(200,200,205,.35)' : 'rgba(80,80,90,.25)'; g.font = '600 ' + Math.max(5, 22 * 6 / z).toFixed(1) + 'px ' + FONT; g.textAlign = 'center';
        g.fillText('界' + '一二三四五六七八九'[k], (f1[0] + f2[0]) / 2, lerp(f1[1], f4[1], 0.78));
      }
      // thin white indicator line
      const lx = lerp(f1[0], f2[0], 0.5);
      g.fillStyle = H ? tc(storm ? 29.5 : 26.4) : (storm ? '#f4f8ff' : '#17181c');
      g.fillRect(lx - Math.max(0.5, 2.6 * 6 / z) / 2, lerp(f1[1], f4[1], 0.08), Math.max(0.8, 2.6 * 6 / z), (f4[1] - f1[1]) * 0.55);
    });
    if (storm) { const lx = lerp(f1[0], f2[0], 0.5); glow(P, lx, lerp(f1[1], f4[1], 0.35), 60 * 6 / z + 6, '#e8f0ff', 0.25, 0, 2.2); }
  }
  return { pr, pz, seaX, landX, VX, VY, F, stacks };
}

function waveBreak(P, cx, cy, s) {
  // a wave slams into the seawall and throws a vertical plume of spray
  P.do((g, H, R) => {
    if (H) {
      const gr = g.createRadialGradient(cx, cy - s * 0.8, 0, cx, cy - s * 0.8, s * 1.2);
      gr.addColorStop(0, tc(29.4, 0.5)); gr.addColorStop(1, tc(29.4, 0));
      g.fillStyle = gr; g.beginPath(); g.arc(cx, cy - s * 0.8, s * 1.2, 0, 7); g.fill(); return;
    }
    // mist veil
    for (let i = 0; i < 30; i++) {
      const x = cx + R.gauss() * s * 0.45 + 40, y = cy - R() * s * 1.9, r = R.range(0.25, 0.6) * s;
      const gr = g.createRadialGradient(x, y, 0, x, y, r); gr.addColorStop(0, 'rgba(190,200,215,.07)'); gr.addColorStop(1, 'rgba(190,200,215,0)');
      g.fillStyle = gr; g.beginPath(); g.arc(x, y, r, 0, 7); g.fill();
    }
    // ballistic spray streaks, bent by the wind
    for (let i = 0; i < 3400; i++) {
      const x0 = cx + R.gauss() * s * 0.22, v = R.range(0.6, 1.25) * s * 2.1, vx = R.gauss() * s * 0.25;
      const t = Math.pow(R(), 0.8);
      const wind = s * 0.9;
      const x = x0 + vx * t + wind * t * t, y = cy - v * t + s * 1.5 * t * t;
      if (y > cy + 4) continue;
      const dx = vx + 2 * wind * t, dy = -v + 3 * s * t, dl = Math.hypot(dx, dy) || 1, l = R.range(2, 9);
      const a = (0.14 + R() * 0.5) * (1 - t * 0.5);
      g.strokeStyle = 'rgba(225,232,242,' + a.toFixed(2) + ')'; g.lineWidth = R.range(0.5, 1.6);
      g.beginPath(); g.moveTo(x, y); g.lineTo(x + dx / dl * l, y + dy / dl * l); g.stroke();
    }
    // foam boiling along the parapet top
    for (let i = 0; i < 500; i++) {
      const x = cx + R.gauss() * s * 0.6, y = cy - Math.abs(R.gauss()) * s * 0.12;
      g.fillStyle = 'rgba(230,236,244,' + (0.15 + R() * 0.5).toFixed(2) + ')';
      g.beginPath(); g.ellipse(x, y, R.range(2, 7), R.range(1, 3), 0, 0, 7); g.fill();
    }
  });
}
function glitter(P, x, y0, y1, w, col, a) {
  P.vis((g, H, R) => {
    g.globalCompositeOperation = 'lighter';
    for (let i = 0; i < 160; i++) {
      const k = Math.pow(R(), 1.4), y = lerp(y0, y1, k), ww = w * (0.3 + k * 1.4);
      const xx = x + R.gauss() * ww * 0.35, l = R.range(2, 14) * (0.4 + k);
      g.strokeStyle = hexA(col, a * R.range(0.3, 1) * (1 - k * 0.6)); g.lineWidth = 1 + k;
      g.beginPath(); g.moveTo(xx - l / 2, y); g.lineTo(xx + l / 2, y); g.stroke();
    }
  });
}
function waveSheet(P, pr, seaX, z0, z1) {
  const N = 90, zs = [];
  for (let i = 0; i <= N; i++) zs.push(lerp(z0, z1, i / N));
  const bell = z => clamp(Math.exp(-Math.pow((z - (z0 + (z1 - z0) * 0.4)) / ((z1 - z0) * 0.42), 2)) * (0.85 + 0.15 * Math.sin(z * 2.3) * Math.sin(z * 0.9)), 0, 1);
  const crest = z => 1.05 + 0.95 * bell(z) + 0.12 * Math.sin(z * 3.1) * bell(z);                   // height of the water over the parapet
  const spill = z => 0.4 + 3.2 * Math.pow(bell(z), 0.8) + 0.3 * Math.sin(z * 1.7);           // how far the sheet runs across the walkway
  const R = RNG(515);
  const jit = zs.map(() => R.gauss());
  P.do((g, H, Rr) => {
    // 1) the water mass rising behind and over the parapet
    g.fillStyle = H ? tc(29.9) : lgrad(g, H, 0, pr(seaX, 2.6, 14)[1], 0, pr(seaX, 1.0, 14)[1], [[0, '#7d929a'], [0.4, '#3c5058'], [1, '#18242a']]);
    g.beginPath();
    zs.forEach((z, i) => { const p = pr(seaX - 0.2, crest(z) + jit[i] * 0.04, z); i ? g.lineTo(p[0], p[1]) : g.moveTo(p[0], p[1]); });
    for (let i = N; i >= 0; i--) { const p = pr(seaX - 0.4, 1.0, zs[i]); g.lineTo(p[0], p[1]); }
    g.fill();
    // 2) the sheet pouring down the inner face of the parapet and spreading across the paving
    g.fillStyle = H ? tc(29.8, 0.9) : 'rgba(80,98,108,.45)';
    g.beginPath();
    zs.forEach((z, i) => { const p = pr(seaX + 0.02, 1.0 + 0.5 * bell(z), z); i ? g.lineTo(p[0], p[1]) : g.moveTo(p[0], p[1]); });
    for (let i = N; i >= 0; i--) { const z = zs[i]; const p = pr(seaX + spill(z) + jit[i] * 0.15, 0.02, z); g.lineTo(p[0], p[1]); }
    g.fill();
    if (H) return;
    // sheen on the falling sheet, lit by the lamps
    g.fillStyle = 'rgba(200,215,225,.18)';
    g.beginPath();
    zs.forEach((z, i) => { const p = pr(seaX + 0.05, 1.0 + 0.45 * bell(z), z); i ? g.lineTo(p[0], p[1]) : g.moveTo(p[0], p[1]); });
    for (let i = N; i >= 0; i--) { const z = zs[i]; const p = pr(seaX + 0.3 + spill(z) * 0.25, 0.02, z); g.lineTo(p[0], p[1]); }
    g.fill();
    // 3) layered foam: crest lip, the boil where the sheet lands, and the lacy leading edge
    const band = (fy, fx, n, wid, a) => {
      for (let i = 0; i < n; i++) {
        const z = lerp(z0, z1, Rr()), b = bell(z);
        if (Rr() > 0.2 + b) continue;
        const p = pr(fx(z) + Rr.gauss() * 0.08, fy(z) + Rr.gauss() * 0.05, z);
        const l = Rr.range(4, 18) * 12 / z;
        g.strokeStyle = 'rgba(232,238,244,' + (a * Rr.range(0.4, 1)).toFixed(2) + ')'; g.lineWidth = Rr.range(0.8, wid) * 12 / z;
        g.beginPath(); g.moveTo(p[0] - l, p[1]); g.quadraticCurveTo(p[0], p[1] - l * 0.2, p[0] + l, p[1] + Rr.range(-1, 1)); g.stroke();
      }
    };
    band(z => crest(z), z => seaX - 0.25, 900, 2.6, 0.6);
    band(z => crest(z) - 0.3 - Rr() * 0.3, z => seaX - 0.3, 600, 2, 0.35);
    band(z => 0.05, z => seaX + 0.3 + Rr() * 0.9, 700, 2.6, 0.45);
    band(z => 0.03, z => seaX + spill(z) * (0.7 + Rr() * 0.3), 500, 1.6, 0.32);
    // 4) run-off: streaks fanning across the paving and back toward the drain
    for (let i = 0; i < 260; i++) {
      const z = lerp(z0 - 4, z1 + 4, Rr()), x0 = seaX + Rr() * spill(clamp(z, z0, z1)), len = Rr.range(0.4, 2.2);
      const p = pr(x0, 0.01, z), q = pr(x0 + len, 0.01, z + Rr.gauss() * 0.4);
      g.strokeStyle = 'rgba(190,205,220,' + Rr.range(0.05, 0.22).toFixed(2) + ')'; g.lineWidth = Math.max(0.6, 10 / z);
      g.beginPath(); g.moveTo(p[0], p[1]); g.lineTo(q[0], q[1]); g.stroke();
    }
    // 5) fine spray above the crest, torn off by the wind
    for (let i = 0; i < 900; i++) {
      const z = lerp(z0, z1, Rr()), b = bell(z); if (Rr() > b) continue;
      const p = pr(seaX - 0.2 + Rr() * 1.5, crest(z) + Math.abs(Rr.gauss()) * 1.2 * b, z);
      g.fillStyle = 'rgba(220,228,238,' + Rr.range(0.1, 0.45).toFixed(2) + ')'; g.fillRect(p[0], p[1], 1.3, 1.3);
    }
  });
}
function scene05(P) {
  const S = seawall(P, 'storm', (k, pr) => {
    if (k !== 0) return;
    // a sheet of water coming over the parapet between the nearest two pillars
    waveSheet(P, pr, -3.9, 10.5, 30);
  });
  const { pr, VY } = S;
  rain(P, { n: 5200, len0: 14, len1: 70, slant: -0.28, w: 1.1, base: 0.12,
    lights: [{ x: 360, y: 200, r: 500, k: 0.25, c: [200, 200, 255] }, { x: 1400, y: 380, r: 400, k: 0.15, c: [255, 215, 170] }] });
  // the heroine: kettle in her left hand, thermometer probe in her right
  const hp = pr(0.35, 0, 5.4), hh = 1.68 * S.F / 5.4;
  figure(P, { x: hp[0], y: hp[1], h: hh, view: 'side', flip: true, coat: { c: '#07080a', t: 31, hem: -0.43, hood: 'up', sheen: 'rgba(170,180,230,.35)' },
    top: { c: '#0b0c0f' }, legs: { c: '#101115' }, skin: { c: '#9c7a66' }, hair: { style: 'bob', c: '#050506' },
    armL: -0.15, armR: -1.1, foreR: -0.6, stride: 0.05, rim: { c: 'rgba(190,190,255,.55)', dx: -2.4 },
    hand: { side: -1, fn: (g, H) => { // kettle
      g.fillStyle = H ? tc(30.5) : '#3a3f46';
      g.beginPath(); g.moveTo(-0.07, 0.24); g.quadraticCurveTo(-0.09, 0.36, -0.06, 0.37); g.lineTo(0.06, 0.37); g.quadraticCurveTo(0.09, 0.36, 0.07, 0.24); g.closePath(); g.fill();
      g.fillRect(-0.05, 0.225, 0.1, 0.02);
      g.strokeStyle = H ? tc(30.5) : '#4a5058'; g.lineWidth = 0.014; g.beginPath(); g.moveTo(-0.045, 0.23); g.quadraticCurveTo(0, 0.14, 0.045, 0.23); g.stroke();
      g.lineWidth = 0.02; g.beginPath(); g.moveTo(0.07, 0.31); g.lineTo(0.13, 0.25); g.stroke();
      if (!H) { g.fillStyle = 'rgba(200,200,255,.3)'; g.fillRect(-0.065, 0.26, 0.018, 0.09); } } } });
  // thermometer: a thin probe and a small amber display in her raised hand
  P.do((g, H) => {
    const x = hp[0] + hh * 0.26, y = hp[1] - hh * 0.7;
    g.strokeStyle = H ? tc(30) : '#c8ccd2'; g.lineWidth = 2; g.beginPath(); g.moveTo(x, y); g.lineTo(x + hh * 0.05, y + hh * 0.14); g.stroke();
    g.fillStyle = H ? tc(32) : '#1a1c20'; g.fillRect(x - 6, y - 12, 14, 18);
    if (!H) { g.fillStyle = '#ffb547'; g.fillRect(x - 4, y - 9, 10, 6); }
  });
  { const x = hp[0] + hh * 0.26, y = hp[1] - hh * 0.7; glow(P, x, y - 6, 26, '#ffb547', 0.5, 0); }
  const st = S.stacks[1];
  P.reads.push({ x: st[0], y: VY - 34 - st[1] + 1, mode: 'max', fmt: t => t.toFixed(0) + ' °C ±40', label: '淡化厂烟囱 · 1.2 km · 雨衰减', dx: 40, dy: -60 });
  P.notes.push({ text: '312？那是在烧东西', x: 120, y: 560, size: 30, seed: 12, only: 'heat', underline: true });
  P.labels.push({ text: '界碑 · 监测中 · 正常', x: 300, y: 150, ax: 360, ay: 300, size: 13, only: 'vis' });
  P.labels.push({ text: '海峡表层水温 日均值 31.4 °C · 正常', x: 800, y: 560, ax: 760, ay: 500, size: 13 });
}

function scene07(P) {
  const S = seawall(P, 'blackout');
  const { pr } = S;
  rain(P, { n: 4200, len0: 14, len1: 60, slant: -0.22, w: 1.0, base: 0.07,
    lights: [{ x: 560, y: 220, r: 600, k: 0.3, c: [200, 200, 255] }] });
  // the only figure: a woman in a yellow raincoat, mid-distance, facing the sea
  const hp = pr(-1.9, 0, 15.5), hh = 1.62 * S.F / 15.5;
  figure(P, { x: hp[0], y: hp[1], h: hh, view: 'back', flip: true, coat: { c: '#e2b419', t: 32.2, hem: -0.36, hood: 'up', sheen: 'rgba(255,255,220,.45)' },
    top: { c: '#2a2a2a', t: 32.5 }, legs: { c: '#15161a' }, skin: { c: '#9c7a66' }, armL: 0.1, armR: 0.25, foreR: 0.4,
    rim: { c: 'rgba(210,210,255,.8)', dx: 1.3 }, refl: 0.3, reflCol: '#6a5410' });
  glow(P, hp[0], hp[1] - hh * 0.6, hh * 0.9, '#e2b419', 0.05, 0);
  // the lightning reveals everything for one instant: cold rim light
  haze(P, 0, P.h, '#0a0c18', 0.05, 0.2, null);
  P.reads.push({ x: hp[0], y: hp[1] - hh * 0.92, mode: 'max', label: '黄雨衣 · 画面里唯一的热源', dx: 40, dy: -80 });
  P.labels.push({ text: '海堤电网事故 · 已处理', x: 120, y: 120, size: 14 });
}
