'use strict';
/* ===== 通用画面元素：天空、雾、光、雨、反射、组屋、路灯、招牌 ===== */

function sky(P, y0, y1, vstops, tTop, tBot) {
  P.do((g, H) => {
    if (H) g.fillStyle = lgrad(g, H, 0, y0, 0, y1, [[0, '', tTop], [1, '', tBot]]);
    else {
      const gr = g.createLinearGradient(0, y0, 0, y1);
      for (const s of vstops) gr.addColorStop(s[0], s[1]);
      g.fillStyle = gr;
    }
    g.fillRect(0, y0, P.w, y1 - y0);
  });
}

/* soft cloud masses; lit from below by city glow */
function clouds(P, o) {
  P.vis((g, H, R) => {
    for (let i = 0; i < o.n; i++) {
      const x = R.range(-100, P.w + 100), y = R.range(o.y0, o.y1);
      const rx = R.range(o.r0, o.r1), ry = rx * R.range(0.18, 0.4);
      const gr = g.createRadialGradient(x, y, 0, x, y, rx);
      const k = (y - o.y0) / (o.y1 - o.y0);
      const col = k > 0.5 ? o.lowCol : o.highCol;
      gr.addColorStop(0, hexA(col, o.a * R.range(0.5, 1)));
      gr.addColorStop(1, hexA(col, 0));
      g.fillStyle = gr;
      g.save(); g.translate(x, y); g.scale(1, ry / rx); g.translate(-x, -y);
      g.beginPath(); g.arc(x, y, rx, 0, 7); g.fill(); g.restore();
    }
  });
}

/* atmospheric perspective: blend what is drawn so far toward fog colour / ambient temperature */
function haze(P, y0, y1, col, a0, a1, tT, ta0, ta1) {
  P.do((g, H) => {
    if (H) {
      if (tT == null) return;
      g.fillStyle = lgrad(g, H, 0, y0, 0, y1, [[0, '', tT, ta0], [1, '', tT, ta1]]);
    } else g.fillStyle = lgrad(g, false, 0, y0, 0, y1, [[0, hexA(col, a0)], [1, hexA(col, a1)]]);
    g.fillRect(0, y0, P.w, y1 - y0);
  });
}
function hazeRect(P, x, y, w, h, col, a, tT, ta) {
  P.do((g, H) => { g.fillStyle = H ? tc(tT, ta) : hexA(col, a); if (H && tT == null) return; g.fillRect(x, y, w, h); });
}

/* additive glow in visible; additive temperature delta in thermal */
function glow(P, x, y, r, col, a, dt, sy) {
  P.do((g, H) => {
    if (H && !dt) return;
    g.globalCompositeOperation = 'lighter';
    g.translate(x, y); if (sy) g.scale(1, sy);
    const gr = g.createRadialGradient(0, 0, 0, 0, 0, r);
    if (H) { gr.addColorStop(0, td(dt, 1)); gr.addColorStop(0.4, td(dt, 0.35)); gr.addColorStop(1, td(dt, 0)); }
    else { gr.addColorStop(0, hexA(col, a)); gr.addColorStop(0.25, hexA(col, a * 0.45)); gr.addColorStop(1, hexA(col, 0)); }
    g.fillStyle = gr; g.beginPath(); g.arc(0, 0, r, 0, 7); g.fill();
  });
}
function vglow(g, x, y, r, col, a, sy) {
  g.save(); g.globalCompositeOperation = 'lighter'; g.translate(x, y); if (sy) g.scale(1, sy);
  const gr = g.createRadialGradient(0, 0, 0, 0, 0, r);
  gr.addColorStop(0, hexA(col, a)); gr.addColorStop(0.25, hexA(col, a * 0.45)); gr.addColorStop(1, hexA(col, 0));
  g.fillStyle = gr; g.beginPath(); g.arc(0, 0, r, 0, 7); g.fill(); g.restore();
}
/* vertical light streak on wet ground */
function streak(P, x, y, len, w, col, a, dt) {
  P.do((g, H) => {
    if (H && !dt) return;
    g.globalCompositeOperation = 'lighter';
    const gr = g.createLinearGradient(0, y, 0, y + len);
    if (H) { gr.addColorStop(0, td(dt, .8)); gr.addColorStop(1, td(dt, 0)); }
    else { gr.addColorStop(0, hexA(col, a)); gr.addColorStop(0.5, hexA(col, a * 0.35)); gr.addColorStop(1, hexA(col, 0)); }
    g.fillStyle = gr;
    g.beginPath(); g.ellipse(x, y + len / 2, w / 2, len / 2, 0, 0, 7); g.fill();
  });
}

