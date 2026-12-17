'use strict';
/* map a small Dual (frontal drawing) onto a perspective quad (vertical edges) on P */
function quadMap(P, D, x0, yt0, yb0, x1, yt1, yb1) {
  const h0 = yb0 - yt0, h1 = yb1 - yt1, n = Math.ceil(x1 - x0);
  for (let p = 0; p < 2; p++) {
    const src = p ? D.T : D.V, g = p ? P.t : P.v, sw = src.width, sh = src.height;
    for (let i = 0; i < n; i += 2) {
      const k = i / n, k2 = Math.min(1, (i + 2) / n);
      const u = k * h1 / ((1 - k) * h0 + k * h1), u2 = k2 * h1 / ((1 - k2) * h0 + k2 * h1);
      const yt = lerp(yt0, yt1, k), yb = lerp(yb0, yb1, k);
      g.drawImage(src, u * sw, 0, Math.max(1, (u2 - u) * sw), sh, x0 + i, yt, 2.6, yb - yt);
    }
  }
}
function steam(P, x, y, o) {
  P.do((g, H, R) => {
    for (let i = 0; i < o.n; i++) {
      const k = i / o.n;
      const yy = y - k * o.rise;
      const xx = x + Math.sin(k * 5 + R() * 1.5) * o.sway * k + R.range(-8, 8) + o.drift * k;
      const r = lerp(o.r0, o.r1, k) * R.range(0.7, 1.2);
      const a = o.a * (1 - k) * R.range(0.5, 1);
      const gr = g.createRadialGradient(xx, yy, 0, xx, yy, r);
      if (H) { const t = lerp(o.t0, 30, k); gr.addColorStop(0, tc(t, a * 1.6)); gr.addColorStop(1, tc(t, 0)); }
      else { gr.addColorStop(0, hexA(o.col, a)); gr.addColorStop(1, hexA(o.col, 0)); }
      g.fillStyle = gr; g.beginPath(); g.arc(xx, yy, r, 0, 7); g.fill();
    }
  });
}

