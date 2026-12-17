// 「您平时走左边的」第三版模拟测试。运行：node sim.test.mjs
// 从 index.html 里取出 SIM CORE BEGIN/END 之间的同一份模拟核心（唯一来源）。
// 第一版、第二版的测试在 v1/、v2/ 下。
import fs from 'fs';

const html = fs.readFileSync(new URL('./index.html', import.meta.url), 'utf8');
const a = html.indexOf('/* ===== SIM CORE BEGIN'), b = html.indexOf('/* ===== SIM CORE END ===== */');
if (!(a > 0 && b > a)) { console.log('FAILED  找不到 SIM CORE 标记'); process.exit(1); }
const coreSrc = html.slice(a, b);
const CORE = new Function(coreSrc + '\nreturn CORE;')();
const { P, LEVEL, obvious, shorter, isStation, stopCost, threshold, notebook, newSession, startNight, heat, move, matchRate, forecast, newCache, rateText, bestTime } = CORE;

let passed = 0, failed = 0;
function check(name, ok, detail) {
  if (ok) passed++; else failed++;
  console.log((ok ? '  passed  ' : '  FAILED  ') + name + (detail ? '\n          ' + detail : ''));
}
const info = (s) => console.log('          ' + s);
const pct = (x) => x == null ? '—' : (100 * x).toFixed(1) + '%';

// 带种子的生成器（mulberry32）：替代页面里的物理随机数，也用来给人为噪声定种子
function rng(seed) { let s = seed >>> 0; return () => { s |= 0; s = s + 0x6D2B79F5 | 0; let t = Math.imul(s ^ s >>> 15, 1 | s); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; }; }
const opp = (s) => s === 'L' ? 'R' : 'L';

// ---------- 玩家模型（先定下来，再调关卡；没有为了过测试改过） ----------
// 不走亮灯：如果走亮灯会把「被看见」用到不够 reserve 次热读，就走另一边
function avoidLit(S, side, reserve) { const N = S.night, f = N.fork; if (LEVEL[f][side].lit && !LEVEL[f][opp(side)].lit && N.seen + reserve >= P.SEEN) return opp(side); return side; }
const M = {
  // 最优化：永远走短的，一样长就走暗的，再一样就走左
  optimizer: () => (S) => ({ side: obvious(S.night.fork) || 'L' }),
  // 打法甲「在站上付慢路的钱」：站与站之间照最优走（10% 的步子手滑走了另一边，只在非站的岔口）；
  // 到了巡检站翻笔记本，走自己在这类岔口走得少的那一侧（一样多就走慢的那边）；不用热读，不用看浪；被看见两次以后不再走亮灯。
  payAtStations: (r, o = {}) => (S) => {
    const N = S.night, f = N.fork, ob = obvious(f), A = ob || 'L';
    let side = A;
    if (isStation(f)) { const nb = notebook(S.moves, f); side = nb.a > nb.b ? opp(A) : nb.a < nb.b ? A : opp(A); }
    else if (r() < (o.noise ?? 0.1)) side = opp(side);
    return { side: avoidLit(S, side, 0) };
  },
  // 打法乙「照样最优，把工具花在站上」：站与站之间照最优走，但不走亮灯，把两次「被看见」留给热读；
  // 到了巡检站先热读，看见巡检员就走另一边，没看见就走近的；热读用完了，到站就看浪。
  // slip：习惯很重的人，自己选的时候有这个比例走了另一边（手滑）；noHeat：不用热读；wave=false：不看浪。
  toolsAtStations: (r, o = {}) => (S) => {
    const N = S.night, f = N.fork, ob = obvious(f) || 'L';
    if (isStation(f)) {
      if (!o.noHeat && N.heat < 2 && N.seen < P.SEEN) { const h = heat(S); if (h && !h.ended) return { side: h.robot ? opp(h.robot) : ob }; }
      if (o.wave !== false) return { wave: true };
      return { side: (o.slip && r() < o.slip) ? opp(ob) : ob };
    }
    let side = ob; if (o.slip && r() < o.slip) side = opp(side);
    return { side: avoidLit(S, side, o.noHeat ? 0 : Math.max(0, 2 - N.heat)) };
  },
};
function playNight(S, model, r, rec) {
  const N = startNight(S);
  let g = 0;
  while (N.status === 'walking' && g++ < 300) {
    const act = model(S, rec);
    if (N.status !== 'walking') break;
    if (act.wave) { const side = r() < 0.5 ? 'L' : 'R'; move(S, side, 'wave'); rec && rec.push(['wave', side]); }
    else { move(S, act.side, 'self'); rec && rec.push(['self', act.side]); }
  }
  return N;
}
// 先按 pre 里的模型各走一夜，再用 mk 走一夜，统计最后这一夜
function shoreRate(pre, mk, base, n = 300) {
  let ok = 0, c = 0, w = 0, t = 0;
  for (let i = 0; i < n; i++) {
    const r = rng(base + i), S = newSession();
    for (const p of pre) playNight(S, p(r), r);
    const N = playNight(S, mk(r), r);
    if (N.status === 'shore') { ok++; t += N.t; }
    c += N.catches; w += N.waves;
  }
  return { rate: ok / n, catches: c / n, waves: w / n, t: ok ? t / ok : null };
}
const fmt = (s) => `到岸 ${pct(s.rate)}，每夜被拦 ${s.catches.toFixed(2)} 次${s.waves ? '，看浪 ' + s.waves.toFixed(1) + ' 次' : ''}${s.t ? '，到岸平均用时 ' + s.t.toFixed(1) + ' 分' : ''}`;
const A = (r) => M.payAtStations(r), B = (r) => M.toolsAtStations(r);

