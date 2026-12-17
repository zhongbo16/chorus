// 「您平时走左边的」模拟测试。运行：node sim.test.mjs
// 从 index.html 里取出 SIM CORE BEGIN/END 之间的同一份模拟核心（唯一来源）。
import fs from 'fs';

const html = fs.readFileSync(new URL('./index.html', import.meta.url), 'utf8');
const a = html.indexOf('/* ===== SIM CORE BEGIN'), b = html.indexOf('/* ===== SIM CORE END ===== */');
if (!(a > 0 && b > a)) { console.log('FAILED  找不到 SIM CORE 标记'); process.exit(1); }
const coreSrc = html.slice(a, b);
const CORE = new Function(coreSrc + '\nreturn CORE;')();
const { P, V7, EXPERTS, notebook, newSession, startNight, heat, move, matchRate, forecastFromPrefix, Predictor } = CORE;

let passed = 0, failed = 0;
const results = [];
function check(name, ok, detail) {
  if (ok) passed++; else failed++;
  results.push({ name, ok });
  console.log((ok ? '  passed  ' : '  FAILED  ') + name + (detail ? '\n          ' + detail : ''));
}
const info = (s) => console.log('          ' + s);
const pct = (x) => x == null ? '—' : (100 * x).toFixed(1) + '%';
const avg = (arr) => arr.length ? arr.reduce((x, y) => x + y, 0) / arr.length : null;

// 带种子的生成器（mulberry32）：替代页面里的 crypto.getRandomValues
function rng(seed) { let s = seed >>> 0; return () => { s |= 0; s = s + 0x6D2B79F5 | 0; let t = Math.imul(s ^ s >>> 15, 1 | s); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; }; }
const opp = (s) => s === 'L' ? 'R' : 'L';
const last = (S) => S.hist[S.hist.length - 1];

// ---------- 玩家模型 ----------
const M = {
  left: () => () => ({ side: 'L' }),
  alt: () => (S) => ({ side: S.hist.length ? opp(last(S)) : 'L' }),
  cyc3: () => (S) => ({ side: 'LLR'[S.hist.length % 3] }),
  // 「假装随机的人」：70% 的时候和上一步相反
  human: (r, pa = 0.7) => (S) => ({ side: S.hist.length ? (r() < pa ? opp(last(S)) : last(S)) : (r() < 0.5 ? 'L' : 'R') }),
  // 更像人的版本：多交替，避免三连，并且让最近 4 步左右持平
  humanRich: (r) => (S) => {
    const h = S.hist, w = h.slice(-4), l = w.filter((x) => x === 'L').length, rr = w.length - l;
    if (l !== rr && r() < 0.75) return { side: l < rr ? 'L' : 'R' };
    return { side: h.length ? (r() < 0.7 ? opp(last(S)) : last(S)) : 'L' };
  },
  // 照笔记本押少数；持平时和上一步相反
  minority: () => (S) => {
    if (!S.hist.length) return { side: 'L' };
    const nb = notebook(S.hist);
    if (nb.L === nb.R) return { side: opp(last(S)) };
    return { side: nb.L < nb.R ? 'L' : 'R' };
  },
};
// 策略玩家：笔记本不平衡（≥5 条记录、多数占 ≥90%）的岔口，先用热读（每夜两次），读到巡检员就走另一边；
// 热读用完以后，不平衡的岔口看浪；其余岔口自己选（own，默认是上面的 human 模型）。
function strategic(r, o = {}) {
  const own = o.own ? o.own(r) : M.human(r), lop = o.lop ?? 0.9, minN = o.minN ?? 5;
  return (S) => {
    const N = S.night, nb = notebook(S.hist);
    const lopsided = nb.total >= minN && Math.max(nb.L, nb.R) / nb.total >= lop;
    if (!lopsided) return { side: own(S).side };
    if (!o.noHeat && N.heat < P.HEAT) { const h = heat(S); return { side: h.robot ? opp(h.robot) : own(S).side }; }
    if (!o.noWave) return { wave: true };
    return { side: own(S).side };
  };
}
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
function run(mk, nights, seed, keepGoing = false) {
  const r = rng(seed), S = newSession(), model = mk(r), res = [];
  for (let i = 0; i < nights; i++) { const N = playNight(S, model, r); res.push(N); if (N.status === 'shore' && !keepGoing) break; }
  return { S, res };
}