/* ===== rain ===== */
function rain(P, o) {
  const lights = o.lights || [];
  P.vis((g, H, R) => {
    g.lineCap = 'round';
    for (let i = 0; i < o.n; i++) {
      const x = R.range(o.x0 == null ? -50 : o.x0, o.x1 == null ? P.w + 50 : o.x1);
      const y = R.range(o.y0 == null ? 0 : o.y0, o.y1 == null ? P.h : o.y1);
      const near = R();
      const len = lerp(o.len0, o.len1, near * near);
      let br = o.base * (0.4 + near * 0.8);
      let cr = 200, cg = 210, cb = 225;
      for (const L of lights) {
        const d = Math.hypot(x - L.x, y - L.y);
        if (d < L.r) {
          const k = (1 - d / L.r); br += L.k * k * k;
          cr = lerp(cr, L.c[0], k * .7); cg = lerp(cg, L.c[1], k * .7); cb = lerp(cb, L.c[2], k * .7);
        }
      }
      if (o.mask && !o.mask(x, y)) continue;
      g.strokeStyle = 'rgba(' + (cr | 0) + ',' + (cg | 0) + ',' + (cb | 0) + ',' + clamp(br, 0, .9).toFixed(3) + ')';
      g.lineWidth = o.w * (0.6 + near);
      g.beginPath(); g.moveTo(x, y); g.lineTo(x + o.slant * len, y + len); g.stroke();
    }
  });
  if (o.heat !== false) P.heat((g, H, R) => {
    g.lineWidth = 1;
    for (let i = 0; i < o.n * 0.15; i++) {
      const x = R.range(0, P.w), y = R.range(o.y0 || 0, o.y1 || P.h), len = R.range(o.len0, o.len1);
      if (o.mask && !o.mask(x, y)) continue;
      g.strokeStyle = tc(26, 0.12);
      g.beginPath(); g.moveTo(x, y); g.lineTo(x + o.slant * len, y + len); g.stroke();
    }
  });
}
function splashes(P, o) {
  P.vis((g, H, R) => {
    for (let i = 0; i < o.n; i++) {
      const y = R.range(o.y0, o.y1), x = R.range(o.x0 || 0, o.x1 || P.w);
      const k = (y - o.y0) / (o.y1 - o.y0);
      const r = lerp(1, 5, k) * R.range(0.6, 1.3);
      g.strokeStyle = 'rgba(200,215,230,' + (0.08 + 0.18 * k * R()).toFixed(3) + ')';
      g.lineWidth = 0.8;
      g.beginPath(); g.ellipse(x, y, r, r * 0.3, 0, 0, 7); g.stroke();
    }
  });
}

/* ===== wet-ground reflection: mirror what's above yG into yG..y1 with ripples, masked by puddles ===== */
function reflect(P, yG, y1, o) {
  o = o || {};
  const w = P.w, h = P.h;
  const stretch = o.stretch || 1;
  const mask = mk(w, h), mg = mask.getContext('2d');
  const R = RNG(o.seed || 11);
  mg.fillStyle = 'rgba(0,0,0,' + (o.base == null ? 0.45 : o.base) + ')';
  if (o.clip) { mg.save(); o.clip(mg); mg.clip(); }
  mg.fillRect(0, yG, w, y1 - yG);
  for (let i = 0; i < (o.puddles == null ? 60 : o.puddles); i++) {
    const y = R.range(yG, y1), k = (y - yG) / (y1 - yG + 1);
    const x = R.range(-100, w + 100), rx = R.range(60, 340) * (0.4 + k), ry = rx * R.range(0.04, 0.12);
    const gr = mg.createRadialGradient(x, y, 0, x, y, rx);
    gr.addColorStop(0, 'rgba(0,0,0,.85)'); gr.addColorStop(0.7, 'rgba(0,0,0,.6)'); gr.addColorStop(1, 'rgba(0,0,0,0)');
    mg.fillStyle = gr; mg.save(); mg.translate(x, y); mg.scale(1, ry / rx); mg.translate(-x, -y);
    mg.beginPath(); mg.arc(x, y, rx, 0, 7); mg.fill(); mg.restore();
  }
  if (o.clip) mg.restore();
  for (let p = 0; p < 2; p++) {
    const H = p === 1;
    const src = H ? P.T : P.V, g = H ? P.t : P.v;
    const a = H ? (o.heatAlpha == null ? 0.12 : o.heatAlpha) : (o.alpha == null ? 0.75 : o.alpha);
    if (a <= 0) continue;
    const L = mk(w, h), lg = L.getContext('2d');
    const RR = RNG(o.seed || 11);
    for (let y = yG; y < y1; y += 2) {
      const dy = y - yG, k = dy / (y1 - yG);
      const sy = yG - dy / stretch - (o.offset || 0);
      if (sy < 1) break;
      const jit = Math.sin(y * 0.31 + RR() * 2) * (o.jitter == null ? 6 : o.jitter) * (0.3 + k) + (RR() - 0.5) * 3;
      lg.globalAlpha = Math.pow(1 - k, o.fall || 0.5);
      lg.drawImage(src, 0, sy - 2 / stretch, w, 2 / stretch + 0.5, jit, y, w, 2.5);
    }
    lg.globalAlpha = 1;
    lg.globalCompositeOperation = 'destination-in';
    lg.drawImage(mask, 0, 0);
    g.save();
    if (H) { g.globalAlpha = a; g.drawImage(L, 0, 0); }
    else {
      if (o.tint) { lg.globalCompositeOperation = 'source-atop'; lg.fillStyle = o.tint; lg.fillRect(0, 0, w, h); }
      g.globalAlpha = a; g.drawImage(L, 0, 0);
    }
    g.restore();
  }
}