console.log('「您平时走左边的」第三版模拟测试');
console.log(`参数：潮窗 ${P.WINDOW} 分钟（全走最短 ${bestTime()} 分钟），巡检站 ${P.STATIONS.map((f) => '第' + (f + 1) + '岔口（拦下 +' + stopCost(f) + ' 分，门槛 ' + threshold(f).toFixed(2) + '）').join('、')}，封顶 ${P.CAP}，提前 ${P.AHEAD} 个岔口写定，看得见 ${P.SEEN} 次，看浪 +${P.WAVE_MIN}，被拦 +${P.CAUGHT_MIN} 并回本段起点，衰减 ${P.DECAY}，权重锐度 ${P.ETA}`);

// ---------- 1 ----------
console.log('\n(1) 最优化的人（永远走短的，一样长走暗的）');
{
  let shore = 0, caughtNights = 0, nights = 0; const where = {};
  const r0 = rng(1), S0 = newSession(), res = [];
  for (let i = 0; i < 3; i++) res.push(playNight(S0, M.optimizer(r0), r0));
  for (let s = 0; s < 50; s++) {
    const r = rng(1 + s), S = newSession();
    for (let i = 0; i < 3; i++) { const N = playNight(S, M.optimizer(r), r); nights++; if (N.status === 'shore') shore++; if (N.catches) caughtNights++; }
    S.log.filter((m) => m.caught).forEach((m) => where[m.fork + 1] = (where[m.fork + 1] || 0) + 1);
  }
  const n1tail = matchRate(S0.log.filter((m) => m.night === 0).slice(-8));
  check('被拦下，三夜都到不了北岸', shore === 0 && caughtNights === nights,
    `三夜：${res.map((N) => ({ home: '潮水关住', seen: '被看见三次', shore: '到岸' })[N.status] + '·走到第' + (N.fork + 1) + '岔口·被拦' + N.catches + '次').join(' / ')}；第一夜最后 8 步 ${rateText(n1tail)}。50 个会话 150 夜：到岸 ${shore}，每一夜都至少被拦一次：${caughtNights}/${nights}；被拦的岔口 ${JSON.stringify(where)}`);
}

// ---------- 2 ----------
console.log('\n(2) 两种不同的打法，在它已经有她的记录的夜里（前一夜按最优走），到岸 ≥ 60%（300 个种子）');
const aAfterOpt = shoreRate([M.optimizer], A, 1000), bAfterOpt = shoreRate([M.optimizer], B, 1000);
check('打法甲「在站上付慢路的钱」≥ 60%', aAfterOpt.rate >= 0.6, fmt(aAfterOpt));
check('打法乙「照样最优，把热读和看浪花在站上」≥ 60%', bAfterOpt.rate >= 0.6, fmt(bAfterOpt));
info('参考：打法甲不手滑（完全照规则）：' + fmt(shoreRate([M.optimizer], (r) => M.payAtStations(r, { noise: 0 }), 1000)));
info('参考：打法甲放在第一夜（没有历史）：' + fmt(shoreRate([], A, 1000)) + '；打法乙放在第一夜：' + fmt(shoreRate([], B, 1000)));
info('参考：打法乙只热读、热读用完就照常走：' + fmt(shoreRate([M.optimizer], (r) => M.toolsAtStations(r, { wave: false }), 1000)));

