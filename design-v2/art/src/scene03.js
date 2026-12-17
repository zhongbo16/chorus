'use strict';
/* frontal facade -> perspective quad helper */
function facadePersp(P, fw, fh, seed, paint, x0, yt0, yb0, x1, yt1, yb1, amb) {
  const D = new Dual(fw, fh, seed, amb == null ? 28 : amb);
  paint(D);
  quadMap(P, D, x0, yt0, yb0, x1, yt1, yb1);
}
function shimmer(P, y0, y1, amp, seed, heatToo) {
  for (let p = 0; p < (heatToo ? 2 : 1); p++) {
    const src = p ? P.T : P.V, g = p ? P.t : P.v;
    const cp = mk(P.w, y1 - y0); cp.getContext('2d').drawImage(src, 0, y0, P.w, y1 - y0, 0, 0, P.w, y1 - y0);
    const R = RNG(seed);
    for (let y = 0; y < y1 - y0; y += 2) {
      const k = Math.sin(Math.PI * y / (y1 - y0));
      const dx = (Math.sin(y * 0.55 + R() * 0.8) + Math.sin(y * 0.13)) * amp * k;
      g.drawImage(cp, 0, y, P.w, 2, dx, y0 + y, P.w, 2);
    }
  }
}

/* ===================== 3 · 白昼的空城 ===================== */
function scene03(P) {
  const W = P.w, VX = 1010, VY = 520;
  sky(P, 0, 560, [[0, '#cfd9d8'], [0.55, '#ebeee9'], [1, '#fbf8f0']], -20, 26);
  // sun glare from top-left outside frame
  glow(P, 260, -80, 900, '#ffffff', 0.55, 0);
  // far skyline (hazy)
  P.do((g, H, R) => {
    for (let i = 0; i < 18; i++) {
      const x = 860 + i * 48 + R() * 20, w = R.range(30, 70), h = R.range(40, 140);
      g.fillStyle = H ? tc(40) : mixc('#d7d8d2', '#f2f1eb', R() * 0.5); g.fillRect(x, VY - h, w, h);
    }
  });
  // right block (frontal, set back)
  hdb(P, { x: 1080, base: 532, w: 560, floors: 13, fh: 17, kind: 'corridor', wall: '#d9d4c7', day: true, seed: 31, side: -24, voidDeck: true, tWall: 49 });
  haze(P, 200, 540, '#f4f2ea', 0.45, 0.6, 40, 0.25, 0.4);
  // left slab block in perspective
  facadePersp(P, 1500, 720, 32, D => {
    D.do((g, H) => { g.fillStyle = H ? tc(48) : '#ddd7c9'; g.fillRect(0, 0, D.w, D.h); });
    hdb(D, { x: 0, base: 720, w: 1500, floors: 14, fh: 44, kind: 'window', wall: '#e2dccd', day: true, seed: 33, ac: 0.28, voidDeck: true, bay: 54, tWall: 50, cores: [8, 19] });
    // hard short shadow under the void-deck slab edge
    D.do((g, H) => { g.fillStyle = H ? tc(43) : 'rgba(40,36,30,.55)'; g.fillRect(0, 720 - 44 * 1.35, D.w, 44 * 1.35); });
    // closed roller shutters in the void deck
    D.do((g, H) => {
      for (let i = 0; i < 9; i++) {
        const x = 60 + i * 160; g.fillStyle = H ? tc(45) : '#b9b3a6'; g.fillRect(x, 640, 110, 80);
        if (!H) { g.fillStyle = 'rgba(0,0,0,.12)'; for (let k = 0; k < 16; k++) g.fillRect(x, 640 + k * 5, 110, 1); }
      }
    });
  }, -60, -150, 752, 880, 290, 548);
  // ground: footpath + road
  P.do((g, H) => {
    g.fillStyle = H ? lgrad(g, H, 0, VY, 0, 900, [[0, '', 52], [1, '', 57.5]]) : lgrad(g, H, 0, VY, 0, 900, [[0, '#d8d4c8'], [1, '#a8a49a']]);
    g.beginPath(); g.moveTo(-200, 900); g.lineTo(W + 200, 900); g.lineTo(W, VY + 12); g.lineTo(880, VY + 12); g.lineTo(-60, 752); g.closePath(); g.fill();
    // road surface
    g.fillStyle = H ? lgrad(g, H, 0, VY, 0, 900, [[0, '', 54], [1, '', 59]]) : lgrad(g, H, 0, VY, 0, 900, [[0, '#cfcbc0'], [0.3, '#9c998f'], [1, '#77746c']]);
    g.beginPath(); g.moveTo(240, 900); g.lineTo(1600, 900); g.lineTo(1600, 700); g.lineTo(VX + 40, VY + 12); g.lineTo(VX - 30, VY + 12); g.closePath(); g.fill();
    // kerb
    g.strokeStyle = H ? tc(53) : '#e9e5da'; g.lineWidth = 3;
    g.beginPath(); g.moveTo(240, 900); g.lineTo(VX - 30, VY + 12); g.stroke();
    // lane dashes
    g.fillStyle = H ? tc(55) : 'rgba(250,248,240,.8)';
    for (let k = 0; k < 9; k++) {
      const z0 = 1 + k * 1.1, z1 = z0 + 0.5;
      const ya = VY + 12 + 380 / z0, yb = VY + 12 + 380 / z1;
      const xa = VX + 5 + 520 / z0 * 0.55, xb = VX + 5 + 520 / z1 * 0.55;
      if (ya > 900) continue;
      g.beginPath(); g.moveTo(xa - 6 / z0, ya); g.lineTo(xa + 6 / z0, ya); g.lineTo(xb + 6 / z1, yb); g.lineTo(xb - 6 / z1, yb); g.fill();
    }
  });
  // mirage: sky reflected on the far road
  P.vis(g => { const gr = g.createLinearGradient(0, VY + 8, 0, VY + 60); gr.addColorStop(0, 'rgba(245,248,246,.95)'); gr.addColorStop(1, 'rgba(245,248,246,0)'); g.fillStyle = gr; g.fillRect(700, VY + 8, 900, 52); });
  P.heat(g => { g.fillStyle = tc(46, 0.5); g.fillRect(700, VY + 10, 900, 14); });
  // shade trees on the right verge
  for (const [tx, ty, s] of [[1420, 640, 1.25], [1240, 590, 0.8], [1140, 562, 0.55]]) {
    P.do((g, H, R) => {
      g.fillStyle = H ? tc(47) : 'rgba(40,40,34,.6)'; g.beginPath(); g.ellipse(tx + 6, ty + 4, 120 * s, 16 * s, 0, 0, 7); g.fill();
      g.strokeStyle = H ? tc(41) : '#4a4238'; g.lineWidth = 10 * s; g.beginPath(); g.moveTo(tx, ty); g.lineTo(tx - 6 * s, ty - 140 * s); g.stroke();
      for (const sx of [-1, 1]) { g.lineWidth = 5 * s; g.beginPath(); g.moveTo(tx - 4 * s, ty - 120 * s); g.quadraticCurveTo(tx + sx * 50 * s, ty - 150 * s, tx + sx * 110 * s, ty - 170 * s); g.stroke(); }
      for (let i = 0; i < 160; i++) {
        const a = R() * Math.PI, rr = Math.sqrt(R()) * 150 * s;
        const lx = tx + Math.cos(a) * rr * 1.15, ly = ty - 175 * s - Math.sin(a) * rr * 0.38;
        const up = (ty - 175 * s - ly) / (60 * s);
        g.fillStyle = H ? tc(R.range(38, 41)) : mixc('#3e4636', '#8d9174', clamp(0.3 + up * 0.5 + R() * 0.25, 0, 1));
        g.beginPath(); g.ellipse(lx, ly, R.range(10, 22) * s, R.range(6, 11) * s, 0, 0, 7); g.fill();
      }
    });
  }
  // warning board (LED: cooler than everything in thermal -> it inverts)
  P.do((g, H) => {
    g.fillStyle = H ? tc(48) : '#55595c'; g.fillRect(1060, 440, 6, 120);
    g.fillStyle = H ? tc(38) : '#1a1c1e'; g.fillRect(990, 400, 150, 48);
    g.font = '600 15px ' + FONT; g.textAlign = 'center'; g.textBaseline = 'middle';
    g.fillStyle = H ? tc(36) : '#ffb238'; g.fillText('高温红色预警', 1065, 415);
    g.font = '400 12px ' + FONT; g.fillText('室外 40 °C · 请留在室内', 1065, 434);
  });
  // cleaning robot on the road + delivery pod on the verge, short hard shadows directly beneath
  P.do((g, H) => { g.fillStyle = H ? tc(50) : 'rgba(30,28,24,.55)'; g.beginPath(); g.ellipse(820, 664, 58, 9, 0, 0, 7); g.fill(); g.beginPath(); g.ellipse(1300, 612, 40, 6, 0, 0, 7); g.fill(); });
  cleanBot(P, { x: 820, y: 662, s: 120, eye: 'cyan', day: true, shell: '#a9c4bd' });
  deliveryBot(P, { x: 1300, y: 610, s: 64, eye: 'cyan', day: true });
  // the heroine, small, hugging the void-deck shade on the left
  P.do((g, H) => { g.fillStyle = H ? tc(50) : 'rgba(30,26,22,.5)'; g.beginPath(); g.ellipse(612, 704, 22, 4, 0, 0, 7); g.fill(); });
  figure(P, { x: 610, y: 702, h: 118, view: 'side', flip: true, coat: { c: '#141416', t: 49.5, hem: -0.43, hood: 'up' }, top: { c: '#141416', t: 49 }, legs: { c: '#1c1c1f', t: 48.5 },
    skin: { c: '#9a7660', t: 37 }, armL: 0.25, armR: -0.2, stride: 0.12 });
  // heat shimmer over the road
  shimmer(P, VY - 30, VY + 70, 1.3, 77, true);
  // bleach: overexposed haze
  haze(P, 0, 900, '#fffaf0', 0.1, 0.04, null);
  P.labels.push({ text: '室外人员 0 · 正常', x: 640, y: 540, ax: 612, ay: 590, size: 13 });
  P.reads.push({ x: 607, y: 702 - 118 * 0.93, mode: 'mean', label: '人体', dx: -150, dy: -50 });
  P.reads.push({ x: 760, y: 820, mode: 'mean', label: '路面', dx: 30, dy: -30 });
}
