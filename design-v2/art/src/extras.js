'use strict';
/* ===== 二 · 人物阵容 ===== */
const LBASE = 700, LM = 186; // ground line, px per metre
const CAST = [
  { n: '陆遥', a: '24', h: 1.68, acc: '#ffb547',
    o: { coat: { c: '#101114', t: 31, hem: -0.43, hood: 'down', sheen: 'rgba(150,170,190,.25)' }, top: { c: '#16171b' }, legs: { c: '#16171b' }, skin: { c: '#a98a76' }, hair: { style: 'bob', c: '#08080a' }, armL: 0.08, armR: 0.08,
      extra: (g, H) => { g.fillStyle = H ? tc(31) : '#5cf2ff'; g.fillRect(-0.05, -0.948, 0.1, 0.008); g.fillStyle = H ? tc(38) : '#d8c0ae'; g.beginPath(); g.arc(-0.052, -0.915, 0.009, 0, 7); g.fill(); },
      hand: { side: 1, fn: (g, H) => { g.fillStyle = H ? tc(33) : '#5cf2ff'; g.fillRect(-0.02, 0.15, 0.04, 0.014); } } },
    tell: [-0.052, -0.915, '耳后贴片 38 °C'] },
  { n: '陆衡', a: '54', h: 1.74, acc: '#8c9294', cold: true,
    o: { top: { c: '#8c9294' }, shortSleeve: true, legs: { c: '#2a2d31' }, skin: { c: '#a08070' }, hair: { style: 'grey', c: '#2a2a2a' }, armL: 0.0, armR: 0.0, cold: true,
      extra: (g, H) => { g.strokeStyle = H ? tc(31) : '#3a6aa8'; g.lineWidth = 0.008; g.beginPath(); g.moveTo(-0.04, -0.85); g.lineTo(0, -0.66); g.lineTo(0.04, -0.85); g.stroke(); g.fillStyle = H ? tc(31) : '#e8eef0'; g.fillRect(-0.022, -0.67, 0.044, 0.055);
        if (H) { g.fillStyle = tc(39); g.beginPath(); g.arc(0.052, -0.92, 0.012, 0, 7); g.fill(); } } },
    tell: [0.052, -0.92, '左耳后 39 °C · 双手冰冷'] },
  { n: '周宁', a: '2040 年逝', h: 1.63, acc: '#e2b419',
    o: { coat: { c: '#e2b419', t: 31.5, hem: -0.36, hood: 'down', short3q: true }, top: { c: '#2a2a2a' }, legs: { c: '#202226' }, skin: { c: '#b08a72' }, hair: { style: 'pony', c: '#151515' }, armL: 0.1, armR: 0.35, foreR: -0.5,
      extra: (g, H) => { g.strokeStyle = H ? tc(31) : '#c8ccd2'; g.lineWidth = 0.006; g.beginPath(); g.moveTo(-0.03, -0.85); g.lineTo(0, -0.62); g.lineTo(0.03, -0.85); g.stroke(); g.lineWidth = 0.004; g.beginPath(); g.moveTo(0, -0.62); g.lineTo(0.01, -0.5); g.stroke(); g.fillStyle = H ? tc(30.2) : '#e0e4ea'; g.fillRect(0.005, -0.505, 0.012, 0.02); },
      hand: { side: 1, fn: (g, H) => { if (!H) { g.fillStyle = 'rgba(20,30,60,.8)'; for (let i = 0; i < 4; i++) g.fillRect(-0.014, 0.04 + i * 0.025, 0.028, 0.006); } } } },
    tell: [0.012, -0.5, '热电偶探头 30.2 °C'] },
  { n: '小满', a: '13', h: 1.62, acc: '#e0703a',
    o: { top: { c: '#eef0f2' }, shortSleeve: true, skirt: { c: '#26324a', hem: -0.33 }, bareLegs: true, legs: { c: '#26324a' }, skin: { c: '#b89480' }, hair: { style: 'pony', c: '#151515' }, armL: -0.5, foreL: -1.6, armR: -0.5, foreR: -1.6, armsFirst: false,
      extra: (g, H) => { g.fillStyle = H ? tc(32) : '#e0703a'; g.beginPath(); g.arc(-0.12, -0.77, 0.016, 0, 7); g.fill();
        // 团团: a lantern-shaped soft companion
        g.fillStyle = H ? tc(36.5) : '#f6e2d6'; g.beginPath(); g.ellipse(0, -0.68, 0.075, 0.085, 0, 0, 7); g.fill();
        g.fillStyle = H ? tc(35) : '#d9a48a'; g.fillRect(-0.04, -0.775, 0.08, 0.014); g.fillRect(-0.04, -0.6, 0.08, 0.014);
        if (!H) { g.fillStyle = '#5cf2ff'; g.fillRect(-0.03, -0.69, 0.06, 0.008); } } },
    tell: [0, -0.68, '团团 36.5 °C'] },
  { n: '法伊兹', a: '24', h: 1.76, acc: '#9cff3a',
    o: { top: { c: '#9cff3a' }, legs: { c: '#2a2e36' }, skin: { c: '#8a6450' }, hair: { style: 'short', c: '#111' }, armL: 0.1, armR: 0.25,
      extraBack: (g, H) => { // cargo e-bike behind him
        g.save(); g.scale(0.8, 0.8); g.strokeStyle = H ? tc(30) : '#3a3e44'; g.lineWidth = 0.02; for (const x of [-0.24, 0.28]) { g.beginPath(); g.arc(x, -0.15, 0.13, 0, 7); g.stroke(); }
        g.beginPath(); g.moveTo(-0.24, -0.15); g.lineTo(-0.02, -0.38); g.lineTo(0.28, -0.15); g.moveTo(-0.02, -0.38); g.lineTo(0.2, -0.56); g.stroke(); g.restore();
        g.fillStyle = H ? tc(41) : '#2a2e34'; g.fillRect(-0.09, -0.27, 0.13, 0.065);
        },
      extra: (g, H) => { g.fillStyle = H ? tc(31) : '#e8ece8'; g.beginPath(); g.ellipse(0, -0.955, 0.062, 0.06, 0, Math.PI, 0); g.fill(); g.fillStyle = H ? tc(30) : 'rgba(160,200,220,.6)'; g.fillRect(-0.055, -0.955, 0.11, 0.035);
        if (!H) { g.strokeStyle = '#fff'; g.lineWidth = 0.004; g.beginPath(); g.moveTo(-0.03, -0.955); g.lineTo(0.0, -0.935); g.lineTo(0.02, -0.925); g.stroke(); g.fillStyle = 'rgba(255,255,255,.7)'; g.fillRect(-0.12, -0.7, 0.24, 0.014); } } },
    tell: [-0.025, -0.24, '电池 41 °C'] },
  { n: '老谭', a: '60 多', h: 1.65, acc: '#d9cfc0',
    o: { top: { c: '#ece9e0' }, sleeveless: true, legs: { c: '#2a2a2a' }, skin: { c: '#a07050' }, hair: { style: 'grey', c: '#3a3a3a' }, wide: 1.12, belly: true, armL: 0.1, armR: 0.2,
      extra: (g, H) => { g.fillStyle = H ? tc(32) : '#d8e8f0'; g.beginPath(); g.moveTo(0.05, -0.85); g.lineTo(0.13, -0.84); g.lineTo(0.12, -0.62); g.lineTo(0.08, -0.64); g.fill();
        if (!H) { g.fillStyle = 'rgba(40,70,90,.45)'; g.fillRect(-0.14, -0.6, 0.03, 0.05); g.fillRect(0.12, -0.58, 0.025, 0.04); } },
      hand: { side: 1, fn: (g, H) => { g.strokeStyle = H ? tc(48) : '#b8bcc0'; g.lineWidth = 0.012; g.beginPath(); g.moveTo(0, 0.2); g.lineTo(0.015, 0.31); g.stroke(); g.fillStyle = H ? tc(62) : '#b8bcc0'; g.beginPath(); g.arc(0.015, 0.33, 0.035, 0, Math.PI); g.fill(); } } },
    tell: [0.21, -0.11, '汤勺 62 °C'] },
  { n: '阿姨', a: '70', h: 1.52, acc: '#d98aa0',
    o: { top: { c: '#e6b8c4' }, legs: { c: '#e6b8c4' }, skin: { c: '#b08a72' }, hair: { style: 'bun', c: '#6a6a6a' }, wide: 1.1, armL: 0.1, armR: 0.35,
      extra: (g, H) => { if (!H) { const R = RNG(5); for (let i = 0; i < 40; i++) { g.fillStyle = R() < 0.5 ? '#b85a78' : '#6a9a6a'; g.beginPath(); g.arc(R.range(-0.11, 0.11), R.range(-0.84, -0.05), 0.008, 0, 7); g.fill(); } }
        g.fillStyle = H ? tc(65) : '#4a7a9a'; rr(g, 0.26, -0.68, 0.07, 0.18, 0.015); g.fill(); g.fillStyle = H ? tc(60) : '#d8dde2'; g.fillRect(0.26, -0.7, 0.07, 0.025); },
      extraBack: (g, H) => { g.fillStyle = H ? tc(30) : '#3a5a8a'; g.fillRect(0.2, -0.5, 0.2, 0.36); g.strokeStyle = H ? tc(30) : '#555'; g.lineWidth = 0.012; g.beginPath(); g.moveTo(0.22, -0.5); g.lineTo(0.18, -0.72); g.stroke();
        g.fillStyle = H ? tc(30) : '#222'; g.beginPath(); g.arc(0.24, -0.05, 0.04, 0, 7); g.arc(0.38, -0.05, 0.04, 0, 7); g.fill();
      } },
    tell: [0.295, -0.6, '保温壶 65 °C'] },
  { n: '林教授', a: '71', h: 1.70, acc: '#c9b48a',
    o: { top: { c: '#d9ccb0' }, shortSleeve: true, legs: { c: '#4a4a46' }, skin: { c: '#b08a72' }, hair: { style: 'grey', c: '#cfcfcf' }, armL: 0.05, armR: 0.3, foreR: -0.4,
      extra: (g, H) => { for (let i = 0; i < 3; i++) { g.fillStyle = H ? tc(31) : ['#1a3a8a', '#1a1a1a', '#8a2a2a'][i]; g.fillRect(-0.075 + i * 0.012, -0.78, 0.008, 0.05); } g.strokeStyle = H ? tc(31) : '#222'; g.lineWidth = 0.005; g.strokeRect(-0.042, -0.95, 0.035, 0.018); g.strokeRect(0.007, -0.95, 0.035, 0.018); },
      hand: { side: 1, fn: (g, H) => { g.fillStyle = H ? tc(29) : '#efe8d0'; g.fillRect(-0.01, 0.16, 0.25, 0.03); if (!H) { g.fillStyle = '#333'; for (let i = 0; i < 12; i++) g.fillRect(i * 0.02, 0.165, 0.002, 0.012); } } } },
    tell: [0.24, -0.42, '计算尺 29 °C · 不发热'] },
  { n: '陈可', a: '17', h: 1.66, acc: '#3a6aa8',
    o: { top: { c: '#3a6aa8' }, shortSleeve: true, shorts: true, bareLegs: true, legs: { c: '#1d2a40' }, skin: { c: '#b49078' }, hair: { style: 'short', c: '#0d0d0d' }, armL: 0.05, armR: 0.5, foreR: -0.6,
      hand: { side: 1, fn: (g, H) => { g.strokeStyle = H ? tc(30) : '#8a6a3a'; g.lineWidth = 0.014; g.beginPath(); g.moveTo(0, 0.18); g.lineTo(0.05, 0.42); g.stroke(); g.fillStyle = H ? tc(27) : '#111'; g.beginPath(); g.ellipse(0.055, 0.45, 0.018, 0.04, -0.2, 0, 7); g.fill(); } } },
    tell: [0.26, -0.33, '湿墨笔 27 °C'] },
  { n: '鹩哥', a: '40 多', h: 1.72, acc: '#2fa39a',
    o: { top: { c: '#2fa39a' }, shortSleeve: true, legs: { c: '#3a3630' }, skin: { c: '#9a7a62' }, hair: { style: 'short', c: '#1a1a1a' }, armL: 0.1, armR: 0.1,
      extra: (g, H) => { if (!H) { const R = RNG(9); for (let i = 0; i < 26; i++) { g.fillStyle = R() < 0.5 ? '#f2d24a' : '#e86a4a'; g.beginPath(); g.ellipse(R.range(-0.1, 0.1), R.range(-0.82, -0.52), 0.016, 0.009, R() * 3, 0, 7); g.fill(); } }
        g.fillStyle = H ? tc(33) : '#2a2a2a'; g.fillRect(-0.06, -0.99, 0.12, 0.015); g.fillStyle = H ? tc(31) : 'rgba(180,220,255,.7)'; g.beginPath(); g.arc(0.03, -0.955, 0.02, 0, 7); g.fill();
        // mynah on his shoulder
        g.fillStyle = H ? tc(41) : '#111'; g.beginPath(); g.ellipse(0.11, -0.87, 0.035, 0.024, -0.3, 0, 7); g.fill(); g.beginPath(); g.arc(0.135, -0.9, 0.015, 0, 7); g.fill();
        g.fillStyle = H ? tc(41) : '#f2b632'; g.beginPath(); g.moveTo(0.148, -0.902); g.lineTo(0.168, -0.897); g.lineTo(0.148, -0.893); g.fill(); } },
    tell: [0.12, -0.875, '鹩哥 41 °C'] },
  { n: '许漫', a: '39', h: 1.64, acc: '#7fb7b0',
    o: { top: { c: '#7fb7b0' }, legs: { c: '#7fb7b0' }, skin: { c: '#b08a72' }, hair: { style: 'bun', c: '#1a1a1a' }, coat: { c: '#9a8a78', t: 31, hem: -0.5, flare: 0.01 }, armL: -0.4, foreL: -1.2, armR: -0.4, foreR: -1.2,
      extra: (g, H) => { g.fillStyle = H ? tc(28.5) : '#b8452e'; g.fillRect(-0.09, -0.66, 0.18, 0.12); if (!H) { g.fillStyle = '#e6d3a0'; g.fillRect(-0.08, -0.65, 0.16, 0.02); g.fillStyle = '#f4efe0'; g.fillRect(-0.06, -0.68, 0.12, 0.02); } } },
    tell: [0.07, -0.6, '饼干罐 · 纸 28.5 °C'] },
  { n: '拉曼女士', a: '61', h: 1.58, acc: '#b0476e',
    o: { top: { c: '#b0476e' }, skirt: { c: '#b0476e', hem: -0.02, flare: 0.02 }, skin: { c: '#7a5644' }, hair: { style: 'bun', c: '#1a1a1a' }, armL: 0.08, armR: 0.08,
      extra: (g, H) => { g.fillStyle = H ? tc(31) : '#d8a84a'; g.beginPath(); g.moveTo(-0.12, -0.8); g.lineTo(0.12, -0.5); g.lineTo(0.12, -0.44); g.lineTo(-0.12, -0.74); g.fill();
        g.strokeStyle = H ? tc(31) : '#3a6aa8'; g.lineWidth = 0.006; g.beginPath(); g.moveTo(-0.035, -0.85); g.lineTo(0, -0.66); g.lineTo(0.035, -0.85); g.stroke(); g.fillStyle = H ? tc(33) : '#f0f0f0'; g.fillRect(-0.022, -0.665, 0.044, 0.055); } },
    tell: [0, -0.64, '工牌芯片 33 °C'] },
  { n: '韩川', a: '62', h: 1.80, acc: '#d8cdb4', even: true,
    o: { coat: { c: '#d8cdb4', t: 34, hem: -0.47, flare: 0.005 }, top: { c: '#eae4d4', t: 34 }, legs: { c: '#cfc4aa', t: 34 }, skin: { c: '#b49480', t: 34 }, shoes: { c: '#3a2a22', t: 34 }, hair: { style: 'grey', c: '#d0d0d0', t: 34 }, armL: 0.04, armR: 0.04 },
    tell: [0.0, -0.55, '全身均匀 34.0 °C · 无热点'] },
  { n: '程曜', a: '25', h: 1.82, acc: '#eef1f4',
    o: { coat: { c: '#eef1f4', t: 31, hem: -0.4, hood: 'down', flare: 0.01 }, top: { c: '#dfe3e8' }, legs: { c: '#cfd4da' }, skin: { c: '#b89c88' }, hair: { style: 'short', c: '#1a1a1a' }, armL: 0.05, armR: 0.05,
      extra: (g, H) => { for (const sx of [-1, 1]) { g.fillStyle = H ? tc(39) : '#c8a094'; g.fillRect(sx * 0.05 - 0.004, -0.94, 0.008, 0.035); } g.fillStyle = H ? tc(31) : '#c9ced4'; g.fillRect(-0.13, -0.62, 0.26, 0.02); } },
    tell: [-0.05, -0.925, '双侧太阳穴 39 °C'] },
  { n: '顾维桢', a: '58', h: 1.69, acc: '#8a5a2e',
    o: { top: { c: '#6a4a2e' }, shortSleeve: true, legs: { c: '#2e2e30' }, skin: { c: '#a08068' }, hair: { style: 'grey', c: '#444' }, armL: 0.06, armR: 0.06, wide: 1.06,
      extra: (g, H) => { if (!H) { const R = RNG(17); for (let i = 0; i < 30; i++) { g.strokeStyle = R() < 0.5 ? '#d8b878' : '#2a3a5a'; g.lineWidth = 0.006; g.beginPath(); g.arc(R.range(-0.1, 0.1), R.range(-0.82, -0.52), 0.014, 0, 5); g.stroke(); } }
        g.strokeStyle = H ? tc(31) : '#c8b070'; g.lineWidth = 0.004; g.beginPath(); g.moveTo(-0.05, -0.93); g.quadraticCurveTo(0, -0.72, 0.05, -0.93); g.stroke(); g.fillStyle = H ? tc(31) : '#888'; g.fillRect(-0.025, -0.76, 0.05, 0.012);
        g.fillStyle = H ? tc(38) : '#222'; g.fillRect(-0.085, -0.76, 0.04, 0.06); } },
    tell: [-0.065, -0.73, '胸袋手机 38 °C'] },
  { n: '沈既白', a: '41', h: 1.78, acc: '#2e3e38',
    o: { coat: { c: '#26302c', t: 30.5, hem: -0.18, hood: null, flare: 0.03 }, top: { c: '#1a1e1c' }, legs: { c: '#1a1e1c' }, skin: { c: '#a8887a' }, hair: { style: 'short', c: '#111' }, armL: 0.05, armR: 0.45, foreR: -0.9,
      extra: (g, H) => { g.fillStyle = H ? tc(30.5) : '#26302c'; g.fillRect(-0.035, -0.875, 0.07, 0.035); },
      hand: { side: 1, fn: (g, H) => { g.fillStyle = H ? tc(29) : '#e8e0cc'; g.fillRect(-0.04, 0.14, 0.08, 0.1); if (!H) { g.fillStyle = '#5a4a3a'; g.fillRect(-0.04, 0.14, 0.01, 0.1); } } } },
    tell: [0.17, -0.47, '纸笔记本 29 °C'] },
];
function paintLineup(vc, tc_) {
  const P = new Dual(1600, 820, 4242, 24);
  P.do((g, H) => {
    g.fillStyle = H ? tc(24.5) : lgrad(g, H, 0, 0, 0, 820, [[0, '#0c0d10'], [1, '#121418']]); g.fillRect(0, 0, 1600, 820);
    // height grid
    for (let m = 0; m <= 2.0001; m += 0.25) {
      const y = LBASE - m * LM;
      g.fillStyle = H ? tc(m % 0.5 === 0 ? 26 : 25) : (m % 0.5 === 0 ? 'rgba(200,210,220,.14)' : 'rgba(200,210,220,.06)');
      g.fillRect(40, Math.round(y), 1530, 1);
      if (!H && m % 0.5 === 0) { g.fillStyle = 'rgba(200,210,220,.4)'; g.font = '300 12px ' + FONT; g.fillText(m.toFixed(1) + ' m', 4, y + 4); }
    }
    g.fillStyle = H ? tc(26) : 'rgba(200,210,220,.35)'; g.fillRect(40, LBASE, 1530, 1.5);
  });
  const spacing = 1490 / CAST.length;
  CAST.forEach((c, i) => {
    const x = 100 + i * spacing;
    const o = Object.assign({ x, y: LBASE, h: c.h * LM, view: 'front' }, c.o);
    // accent floor swatch
    P.do((g, H) => { g.fillStyle = H ? tc(25) : hexA(c.acc, 0.85); g.fillRect(x - spacing * 0.38, LBASE + 10, spacing * 0.76, 3); });
    figure(P, o);
    c._x = x;
  });
  const th = thermalize(P, { seed: 77, bloom: 0.6, blur: 1, noScale: true });
  const vi = finishVisible(P, { seed: 78, bloomThreshold: 230, bloom: 0.4, vignette: 0.25 });
  // labels + tells on both
  for (const [cv, isT] of [[vi, false], [th, true]]) {
    const g = cv.getContext('2d');
    CAST.forEach((c, i) => {
      const x = c._x, s = c.h * LM;
      g.textAlign = 'center'; g.fillStyle = '#e4e7ec'; g.font = '500 16px ' + FONT; g.fillText(c.n, x, LBASE + 40);
      g.fillStyle = 'rgba(200,206,214,.6)'; g.font = '300 12px ' + FONT; g.fillText(c.a + (/\d$/.test(c.a) ? ' 岁' : ''), x, LBASE + 60); g.fillText(c.h.toFixed(2) + ' m', x, LBASE + 76);
      // tell marker
      const tx = x + c.tell[0] * s, ty = LBASE + c.tell[1] * s;
      const ly = 130 + (i % 2) * 34;
      g.strokeStyle = isT ? 'rgba(255,255,255,.75)' : hexA('#ffb547', 0.8); g.lineWidth = 1;
      g.beginPath(); g.arc(tx, ty, 6, 0, 7); g.stroke();
      g.beginPath(); g.moveTo(tx, ty - 6); g.lineTo(tx, ly + 8); g.stroke();
      g.fillStyle = isT ? '#f4f6fa' : '#ffc77a'; g.font = '400 12px ' + FONT;
      const parts = c.tell[2].split(' · ');
      g.fillText(parts[0], x, ly - (parts.length > 1 ? 6 : 0)); if (parts[1]) g.fillText(parts[1], x, ly + 8);
    });
    g.textAlign = 'left';
    if (!isT) { g.fillStyle = 'rgba(220,224,230,.55)'; g.font = '300 13px ' + FONT; g.fillText('可见光 · 剪影、标志色与热征标注', 40, 40); }
  }
  vc.getContext('2d').drawImage(vi, 0, 0);
  tc_.getContext('2d').drawImage(th, 0, 0);
}

