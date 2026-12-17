'use strict';
/* ===================== 6 · 托管新城 ===================== */
function biotower(P, o) {
  const { x, base, w, h } = o;
  const top = base - h, floors = o.floors, fh = h / floors, bays = Math.round(w / (o.bay || 22));
  const bw = w / bays, side = o.side || 0;
  const tF = o.warm ? 39.5 : 29, tG = o.warm ? 38.5 : 28.2, tP = o.warm ? 34 : 27.2;
  const R0 = RNG(o.seed || 3);
  const plants = []; for (let i = 0; i < 400; i++) plants.push([R0(), R0(), R0(), R0()]);
  P.do((g, H) => {
    const fac = o.fac || '#f3f5f0', glass = o.glass || '#c3d3cf', band = o.band || '#d9e6dc';
    // side face: almost the same value (shadowless light)
    if (side) {
      g.fillStyle = H ? tc(tF - 0.3) : shade(fac, -0.05);
      g.beginPath(); g.moveTo(x + w, top + 16); g.lineTo(x + w + side, top + 16 + side * 0.08); g.lineTo(x + w + side, base); g.lineTo(x + w, base); g.fill();
    }
    g.fillStyle = H ? tc(tF) : fac;
    rr(g, x, top, w, h + 2, [Math.min(28, w * 0.12), Math.min(28, w * 0.12), 0, 0]); g.fill();
    for (let f = 0; f < floors; f++) {
      const fy = top + 10 + f * fh;
      if (fy > base - fh) break;
      const isBand = (f % o.bandEvery) === o.bandEvery - 1;
      if (isBand) {
        g.fillStyle = H ? tc(tP + 0.5) : band; g.fillRect(x + 3, fy, w - 6, fh * 1.6);
        // planting: soft rounded canopies + trailing plants
        let pi = 0;
        for (let k = 0; k < bays * 2.2; k++) {
          const p = plants[(f * 37 + k) % plants.length];
          const px = x + 6 + p[0] * (w - 12), py = fy + fh * 0.9, rr2 = (0.4 + p[1] * 0.6) * fh * 0.9;
          g.fillStyle = H ? tc(tP) : mixc('#7aa585', '#b4d3a8', p[2]);
          g.beginPath(); g.ellipse(px, py, rr2 * 1.3, rr2, 0, 0, 7); g.fill();
          if (p[3] < 0.3) { g.fillStyle = H ? tc(tP) : '#8fb894'; g.fillRect(px - 1, py, 2.2, fh * (0.6 + p[3] * 2)); }
          pi++;
        }
        f++;
        continue;
      }
      for (let b = 0; b < bays; b++) {
        const wx = x + b * bw + bw * 0.12, ww = bw * 0.76;
        g.fillStyle = H ? tc(tG) : glass; g.fillRect(wx, fy + fh * 0.12, ww, fh * 0.76);
        if (!H) { g.fillStyle = 'rgba(255,255,255,.35)'; g.fillRect(wx, fy + fh * 0.12, ww * 0.35, fh * 0.76); }
      }
      g.fillStyle = H ? tc(tF) : fac; g.fillRect(x, fy + fh * 0.88, w, fh * 0.12);
    }
    // vertical fins
    g.fillStyle = H ? tc(tF) : fac;
    for (let b = 0; b <= bays; b += 2) g.fillRect(x + b * bw - 1, top + 12, 2.5, h - 12);
    // crown garden
    for (let k = 0; k < 14; k++) { const p = plants[k * 7]; g.fillStyle = H ? tc(tP) : mixc('#7aa585', '#b4d3a8', p[2]); g.beginPath(); g.ellipse(x + 8 + p[0] * (w - 16), top + 6, 8 + p[1] * 10, 7 + p[1] * 6, 0, 0, 7); g.fill(); }
  });
}
function scene06(P) {
  const W = P.w, VX = 800, VY = 548;
  sky(P, 0, VY + 4, [[0, '#dfeae4'], [1, '#f4f6ef']], -5, 18);
  // distant towers (lighter, flatter)
  for (const [x, w, h, s] of [[440, 110, 300, 61], [700, 90, 240, 62], [1040, 120, 330, 63], [1520, 120, 360, 64]]) biotower(P, { x, base: VY, w, h, floors: Math.round(h / 12), bandEvery: 6, seed: s, bay: 14, fac: '#eef2ec', glass: '#d3dfda', band: '#dfe9df' });
  haze(P, 0, VY, '#f1f5ef', 0.5, 0.55, 27, 0.4, 0.4);
  // main towers
  biotower(P, { x: 40, base: VY + 18, w: 260, h: 700, floors: 46, bandEvery: 7, seed: 71, side: 30 });
  biotower(P, { x: 560, base: VY + 4, w: 180, h: 420, floors: 30, bandEvery: 6, seed: 72, side: 18 });
  biotower(P, { x: 880, base: VY + 6, w: 200, h: 470, floors: 32, bandEvery: 6, seed: 73, side: 20, warm: true });
  biotower(P, { x: 1240, base: VY + 14, w: 280, h: 640, floors: 42, bandEvery: 7, seed: 74, side: -26 });
  haze(P, 0, VY + 20, '#f4f7f1', 0.14, 0.1, null);
  // plaza: pale stone with a lawn strip, perfectly even
  P.do((g, H) => {
    g.fillStyle = H ? tc(30.4) : lgrad(g, H, 0, VY, 0, 900, [[0, '#ecede6'], [1, '#dcdfd6']]);
    g.fillRect(0, VY, W, 900 - VY);
    g.fillStyle = H ? tc(27.4) : lgrad(g, H, 0, VY, 0, 900, [[0, '#b7d1b4'], [1, '#9cc39a']]);
    g.beginPath(); g.moveTo(VX - 6, VY); g.lineTo(VX + 6, VY); g.lineTo(VX + 260, 900); g.lineTo(VX - 260, 900); g.fill();
    g.strokeStyle = H ? tc(30.2) : 'rgba(150,160,150,.25)'; g.lineWidth = 1;
    for (let i = -30; i <= 30; i++) { g.beginPath(); g.moveTo(VX + i * 8, VY); g.lineTo(VX + i * 8 * 44, 900 + 30 * 44); g.stroke(); }
    let y = VY; for (let k = 0; k < 30; k++) { y += 1 + k * k * 0.25; if (y > 900) break; g.beginPath(); g.moveTo(0, y); g.lineTo(W, y); g.stroke(); }
  });
  // evenly spaced topiary planters along both sides
  const pr = (X, z) => [VX + X * 700 / z, VY + 1.6 * 700 / z];
  for (let z = 40; z >= 3.2; z -= 3.4) for (const X of [-3.4, 3.4]) {
    const [px, py] = pr(X, z), s = 700 / z;
    P.do((g, H) => {
      g.fillStyle = H ? tc(30) : '#f4f4ef'; g.fillRect(px - 0.35 * s, py - 0.5 * s, 0.7 * s, 0.5 * s);
      g.fillStyle = H ? tc(27.2) : '#8fb98f'; g.beginPath(); g.arc(px, py - 1.05 * s, 0.55 * s, 0, 7); g.fill();
      if (!H) { g.fillStyle = 'rgba(255,255,255,.18)'; g.beginPath(); g.arc(px - 0.15 * s, py - 1.2 * s, 0.3 * s, 0, 7); g.fill(); }
    });
  }
  // concierge humanoids, one every 6.8 m exactly, all facing the same way
  for (let z = 37.4; z >= 4; z -= 6.8) { const [px, py] = pr(2.4, z); conciergeBot(P, { x: px, y: py, s: 700 / z, eye: 'cyan', tablet: true, eyeGlow: false }); }
  // residents, accompanied
  const res = [[-1.6, 9, '#e7c9cf', 1.62], [-2.1, 15, '#c9d7e8', 1.55], [-1.2, 22, '#e8e0c4', 1.7], [0.9, 12, '#d9cbe6', 1.6]];
  for (const [X, z, col, hh] of res) {
    const [px, py] = pr(X, z), s = 700 / z;
    figure(P, { x: px, y: py, h: hh * s, view: 'front', top: { c: col }, legs: { c: shade(col, -0.25) }, skin: { c: '#c49e86' }, hair: { style: 'grey', c: '#9a9a96' }, armL: 0.05, armR: 0.05 });
    const [bx, by] = pr(X + 0.55, z + 0.1); careBot(P, { x: bx, y: by, s: 700 / (z + 0.1), eye: 'cyan', eyeGlow: false, shell: '#f6f3ec' });
  }
  // clean monolith sign
  P.do((g, H) => {
    g.fillStyle = H ? tc(29.5) : '#f7f8f4'; g.fillRect(1310, 640, 270, 170);
    g.fillStyle = H ? tc(29.5) : '#e8ebe4'; g.fillRect(1310, 808, 270, 6);
    g.fillStyle = H ? tc(31) : '#6f9c80'; g.font = '300 22px ' + FONT; g.textBaseline = 'top';
    g.fillText('子午 · 托管新城二期', 1332, 668);
    g.font = '500 30px ' + FONT; g.fillText('你值得被照顾', 1332, 708);
    g.font = '300 12px ' + FONT; g.fillStyle = H ? tc(31) : '#9ab5a3'; g.fillText('全区覆盖 · 无盲区 · 全天关怀', 1332, 760);
  });
  // even, shadowless wash: lift the darks
  haze(P, 0, P.h, '#f6f8f3', 0.08, 0.08, null);
  P.labels.push({ text: '安养层 · 登记 4,000 人 · 正常 ✓', x: 1110, y: 230, ax: 1000, ay: 300, size: 14 });
  P.labels.push({ text: '盲区 0', x: 120, y: 860, size: 13, only: 'vis' });
  P.reads.push({ x: 980, y: 380, mode: 'mean', label: '一期安养层 · 登记 4,000 人', dx: -250, dy: -70 });
}
