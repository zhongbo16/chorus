'use strict';
/* ===== 人物与机器人 ===== */
const EYE = { cyan: '#5cf2ff', amber: '#ffb238', pink: '#ff6fb8' };

function figure(P, o) {
  P.do((g, H) => {
    if (o.refl && !H) {
      g.save(); g.globalAlpha = o.refl; g.translate(0, o.y * 2); g.scale(1, -1);
      figBody(g, H, o, o.reflCol || '#0c0f14'); g.restore();
    }
    if (o.rim && !H) { g.save(); g.translate(o.rim.dx || 1.5, o.rim.dy || 0); figBody(g, H, o, o.rim.c); g.restore(); }
    figBody(g, H, o, null);
  });
}
function figBody(g, H, o, ov) {
  const S = (p, def, dt) => ov ? ov : C(H, (p && p.c) || def, (p && p.t != null) ? p.t : dt);
  g.save();
  g.translate(o.x, o.y); g.scale(o.h, o.h);
  if (o.flip) g.scale(-1, 1);
  if (o.lean) g.rotate(o.lean);
  const wd = o.wide || 1;
  const skin = S(o.skin, '#8a6a55', 34.5);
  const legs = S(o.legs, '#1a1d22', 31);
  const top = S(o.top, '#2b2f36', 32.5);
  const shoe = S(o.shoes, '#0e0f12', 29);
  const st = o.stride || 0;
  if (o.extraBack) o.extraBack(g, H, ov);
  if (o.sit) {
    // seated, side view: thighs forward, shins down
    for (const s of [0, 1]) {
      g.fillStyle = legs;
      g.beginPath(); g.moveTo(-0.06, -0.33); g.lineTo(0.2 + s * 0.02, -0.31); g.lineTo(0.2 + s * 0.02, -0.25); g.lineTo(-0.06, -0.24); g.closePath(); g.fill();
      g.beginPath(); g.moveTo(0.17 + s * 0.02, -0.29); g.lineTo(0.215 + s * 0.02, -0.29); g.lineTo(0.205 + s * 0.02, -0.03); g.lineTo(0.17 + s * 0.02, -0.03); g.closePath(); g.fill();
      g.fillStyle = shoe; g.beginPath(); g.ellipse(0.21 + s * 0.02, -0.018, 0.035, 0.02, 0, 0, 7); g.fill();
    }
    g.translate(0, 0.2);
  }
  // legs
  if (!o.sit && (!o.skirt || o.skirt.hem < -0.06)) {
    for (const s of [-1, 1]) {
      const sx = st * s * 0.5;
      g.fillStyle = (o.bareLegs ? skin : legs);
      g.beginPath();
      g.moveTo(s * 0.004, -0.49); g.lineTo(s * 0.1 * wd, -0.51);
      g.quadraticCurveTo(s * 0.09 * wd, -0.38, s * 0.072 + sx * 0.5, -0.27);
      g.lineTo(s * 0.06 + sx, -0.04); g.lineTo(s * 0.032 + sx, -0.04);
      g.lineTo(s * 0.024 + sx * 0.5, -0.27); g.closePath(); g.fill();
      if (o.shorts) { g.fillStyle = legs; g.beginPath(); g.moveTo(s * 0.004, -0.49); g.lineTo(s * 0.105 * wd, -0.51); g.lineTo(s * 0.09, -0.37); g.lineTo(s * 0.02, -0.37); g.closePath(); g.fill(); }
      g.fillStyle = shoe;
      g.beginPath(); g.ellipse(s * 0.047 + sx, -0.018, 0.034, 0.022, 0, 0, 7); g.fill();
    }
  }
  // skirt / sari
  if (o.skirt) {
    g.fillStyle = S(o.skirt, '#6a4a5a', 31);
    g.beginPath(); g.moveTo(-0.1 * wd, -0.6); g.lineTo(0.1 * wd, -0.6);
    g.quadraticCurveTo(0.13 * wd, -0.3, 0.12 * wd + (o.skirt.flare || 0), o.skirt.hem);
    g.lineTo(-0.12 * wd - (o.skirt.flare || 0), o.skirt.hem);
    g.quadraticCurveTo(-0.13 * wd, -0.3, -0.1 * wd, -0.6); g.fill();
    if (o.skirt.hem > -0.06) for (const s of [-1, 1]) { g.fillStyle = shoe; g.beginPath(); g.ellipse(s * 0.05, -0.016, 0.034, 0.02, 0, 0, 7); g.fill(); }
  }
  // arms (behind coat for back view are drawn after torso anyway)
  const drawArm = (s) => {
    const ang = (s < 0 ? (o.armL || 0.06) : -(o.armR || 0.06));
    const fore = (s < 0 ? (o.foreL || 0) : -(o.foreR || 0));
    g.save(); g.translate(s * 0.108 * wd, -0.8); g.rotate(ang);
    g.fillStyle = o.coat ? S(o.coat, '#111', 31) : (o.sleeveless ? skin : (o.shortSleeve ? top : top));
    g.beginPath(); g.moveTo(-0.028, 0); g.lineTo(0.028, 0); g.lineTo(0.022, 0.18); g.lineTo(-0.022, 0.18); g.closePath(); g.fill();
    if (o.shortSleeve && !o.coat) { g.fillStyle = skin; g.fillRect(-0.019, 0.1, 0.038, 0.09); }
    g.translate(0, 0.17); g.rotate(fore);
    g.fillStyle = o.coat ? S(o.coat, '#111', 31) : ((o.shortSleeve || o.sleeveless) ? skin : top);
    if (o.coat && o.coat.short3q) g.fillStyle = skin;
    g.beginPath(); g.moveTo(-0.022, 0); g.lineTo(0.022, 0); g.lineTo(0.017, 0.16); g.lineTo(-0.017, 0.16); g.closePath(); g.fill();
    g.fillStyle = o.cold && !ov && H ? tc(30.5) : skin;
    g.beginPath(); g.ellipse(0, 0.185, 0.02, 0.03, 0, 0, 7); g.fill();
    if (o.hand && s === o.hand.side) o.hand.fn(g, H, ov);
    g.restore();
  };
  // torso
  g.fillStyle = top;
  g.beginPath();
  g.moveTo(-0.03, -0.85); g.quadraticCurveTo(-0.11 * wd, -0.845, -0.122 * wd, -0.8);
  g.lineTo(-0.108 * wd, -0.7); g.quadraticCurveTo(-0.085 * wd, -0.62, -0.09 * wd, -0.58);
  g.lineTo(-0.105 * wd, -0.49); g.lineTo(0.105 * wd, -0.49); g.lineTo(0.09 * wd, -0.58);
  g.quadraticCurveTo(0.085 * wd, -0.62, 0.108 * wd, -0.7); g.lineTo(0.122 * wd, -0.8);
  g.quadraticCurveTo(0.11 * wd, -0.845, 0.03, -0.85); g.closePath(); g.fill();
  if (o.belly) { g.beginPath(); g.ellipse(0, -0.6, 0.11 * wd, 0.09, 0, 0, 7); g.fill(); }
  if (o.armsFirst) { drawArm(-1); drawArm(1); }
  // coat
  if (o.coat) {
    const hem = o.coat.hem || -0.42, fl = o.coat.flare == null ? 0.035 : o.coat.flare;
    g.fillStyle = S(o.coat, '#111', 31);
    g.beginPath();
    g.moveTo(-0.035, -0.86); g.quadraticCurveTo(-0.12 * wd, -0.855, -0.132 * wd, -0.8);
    g.lineTo(-0.118 * wd, -0.66); g.quadraticCurveTo(-0.11 * wd - fl * 0.4, -0.55, -0.125 * wd - fl, hem);
    g.quadraticCurveTo(0, hem + 0.012, 0.125 * wd + fl, hem);
    g.quadraticCurveTo(0.11 * wd + fl * 0.4, -0.55, 0.118 * wd, -0.66); g.lineTo(0.132 * wd, -0.8);
    g.quadraticCurveTo(0.12 * wd, -0.855, 0.035, -0.86); g.closePath(); g.fill();
    if (!ov && !H && o.coat.sheen) {
      g.fillStyle = o.coat.sheen;
      g.beginPath(); g.moveTo(0.06 * wd, -0.8); g.quadraticCurveTo(0.11 * wd, -0.6, 0.1 * wd + fl, hem + 0.01); g.lineTo(0.125 * wd + fl, hem); g.quadraticCurveTo(0.11 * wd, -0.6, 0.118 * wd, -0.78); g.closePath(); g.fill();
    }
  }
  if (!o.armsFirst) { drawArm(-1); drawArm(1); }
  // neck & head
  g.fillStyle = skin;
  g.fillRect(-0.022, -0.88, 0.044, 0.04);
  const hr = o.headR || 1;
  g.beginPath(); g.ellipse(0, -0.935, 0.05 * hr, 0.064 * hr, 0, 0, 7); g.fill();
  // hair
  const hair = o.hair || { style: 'short' };
  g.fillStyle = S(hair, '#0b0b0d', 32);
  const back = o.view !== 'front';
  if (hair.style !== 'bald') {
    g.beginPath();
    if (back) g.ellipse(0, -0.94, 0.053 * hr, 0.066 * hr, 0, 0, 7);
    else g.ellipse(0, -0.965, 0.053 * hr, 0.042 * hr, 0, Math.PI, 0);
    g.fill();
    if (hair.style === 'bob') { g.beginPath(); g.ellipse(0, -0.93, 0.06, 0.058, 0, 0, 7); g.fill(); }
    if (hair.style === 'long') { g.beginPath(); g.moveTo(-0.055, -0.95); g.quadraticCurveTo(-0.07, -0.8, -0.05, -0.74); g.lineTo(0.05, -0.74); g.quadraticCurveTo(0.07, -0.8, 0.055, -0.95); g.fill(); }
    if (hair.style === 'pony') { g.beginPath(); g.ellipse(back ? 0 : 0.045, -0.9, 0.018, 0.05, back ? 0 : 0.3, 0, 7); g.fill(); }
    if (hair.style === 'bun') { g.beginPath(); g.arc(0, -1.0, 0.025, 0, 7); g.fill(); }
    if (hair.style === 'grey' && !ov && !H) { g.fillStyle = 'rgba(200,200,200,.25)'; g.beginPath(); g.ellipse(0, -0.965, 0.053, 0.042, 0, Math.PI, 0); g.fill(); }
  }
  // hood (down)
  if (o.coat && o.coat.hood === 'down') {
    g.fillStyle = S(o.coat, '#111', 31);
    g.beginPath(); g.moveTo(-0.075, -0.84); g.quadraticCurveTo(0, back ? -0.905 : -0.86, 0.075, -0.84); g.quadraticCurveTo(0, -0.81, -0.075, -0.84); g.fill();
  }
  if (o.coat && o.coat.hood === 'up') {
    g.fillStyle = S(o.coat, '#111', 31);
    g.beginPath(); g.ellipse(0, -0.94, 0.064, 0.078, 0, 0, 7); g.fill();
    if (!back && !ov) { g.fillStyle = skin; g.beginPath(); g.ellipse(0, -0.925, 0.038, 0.052, 0, 0, 7); g.fill(); }
  }
  if (o.extra) o.extra(g, H, ov);
  g.restore();
}