/* ===== 三 · 机器人图鉴 ===== */
const BOTS = [
  { n: '社区关怀员', d: '软壳人形，只在人类空间工作。眼高 1.44 m，和蹲下的你差不多一样高。', fn: careBot, s: 175, h: 1.6, x: 210, extra: { arm: 0.15 }, t: '外壳 33 · 电池 40 · 计算模块 37 °C' },
  { n: '安保四足', d: '守关键基础设施。眼高 0.80 m：蹲低一点，它就不太看得到你。', fn: quadBot, s: 220, h: 0.86, x: 180, t: '关节电机 38 · 电池 40 °C' },
  { n: '配送车', d: '六轮，走人行道。小旗子是给人看的，不是给它自己看的。', fn: deliveryBot, s: 190, h: 1.15, x: 200, t: '底盘电池 40 °C' },
  { n: '清洁机器人', d: '低矮、慢、几乎无声。它看到的世界从脚踝开始。', fn: cleanBot, s: 250, h: 0.6, x: 200, t: '刷头电机 35 · 电池 38 °C' },
  { n: '抚平车', d: '没有车窗的柔白色厢车。车里循环播放一首摇篮曲。', fn: smoothVan, s: 62, h: 1.95, x: 200, t: '地板电池 40 · 车顶计算 37 °C' },
  { n: '雨燕', d: '小型巡逻无人机。暴雨里飞不起来，只能停在地上等。', fn: droneBot, s: 380, h: 0.3, x: 200, t: '旋翼电机 38 · 电池 40 °C' },
  { n: '导览员', d: '托管新城的礼宾人形。完美、干净、永远站在同一个位置。', fn: conciergeBot, s: 165, h: 1.78, x: 200, extra: { tablet: true }, t: '领带散热条 40 · 计算模块 37 °C' },
  { n: '殡仪机器人', d: '书法臂写挽联，背架挂花圈。字很工整，灵堂里没有人。', fn: funeralBot, s: 170, h: 1.6, x: 210, t: '肘关节 37 · 底座电池 40 °C' },
  { n: '珊瑚蟹', d: '机器珊瑚的维护蟹，壳上压印版本号。海水冷却，几乎不发热。', fn: crabBot, s: 300, h: 0.45, x: 200, extra: { ver: 'v9.3' }, t: '外壳 31 · 电池 38 °C' },
  { n: '货运吊舱', d: '地下货运隧道里的冷链吊舱。货是 4 °C，驱动电机是热的。', fn: cargoPod, s: 92, h: 1.6, x: 200, extra: { cold: true }, t: '货舱 4 · 驱动电机 58 °C' },
];
function paintRobot(b, cv) {
  const P = new Dual(600, 380, hashStr(b.n), 26);
  const GY = 320;
  P.do((g, H) => {
    g.fillStyle = H ? tc(26) : '#0f1216'; g.fillRect(0, 0, 600, 380);
    if (!H) { g.strokeStyle = 'rgba(120,150,170,.07)'; g.lineWidth = 1; for (let x = 0; x < 600; x += 20) { g.beginPath(); g.moveTo(x + 0.5, 0); g.lineTo(x + 0.5, 380); g.stroke(); } for (let y = 0; y < 380; y += 20) { g.beginPath(); g.moveTo(0, y + 0.5); g.lineTo(600, y + 0.5); g.stroke(); } }
    g.fillStyle = H ? tc(27) : 'rgba(180,200,215,.35)'; g.fillRect(30, GY, 540, 1);
  });
  b.fn(P, Object.assign({ x: b.x, y: GY, s: b.s, eye: 'cyan' }, b.extra || {}));
  const th = thermalize(P, { seed: 5, bloom: 0.5, blur: 1, bare: true, noise: 0.35 });
  const vi = finishVisible(P, { seed: 6, bloomThreshold: 245, bloom: 0.35, vignette: 0.15, grain: 5 });
  const g = cv.getContext('2d');
  g.drawImage(vi, 0, 0);
  // dimension line
  const top = GY - b.h * b.s;
  g.strokeStyle = 'rgba(200,210,220,.5)'; g.lineWidth = 1;
  g.beginPath(); g.moveTo(40, GY); g.lineTo(40, top); g.moveTo(34, GY); g.lineTo(46, GY); g.moveTo(34, top); g.lineTo(46, top); g.stroke();
  g.fillStyle = 'rgba(210,216,224,.8)'; g.font = '300 12px ' + FONT; g.save(); g.translate(56, (GY + top) / 2); g.fillText(b.h.toFixed(2) + ' m', 0, 4); g.restore();
  if (b.n === '社区关怀员' || b.n === '安保四足') {
    const ey = GY - (b.n === '社区关怀员' ? 1.44 : 0.8) * b.s;
    g.setLineDash([3, 4]); g.strokeStyle = 'rgba(92,242,255,.5)'; g.beginPath(); g.moveTo(40, ey); g.lineTo(b.x + 140, ey); g.stroke(); g.setLineDash([]);
    g.fillStyle = 'rgba(92,242,255,.85)'; g.fillText('眼高 ' + (b.n === '社区关怀员' ? '1.44' : '0.80') + ' m', 56, ey - 6);
  }
  // thermal inset
  const iw = 210, ih = 133, ix = 600 - iw - 14, iy = 14;
  g.drawImage(th, 0, 0, 600, 380, ix, iy, iw, ih);
  g.strokeStyle = 'rgba(230,235,240,.35)'; g.strokeRect(ix - 0.5, iy - 0.5, iw + 1, ih + 1);
  g.fillStyle = 'rgba(0,0,0,.5)'; g.fillRect(ix, iy + ih - 20, iw, 20);
  g.fillStyle = '#f0f2f5'; g.font = '400 11px ' + FONT; g.fillText('热读 · ' + b.t, ix + 8, iy + ih - 6);
  // eye-light states: three small eye bars
  const states = [['cyan', '巡逻'], ['amber', '怀疑'], ['pink', '交涉']];
  states.forEach(([e, t], k) => {
    const x = ix + k * 72, y = iy + ih + 22;
    g.save(); g.shadowColor = EYE[e]; g.shadowBlur = 10; g.fillStyle = EYE[e]; rr(g, x, y, 40, 8, 4); g.fill(); g.restore();
    g.fillStyle = 'rgba(210,216,224,.8)'; g.font = '300 12px ' + FONT; g.fillText(t, x + 44, y + 8);
  });
}