console.log('「您平时走左边的」模拟测试');
console.log(`参数：${P.FORKS} 岔口 × ${P.FORK_MIN} 分钟，潮窗 ${P.WINDOW} 分钟，派员阈值 ${P.THRESHOLD}，每夜 ${P.ROBOTS} 台，封顶 ${P.CAP}，提前 ${P.AHEAD} 个岔口写定，热读 ${P.HEAT} 次，看浪 +${P.WAVE_MIN}，v7 +${P.V7_MIN}，被拦 +${P.CAUGHT_MIN} 并回本段起点`);

// ---------- 1. 习惯玩家 ----------
console.log('\n(1) 有固定习惯的玩家');
for (const [k, label] of [['left', '一直走左'], ['alt', '严格左右交替'], ['cyc3', '固定三步循环 左左右']]) {
  const { S, res } = run(M[k], 3, 1);
  const after = matchRate(S.moves.filter((m) => m.night >= 1)).rate;
  const n1 = matchRate(S.moves.filter((m) => m.night === 0)).rate;
  const shore = res.some((N) => N.status === 'shore');
  check(`${label}：第一夜之后一致率 ≥ 80%，三夜都到不了北岸`, after >= 0.8 && !shore,
    `第一夜 ${pct(n1)}，之后 ${pct(after)}；三夜结果 ${res.map((N) => N.status + '@第' + (N.fork + 1) + '岔口').join(' / ')}；被拦 ${res.map((N) => N.catches).join('/')} 次`);
}

// ---------- 2. 假装随机的人 ----------
console.log('\n(2) 假装随机的人（300 个种子）');
function humanStats(mk, seedBase) {
  let fail1 = 0; const mr = [], mrAfter = [];
  for (let i = 0; i < 300; i++) {
    const { S, res } = run(mk, 3, seedBase + i);
    if (res[0].status !== 'shore') fail1++;
    mr.push(matchRate(S.moves).rate ?? 0.5);
    const af = S.moves.filter((m) => m.night >= 1); if (af.length) mrAfter.push(matchRate(af).rate);
  }
  return { fail1: fail1 / 300, mr: avg(mr), mrAfter: avg(mrAfter) };
}
{
  const h = humanStats((r) => M.human(r), 1000);
  // 理论上限：只知道 t-3 步及以前时，70% 交替的马尔可夫链最多猜中 P(三步里翻转奇数次)
  const pa = 0.7, ceil = 3 * pa * (1 - pa) ** 2 + pa ** 3;
  check('70% 交替：一致率明显高于 55%，并且第一夜通常失败', h.mr > 0.55 && h.fail1 > 0.5,
    `一致率 ${pct(h.mr)}（第二夜起 ${pct(h.mrAfter)}），第一夜失败 ${pct(h.fail1)}。提前两个岔口写定时，任何预测器对它的理论上限是 ${pct(ceil)}`);
  const hr = humanStats((r) => M.humanRich(r), 5000);
  info(`参考：更像人的模型（多交替、避免三连、最近 4 步求平）一致率 ${pct(hr.mr)}，第一夜失败 ${pct(hr.fail1)}`);
}