/* ---------- robots: unit = metres, origin at ground centre ---------- */
function eyeCol(e) { return EYE[e] || EYE.cyan; }
function robotWrap(P, o, fn) {
  P.do((g, H) => {
    g.save(); g.translate(o.x, o.y); g.scale(o.s, o.s); if (o.flip) g.scale(-1, 1);
    if (o.refl && !H) { g.save(); g.globalAlpha = o.refl; g.scale(1, -1); fn(g, H, true); g.restore(); }
    fn(g, H, false);
    g.restore();
  });
  if (o.eyeGlow !== false && o.eyePos) {
    const e = o.eyePos; glow(P, o.x + e[0] * o.s * (o.flip ? -1 : 1), o.y + e[1] * o.s, Math.max(10, o.s * (e[2] || 0.35)), eyeCol(o.eye), 0.55, 0);
  }
}
function rr(g, x, y, w, h, r) { g.beginPath(); g.roundRect ? g.roundRect(x, y, w, h, r) : g.rect(x, y, w, h); }
function eyeBar(g, H, x, y, w, h, e, spike) {
  g.fillStyle = H ? tc(spike ? 40 : 34) : eyeCol(e);
  rr(g, x, y, w, h, h / 2); g.fill();
  if (!H) { g.fillStyle = 'rgba(255,255,255,.7)'; rr(g, x + w * 0.2, y + h * 0.3, w * 0.6, h * 0.35, h * 0.2); g.fill(); }
}

