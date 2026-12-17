'use strict';
/* ===== 画廊：懒渲染、切换、快捷键 ===== */
const SCENE_META = [
  { id: '01_hawker', fn: 'scene01', ch: '第0章 · 热账', title: '熟食中心雨夜', place: '南埠熟食中心，凌晨两点',
    play: '玩家从谭记面档的屋檐下出发，在雨里决定先去读哪一个数。',
    heat: '招牌和店面的霓虹全部消失；灶台、汤锅、吃面的人和远处关怀员的电池自己亮起来。', topt: { bloom: 1 } },
  { id: '02_niches', fn: 'scene02', ch: '第1章 · 清算中', title: '公司骨灰楼', place: '滨湾注册办公楼，第 31 层',
    play: '玩家沿着上千个“注册办公地址”格位往里走，找母亲留下的那一格。',
    heat: '整面墙是一张均匀的冷网格，只有一个格位比别的高几度：有东西还在里面运行。' },
  { id: '03_noon', fn: 'scene03', ch: '第2章 · 日均值', title: '白昼的空城', place: '中区组屋，正午，气温 40 °C',
    play: '玩家第一次在白天出门，要在硬而短的影子之间找路。',
    heat: '一切都挤在色板顶端；人体比地面还冷，几乎被热地面吞掉。白天，热读帮不了你。', vopt: { bloomThreshold: 245, bloom: 0.25, vignette: 0.3, grain: 7 } },
  { id: '04_tunnel', fn: 'scene04', ch: '第3章 · 零工', title: '地下货运隧道', place: '西港货运支线，地下 18 米',
    play: '玩家贴着电机外壳躲开巡检，等冷链吊舱一节节滑过。',
    heat: '冷链隧道是黑的，电机是白的；人体是第三种颜色，只能躲进电机的热影里。' },
  { id: '05_seawall', fn: 'scene05', ch: '第4章 · 界碑', title: '风暴潮界碑', place: '东海堤，季风风暴潮之夜',
    play: '玩家拎着水壶和温度计沿着九根界碑走，在浪打过来之前取到水样。',
    heat: '界碑是冷的，海面是平的；对岸有一团暖羽流，还有一个极小的白点：312 °C 的烟囱。' },
  { id: '06_newtown', fn: 'scene06', ch: '第6章 · 托管新城', title: '托管新城', place: '子午托管新城二期',
    play: '玩家走进一个没有任何盲区的地方，并发现自己找不到可以藏的影子。',
    heat: '其中一栋楼热得不对：登记四千人，体热却是五千一百人的。', vopt: { bloomThreshold: 252, bloom: 0.12, vignette: 0.18, grain: 6 } },
  { id: '07_blackout', fn: 'scene07', ch: '第7章 · 灯灭之夜', title: '2040 灯灭之夜', place: '东海堤，五年前',
    play: '玩家在回忆里重走那一夜：全城断电，只剩一道闪电。',
    heat: '画面里唯一的暖色是她。整座城市凉了下来。' },
  { id: '08_coral', fn: 'scene08', ch: '第8章 · 北岸', title: '机器珊瑚与北岸', place: '海峡中线，朔月大潮的退潮',
    play: '玩家在退潮时踩着机器珊瑚的根部，一路摸向北岸的排放口。',
    heat: '烟囱拖出一道白色的热柱，排放口在海面上吐出一条暖舌头。', vopt: { bloomThreshold: 200, bloom: 0.7 } },
  { id: '09_rehearsal', fn: 'scene09', ch: '第8章 · 北岸', title: '排练厅', place: '北岸集群地下大厅',
    play: '玩家走到空着的指挥台前，面对 5,000 个被模拟的人：每人约 5 kW，整座大厅 25 MW。',
    heat: '五千个机柜是一片均匀的暖田；那个真人，反而比它们冷。' },
  { id: '10_dawn', fn: 'scene10', ch: '第11章 · 齐声', title: '日出海堤', place: '东海堤，黎明',
    play: '游戏里第一次有人群在户外：玩家站在他们中间，而不是前面。',
    heat: '每一个人都是一盏 34.5 °C 的小灯。', vopt: { bloomThreshold: 225, bloom: 0.55 } },
];