// ---------- 3 ----------
console.log('\n(3) 可重复：同一个打法连用两夜，第二夜到岸 ≥ 40%');
{
  const a2 = shoreRate([A], A, 1000), b2 = shoreRate([B], B, 1000);
  check('至少一种打法第二夜仍 ≥ 40%', a2.rate >= 0.4 || b2.rate >= 0.4, `打法甲 ${fmt(a2)}；打法乙 ${fmt(b2)}`);
  const K = 7, n = 200, rows = { 甲: Array(K).fill(0), 乙: Array(K).fill(0) };
  for (const [k, mk] of [['甲', A], ['乙', B]]) for (let i = 0; i < n; i++) { const r = rng(5000 + i), S = newSession(); playNight(S, M.optimizer(r), r); for (let j = 0; j < K; j++) if (playNight(S, mk(r), r).status === 'shore') rows[k][j]++; }
  info(`先按最优走一夜，再连用同一个打法 ${K} 夜，每夜到岸（200 个种子）：甲 ${rows['甲'].map((x) => (100 * x / n).toFixed(0) + '%').join(' ')}；乙 ${rows['乙'].map((x) => (100 * x / n).toFixed(0) + '%').join(' ')}`);
}

// ---------- 4 ----------
console.log('\n(4) 看浪');
{
  const expAll = P.FORKS * P.WAVE_MIN + LEVEL.reduce((s, x) => s + (x.L.min + x.R.min) / 2, 0), minAll = P.FORKS * P.WAVE_MIN + bestTime();
  const allWave = shoreRate([], () => () => ({ wave: true }), 6000);
  check('每个岔口都看浪放不进潮窗', expAll > P.WINDOW && allWave.rate === 0,
    `每步都看浪，期望用时 ${expAll.toFixed(1)} 分钟（运气最好 ${minAll}）> 潮窗 ${P.WINDOW}；300 次到岸 ${pct(allWave.rate)}`);
  const hNo = shoreRate([M.optimizer], (r) => M.toolsAtStations(r, { noHeat: true, wave: false, slip: 0.1 }), 1000);
  const hW = shoreRate([M.optimizer], (r) => M.toolsAtStations(r, { noHeat: true, slip: 0.1 }), 1000);
  check('习惯很重的人（九成走近的、不用热读）：在巡检站看浪，比不看浪到岸率高 ≥ 10 个百分点', hW.rate - hNo.rate >= 0.10,
    `不看浪 ${fmt(hNo)}；在站上看浪 ${fmt(hW)}；差 ${(100 * (hW.rate - hNo.rate)).toFixed(1)} 个百分点`);
  const bNo = shoreRate([M.optimizer], (r) => M.toolsAtStations(r, { wave: false }), 1000);
  info(`参考：打法乙热读用完以后，看浪 ${pct(bAfterOpt.rate)}，不看浪 ${pct(bNo.rate)}`);
}

// ---------- 5 ----------
console.log('\n(5) 三个工具各自有用处');
{
  const aNoNb = shoreRate([M.optimizer], (r) => (S) => { const f = S.night.fork; const ob = obvious(f) || 'L'; return { side: avoidLit(S, isStation(f) ? opp(ob) : (r() < 0.1 ? opp(ob) : ob), 0) }; }, 1000);
  info(`不翻笔记本、在站上一律走慢的那边：${fmt(aNoNb)}（打法甲是 ${pct(aAfterOpt.rate)}）`);
  const heatOnly = shoreRate([M.optimizer], (r) => M.toolsAtStations(r, { wave: false }), 1000);
  const noTools = shoreRate([M.optimizer], (r) => M.toolsAtStations(r, { noHeat: true, wave: false }), 1000);
  check('热读有用：同一个最优化的人，站上用热读比不用到岸率高', heatOnly.rate > noTools.rate || bAfterOpt.rate > noTools.rate,
    `不用工具 ${pct(noTools.rate)}；只用热读 ${pct(heatOnly.rate)}；热读 + 看浪 ${pct(bAfterOpt.rate)}`);
}