/* ===== HDB slab block ===== */
function hdb(P, o) {
  const fh = o.fh, vd = o.voidDeck === false ? 0 : fh * 1.35;
  const top = o.base - vd - o.floors * fh;
  const x = o.x, w = o.w, side = o.side || 0;
  const wall = o.wall || '#2a3038', parapet = o.parapet || '#3a424c', recess = o.recess || '#0d1015';
  const R0 = RNG(o.seed || 5);
  const bays = Math.max(4, Math.round(w / (o.bay || fh * 1.3)));
  const bw = w / bays;
  const cores = o.cores || [Math.round(bays * 0.33), Math.round(bays * 0.7)];
  const day = !!o.day;
  // precompute stochastic choices
  const cells = [];
  for (let f = 0; f < o.floors; f++) for (let b = 0; b < bays; b++) {
    const r = R0();
    cells.push({ lit: r < (o.lit == null ? 0.35 : o.lit), warm: R0() < 0.62, dim: R0(), ac: R0() < (o.ac == null ? 0.18 : o.ac), door: R0() < 0.5, shut: R0() });
  }
  P.do((g, H, R) => {
    // gable
    if (side) {
      const gx = side > 0 ? x + w : x + side;
      g.fillStyle = H ? tc(o.tWall == null ? 29.5 : o.tWall - 0.4) : (o.gable || shade(wall, -0.25));
      g.fillRect(gx, top - fh * 0.3, Math.abs(side), o.base - top + fh * 0.3);
      if (o.number && !H) {
        g.font = '700 ' + Math.round(Math.abs(side) * 0.42) + 'px ' + FONT;
        g.textAlign = 'center'; g.fillStyle = o.numCol || 'rgba(190,196,204,.35)';
        g.fillText(o.number, gx + Math.abs(side) / 2, top + fh * 1.4);
      }
      // gable vertical service strip
      g.fillStyle = H ? tc(29) : shade(wall, -0.4);
      g.fillRect(gx + Math.abs(side) * 0.45, top + fh * 2, Math.abs(side) * 0.1, o.base - vd - top - fh * 2);
    }
    // facade
    g.fillStyle = H ? tc(o.tWall == null ? 29.8 : o.tWall) : (day ? wall : lgrad(g, false, 0, top, 0, o.base, [[0, shade(wall, -0.2)], [1, wall]]));
    g.fillRect(x, top - fh * 0.3, w, o.base - top + fh * 0.3 - vd);
    // floors
    for (let f = 0; f < o.floors; f++) {
      const fy = o.base - vd - (f + 1) * fh;
      if (o.kind === 'window') {
        for (let b = 0; b < bays; b++) {
          const c = cells[f * bays + b];
          if (cores.includes(b)) continue;
          const wx = x + b * bw + bw * 0.18, wy = fy + fh * 0.2, ww = bw * 0.64, wh = fh * 0.55;
          if (day) {
            g.fillStyle = H ? tc(o.tGlass == null ? 46 : o.tGlass) : (c.shut < 0.7 ? (o.shutCol || '#c9c2b2') : '#5d6266');
            g.fillRect(wx, wy, ww, wh);
            if (!H) { g.fillStyle = 'rgba(0,0,0,.12)'; for (let s = 1; s < 5; s++) g.fillRect(wx, wy + wh * s / 5, ww, 1);
              g.fillStyle = 'rgba(70,58,44,.45)'; g.fillRect(wx, wy, ww, wh * 0.28);
              g.fillStyle = 'rgba(90,76,60,.32)'; g.fillRect(wx - bw * 0.06, wy + wh + fh * 0.07, ww + bw * 0.12, fh * 0.13); }
          } else {
            g.fillStyle = H ? tc(28.2) : c.lit ? (c.warm ? mixc('#ffcf8a', '#5a4630', c.dim * 0.6) : mixc('#cfe6ff', '#3a4a5c', c.dim * 0.6)) : '#0b0e13';
            g.fillRect(wx, wy, ww, wh);
            if (!H && c.lit) { g.fillStyle = 'rgba(0,0,0,.35)'; g.fillRect(wx + ww * 0.48, wy, ww * 0.04, wh); }
          }
          // ledge
          g.fillStyle = H ? tc(day ? 49 : 29.6) : shade(wall, 0.12);
          g.fillRect(wx - bw * 0.06, wy + wh, ww + bw * 0.12, Math.max(1, fh * 0.07));
          if (c.ac) {
            g.fillStyle = H ? tc(day ? 62 : 46) : (day ? '#d8d6cf' : '#3a3f45');
            g.fillRect(wx + ww * 0.62, wy + wh + fh * 0.07, ww * 0.34, fh * 0.16);
          }
        }
      } else {
        // corridor elevation: parapet band + recess with lights
        const ph = fh * 0.36, rh = fh - ph;
        g.fillStyle = H ? tc(day ? 52 : 30.2) : (day ? shade(wall, -0.55) : recess);
        g.fillRect(x, fy, w, rh);
        for (let b = 0; b < bays; b++) {
          const c = cells[f * bays + b];
          const bx = x + b * bw;
          if (!day && c.door) {
            g.fillStyle = H ? tc(29) : (c.lit ? (c.warm ? 'rgba(255,190,120,.28)' : 'rgba(170,200,230,.22)') : 'rgba(60,70,80,.25)');
            g.fillRect(bx + bw * 0.2, fy + rh * 0.25, bw * 0.28, rh * 0.75);
          }
          if (day) {
            g.fillStyle = H ? tc(45) : 'rgba(120,115,105,.5)';
            g.fillRect(bx + bw * 0.2, fy + rh * 0.3, bw * 0.28, rh * 0.7);
          }
          if (!day && c.dim > 0.18 && b % 2 === 0) {
            g.fillStyle = H ? tc(34) : (o.corridorLight || '#e8f2ff');
            g.fillRect(bx + bw * 0.5, fy + 1, Math.max(2, bw * 0.12), Math.max(1.2, fh * 0.06));
          }
        }
        g.fillStyle = H ? tc(day ? 50 : 29.8) : (day ? wall : lgrad(g, false, 0, fy + rh, 0, fy + fh, [[0, parapet], [1, shade(parapet, -0.15)]]));
        g.fillRect(x, fy + rh, w, ph);
        if (!day) { g.fillStyle = H ? tc(32) : 'rgba(200,220,255,.10)'; g.fillRect(x, fy + rh, w, 1); }
        else { g.fillStyle = H ? tc(48) : 'rgba(0,0,0,.18)'; g.fillRect(x, fy + rh + ph - 1.5, w, 1.5); }
      }
    }
    // cores (lift/stair)
    for (const cb of cores) {
      const cx = x + cb * bw;
      g.fillStyle = H ? tc(day ? 50 : 29.6) : (day ? shade(wall, 0.06) : shade(wall, 0.05));
      g.fillRect(cx, top - fh * 0.9, bw, o.base - vd - top + fh * 0.9);
      for (let f = 0; f < o.floors; f++) {
        const fy = o.base - vd - (f + 1) * fh;
        g.fillStyle = H ? tc(day ? 40 : 31) : (day ? '#4b4f52' : (cells[f * bays].dim > 0.3 ? 'rgba(180,220,210,.55)' : '#111'));
        g.fillRect(cx + bw * 0.42, fy + fh * 0.15, bw * 0.16, fh * 0.6);
      }
    }
    // roof
    g.fillStyle = H ? tc(day ? 55 : 29.4) : shade(wall, -0.1);
    g.fillRect(x, top - fh * 0.3, w, fh * 0.3);
    g.fillStyle = H ? tc(day ? 54 : 30.5) : shade(wall, -0.05);
    g.fillRect(x + w * 0.12, top - fh * 1.0, w * 0.08, fh * 0.7);
    g.fillRect(x + w * 0.66, top - fh * 1.2, w * 0.1, fh * 0.9);
    if (!day && o.beacon !== false) { g.fillStyle = H ? tc(30) : 'rgba(255,255,255,.75)'; g.fillRect(x + w * 0.705, top - fh * 1.3, 2, 2); }
    // void deck
    if (vd) {
      g.fillStyle = H ? tc(day ? 40 : 30.4) : (day ? '#3d3b37' : '#07090c');
      g.fillRect(x, o.base - vd, w, vd);
      if (!day) {
        g.fillStyle = 'rgba(0,0,0,0)';
        if (!H) {
          const gr = g.createLinearGradient(0, o.base - vd, 0, o.base);
          gr.addColorStop(0, 'rgba(160,200,190,.16)'); gr.addColorStop(1, 'rgba(60,80,80,.05)');
          g.fillStyle = gr; g.fillRect(x, o.base - vd, w, vd);
        }
      }
      const ncol = Math.max(3, Math.round(w / (fh * 3.2)));
      for (let i = 0; i <= ncol; i++) {
        const cx = x + i * (w - fh * 0.35) / ncol;
        g.fillStyle = H ? tc(day ? 46 : 29.8) : (day ? shade(wall, 0.1) : shade(wall, -0.05));
        g.fillRect(cx, o.base - vd, fh * 0.35, vd);
        if (!day && i < ncol) {
          g.fillStyle = H ? tc(36) : '#f3fbff';
          g.fillRect(cx + (w / ncol) * 0.5, o.base - vd + 2, Math.max(4, fh * 0.6), Math.max(1.5, fh * 0.06));
        }
      }
      g.fillStyle = H ? tc(day ? 50 : 29.5) : shade(wall, -0.15);
      g.fillRect(x, o.base - vd - fh * 0.12, w, fh * 0.14);
    }
  });
  if (!day && vd && o.voidGlow !== false) {
    const ncol = Math.max(3, Math.round(w / (fh * 3.2)));
    for (let i = 0; i < ncol; i++) {
      const cx = x + i * (w - fh * 0.35) / ncol + (w / ncol) * 0.5;
      glow(P, cx + fh * 0.3, o.base - vd + 4, fh * 2.2, '#cfeee8', 0.12, 0, 0.6);
    }
  }
  return { top, vdTop: o.base - vd };
}
function shade(hex, k) {
  const n = parseInt(hex.slice(1), 16);
  let r = n >> 16 & 255, g = n >> 8 & 255, b = n & 255;
  if (k < 0) { r *= 1 + k; g *= 1 + k; b *= 1 + k; } else { r += (255 - r) * k; g += (255 - g) * k; b += (255 - b) * k; }
  return 'rgb(' + (r | 0) + ',' + (g | 0) + ',' + (b | 0) + ')';
}
function mixc(a, b, k) {
  const A = parseInt(a.slice(1), 16), B = parseInt(b.slice(1), 16);
  const r = lerp(A >> 16 & 255, B >> 16 & 255, k), g = lerp(A >> 8 & 255, B >> 8 & 255, k), bb = lerp(A & 255, B & 255, k);
  return 'rgb(' + (r | 0) + ',' + (g | 0) + ',' + (bb | 0) + ')';
}