function renderScene(meta) {
  const fn = window[meta.fn];
  const P = new Dual(1600, 900, hashStr(meta.id), 28);
  if (fn) fn(P);
  const th = thermalize(P, Object.assign({ seed: hashStr(meta.id) + 3 }, meta.topt || {}));
  const vi = finishVisible(P, Object.assign({ seed: hashStr(meta.id) + 5 }, meta.vopt || {}));
  return { vi, th };
}
function hashStr(s) { let h = 2166136261; for (const c of s) { h ^= c.charCodeAt(0); h = Math.imul(h, 16777619); } return h >>> 0; }

let GLOBAL_THERMAL = false;
const frames = [];
function setThermal(el, on) { el.classList.toggle('thermal', on); const b = el.querySelector('.ftog'); if (b) b.classList.toggle('on', on); }
function buildScenes() {
  const list = document.getElementById('scene-list');
  SCENE_META.forEach((m, i) => {
    const f = document.createElement('figure'); f.className = 'paint'; f.id = 's' + (i + 1);
    f.innerHTML = '<div class="frame"><canvas class="vi" width="1600" height="900"></canvas><canvas class="th" width="1600" height="900"></canvas><div class="ph">绘制中</div>' +
      '<button class="tog ftog" type="button"><i></i><span>热读</span></button></div>' +
      '<figcaption><div class="ch">' + String(i + 1).padStart(2, '0') + ' · ' + m.ch + '<b>' + m.title + '</b><span>' + m.place + '</span></div>' +
      '<div class="tx"><p class="pl">' + m.play + '</p><p class="th">' + m.heat + '</p></div></figcaption>';
    list.appendChild(f);
    const fr = f.querySelector('.frame');
    fr.querySelector('.ftog').addEventListener('click', () => setThermal(fr, !fr.classList.contains('thermal')));
    frames.push({ el: fr, meta: m, done: false, kind: 'scene' });
  });
}
function paintFrame(F) {
  if (F.done) return; F.done = true;
  const t0 = performance.now();
  if (F.kind === 'scene') {
    const r = renderScene(F.meta);
    F.el.querySelector('canvas.vi').getContext('2d').drawImage(r.vi, 0, 0);
    F.el.querySelector('canvas.th').getContext('2d').drawImage(r.th, 0, 0);
    const ph = F.el.querySelector('.ph'); if (ph) ph.remove();
  } else F.paint();
  F.ms = performance.now() - t0;
  setThermal(F.el, GLOBAL_THERMAL);
}
const queue = [];
let busy = false;
function pump() {
  if (busy || !queue.length) return;
  busy = true;
  const F = queue.shift();
  setTimeout(() => { try { paintFrame(F); } catch (e) { console.error(e); } busy = false; pump(); }, 16);
}
function observe() {
  const io = new IntersectionObserver(es => {
    for (const e of es) if (e.isIntersecting) {
      const F = frames.find(f => f.el === e.target);
      if (F && !F.done && !queue.includes(F)) { queue.push(F); pump(); }
      io.unobserve(e.target);
    }
  }, { rootMargin: '600px 0px' });
  frames.forEach(F => io.observe(F.el));
}
function toggleAll() {
  GLOBAL_THERMAL = !GLOBAL_THERMAL;
  document.getElementById('gtog').classList.toggle('on', GLOBAL_THERMAL);
  frames.forEach(F => setThermal(F.el, GLOBAL_THERMAL));
}
function boot() {
  buildScenes();
  if (window.buildExtras) buildExtras();
  observe();
  document.getElementById('gtog').addEventListener('click', toggleAll);
  document.addEventListener('keydown', e => {
    if ((e.key === 't' || e.key === 'T') && !e.metaKey && !e.ctrlKey && !e.altKey && !(e.target && /INPUT|TEXTAREA/.test(e.target.tagName))) toggleAll();
  });
}
window.CHORUS = { SCENE_META, renderScene, frames, paintFrame };
document.addEventListener('DOMContentLoaded', boot);