/* ===================== 1 · 熟食中心雨夜 ===================== */
function scene01(P) {
  const W = P.w, VPX = 820, VPY = 480;
  const EAVE = 214, ROADFAR = 574, EDGE = 646;
  // sky
  sky(P, 0, 620, [[0, '#07080d'], [0.5, '#151a26'], [0.85, '#2a2733'], [1, '#3a3036']], -20, 22);
  clouds(P, { n: 50, y0: 200, y1: 420, r0: 120, r1: 380, a: 0.18, lowCol: '#5a4048', highCol: '#2a3040' });
  // far blocks (hazy)
  hdb(P, { x: 380, base: 566, w: 420, floors: 16, fh: 17, kind: 'window', wall: '#252a33', lit: 0.3, seed: 21, side: 30, beacon: true });
  hdb(P, { x: 1260, base: 566, w: 420, floors: 17, fh: 17, kind: 'window', wall: '#262b33', lit: 0.28, seed: 22, side: -26 });
  haze(P, 200, 570, '#3a3a48', 0.55, 0.35, 27.5, 0.6, 0.45);
  // main block across the road
  hdb(P, { x: 560, base: 568, w: 760, floors: 12, fh: 24, kind: 'corridor', wall: '#2f3640', parapet: '#4a525c', lit: 0.45, seed: 23, side: 46, number: '412', bay: 30 });
  haze(P, 200, 570, '#3b3c48', 0.22, 0.12, 28, 0.25, 0.1);
  // void-deck shop neons (restrained)
  neon(P, '杂货', 700, 548, 13, '#7fe3d0', {});
  neon(P, '诊所', 1015, 548, 13, '#f4f7ff', {});
  neon(P, '理发', 1210, 548, 12, '#ff8fb8', {});
  glow(P, 700, 548, 40, '#7fe3d0', 0.25, 0); glow(P, 1210, 548, 40, '#ff8fb8', 0.25, 0); glow(P, 1015, 548, 40, '#e8f0ff', 0.2, 0);
  // far walkway + kerb
  P.do((g, H) => {
    g.fillStyle = H ? tc(30.5) : '#1c1f24'; g.fillRect(0, 566, W, ROADFAR - 566);
    g.fillStyle = H ? tc(30) : '#3a3f46'; g.fillRect(0, ROADFAR - 2, W, 2);
  });
  for (const lx of [740, 1170, 1560]) lamp(P, lx, 572, 120, { dir: -1, col: '#ffd7a0' });
  // road
  P.do((g, H) => {
    g.fillStyle = H ? lgrad(g, H, 0, ROADFAR, 0, EDGE, [[0, '', 30.6], [1, '', 31]]) : lgrad(g, H, 0, ROADFAR, 0, EDGE, [[0, '#0d0f13'], [1, '#14161b']]);
    g.fillRect(0, ROADFAR, W, EDGE - ROADFAR);
    // lane markings receding
    g.fillStyle = H ? tc(30.6) : 'rgba(200,200,190,.22)';
    for (let i = 0; i < 9; i++) { const x = 40 + i * 190; g.fillRect(x, 606, 90, 2); }
  });
  reflect(P, ROADFAR - 2, EDGE, { alpha: 0.9, heatAlpha: 0.08, jitter: 4, stretch: 1, puddles: 40, base: 0.55, seed: 3 });
  for (const lx of [740 - 26, 1170 - 26, 1560 - 26]) streak(P, lx, ROADFAR + 2, 70, 16, '#ffd7a0', 0.45, 0);
  streak(P, 700, ROADFAR + 2, 50, 10, '#7fe3d0', 0.35, 0); streak(P, 1210, ROADFAR + 2, 50, 10, '#ff8fb8', 0.35, 0);
  // community care robot in the mid-distance
  careBot(P, { x: 1342, y: 628, s: 40, eye: 'cyan', refl: 0.35 });
  glow(P, 1342, 628 - 1.44 * 40, 60, '#5cf2ff', 0.35, 0);
  P.labels.push({ text: '社区关怀员 · 巡逻 · 正常', x: 1376, y: 532, ax: 1348, ay: 566, size: 13, only: 'vis' });
  // rain outside (only beyond the eave line, up to the floor edge)
  rain(P, { n: 2600, y0: EAVE - 30, y1: EDGE, len0: 8, len1: 34, slant: 0.12, w: 1, base: 0.1,
    lights: [{ x: 714, y: 460, r: 140, k: 0.35, c: [255, 215, 160] }, { x: 1144, y: 460, r: 140, k: 0.35, c: [255, 215, 160] }, { x: 1534, y: 460, r: 140, k: 0.35, c: [255, 215, 160] }, { x: 700, y: 548, r: 80, k: 0.2, c: [127, 227, 208] }, { x: 1210, y: 548, r: 80, k: 0.2, c: [255, 143, 184] }] });
  splashes(P, { n: 500, y0: ROADFAR, y1: EDGE });
  // hawker floor (inside)
  P.do((g, H) => {
    g.fillStyle = H ? tc(29.3) : lgrad(g, H, 0, EDGE, 0, 900, [[0, '#2a2c2e'], [1, '#4a4a47']]);
    g.fillRect(0, EDGE, W, 900 - EDGE);
    g.fillStyle = H ? tc(29.6) : '#5a5e62'; g.fillRect(0, EDGE - 3, W, 5); // kerb nosing
    if (!H) {
      g.strokeStyle = 'rgba(0,0,0,.22)'; g.lineWidth = 1;
      for (let i = -40; i <= 40; i++) { const k = (900 - VPY) / (EDGE - VPY); g.beginPath(); g.moveTo(VPX + i * 46, EDGE); g.lineTo(VPX + i * 46 * k, 900); g.stroke(); }
      let y = EDGE; for (let k = 0; k < 14; k++) { y += 6 + k * 4.2; g.beginPath(); g.moveTo(0, y); g.lineTo(W, y); g.stroke(); }
    }
  });
  reflect(P, EDGE - 3, 900, { alpha: 0.38, heatAlpha: 0.05, jitter: 3, stretch: 1.6, puddles: 30, base: 0.25, seed: 5, fall: 1.2 });
  // ceiling with trusses
  P.do((g, H) => {
    g.fillStyle = H ? tc(30.4) : lgrad(g, H, 0, 0, 0, EAVE, [[0, '#1d2127'], [1, '#121418']]);
    g.beginPath(); g.moveTo(0, 0); g.lineTo(W, 0); g.lineTo(W, EAVE - 18); g.lineTo(0, EAVE - 18); g.fill();
    // corrugated roof lines toward VP
    g.strokeStyle = H ? tc(30) : 'rgba(80,90,100,.25)'; g.lineWidth = 1;
    for (let i = -40; i <= 40; i++) { const xt = VPX + i * 70; const k = (EAVE - 18) / VPY; g.beginPath(); g.moveTo(xt, 0); g.lineTo(lerp(xt, VPX, k), EAVE - 18); g.stroke(); }
    // cross trusses (perspective spacing)
    g.strokeStyle = H ? tc(30.2) : '#2c3138'; g.lineWidth = 3;
    for (const yy of [30, 92, 140, 176]) truss(g, -10, yy, W + 10, yy, (EAVE - yy) * 0.09 + 4, Math.round(26 - yy * 0.08));
    // fascia (eave beam)
    g.fillStyle = H ? tc(29.8) : '#0e1013'; g.fillRect(0, EAVE - 20, W, 22);
    g.fillStyle = H ? tc(29.6) : '#2a2f36'; g.fillRect(0, EAVE - 2, W, 2);
    // gutter drips
    if (!H) { for (let x = 6; x < W; x += 14) { g.fillStyle = 'rgba(210,220,235,.28)'; g.fillRect(x + (x * 7 % 5), EAVE + 2 + (x * 13 % 23), 1.2, 6 + (x * 17 % 9)); } }
  });
  // fluorescent tubes
  for (const [x, y, w] of [[260, 60, 120], [640, 60, 120], [1040, 60, 120], [1430, 60, 120], [420, 118, 70], [760, 118, 70], [1120, 118, 70], [1470, 118, 70], [580, 158, 44], [880, 158, 44], [1190, 158, 44]]) {
    P.do((g, H) => { g.fillStyle = H ? tc(38) : '#f4fbff'; g.fillRect(x - w / 2, y, w, Math.max(3, w * 0.05)); });
    glow(P, x, y + 3, w * 1.2, '#d8eeff', 0.35, 0, 0.45);
  }
  // steel columns framing the view
  for (const [cx, cw] of [[594, 22], [1478, 30]]) P.do((g, H) => {
    g.fillStyle = H ? tc(29.8) : lgrad(g, H, cx, 0, cx + cw, 0, [[0, '#1a1d22'], [0.4, '#4a5058'], [1, '#121418']]);
    g.fillRect(cx, 0, cw, EDGE + (cx > 1000 ? 70 : 40));
  });
  // ===== 谭记 stall (frontal Dual mapped into perspective) =====
  const D = new Dual(640, 460, 77, 28);
  stallFront(D);
  quadMap(P, D, 30, 224, 742, 572, 300, 664);
  // stall side return (left edge) & canopy shadow
  P.do((g, H) => { g.fillStyle = H ? tc(29.5) : '#0c0d10'; g.fillRect(0, 210, 32, 560); });
  // steam from stockpot (pot sits at the left of the stall)
  steam(P, 150, 470, { n: 90, rise: 330, sway: 60, drift: 90, r0: 20, r1: 90, a: 0.2, col: '#ffe6c8', t0: 58 });
  steam(P, 280, 500, { n: 50, rise: 260, sway: 40, drift: 60, r0: 16, r1: 70, a: 0.14, col: '#ffe6cc', t0: 48 });
  glow(P, 190, 520, 260, '#ffb060', 0.1, 0);
  // warm spill from the stall across the floor
  glow(P, 300, 720, 420, '#ffb060', 0.16, 0, 0.3);
  // tables & stools in the foreground
  P.do((g, H) => {
    const tbl = (x, y, r) => {
      g.fillStyle = H ? tc(29.5) : '#202326'; g.fillRect(x - 4, y, 8, r * 0.9);
      g.fillStyle = H ? tc(29.8) : '#c9c8c0'; g.beginPath(); g.ellipse(x, y, r, r * 0.22, 0, 0, 7); g.fill();
      g.fillStyle = H ? tc(29.6) : 'rgba(0,0,0,.25)'; g.beginPath(); g.ellipse(x, y + r * 0.04, r, r * 0.18, 0, 0, Math.PI); g.fill();
    };
    tbl(540, 790, 110);
    stool(g, H, 400, 868, 46, '#7d3a32'); stool(g, H, 690, 868, 46, '#2f5a4e');
    stool(g, H, 640, 800, 32, '#7d3a32');
    tbl(890, 742, 70); stool(g, H, 820, 790, 28, '#2f5a4e'); stool(g, H, 970, 784, 26, '#7d3a32');
  });
  // a diner hunched over a bowl (warm)
  figure(P, { x: 402, y: 872, h: 230, view: 'side', sit: true, top: { c: '#3c4650', t: 32.5 }, legs: { c: '#24272c' }, armL: -1.1, foreL: -0.5, armR: -0.9, foreR: -0.4, lean: 0.25, hair: { style: 'grey', c: '#4b4b4b' }, wide: 1.1 });
  P.do((g, H) => { g.fillStyle = H ? tc(68) : '#e7e2d6'; g.beginPath(); g.ellipse(555, 772, 26, 8, 0, 0, 7); g.fill(); });
  glow(P, 555, 770, 30, '#ffffff', 0.0, 12);
  // the heroine, small, from behind, at the eave line looking out into the rain
  figure(P, { x: 1070, y: 696, h: 150, view: 'back', coat: { c: '#08090b', t: 31, hem: -0.43, hood: 'down', sheen: 'rgba(120,150,170,.22)' },
    top: { c: '#0c0d10' }, legs: { c: '#121317' }, hair: { style: 'bob', c: '#050506' }, armL: 0.05, armR: 0.08, stride: 0.02,
    rim: { c: 'rgba(140,220,215,.55)', dx: 2.2 }, refl: 0.28 });
  P.do((g, H) => { if (H) { g.fillStyle = tc(38); g.beginPath(); g.arc(1078, 696 - 150 * 0.925, 2.2, 0, 7); g.fill(); } });
  glow(P, 1100, 560, 140, '#7fe3d0', 0.05, 0);
  // mist where rain meets the floor edge
  haze(P, EDGE - 40, EDGE + 10, '#9aa4b0', 0, 0.07, null);
  P.labels.push({ text: '文物招牌 · 不可更换 · 合规 ✓', x: 120, y: 205, ax: 200, ay: 250, size: 13, only: 'vis' });
  P.reads.push({ x: 184, y: 552, mode: 'mean', label: '灶台', dx: 40, dy: 60 });
}