/* street lamp (pole + arm + head + cone) */
function lamp(P, x, base, hgt, o) {
  o = o || {};
  const dir = o.dir || 1, col = o.col || '#ffd9a0';
  const hx = x + dir * hgt * 0.22, hy = base - hgt;
  P.do((g, H) => {
    g.strokeStyle = H ? tc(30) : (o.pole || '#1b1f24');
    g.lineWidth = Math.max(1.5, hgt * 0.022);
    g.beginPath(); g.moveTo(x, base); g.lineTo(x, hy + hgt * 0.04);
    g.quadraticCurveTo(x, hy, hx, hy); g.stroke();
    g.fillStyle = H ? tc(55) : '#2a2e33';
    g.fillRect(hx - hgt * 0.05, hy - hgt * 0.012, hgt * 0.1, hgt * 0.03);
    g.fillStyle = H ? tc(57) : '#fff6e0';
    g.fillRect(hx - hgt * 0.04, hy + hgt * 0.012, hgt * 0.08, hgt * 0.01);
  });
  // cone
  if (o.cone !== false) P.vis(g => {
    g.globalCompositeOperation = 'lighter';
    const gr = g.createLinearGradient(0, hy, 0, base);
    gr.addColorStop(0, hexA(col, o.coneA || 0.16)); gr.addColorStop(1, hexA(col, 0));
    g.fillStyle = gr;
    g.beginPath(); g.moveTo(hx - hgt * 0.04, hy); g.lineTo(hx + hgt * 0.04, hy);
    g.lineTo(hx + hgt * 0.42, base); g.lineTo(hx - hgt * 0.42, base); g.closePath(); g.fill();
  });
  glow(P, hx, hy + 3, hgt * 0.18, col, 0.9, 6);
  glow(P, hx, hy + 3, hgt * 0.6, col, 0.18, 0);
  if (o.pool !== false) glow(P, hx, base, hgt * 0.55, col, 0.22, 0, 0.18);
  return { x: hx, y: hy };
}

