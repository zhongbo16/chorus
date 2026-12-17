// 「您平时走左边的」第二版模拟测试。运行：node sim.test.mjs
// 从 index.html 里取出 SIM CORE BEGIN/END 之间的同一份模拟核心（唯一来源）。
// 第一版的测试在 v1/sim.test.mjs。
import fs from 'fs';

const html = fs.readFileSync(new URL('./index.html', import.meta.url), 'utf8');
const a = html.indexOf('/* ===== SIM CORE BEGIN'), b = html.indexOf('/* ===== SIM CORE END ===== */');
if (!(a > 0 && b > a)) { console.log('FAILED  找不到 SIM CORE 标记'); process.exit(1); }
const coreSrc = html.slice(a, b);
const CORE = new Function(coreSrc + '\nreturn CORE;')();
const { P, LEVEL, obvious, shorter, stakes, newSession, startNight, heat, move, matchRate, forecast, newCache, rateText, bestTime } = CORE;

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

// ---------- 玩家模型 ----------
// 两个最贵的岔口（分钟差最大，并列取靠后的）：第 13、9 岔口
const EXPENSIVE = [...Array(P.FORKS).keys()].sort((x, y) => stakes(y) - stakes(x) || y - x).slice(0, 2);
// 被拦下代价最高的岔口：每段最后一个（要重走整段）。它们都是一样长的岔口
const STAKES_HIGH = [4, 9, 14];
const M = {
  // 最优化：永远走短的，一样长就走暗的，再一样就走左
  optimizer: () => (S) => ({ side: obvious(S.night.fork) || 'L' }),
  // 固定规则的「够用就行」：只差 1 分钟时走长的，其余照最优
  satisficer: (r, noise = 0) => (S) => {
    const f = S.night.fork, sh = shorter(f);
    let side = sh && stakes(f) === 1 ? opp(sh) : (obvious(f) || 'L');
    if (r() < noise) side = opp(side);
    return { side };
  },
  // 先养习惯再打破：第一段在便宜的岔口走差的一侧；之后便宜的岔口 70% 继续走差的；
  // 分钟差 ≥ 2 的岔口走好的一侧；一样长的岔口走左；便宜岔口有 15% 的人为噪声；
  // 两次热读用在两个最贵的岔口，读到巡检员就走另一边；看得见的次数不够时避开亮灯的一侧。
  habitBreak: (r, o = {}) => {
    const noise = o.noise ?? 0.15, heatSet = new Set(o.heat === false ? [] : EXPENSIVE), waveSet = new Set(o.wave ?? []);
    return (S) => {
      const N = S.night, f = N.fork, st = stakes(f), sh = shorter(f), ob = obvious(f);
      let side;
      if (!ob) side = 'L';
      else if (st >= 2) side = ob;
      else if (f < P.STRETCH) side = sh ? opp(sh) : ob;
      else side = r() < 0.7 ? (sh ? opp(sh) : ob) : ob;
      if (ob && st < 2 && r() < noise) side = opp(side);
      if (LEVEL[f][side].lit && !LEVEL[f][opp(side)].lit && N.seen + (heatSet.size - N.heat) >= P.SEEN) side = opp(side);
      if (heatSet.has(f) && N.heat < 2 && N.seen < P.SEEN) { const h = heat(S); if (h && h.robot) return { side: opp(h.robot) }; }
      if (waveSet.has(f)) return { wave: true };
      return { side };
    };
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

console.log('「您平时走左边的」第二版模拟测试');
console.log(`参数：潮窗 ${P.WINDOW} 分钟（全走最短 ${bestTime()} 分钟），阈值 ${P.THRESHOLD}，每夜 ${P.ROBOTS} 台、每段最多 ${P.PER_STRETCH} 台，封顶 ${P.CAP}，提前 ${P.AHEAD} 个岔口写定，看得见 ${P.SEEN} 次，看浪 +${P.WAVE_MIN}，被拦 +${P.CAUGHT_MIN} 并回本段起点，衰减 ${P.DECAY}，权重锐度 ${P.ETA}`);

// ---------- 1 ----------
console.log('\n(1) 最优化的人（永远走短的，一样长走暗的）');
{
  const r = rng(1), S = newSession(), res = [];
  for (let i = 0; i < 3; i++) res.push(playNight(S, M.optimizer(r), r));
  const n1 = matchRate(S.log.filter((m) => m.night === 0));
  const n1tail = matchRate(S.log.filter((m) => m.night === 0).slice(-8));
  check('第一夜结束时一致率 ≥ 85%，三夜都到不了北岸', n1tail.rate >= 0.85 && res.every((N) => N.status !== 'shore'),
    `第一夜整夜 ${rateText(n1)}，最后 8 步 ${rateText(n1tail)}；三夜：${res.map((N) => '走到第' + (N.fork + 1) + '岔口·被拦' + N.catches + '次').join(' / ')}`);
}

// ---------- 2 ----------
console.log('\n(2) 固定规则的「够用就行」（只差 1 分钟就走长的）');
{
  const nightsShore = [0, 0, 0], mr = [[], [], []];
  for (let i = 0; i < 50; i++) {
    const r = rng(100 + i), S = newSession();
    for (let n = 0; n < 3; n++) { const N = playNight(S, M.satisficer(r), r); if (N.status === 'shore') nightsShore[n]++; mr[n].push(matchRate(S.log.filter((m) => m.night === n)).rate); }
  }
  const avg = (x) => x.reduce((p, q) => p + q, 0) / x.length;
  check('到第二或第三夜一致率 ≥ 80%，并且被拦住', (avg(mr[1]) >= 0.8 && nightsShore[1] === 0) || (avg(mr[2]) >= 0.8 && nightsShore[2] === 0),
    `每夜一致率 ${mr.map((x) => pct(avg(x))).join(' → ')}；50 次里每夜到岸 ${nightsShore.join('/')}（第一夜就被拦住了，没有「一开始走得过去」）`);
  const nz = [0, 0, 0];
  for (let i = 0; i < 50; i++) { const r = rng(200 + i), S = newSession(); for (let n = 0; n < 3; n++) if (playNight(S, M.satisficer(r, 0.1), r).status === 'shore') nz[n]++; }
  info(`参考：同一规则加 10% 噪声，50 次里每夜到岸 ${nz.join('/')}`);
}

// ---------- 3 ----------
console.log('\n(3) 先养习惯再打破（300 个种子，人为噪声带种子）');
const hbAfterOpt = shoreRate([M.optimizer], (r) => M.habitBreak(r), 1000);
{
  check('第一夜按最优走、被拦；第二夜照这个计划走：到岸 ≥ 70%', hbAfterOpt.rate >= 0.70, fmt(hbAfterOpt));
  info('同一个计划放在第一夜（没有历史）：' + fmt(shoreRate([], (r) => M.habitBreak(r), 1000)));
  info('同一个计划连用两夜，第二次：' + fmt(shoreRate([(r) => M.habitBreak(r)], (r) => M.habitBreak(r), 1000)));
}

// ---------- 4 ----------
console.log('\n(4) 看浪');
{
  const minAll = P.FORKS * P.WAVE_MIN + LEVEL.reduce((s, x) => s + Math.min(x.L.min, x.R.min), 0);
  const expAll = P.FORKS * P.WAVE_MIN + LEVEL.reduce((s, x) => s + (x.L.min + x.R.min) / 2, 0);
  const allWave = shoreRate([], () => () => ({ wave: true }), 6000);
  check('每个岔口都看浪放不进潮窗', expAll > P.WINDOW && allWave.rate === 0,
    `每步都看浪，期望用时 ${expAll.toFixed(1)} 分钟（运气最好 ${minAll}）> 潮窗 ${P.WINDOW}；300 次到岸 ${pct(allWave.rate)}`);
  const w2 = shoreRate([M.optimizer], (r) => M.habitBreak(r, { wave: [9, 14] }), 1000);
  const w3 = shoreRate([M.optimizer], (r) => M.habitBreak(r, { wave: STAKES_HIGH }), 1000);
  const wExp = shoreRate([M.optimizer], (r) => M.habitBreak(r, { wave: EXPENSIVE }), 1000);
  const best = Math.max(w2.rate, w3.rate, wExp.rate);
  check('同一个人在代价最高的两三个岔口看浪，比不看浪到岸率高（至少 5 个百分点）', best >= hbAfterOpt.rate + 0.05,
    `不看浪 ${pct(hbAfterOpt.rate)}；第 10、15 岔口看浪 ${fmt(w2)}；第 5、10、15 岔口看浪 ${fmt(w3)}；分钟差最大的第 9、13 岔口看浪 ${fmt(wExp)}`);
  const fNo = shoreRate([], (r) => M.habitBreak(r, { heat: false }), 1000), fW = shoreRate([], (r) => M.habitBreak(r, { heat: false, wave: [9, 14] }), 1000);
  const aNo = shoreRate([(r) => M.habitBreak(r)], (r) => M.habitBreak(r), 1000), aW = shoreRate([(r) => M.habitBreak(r)], (r) => M.habitBreak(r, { wave: STAKES_HIGH }), 1000);
  info(`参考：第一夜、不用热读，第 10、15 岔口看浪与否 ${pct(fNo.rate)} → ${pct(fW.rate)}；同一计划第二次用，段末看浪与否 ${pct(aNo.rate)} → ${pct(aW.rate)}`);
}

// ---------- 5 ----------
console.log('\n(5) 工具有没有用');
{
  const noTools = shoreRate([M.optimizer], (r) => M.habitBreak(r, { heat: false }), 1000);
  const d = hbAfterOpt.rate - noTools.rate;
  check('至少一种玩家：用工具比不用工具到岸率高 ≥ 20 个百分点', d >= 0.20,
    `先养习惯再打破（第一夜按最优走）：用两次热读 ${pct(hbAfterOpt.rate)}，不用 ${pct(noTools.rate)}，差 ${(100 * d).toFixed(1)} 个百分点`);
  const optHeat = () => (S) => {
    const N = S.night, f = N.fork; let side = obvious(f) || 'L';
    if (N.heat < 2 && N.seen < P.SEEN) { const h = heat(S); if (h && h.robot) return { side: opp(h.robot) }; }
    if (LEVEL[f][side].lit && !LEVEL[f][opp(side)].lit) side = opp(side);
    return { side };
  };
  info(`参考：最优化的人第二夜在头两个岔口热读、避开亮灯：${fmt(shoreRate([M.optimizer], optHeat, 1000))}。不改习惯，工具救不了`);
}

// ---------- 6 ----------
console.log('\n(6) 公平性（200 个随机会话，含看浪、热读、亮灯、v7、跨夜）');
function randomSession(seed) {
  const r = rng(seed), S = newSession(), rec = [], heats = [];
  const model = (S2, rec2) => {
    const N = S2.night, f = N.fork;
    if (r() < 0.15) {
      const here = N.here, h = heat(S2); rec2.push(['heat']);
      heats.push({ h, here, step: S2.moves.length });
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
  const sessions = []; for (let s = 1; s <= 200; s++) sessions.push(randomSession(70000 + s));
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
  check('巡检员只站在写定的预测一侧，且置信度到阈值', all.filter((m) => m.robot && (m.robot !== m.pred || m.conf < P.THRESHOLD)).length === 0);
  check('v7 一侧从来没有巡检员', all.filter((m) => m.robot && LEVEL[m.fork][m.robot].v7).length === 0);
  check('只有走进巡检员等着的那一侧才会被拦下', all.filter((m) => m.caught !== (!!m.robot && m.robot === m.side)).length === 0);
  let hN = 0, hBad = 0;
  for (const { S, heats } of sessions) for (const x of heats) { if (x.h.ended) continue; hN++; const m = S.log[x.step]; if (x.h.robot !== x.here || (m && (m.robot || null) !== x.h.robot)) hBad++; }
  check('热读总是如实照出等着的巡检员', hBad === 0 && hN > 50, `${hN} 次热读，不符 ${hBad}`);
  let confMax = 0; for (const { S } of sessions) for (const c of Object.values(S.commits)) confMax = Math.max(confMax, c.conf);
  check('置信度从不超过 0.90', confMax <= P.CAP + 1e-12, `最大 ${confMax.toFixed(4)}`);
  let quota = 0;
  for (const { S } of sessions) S.nights.forEach((N) => { if (N.robots < 0 || N.perS.some((x) => x < 0 || x > P.PER_STRETCH) || P.ROBOTS - N.robots !== N.perS.reduce((p, q) => p + q, 0)) quota++; });
  check(`派遣名额：每夜不超过 ${P.ROBOTS} 台，每段不超过 ${P.PER_STRETCH} 台`, quota === 0, `违例 ${quota}`);
  let seenBad = 0; for (const { S } of sessions) S.nights.forEach((N) => { if ((N.status === 'seen') !== (N.seen > P.SEEN) || N.seen > P.SEEN + 1) seenBad++; });
  check('看得见的次数（热读 + 走亮灯的一侧）到第三次才结束这一夜', seenBad === 0, `不符 ${seenBad}`);
  let det = 0;
  for (const x of sessions.slice(0, 80)) { const S2 = replay(x.rec); if (JSON.stringify(S2.log) !== JSON.stringify(x.S.log) || JSON.stringify(S2.nights) !== JSON.stringify(x.S.nights)) det++; }
  for (let s = 1; s <= 20; s++) if (JSON.stringify(randomSession(70000 + s).S.log) !== JSON.stringify(sessions[s - 1].S.log)) det++;
  check('确定性：同一串操作和同一个种子，结果逐字节相同', det === 0, `不一致 ${det}`);
  check('模拟核心里没有随机数、时钟和 DOM', !/Math\.random|Date\.|performance\.|document\.|window\.|crypto/.test(coreSrc));
  const t5 = rateText({ n: 5, k: 5 }), t8 = rateText({ n: 8, k: 7 });
  check('少于 8 步只报计数，8 步起才加百分比', !/%/.test(t5) && /%/.test(t8), `「${t5}」「${t8}」`);
}

console.log(`\n${passed} passed, ${failed} failed`);
process.exit(failed ? 1 : 0);