/* ===== 四 · 色彩脚本 ===== */
const SCRIPT = [
  ['第0章', '热账', '灶火与霓虹', 'neon', ['#0b0e14', '#2f3640', '#ffcf8a', '#7fe3d0', '#ff8fb8']],
  ['第1章', '清算中', '冷荧光灯', 'fluoro', ['#0a0d0d', '#5d6863', '#c9d4cc', '#d8f0ea', '#ffb238']],
  ['第2章', '日均值', '正午直射', 'noon', ['#fbf8f0', '#e2dccd', '#a8a49a', '#56604a', '#ffb238']],
  ['第3章', '零工', '钠灯 · 冷链雾', 'sodium', ['#121a1e', '#4a4740', '#ff9a40', '#d8e4ea', '#5cf2ff']],
  ['第4章', '界碑', '闪电 · 路灯', 'lightning', ['#07080c', '#3c3d40', '#b9b6ff', '#f4f8ff', '#ffd7a0']],
  ['第5章', '根', '旧台灯', 'lamp', ['#1a1410', '#5a4030', '#e8b070', '#c9a080', '#3a4a40']],
  ['第6章', '托管新城', '无影漫射', 'even', ['#f4f6ef', '#c3d3cf', '#9cc39a', '#6f9c80', '#e7c9cf']],
  ['第7章', '灯灭之夜', '一道闪电', 'black', ['#020203', '#0b0d14', '#2a2e3a', '#b9b6ff', '#e2b419']],
  ['第8章', '北岸', '礁灯 · 烟囱红点（朔月）', 'moon', ['#04070f', '#1a2436', '#3c4852', '#5cf2ff', '#ff5a4a']],
  ['第9章', '抚平', '暖白柔光', 'soft', ['#f1efea', '#e9dcd6', '#ffc8e2', '#c8e6ff', '#2d3035']],
  ['第10章', '签与认', '台灯与纸', 'desk', ['#141618', '#3a3f46', '#e8e2d6', '#b59a5a', '#ffb547']],
  ['第11章', '齐声', '黎明', 'dawn', ['#18223c', '#86707f', '#f6c48e', '#ffe2b0', '#15141c']],
];
function paintSwatch(sw, cv) {
  const g = cv.getContext('2d'), W = cv.width, H = cv.height, p = sw[4], type = sw[3];
  const gr = g.createLinearGradient(0, 0, 0, H);
  const light = type === 'noon' || type === 'even' || type === 'soft';
  if (light) { gr.addColorStop(0, p[0]); gr.addColorStop(0.62, p[1]); gr.addColorStop(1, p[2]); }
  else { gr.addColorStop(0, p[0]); gr.addColorStop(0.62, p[1]); gr.addColorStop(1, p[0]); }
  g.fillStyle = gr; g.fillRect(0, 0, W, H);
  const hz = H * 0.62;
  const R = RNG(hashStr(sw[1]));
  // simple massing: blocks on the horizon
  g.fillStyle = light ? hexA(p[3], 0.35) : hexA(p[0], 0.85);
  for (let i = 0; i < 7; i++) { const x = R() * W, w = 20 + R() * 50, h = 20 + R() * 70; if (type !== 'dawn' && type !== 'moon') g.fillRect(x, hz - h, w, h); }
  const G = (x, y, r, c, a) => vglow(g, x, y, r, c, a);
  if (type === 'neon') { G(70, hz - 10, 60, p[2], 0.8); G(190, hz - 30, 30, p[3], 0.9); G(240, hz - 20, 26, p[4], 0.9); }
  if (type === 'fluoro') { for (let i = 0; i < 6; i++) { const y = 20 + i * 12, w = 60 - i * 9; g.fillStyle = p[3]; g.fillRect(W / 2 - w / 2, y, w, 2); } G(W / 2, 40, 90, p[3], 0.3); }
  if (type === 'noon') { G(W * 0.2, -10, 200, '#ffffff', 0.9); }
  if (type === 'sodium') { g.strokeStyle = p[2]; g.lineWidth = 3; g.beginPath(); g.moveTo(20, 10); g.lineTo(W / 2, hz - 30); g.moveTo(W - 20, 10); g.lineTo(W / 2, hz - 30); g.stroke(); G(W / 2, hz + 10, 80, p[3], 0.35); }
  if (type === 'lightning') { g.strokeStyle = p[3]; g.lineWidth = 2; g.beginPath(); let x = 60, y = 0; g.moveTo(x, y); while (y < hz) { x += R.range(-12, 12); y += 14; g.lineTo(x, y); } g.stroke(); G(60, 40, 100, p[2], 0.5); G(W - 50, hz - 40, 30, p[4], 0.8); }
  if (type === 'lamp') { G(W * 0.65, hz - 30, 110, p[2], 0.7); }
  if (type === 'even') { g.fillStyle = 'rgba(255,255,255,.25)'; g.fillRect(0, 0, W, H); }
  if (type === 'black') { g.fillStyle = '#000'; g.fillRect(0, 0, W, H); g.strokeStyle = p[3]; g.lineWidth = 1.5; g.beginPath(); let x = 200, y = 0; g.moveTo(x, y); while (y < hz) { x += R.range(-10, 10); y += 12; g.lineTo(x, y); } g.stroke(); g.fillStyle = p[4]; g.fillRect(W * 0.45, hz - 10, 3, 9); }
  if (type === 'moon') { g.fillStyle = '#000'; for (const x of [130, 142, 154]) g.fillRect(x, hz - 50, 4, 50); g.fillRect(110, hz - 14, 80, 14); g.fillStyle = p[4]; g.fillRect(141, hz - 53, 3, 3); G(142, hz - 52, 14, p[4], 0.7); for (let i = 0; i < 14; i++) G(R() * W, hz + 10 + R() * 50, 8, p[3], 0.8); }
  if (type === 'soft') { G(W / 2, hz - 20, 160, p[2], 0.5); g.fillStyle = '#fbf9f5'; rr(g, W * 0.3, hz - 40, W * 0.4, 34, 12); g.fill(); g.fillStyle = p[2]; g.fillRect(W * 0.32, hz - 22, W * 0.36, 2); }
  if (type === 'desk') { G(W * 0.4, hz - 40, 110, p[4], 0.7); g.fillStyle = p[2]; g.fillRect(W * 0.32, hz - 6, W * 0.3, 18); }
  if (type === 'dawn') { G(W * 0.45, hz, 220, p[2], 0.8); g.fillStyle = p[4]; for (let i = 0; i < 40; i++) { const x = R() * W, h = 10 + R() * 14; g.fillRect(x, hz - h + 6, 4, h); g.beginPath(); g.arc(x + 2, hz - h + 4, 3, 0, 7); g.fill(); } }
}