// ---------- 3. 押笔记本少数的人 ----------
console.log('\n(3) 押笔记本少数的人（连走 4 夜，到岸也继续「再来一次」）');
{
  const per = [[], [], [], []], ngAcc = [[], [], [], []], ivAcc = [[], [], [], []], ivW = [[], [], [], []], shores = [0, 0, 0, 0];
  const NG = EXPERTS.map((e, j) => (e.id.startsWith('ng') ? j : -1)).filter((j) => j >= 0);
  const IV = EXPERTS.map((e, j) => (e.id.startsWith('iv') ? j : -1)).filter((j) => j >= 0);
  for (let seed = 1; seed <= 20; seed++) {
    const { S, res } = run(M.minority, 4, seed, true);
    res.forEach((N, i) => { if (N.status === 'shore') shores[i]++; });
    // 用同样的写定时刻重放，取出每个专家各自的判断
    const pr = Predictor(), fs_ = {};
    for (let j = 0; j < P.AHEAD; j++) fs_[j] = pr.forecast(j);
    S.hist.forEach((side, i) => { fs_[i + P.AHEAD] = pr.forecast(i + P.AHEAD); pr.push(side); });
    for (let n = 0; n < 4; n++) {
      const mv = S.moves.filter((m) => m.night === n); if (!mv.length) continue;
      per[n].push(matchRate(mv).rate);
      const acc = (idx) => { let k = 0, t = 0; for (const m of mv) for (const j of idx) { const sd = fs_[m.step].sides[j]; if (sd) { t++; if (sd === m.side) k++; } } return t ? k / t : 0.5; };
      ngAcc[n].push(acc(NG)); ivAcc[n].push(acc(IV));
      ivW[n].push(avg(mv.map((m) => IV.reduce((s, j) => s + fs_[m.step].weights[j], 0))));
    }
  }
  const r = per.map(avg);
  info('每夜一致率：' + r.map((x, i) => `第${i + 1}夜 ${pct(x)}`).join('，') + `；到岸 ${shores.join('/')} / 20`);
  info('频率表（顺）专家猜中：' + ngAcc.map((x) => pct(avg(x))).join(' → ') + '；反向专家猜中：' + ivAcc.map((x) => pct(avg(x))).join(' → '));
  info('反向专家的权重合计：' + ivW.map((x) => pct(avg(x))).join(' → '));
  check('一开始她走得过去（前两夜到岸 ≥ 80%），之后被抓住（第三、四夜到岸 ≤ 20%）', shores[0] >= 16 && shores[1] >= 16 && shores[2] <= 4 && shores[3] <= 4, `到岸 ${shores.join('/')} / 20`);
  check('一致率逐夜上升，第三夜起 ≥ 85%', r[2] > r[0] + 0.2 && r[2] >= 0.85 && r[3] >= 0.85, `${pct(r[0])} → ${pct(r[1])} → ${pct(r[2])} → ${pct(r[3])}`);
  info('注意：抓住她的主要不是反向专家。她的规则是确定性的，几夜之后走成一个 8 步的循环，被顺着的四阶频率表认出来');
  const { S } = run(M.minority, 4, 1, true);
  info('种子 1 的走法：' + S.hist.join(''));
}

// ---------- 4. 会用工具的玩家 ----------
console.log('\n(4) 会用工具的玩家（300 个种子）');
function shoreRate(mkNight1, mkNight2, seedBase) {
  let ok = 0, waves = 0, catches = 0, t = 0;
  for (let i = 0; i < 300; i++) {
    const r = rng(seedBase + i), S = newSession();
    if (mkNight1) playNight(S, mkNight1(r), r);
    const N = playNight(S, mkNight2(r), r);
    if (N.status === 'shore') { ok++; t += N.t; }
    waves += N.waves; catches += N.catches;
  }
  return { rate: ok / 300, waves: waves / 300, catches: catches / 300, t: ok ? t / ok : null };
}
const fmtS = (s) => `到岸 ${pct(s.rate)}，平均看浪 ${s.waves.toFixed(1)} 次，被拦 ${s.catches.toFixed(2)} 次${s.t ? '，到岸用时 ' + s.t.toFixed(1) + ' 分' : ''}`;
{
  const s1 = shoreRate(null, (r) => strategic(r), 2000);
  check('策略玩家（不平衡处热读或看浪、其余自己选）第一夜在潮窗内到岸 ≥ 85%', s1.rate >= 0.85, '第一夜：' + fmtS(s1));
  const s2 = shoreRate((r) => M.human(r), (r) => strategic(r), 3000);
  check('同一个人先按 70% 交替走一夜、第二夜再用工具，到岸 ≥ 85%', s2.rate >= 0.85, '第二夜：' + fmtS(s2));
  const bare = shoreRate(null, (r) => M.human(r), 2000), bare2 = shoreRate((r) => M.human(r), (r) => M.human(r), 3000);
  const nw2 = shoreRate((r) => M.human(r), (r) => strategic(r, { noWave: true }), 3000);
  info(`对照：同一个人什么工具都不用，第一夜 ${pct(bare.rate)}，第二夜 ${pct(bare2.rate)}；只用热读不看浪，第二夜 ${pct(nw2.rate)}`);
  for (const pa of [0.85, 0.9]) {
    const habit = (r) => M.human(r, pa);
    const hb = shoreRate(habit, habit, 4000);
    const hh = shoreRate(habit, (r) => strategic(r, { own: () => habit(r), noWave: true }), 4000);
    const ht = shoreRate(habit, (r) => strategic(r, { own: () => habit(r) }), 4000);
    info(`习惯更重的人（${pa * 100}% 交替），第二夜：不用工具 ${pct(hb.rate)}；只用热读 ${pct(hh.rate)}；热读加看浪 ${fmtS(ht)}`);
  }
  const allWave = shoreRate(null, () => () => ({ wave: true }), 6000);
  const minAll = P.FORKS * (P.FORK_MIN + P.WAVE_MIN);
  check('每个岔口都看浪放不进潮窗', minAll > P.WINDOW && allWave.rate === 0,
    `最少 ${minAll} 分钟 > 潮窗 ${P.WINDOW} 分钟；300 次模拟到岸 ${pct(allWave.rate)}。最多能看浪 ${P.WINDOW - P.FORKS * P.FORK_MIN} 次（一次都不被拦、不走 v7）`);
}