function stallFront(D) {
  const W = D.w, Hh = D.h;
  // interior back wall (warm)
  D.do((g, H) => {
    g.fillStyle = H ? tc(31.5) : lgrad(g, H, 0, 110, 0, 320, [[0, '#6a4a2e'], [1, '#3a2a1e']]);
    g.fillRect(0, 110, W, 230);
    if (!H) { g.strokeStyle = 'rgba(255,220,170,.10)'; for (let x = 0; x < W; x += 18) { g.beginPath(); g.moveTo(x, 110); g.lineTo(x, 330); g.stroke(); } for (let y = 110; y < 330; y += 18) { g.beginPath(); g.moveTo(0, y); g.lineTo(W, y); g.stroke(); } }
    // shelves with bowls
    g.fillStyle = H ? tc(31) : '#2a1c12'; g.fillRect(250, 170, 360, 6); g.fillRect(250, 222, 360, 6);
    for (let i = 0; i < 14; i++) { g.fillStyle = H ? tc(31) : (i % 3 ? '#e8e2d2' : '#c94a3a'); g.beginPath(); g.ellipse(266 + i * 24, 166, 10, 5, 0, 0, Math.PI); g.fill(); }
    // hanging noodles
    g.fillStyle = H ? tc(31) : '#f0d79a'; for (let i = 0; i < 5; i++) g.fillRect(430 + i * 26, 232, 12, 50);
    // menu boards
    g.fillStyle = H ? tc(31) : '#efe6cf'; g.fillRect(470, 122, 130, 40);
    if (!H) { g.fillStyle = '#7a2a22'; g.font = '600 14px ' + FONT; g.fillText('云吞面　五元', 480, 140); g.fillText('叻沙　　六元', 480, 157); }
  });
  // 老谭 behind the counter
  figure(D, { x: 360, y: 430, h: 300, view: 'front', top: { c: '#ece9e0', t: 33.5 }, sleeveless: true, skin: { c: '#a07050' }, legs: { c: '#2a2a2a' },
    hair: { style: 'short', c: '#2a2a2a' }, armL: -0.5, foreL: -0.9, armR: 0.2, wide: 1.12, belly: true,
    extra: (g, H) => { g.fillStyle = H ? tc(32) : '#d8e8f0'; g.beginPath(); g.moveTo(0.06, -0.85); g.lineTo(0.13, -0.84); g.lineTo(0.12, -0.6); g.lineTo(0.08, -0.62); g.fill(); } });
  // stove + stockpot
  D.do((g, H) => {
    g.fillStyle = H ? tc(78) : '#2c2d2f'; g.fillRect(40, 268, 210, 50);
    g.fillStyle = H ? tc(47) : lgrad(g, H, 60, 0, 230, 0, [[0, '#5a5c5e'], [0.4, '#c8cacc'], [1, '#47494b']]);
    g.fillRect(70, 160, 160, 110);
    g.fillStyle = H ? tc(88) : '#8a8c8e'; g.fillRect(64, 154, 172, 10);
    if (!H) { g.fillStyle = 'rgba(80,160,255,.8)'; for (let i = 0; i < 9; i++) { g.beginPath(); g.ellipse(84 + i * 17, 272, 5, 4, 0, Math.PI, 0); g.fill(); } }
    else { g.fillStyle = tc(110); g.fillRect(76, 270, 148, 5); }
    // second pot (noodle boiler)
    g.fillStyle = H ? tc(45) : '#8e9092'; g.fillRect(150, 210, 70, 60);
  });
  // incandescent bulb light inside
  glow(D, 330, 120, 300, '#ffb46a', 0.22, 0);
  glow(D, 330, 118, 22, '#fff2d0', 0.8, 0);
  D.do((g, H) => { g.fillStyle = H ? tc(70) : '#fff6dd'; g.beginPath(); g.arc(330, 118, 6, 0, 7); g.fill(); });
  // counter: stainless steel front + glass case
  D.do((g, H) => {
    g.fillStyle = H ? tc(30.5) : lgrad(g, H, 0, 330, 0, 460, [[0, '#8f979c'], [0.15, '#4c5257'], [1, '#2a2e31']]);
    g.fillRect(0, 330, W, 130);
    if (!H) { g.fillStyle = 'rgba(255,255,255,.06)'; for (let x = 0; x < W; x += 80) g.fillRect(x, 334, 2, 126); }
    g.fillStyle = H ? tc(30) : 'rgba(200,230,240,.18)'; g.fillRect(380, 286, 220, 44);
    g.strokeStyle = H ? tc(30) : 'rgba(220,240,250,.5)'; g.strokeRect(380, 286, 220, 44);
    if (!H) { g.fillStyle = '#e8c98a'; for (let i = 0; i < 7; i++) { g.beginPath(); g.ellipse(400 + i * 28, 316, 10, 6, 0, 0, 7); g.fill(); } }
  });
  // heritage signboard: painted wood + neon outline
  D.do((g, H) => {
    g.fillStyle = H ? tc(29.8) : lgrad(g, H, 0, 0, 0, 110, [[0, '#5a1a16'], [1, '#3e110e']]);
    g.fillRect(0, 0, W, 112);
    if (!H) {
      g.strokeStyle = 'rgba(230,190,120,.55)'; g.lineWidth = 3; g.strokeRect(10, 10, W - 20, 92);
      g.font = '900 74px "Noto Serif CJK SC","Songti SC","STSong",serif'; g.textBaseline = 'middle';
      g.fillStyle = '#e9c97a'; g.fillText('谭记', 44, 58);
      g.font = '700 34px "Noto Serif CJK SC","Songti SC",serif'; g.fillText('云吞面 · 叻沙', 250, 48);
      g.font = '400 14px ' + FONT; g.fillStyle = 'rgba(233,201,122,.65)'; g.fillText('始创一九八七　南埠熟食中心第十四号', 252, 82);
      g.font = '300 6px ' + FONT; g.fillStyle = 'rgba(233,201,122,.32)'; g.fillText('二五〇份文件　宁海　七号　二〇四〇年　请　替　我　记　住　这　块　招　牌', 252, 98);
      // weathering
      const R = RNG(9); g.fillStyle = 'rgba(0,0,0,.18)'; for (let i = 0; i < 120; i++) g.fillRect(R() * W, R() * 110, R() * 30, 1);
    }
  });
  neonRect(D, 6, 6, W - 12, 100, '#ff7a9a');
  neon(D, '面', 590, 56, 46, '#8cf2c8', {});
}
function neonRect(D, x, y, w, h, col) {
  D.do((g, H) => {
    g.lineWidth = H ? 3 : 3; g.lineJoin = 'round';
    if (H) { g.strokeStyle = tc(32.5); g.strokeRect(x, y, w, h); return; }
    g.shadowColor = col; g.shadowBlur = 18; g.strokeStyle = hexA(col, 0.9); g.strokeRect(x, y, w, h);
    g.shadowBlur = 4; g.strokeStyle = mixc(col, '#ffffff', 0.6); g.lineWidth = 1.5; g.strokeRect(x, y, w, h);
  });
}