const TEMPS = [['天空', '−20'], ['海面', '30.2'], ['北岸羽流', '最高 +8'], ['沥青', '31'], ['混凝土', '30'], ['皮肤', '34.5'], ['衣服', '31'], ['霓虹 / LED 标语', '≈33'],
  ['机器人外壳', '33'], ['电池', '40'], ['计算模块', '37（尖峰 +34）'], ['灶台', '78'], ['电缆柜', '52'], ['路灯头', '55'], ['北岸数据中心', '41'], ['淡化厂建筑', '46'], ['淡化厂烟囱', '312']];

function buildExtras() {
  // lineup
  const lw = document.getElementById('lineup-wrap');
  const lf = { el: lw, done: false, kind: 'extra', paint: () => paintLineup(lw.querySelector('canvas.vi'), lw.querySelector('canvas.th')) };
  lw.querySelector('.ftog').addEventListener('click', () => setThermal(lw, !lw.classList.contains('thermal')));
  frames.push(lf);
  // robots
  const rl = document.getElementById('robot-list');
  BOTS.forEach(b => {
    const d = document.createElement('div'); d.className = 'rcard';
    d.innerHTML = '<canvas width="600" height="380"></canvas><div class="meta"><b>' + b.n + '</b>' + b.d + '</div>';
    rl.appendChild(d);
    frames.push({ el: d, done: false, kind: 'extra', paint: () => paintRobot(b, d.querySelector('canvas')) });
  });
  // colour script
  const sl = document.getElementById('script-list');
  SCRIPT.forEach(sw => {
    const d = document.createElement('div'); d.className = 'sw12';
    d.innerHTML = '<canvas width="300" height="200"></canvas><div class="chips">' + sw[4].map(c => '<i style="background:' + c + '" title="' + c + '"></i>').join('') + '</div><div class="m"><b>' + sw[0] + ' · ' + sw[1] + '</b>主光源：' + sw[2] + '</div>';
    sl.appendChild(d);
    paintSwatch(sw, d.querySelector('canvas'));
  });
  const tl = document.getElementById('tlist');
  tl.innerHTML = TEMPS.map(([a, b]) => '<span>' + a + '<em>' + b + ' °C</em></span>').join('');
}
window.CHORUS_EXTRAS = { paintLineup, paintRobot, BOTS };