// ---------- 5. 公平性 ----------
console.log('\n(5) 公平性（200 个随机会话，含看浪、热读、v7、跨夜）');
function randomSession(seed) {
  const r = rng(seed), S = newSession(), rec = [], heats = [];
  const bias = r() < 0.5 ? 'L' : 'R';
  const model = (S2, rec2) => {
    const N = S2.night;
    if (r() < 0.18 && N.heat < P.HEAT + (r() < 0.1 ? 1 : 0)) {
      const here = N.here, h = heat(S2); rec2.push(['heat']);
      heats.push({ h, here, step: S2.hist.length });
      if (h.ended) return { side: 'L' };
    }
    if (r() < 0.15) return { wave: true };
    if (r() < 0.6) return { side: S2.hist.length && r() < 0.8 ? opp(last(S2)) : bias };
    return { side: r() < 0.5 ? 'L' : 'R' };
  };
  const nights = 1 + Math.floor(r() * 4);
  for (let i = 0; i < nights; i++) playNight(S, model, r, rec);
  return { S, rec, heats };
}
function replay(rec) {
  const S = newSession();
  let i = 0;
  while (i < rec.length) {
    const N = startNight(S);
    while (N.status === 'walking' && i < rec.length) {
      const [k, side] = rec[i++];
      if (k === 'heat') heat(S); else move(S, side, k);
    }
  }
  return S;
}
{
  const sessions = []; for (let s = 1; s <= 200; s++) sessions.push(randomSession(70000 + s));
  const allMoves = sessions.flatMap((x) => x.S.moves);
  info(`共 ${sessions.length} 个会话，${allMoves.length} 步，${allMoves.filter((m) => m.robot).length} 次有巡检员等着，${allMoves.filter((m) => m.caught).length} 次被拦下`);

  let bad = 0, checked = 0, tsBad = 0;
  const r = rng(99);
  for (const { S } of sessions) {
    for (const m of S.moves) {
      const t = m.step, k = Math.max(0, t - P.AHEAD);
      // 把写定之后的历史全部换成乱码，预测必须一模一样
      const junk = S.hist.slice(0, k).concat(Array.from({ length: 5 }, () => (r() < 0.5 ? 'L' : 'R')));
      const f = forecastFromPrefix(junk, t);
      checked++;
      if (f.side !== m.pred || Math.abs(f.conf - m.conf) > 1e-9 || f.basedOn !== k || m.basedOn !== k) bad++;
      // 写定时间：同一夜里就是她到达第 t-2 步岔口的时刻；否则是出发前
      const night = S.nights[m.night];
      if (m.committedPre) { if (t - night.firstStep >= P.AHEAD || m.committedNight !== m.night) tsBad++; }
      else {
        const src = S.moves[t - P.AHEAD];
        if (!src || src.night !== m.night || src.t0 !== m.committedAt || m.committedAt > m.t0 - P.AHEAD * P.FORK_MIN + 0) tsBad++;
      }
    }
  }
  check('预测只用写定那一刻之前的历史（之后的步子换成乱码，预测不变）', bad === 0, `${checked} 步，不一致 ${bad} 步`);
  check('日志里的写定时间就是她到达前两个岔口的时刻（或出发前），至少早 4 分钟', tsBad === 0, `不符 ${tsBad} 步`);

  const robotBad = allMoves.filter((m) => m.robot && (m.robot !== m.pred || m.conf < P.THRESHOLD)).length;
  check('巡检员只站在已写定的预测一侧，且置信度达到阈值', robotBad === 0, `违例 ${robotBad}`);
  const v7Bad = allMoves.filter((m) => m.robot && V7[m.fork] === m.robot).length;
  check('v7 一侧从来没有巡检员', v7Bad === 0, `违例 ${v7Bad}；v7 岔口上被让开的派遣 ${sessions.reduce((s, x) => s + Object.values(x.S.commits).filter((c) => c.stoodDown).length, 0)} 次`);
  const catchBad = allMoves.filter((m) => m.caught !== (!!m.robot && m.robot === m.side)).length;
  check('只有走进巡检员等着的那一侧才会被拦下', catchBad === 0, `违例 ${catchBad}`);

  let heatN = 0, heatBad = 0, heatEnded = 0;
  for (const { S, heats } of sessions) {
    for (const x of heats) {
      if (x.h.ended) { heatEnded++; continue; }
      heatN++;
      const m = S.moves[x.step];
      if (x.h.robot !== x.here) heatBad++;
      if (m && (m.robot || null) !== x.h.robot) heatBad++;
    }
  }
  check('热读总是照出等着的巡检员（有就显示，没有就不显示）', heatBad === 0 && heatN > 50, `${heatN} 次热读，不符 ${heatBad}；第三次热读结束夜晚 ${heatEnded} 次`);

  let confMax = 0; for (const { S } of sessions) for (const c of Object.values(S.commits)) confMax = Math.max(confMax, c.conf);
  check('置信度从不超过 0.90', confMax <= P.CAP + 1e-12, `最大 ${confMax.toFixed(4)}`);

  let perNightBad = 0;
  for (const { S } of sessions) S.nights.forEach((N) => { if (S.moves.filter((m) => m.night === N.idx && m.robot).length > P.ROBOTS + 2 * 0) perNightBad++; });
  check(`每夜真正站到岔口上的巡检员不超过 ${P.ROBOTS} 台`, perNightBad === 0, `违例 ${perNightBad}`);

  let detBad = 0;
  for (const x of sessions.slice(0, 80)) {
    const S2 = replay(x.rec);
    if (JSON.stringify(S2.moves) !== JSON.stringify(x.S.moves) || JSON.stringify(S2.nights) !== JSON.stringify(x.S.nights)) detBad++;
  }
  for (let s = 1; s <= 20; s++) if (JSON.stringify(randomSession(70000 + s).S.moves) !== JSON.stringify(sessions[s - 1].S.moves)) detBad++;
  check('确定性：同一串操作（含浪的结果）和同一个种子，结果逐字节相同', detBad === 0, `不一致 ${detBad}`);
  check('模拟核心里没有随机数、时钟和 DOM', !/Math\.random|Date\.|performance\.|document\.|window\.|crypto/.test(coreSrc));
}

// ---------- 6. 反事实：写定提前量 ----------
console.log('\n(6) 参考：如果预测提前 0 / 1 / 2 个岔口写定（只打印，不判定）');
{
  const keep = P.AHEAD;
  for (const ah of [0, 1, 2]) {
    P.AHEAD = ah;
    const h = humanStats((r) => M.human(r), 1000);
    const s1 = shoreRate(null, (r) => strategic(r), 2000);
    info(`提前 ${ah}：70% 交替一致率 ${pct(h.mr)}、第一夜失败 ${pct(h.fail1)}；策略玩家到岸 ${pct(s1.rate)}`);
  }
  P.AHEAD = keep;
}

console.log(`\n${passed} passed, ${failed} failed`);
process.exit(failed ? 1 : 0);