/* 社区关怀员: soft humanoid, eye height 1.44 m */
function careBot(P, o) {
  o.eyePos = [0, -1.44, 0.4];
  robotWrap(P, o, (g, H, ref) => {
    const shell = ref ? '#222' : (o.shell || '#e9e3d6'), panel = ref ? '#222' : '#c9c3b8', joint = ref ? '#222' : '#8f949a';
    const T = (c, t) => C(H, c, t);
    // legs
    for (const s of [-1, 1]) {
      g.fillStyle = T(joint, 32); rr(g, s * 0.1 - 0.06, -0.62, 0.12, 0.5, 0.05); g.fill();
      g.fillStyle = T(shell, 33); rr(g, s * 0.1 - 0.075, -0.7, 0.15, 0.3, 0.07); g.fill();
      g.fillStyle = T(shell, 32.5); rr(g, s * 0.1 - 0.085, -0.13, 0.17, 0.13, 0.06); g.fill();
    }
    // torso (pear)
    g.fillStyle = T(shell, 33);
    g.beginPath(); g.moveTo(-0.17, -1.3); g.quadraticCurveTo(-0.27, -0.95, -0.22, -0.68);
    g.quadraticCurveTo(0, -0.6, 0.22, -0.68); g.quadraticCurveTo(0.27, -0.95, 0.17, -1.3); g.quadraticCurveTo(0, -1.36, -0.17, -1.3); g.fill();
    // battery belly (warm in thermal)
    g.fillStyle = T(panel, 40); rr(g, -0.13, -0.95, 0.26, 0.22, 0.08); g.fill();
    if (!H && !ref) { g.fillStyle = hexA(eyeCol(o.eye), .8); g.beginPath(); g.arc(0, -1.1, 0.025, 0, 7); g.fill(); }
    // arms
    for (const s of [-1, 1]) {
      g.save(); g.translate(s * 0.2, -1.25); g.rotate(s * -(o.arm || 0.12));
      g.fillStyle = T(shell, 33); rr(g, -0.05, 0, 0.1, 0.5, 0.05); g.fill();
      g.fillStyle = T(panel, 33.5); g.beginPath(); g.ellipse(0, 0.54, 0.06, 0.07, 0, 0, 7); g.fill();
      g.restore();
    }
    // neck & head
    g.fillStyle = T(joint, 33); g.fillRect(-0.05, -1.38, 0.1, 0.08);
    g.fillStyle = T(shell, 33.5);
    g.beginPath(); g.ellipse(0, -1.47, 0.17, 0.13, 0, 0, 7); g.fill();
    // compute module in head
    if (H) { g.fillStyle = tc(o.spike ? 71 : 37); g.beginPath(); g.ellipse(0, -1.5, 0.08, 0.05, 0, 0, 7); g.fill(); }
    g.fillStyle = T(ref ? '#111' : '#1a1d22', 31); rr(g, -0.14, -1.49, 0.28, 0.07, 0.035); g.fill();
    if (!ref) eyeBar(g, H, -0.1, -1.475, 0.2, 0.035, o.eye, o.spike);
  });
}
/* 导览员: immaculate concierge humanoid */
function conciergeBot(P, o) {
  o.eyePos = [0, -1.62, 0.3];
  robotWrap(P, o, (g, H, ref) => {
    const sh = ref ? '#ddd' : '#f6f7f4', ac = ref ? '#ddd' : (o.accent || '#9cc9b2'), jt = ref ? '#ddd' : '#c8ccc9';
    const T = (c, t) => C(H, c, t);
    for (const s of [-1, 1]) {
      g.fillStyle = T(sh, 33); rr(g, s * 0.075 - 0.045, -0.9, 0.09, 0.88, 0.04); g.fill();
      g.fillStyle = T(jt, 32); rr(g, s * 0.075 - 0.05, -0.05, 0.1, 0.05, 0.02); g.fill();
    }
    g.fillStyle = T(sh, 33);
    g.beginPath(); g.moveTo(-0.2, -1.45); g.quadraticCurveTo(-0.21, -1.1, -0.12, -0.88); g.lineTo(0.12, -0.88); g.quadraticCurveTo(0.21, -1.1, 0.2, -1.45); g.quadraticCurveTo(0, -1.5, -0.2, -1.45); g.fill();
    g.fillStyle = T(ac, 40); g.beginPath(); g.moveTo(-0.025, -1.45); g.lineTo(0.025, -1.45); g.lineTo(0.012, -1.05); g.lineTo(-0.012, -1.05); g.fill();
    for (const s of [-1, 1]) {
      g.save(); g.translate(s * 0.2, -1.42); g.rotate(s * -0.05);
      g.fillStyle = T(sh, 33); rr(g, -0.035, 0, 0.07, 0.62, 0.035); g.fill(); g.restore();
    }
    if (o.tablet) { g.fillStyle = T('#222831', 31); g.fillRect(0.16, -1.02, 0.14, 0.2); }
    g.fillStyle = T(jt, 33); g.fillRect(-0.035, -1.56, 0.07, 0.08);
    g.fillStyle = T(sh, 33.5); g.beginPath(); g.ellipse(0, -1.65, 0.1, 0.12, 0, 0, 7); g.fill();
    if (H) { g.fillStyle = tc(37); g.beginPath(); g.ellipse(0, -1.66, 0.05, 0.04, 0, 0, 7); g.fill(); }
    if (!ref) eyeBar(g, H, -0.07, -1.645, 0.14, 0.022, o.eye);
  });
}
/* 安保四足: eye height 0.8 m */
function quadBot(P, o) {
  o.eyePos = [0.5, -0.8, 0.3];
  robotWrap(P, o, (g, H, ref) => {
    const sh = ref ? '#333' : '#5d646c', pl = ref ? '#333' : '#c9cdd1', dk = ref ? '#333' : '#2a2e33';
    const T = (c, t) => C(H, c, t);
    for (const [lx, ph] of [[-0.32, 1], [0.3, -1], [-0.26, -1], [0.36, 1]]) {
      g.strokeStyle = T(dk, 34); g.lineWidth = 0.06; g.lineCap = 'round';
      g.beginPath(); g.moveTo(lx, -0.55); g.lineTo(lx + 0.1 * ph, -0.3); g.lineTo(lx, -0.03); g.stroke();
      g.fillStyle = T(dk, 38); g.beginPath(); g.arc(lx + 0.1 * ph, -0.3, 0.045, 0, 7); g.fill();
    }
    g.fillStyle = T(sh, 33); rr(g, -0.45, -0.7, 0.9, 0.22, 0.1); g.fill();
    g.fillStyle = T(pl, 33); rr(g, -0.3, -0.73, 0.55, 0.08, 0.04); g.fill();
    g.fillStyle = T(dk, 40); rr(g, -0.25, -0.52, 0.5, 0.05, 0.02); g.fill();
    g.fillStyle = T(sh, 33.5); rr(g, 0.38, -0.86, 0.2, 0.14, 0.05); g.fill();
    if (H) { g.fillStyle = tc(o.spike ? 71 : 37); g.fillRect(0.4, -0.84, 0.1, 0.08); }
    if (!ref) eyeBar(g, H, 0.47, -0.815, 0.1, 0.03, o.eye, o.spike);
  });
}
/* 配送车 */
function deliveryBot(P, o) {
  o.eyePos = [0.32, -0.62, 0.3];
  robotWrap(P, o, (g, H, ref) => {
    const sh = ref ? '#444' : (o.shell || '#dfe3e6'), dk = ref ? '#444' : '#2b2f34';
    const T = (c, t) => C(H, c, t);
    g.fillStyle = T(dk, 33); for (const wx of [-0.28, 0, 0.28]) { g.beginPath(); g.arc(wx, -0.08, 0.08, 0, 7); g.fill(); }
    g.fillStyle = T(dk, 40); g.fillRect(-0.36, -0.2, 0.72, 0.08);
    g.fillStyle = T(sh, o.day ? 52 : 33); rr(g, -0.38, -0.72, 0.76, 0.56, 0.1); g.fill();
    g.fillStyle = T(shade(o.shell || '#dfe3e6', -0.15), o.day ? 50 : 32.5); rr(g, -0.36, -0.75, 0.72, 0.08, 0.04); g.fill();
    g.strokeStyle = T('#e8a94a', o.day ? 52 : 33); g.lineWidth = 0.02; g.beginPath(); g.moveTo(0.4, -0.75); g.lineTo(0.4, -1.15); g.stroke();
    g.fillStyle = T('#f0b54a', 33); g.fillRect(0.4, -1.15, 0.12, 0.07);
    if (!ref) eyeBar(g, H, 0.12, -0.63, 0.26, 0.04, o.eye);
  });
}
/* 清洁机器人 */
function cleanBot(P, o) {
  o.eyePos = [0.2, -0.5, 0.25];
  robotWrap(P, o, (g, H, ref) => {
    const sh = ref ? '#444' : (o.shell || '#9bb7b0'), dk = ref ? '#444' : '#2b2f34';
    const T = (c, t) => C(H, c, t);
    g.fillStyle = T(dk, 35); g.beginPath(); g.ellipse(0.35, -0.06, 0.1, 0.06, 0, 0, 7); g.fill();
    g.fillStyle = T(dk, 38); g.fillRect(-0.4, -0.12, 0.7, 0.1);
    g.fillStyle = T(sh, o.day ? 52 : 33); g.beginPath(); g.moveTo(-0.42, -0.12); g.lineTo(-0.38, -0.5); g.quadraticCurveTo(0, -0.58, 0.3, -0.5); g.lineTo(0.42, -0.12); g.closePath(); g.fill();
    g.fillStyle = T('#6d8fa0', o.day ? 45 : 30); rr(g, -0.32, -0.44, 0.3, 0.2, 0.04); g.fill();
    if (!ref) eyeBar(g, H, 0.08, -0.5, 0.22, 0.035, o.eye);
  });
}
/* 抚平车: windowless soft-white van */
function smoothVan(P, o) {
  o.eyePos = [2.2, -0.95, 0.4];
  robotWrap(P, o, (g, H, ref) => {
    const sh = ref ? '#555' : '#f1efea', dk = ref ? '#555' : '#2d3035';
    const T = (c, t) => C(H, c, t);
    g.fillStyle = T(sh, 32);
    g.beginPath(); g.moveTo(-2.3, -0.3); g.lineTo(-2.3, -1.6); g.quadraticCurveTo(-2.3, -1.95, -1.9, -1.95);
    g.lineTo(1.5, -1.95); g.quadraticCurveTo(2.35, -1.9, 2.35, -1.0); g.lineTo(2.35, -0.3); g.closePath(); g.fill();
    g.fillStyle = T(dk, 40); g.fillRect(-2.2, -0.34, 4.45, 0.1);
    for (const wx of [-1.5, 1.5]) { g.fillStyle = T(dk, 36); g.beginPath(); g.arc(wx, -0.3, 0.3, 0, 7); g.fill(); g.fillStyle = T(sh, 32); g.beginPath(); g.arc(wx, -0.3, 0.12, 0, 7); g.fill(); }
    g.fillStyle = T('#e7e3dc', 32); rr(g, -2.25, -1.2, 4.5, 0.08, 0.04); g.fill();
    if (!H && !ref) {
      const gr = g.createLinearGradient(-2, 0, 2, 0);
      gr.addColorStop(0, 'rgba(255,190,220,.0)'); gr.addColorStop(0.5, 'rgba(255,200,226,.85)'); gr.addColorStop(1, 'rgba(200,230,255,.0)');
      g.fillStyle = gr; rr(g, -2, -1.17, 4, 0.03, 0.015); g.fill();
      g.fillStyle = 'rgba(120,120,130,.35)'; for (let i = 0; i < 6; i++) { g.beginPath(); g.arc(-1.9 + i * 0.07, -0.9, 0.018, 0, 7); g.fill(); }
      g.strokeStyle = 'rgba(160,160,170,.4)'; g.lineWidth = 0.012; g.beginPath(); g.moveTo(-0.6, -1.9); g.lineTo(-0.6, -0.45); g.stroke();
    }
    if (H) { g.fillStyle = tc(37); g.fillRect(1.6, -1.8, 0.4, 0.2); }
    if (!ref) eyeBar(g, H, 1.95, -0.98, 0.35, 0.05, o.eye);
  });
}
/* 雨燕 drone (grounded) */
function droneBot(P, o) {
  o.eyePos = [0.12, -0.14, 0.2];
  robotWrap(P, o, (g, H, ref) => {
    const sh = ref ? '#444' : '#d9dde0', dk = ref ? '#444' : '#30353b';
    const T = (c, t) => C(H, c, t);
    for (const s of [-1, 1]) {
      g.strokeStyle = T(dk, 33); g.lineWidth = 0.025; g.beginPath(); g.moveTo(0, -0.15); g.lineTo(s * 0.32, -0.2); g.stroke();
      g.fillStyle = T(dk, 38); g.beginPath(); g.ellipse(s * 0.32, -0.21, 0.045, 0.03, 0, 0, 7); g.fill();
      g.strokeStyle = T('#9aa0a6', 30); g.lineWidth = 0.012; g.beginPath(); g.moveTo(s * 0.32 - 0.16, -0.24); g.lineTo(s * 0.32 + 0.16, -0.24); g.stroke();
      g.strokeStyle = T(dk, 31); g.lineWidth = 0.015; g.beginPath(); g.moveTo(s * 0.08, -0.08); g.lineTo(s * 0.12, 0); g.stroke();
    }
    g.fillStyle = T(sh, 33); g.beginPath(); g.ellipse(0, -0.13, 0.15, 0.07, 0, 0, 7); g.fill();
    g.fillStyle = T(dk, 40); g.fillRect(-0.08, -0.1, 0.16, 0.03);
    if (!ref) eyeBar(g, H, 0.04, -0.15, 0.1, 0.02, o.eye);
  });
}
/* 殡仪机器人: calligraphy arm + wreaths */
function funeralBot(P, o) {
  o.eyePos = [0.05, -1.5, 0.25];
  robotWrap(P, o, (g, H, ref) => {
    const sh = ref ? '#444' : '#ece8e0', dk = ref ? '#444' : '#2b2e33';
    const T = (c, t) => C(H, c, t);
    // wreaths on rear rack
    for (const [wx, wy, col] of [[-0.45, -1.15, '#f2efe6'], [-0.35, -0.75, '#f1d36b']]) {
      g.strokeStyle = T(col, 29); g.lineWidth = 0.09; g.beginPath(); g.arc(wx, wy, 0.26, 0, 7); g.stroke();
      if (!H && !ref) { g.fillStyle = 'rgba(40,40,40,.6)'; g.fillRect(wx - 0.03, wy - 0.05, 0.06, 0.5); }
    }
    g.fillStyle = T(dk, 40); rr(g, -0.35, -0.25, 0.7, 0.2, 0.06); g.fill();
    g.fillStyle = T(dk, 33); for (const wx of [-0.25, 0.25]) { g.beginPath(); g.arc(wx, -0.06, 0.06, 0, 7); g.fill(); }
    g.fillStyle = T(sh, 33); rr(g, -0.08, -1.45, 0.16, 1.22, 0.05); g.fill();
    // arm with brush
    g.strokeStyle = T(sh, 33); g.lineWidth = 0.06; g.lineCap = 'round';
    g.beginPath(); g.moveTo(0, -1.3); g.lineTo(0.35, -1.12); g.lineTo(0.55, -0.92); g.stroke();
    g.fillStyle = T(dk, 37); g.beginPath(); g.arc(0.35, -1.12, 0.045, 0, 7); g.fill();
    g.strokeStyle = T('#3a2a1c', 30); g.lineWidth = 0.025; g.beginPath(); g.moveTo(0.55, -0.92); g.lineTo(0.6, -0.78); g.stroke();
    // banner being written
    g.fillStyle = T('#f6f3ea', 29); g.fillRect(0.55, -0.76, 0.16, 0.72);
    if (!H && !ref) { g.fillStyle = '#1b1b1b'; g.font = '0.11px ' + FONT; g.textAlign = 'center'; ['音', '容', '宛', '在'].forEach((c, i) => g.fillText(c, 0.63, -0.62 + i * 0.15)); }
    g.fillStyle = T(sh, 33.5); rr(g, -0.1, -1.6, 0.2, 0.16, 0.06); g.fill();
    if (!ref) eyeBar(g, H, -0.06, -1.54, 0.12, 0.025, o.eye);
  });
}
/* 珊瑚蟹 */
function crabBot(P, o) {
  o.eyePos = [0.2, -0.32, 0.2];
  robotWrap(P, o, (g, H, ref) => {
    const sh = ref ? '#444' : '#c96f4a', dk = ref ? '#444' : '#3a2d28';
    const T = (c, t) => C(H, c, t);
    g.strokeStyle = T(dk, 31.5); g.lineWidth = 0.035; g.lineCap = 'round';
    for (let i = 0; i < 3; i++) for (const s of [-1, 1]) {
      const bx = s * (0.12 + i * 0.07);
      g.beginPath(); g.moveTo(bx, -0.22); g.lineTo(bx + s * 0.18, -0.32); g.lineTo(bx + s * 0.26, -0.0); g.stroke();
    }
    for (const s of [-1, 1]) { g.beginPath(); g.moveTo(s * 0.2, -0.28); g.lineTo(s * 0.42, -0.42); g.stroke(); g.fillStyle = T(dk, 33); g.beginPath(); g.ellipse(s * 0.45, -0.44, 0.06, 0.035, s * 0.4, 0, 7); g.fill(); }
    g.fillStyle = T(sh, 31); g.beginPath(); g.ellipse(0, -0.26, 0.3, 0.13, 0, Math.PI, 0); g.lineTo(0.3, -0.2); g.lineTo(-0.3, -0.2); g.fill();
    g.fillStyle = T(dk, 38); g.fillRect(-0.2, -0.22, 0.4, 0.04);
    if (!H && !ref) { g.fillStyle = 'rgba(30,20,15,.6)'; g.font = '600 0.07px ' + FONT; g.textAlign = 'center'; g.fillText(o.ver || 'v9.3', -0.05, -0.29); }
    if (!ref) eyeBar(g, H, 0.12, -0.34, 0.12, 0.022, o.eye);
  });
}
/* 货运吊舱 on rail */
function cargoPod(P, o) {
  o.eyePos = [1.25, -0.9, 0.3];
  robotWrap(P, o, (g, H, ref) => {
    const sh = ref ? '#444' : (o.shell || '#c9d2d8'), dk = ref ? '#444' : '#2a2f35';
    const T = (c, t) => C(H, c, t);
    g.fillStyle = T(dk, 30); g.fillRect(-1.6, -0.08, 3.2, 0.08);
    g.fillStyle = T(dk, o.motorT || 58); for (const mx of [-0.9, 0.9]) { rr(g, mx - 0.25, -0.38, 0.5, 0.26, 0.05); g.fill(); }
    g.fillStyle = T(sh, o.cold ? 6 : 31); rr(g, -1.25, -1.6, 2.5, 1.2, 0.08); g.fill();
    if (!H && !ref) { g.fillStyle = 'rgba(0,0,0,.18)'; for (let i = 1; i < 10; i++) g.fillRect(-1.25 + i * 0.25, -1.55, 0.015, 1.1); g.fillStyle = 'rgba(40,60,80,.8)'; g.font = '600 0.12px ' + FONT; g.fillText(o.label || '冷链 · 4 °C', -1.1, -1.4); }
    if (!ref) eyeBar(g, H, 1.12, -0.92, 0.12, 0.04, o.eye);
  });
}