/* neon text: glows in visible, barely 33 °C in thermal (it vanishes) */
function neon(P, text, x, y, size, col, o) {
  o = o || {};
  P.do((g, H) => {
    g.font = (o.weight || '600') + ' ' + size + 'px ' + (o.font || FONT);
    g.textAlign = o.align || 'center'; g.textBaseline = 'middle';
    if (o.rot) { g.translate(x, y); g.rotate(o.rot); g.translate(-x, -y); }
    if (o.vertical) {
      const chars = [...text];
      chars.forEach((ch, i) => draw1(ch, x, y + i * size * 1.08));
    } else draw1(text, x, y);
    function draw1(t, xx, yy) {
      if (H) { g.fillStyle = tc(o.temp || 32.6); g.fillText(t, xx, yy); return; }
      if (o.off) { g.fillStyle = o.offCol || '#2b2f35'; g.fillText(t, xx, yy); return; }
      g.shadowColor = col; g.shadowBlur = size * 0.9;
      g.fillStyle = hexA(col, 0.9); g.fillText(t, xx, yy);
      g.shadowBlur = size * 0.25;
      g.fillStyle = mixc(col, '#ffffff', 0.55); g.fillText(t, xx, yy);
      g.shadowBlur = 0;
      g.lineWidth = Math.max(1, size * 0.03); g.strokeStyle = hexA('#ffffff', 0.5); g.strokeText(t, xx, yy);
    }
  });
}