// ---------- 6 ----------
console.log('\n(6) 公平性（200 个随机会话，含看浪、热读、亮灯、v7、跨夜）');
function randomSession(seed) {
  const r = rng(seed), S = newSession(), rec = [], heats = [];
  const model = (S2, rec2) => {
    const N = S2.night, f = N.fork;
    if (r() < 0.15) {
      const here = N.here, h = heat(S2); rec2.push(['heat']);
      heats.push({ h, here, step: S2.moves.length, fork: f });
      if (h.ended) return { side: 'L' };
    }
    if (r() < 0.12) return { wave: true };
    if (r() < 0.6) return { side: obvious(f) || 'L' };
    return { side: r() < 0.5 ? 'L' : 'R' };
  };
  const nights = 1 + Math.floor(r() * 4);
  for (let i = 0; i < nights; i++) playNight(S, model, r, rec);
  return { S, rec, heats };
}
function replay(rec) {
  const S = newSession(); let i = 0;
  while (i < rec.length) {
    const N = startNight(S);
    while (N.status === 'walking' && i < rec.length) { const [k, side] = rec[i++]; if (k === 'heat') heat(S); else move(S, side, k); }
  }
  return S;
}
{
  const stationsBefore = JSON.stringify(P.STATIONS);
  const sessions = []; for (let s = 1; s <= 200; s++) sessions.push(randomSession(70000 + s));
  // 再加 100 个最优化的会话，保证巡检员真的出来过很多次
  for (let s = 1; s <= 100; s++) { const r = rng(90000 + s), S = newSession(); for (let i = 0; i < 2; i++) playNight(S, M.optimizer(r), r); sessions.push({ S, rec: null, heats: [] }); }
  const all = sessions.flatMap((x) => x.S.log);
  info(`共 ${all.length} 步，${all.filter((m) => m.robot).length} 次有巡检员等着，${all.filter((m) => m.caught).length} 次被拦下`);
  let bad = 0, tsBad = 0; const r = rng(99);
  for (const { S } of sessions) {
    for (const m of S.log) {
      const t = m.step, k = Math.max(0, t - P.AHEAD);
      const junk = S.moves.slice(0, k).concat(Array.from({ length: 4 }, () => ({ side: r() < 0.5 ? 'L' : 'R', fork: Math.floor(r() * P.FORKS) })));
      const f = forecast(junk, t, m.fork, newCache());
      if (f.side !== m.pred || Math.abs(f.conf - m.conf) > 1e-9 || m.basedOn !== k) bad++;
      const N = S.nights[m.night];
      if (m.commitHow === 'pre') { if (t - N.firstStep >= P.AHEAD || m.committedAt !== 0) tsBad++; }
      else if (m.commitHow === 'arrive') { const src = S.log[t - P.AHEAD]; if (!src || src.night !== m.night || src.t0 !== m.committedAt || src.fork !== m.fork - P.AHEAD || !(m.committedAt < m.t0)) tsBad++; }
      else if (m.commitHow === 'back') {
        const src = [S.log[t - 1], S.log[t - 2]].find((x) => x && x.caught && x.night === m.night);
        if (!src || m.committedAt < src.t0 || m.committedAt > src.t0 + P.WAVE_MIN || !(m.committedAt < m.t0)) tsBad++;
      } else tsBad++;
    }
  }
  check('预测只用她前 t-2 步的记录（之后的步子和岔口换成乱码，预测不变）', bad === 0, `${all.length} 步，不一致 ${bad}`);
  check('写定时间是出发前、到达前两个岔口时、或被拦下的那一刻，都早于她走到这个岔口', tsBad === 0, `不符 ${tsBad}`);
  check('巡检员只站在写定的预测一侧，且置信度到这个站的门槛', all.filter((m) => m.robot && (m.robot !== m.pred || m.conf < threshold(m.fork))).length === 0);
  check('巡检员从来不站在地图上画出的巡检站以外', all.filter((m) => m.robot && !isStation(m.fork)).length === 0 && all.some((m) => m.robot),
    `巡检员出现 ${all.filter((m) => m.robot).length} 次，按岔口：${JSON.stringify(all.filter((m) => m.robot).reduce((o, m) => (o[m.fork + 1] = (o[m.fork + 1] || 0) + 1, o), {}))}；站在站外 ${all.filter((m) => m.robot && !isStation(m.fork)).length} 次`);
  check('站上把握到门槛而预测的一侧不是 v7，就一定有巡检员（导演不挑时机）', all.filter((m) => isStation(m.fork) && m.pred && m.conf >= threshold(m.fork) && !LEVEL[m.fork][m.pred].v7 && !m.robot).length === 0);
  check('被拦代价高的站门槛更低', P.STATIONS.every((f) => P.STATIONS.every((g) => !(stopCost(f) > stopCost(g)) || threshold(f) <= threshold(g))),
    P.STATIONS.map((f) => `第${f + 1}岔口 +${stopCost(f)} 分 → ${threshold(f).toFixed(2)}`).join('，'));
  check('巡检站是固定常数，玩过 300 个会话后没有变', JSON.stringify(P.STATIONS) === stationsBefore && !/STATIONS\s*(=|\.push|\.splice|\.pop|\.shift|\.unshift)/.test(coreSrc.replace(/STATIONS:\s*\[[^\]]*\]/, '')), stationsBefore);
  // 开局可见：页面在开始前（还没有这一夜）就调用 drawMap，而 drawMap 画站的那段不依赖这一夜
  const dm = html.slice(html.indexOf('function drawMap()'), html.indexOf('/* ---------------- 面板'));
  const stBlock = dm.slice(dm.indexOf('if (C.isStation(i))'), dm.indexOf("o.push('<circle class=\"node\""));
  const tail = html.slice(html.lastIndexOf("$('#introwin')"));
  check('巡检站在第一步之前就画在地图上（标题卡下面的地图里已经有）', stBlock.length > 0 && !/\bN\b/.test(stBlock) && /drawMap\(\);/.test(tail),
    '画站的代码不读当前这一夜；页面加载时就画一次地图。浏览器里的计数见 shots/report.json');
  check('v7 一侧从来没有巡检员', all.filter((m) => m.robot && LEVEL[m.fork][m.robot].v7).length === 0);
  check('只有走进巡检员等着的那一侧才会被拦下', all.filter((m) => m.caught !== (!!m.robot && m.robot === m.side)).length === 0);
  let hN = 0, hBad = 0, hRobot = 0;
  for (const { S, heats } of sessions) for (const x of heats) { if (x.h.ended) continue; hN++; if (x.h.robot) hRobot++; const m = S.log[x.step]; if (x.h.robot !== x.here || (m && (m.robot || null) !== x.h.robot) || (x.h.robot && !isStation(x.fork))) hBad++; }
  check('热读总是如实照出等着的巡检员', hBad === 0 && hN > 50 && hRobot > 5, `${hN} 次热读，其中 ${hRobot} 次照到巡检员，不符 ${hBad}`);
  let confMax = 0; for (const { S } of sessions) for (const c of Object.values(S.commits)) confMax = Math.max(confMax, c.conf);
  check('置信度从不超过 0.90', confMax <= P.CAP + 1e-12, `最大 ${confMax.toFixed(4)}`);
  let seenBad = 0; for (const { S } of sessions) S.nights.forEach((N) => { if ((N.status === 'seen') !== (N.seen > P.SEEN) || N.seen > P.SEEN + 1) seenBad++; });
  check('看得见的次数（热读 + 走亮灯的一侧）到第三次才结束这一夜', seenBad === 0, `不符 ${seenBad}`);
  let det = 0;
  for (const x of sessions.slice(0, 80)) { const S2 = replay(x.rec); if (JSON.stringify(S2.log) !== JSON.stringify(x.S.log) || JSON.stringify(S2.nights) !== JSON.stringify(x.S.nights)) det++; }
  for (let s = 1; s <= 20; s++) if (JSON.stringify(randomSession(70000 + s).S.log) !== JSON.stringify(sessions[s - 1].S.log)) det++;
  check('确定性：同一串操作和同一个种子，结果逐字节相同', det === 0, `不一致 ${det}`);
  check('模拟核心里没有随机数、时钟和 DOM', !/Math\.random|Date\.|performance\.|document\.|window\.|crypto/.test(coreSrc));
  const t5 = rateText({ n: 5, k: 5 }), t8 = rateText({ n: 8, k: 7 });
  check('少于 8 步只报计数，8 步起才加百分比', !/%/.test(t5) && /%/.test(t8), `「${t5}」「${t8}」`);
  check('页面里没有外部网址、网络请求和本地存储', !/https?:\/\//.test(html.replace(/http:\/\/www\.w3\.org\/2000\/svg/g, '')) && !/fetch\(|XMLHttpRequest|WebSocket|localStorage|sessionStorage|document\.cookie/.test(html));
}

console.log(`\n${passed} passed, ${failed} failed`);
process.exit(failed ? 1 : 0);