/* simple steel truss line between two points */
function truss(g, x0, y0, x1, y1, d, n) {
  g.beginPath();
  g.moveTo(x0, y0); g.lineTo(x1, y1);
  g.moveTo(x0, y0 + d); g.lineTo(x1, y1 + d);
  for (let i = 0; i <= n; i++) {
    const k = i / n, xa = lerp(x0, x1, k), ya = lerp(y0, y1, k);
    const k2 = (i + 1) / n, xb = lerp(x0, x1, k2), yb = lerp(y0, y1, k2);
    g.moveTo(xa, ya); g.lineTo(xa, ya + d);
    if (i < n) { g.moveTo(xa, ya + (i % 2 ? 0 : d)); g.lineTo(xb, yb + (i % 2 ? d : 0)); }
  }
  g.stroke();
}

/* a small plastic stool (hawker centre) */
function stool(g, H, x, y, s, col) {
  g.fillStyle = H ? tc(29.5) : col;
  g.beginPath(); g.ellipse(x, y - s, s * 0.55, s * 0.14, 0, 0, 7); g.fill();
  g.fillRect(x - s * 0.5, y - s, s, s * 0.12);
  g.beginPath(); g.moveTo(x - s * 0.5, y - s * 0.9); g.lineTo(x - s * 0.58, y); g.lineTo(x - s * 0.42, y); g.lineTo(x - s * 0.3, y - s * 0.75);
  g.lineTo(x + s * 0.3, y - s * 0.75); g.lineTo(x + s * 0.42, y); g.lineTo(x + s * 0.58, y); g.lineTo(x + s * 0.5, y - s * 0.9); g.closePath(); g.fill();
}
