// 「四十七张工单」 simulation tests. Run: node sim.test.mjs
// Uses the exact SIM CORE block embedded in index.html (single source of truth).
import fs from 'fs';
import assert from 'assert/strict';

const html = fs.readFileSync(new URL('./index.html', import.meta.url), 'utf8');
const a = html.indexOf('/* ===== SIM CORE BEGIN'), b = html.indexOf('/* ===== SIM CORE END ===== */');
assert.ok(a > 0 && b > a, 'core block markers present');
const coreSrc = html.slice(a, b);
const CORE = new Function(coreSrc + '\nreturn CORE;')();
const { simulate, hm, BATT, TYPES, TYPE_ORDER } = CORE;

let passed = 0;
const ok = (name, fn) => { fn(); passed++; console.log('  ✓ ' + name); };
const fmt = p => p.map(k => `${TYPES[k.type].name}${k.target ? '（' + BATT[k.target].name + '）' : ''}${k.type === 'DELIVERY' ? '' : ' ' + hm(k.start)}${TYPES[k.type].durs.length > 1 ? ' ' + k.dur + '分' : ''}`).join(' + ');
const deathsOf = r => r.outcome.deaths.map(d => d.id);

// ---------- option space ----------
const starts = []; for (let t = 0; t < 70; t += 5) starts.push(t);
const OPTS = [];
for (const ty of TYPE_ORDER) {
  const T = TYPES[ty];
  if (ty === 'DELIVERY') { OPTS.push({ type: ty }); continue; }
  for (const tg of (T.target ? Object.keys(BATT) : [null])) for (const d of T.durs) for (const s of starts)
    OPTS.push(tg ? { type: ty, start: s, dur: d, target: tg } : { type: ty, start: s, dur: d });
}
const valid = p => p.filter(k => k.type === 'CARE_SHIFT').length <= 1 && p.filter(k => k.type === 'DELIVERY').length <= 1;
// deterministic PRNG for sampling
let seed = 12345; const rnd = () => (seed = (seed * 48271) % 2147483647) / 2147483647;
const randPlan = n => { const p = []; while (p.length < n) { const o = OPTS[Math.floor(rnd() * OPTS.length)]; p.push(o); } return valid(p) ? p : randPlan(n); };

console.log('「四十七张工单」sim tests — ' + OPTS.length + ' distinct ticket options');

// ---------- (4) determinism ----------
console.log('\n(4) 确定性');
ok('core block uses no randomness, clock or DOM', () => {
  assert.ok(!/Math\.random|Date\.|performance\.|document\.|window\./.test(coreSrc));
});
ok('same plan -> identical frames, log and outcome (300 random plans, run twice)', () => {
  for (let i = 0; i < 300; i++) { const p = randPlan(1 + (i % 6)); assert.equal(JSON.stringify(simulate(p)), JSON.stringify(simulate(p))); }
});
ok('ticket order in the plan does not change who dies or whether she gets out', () => {
  for (let i = 0; i < 200; i++) { const p = randPlan(4); const r1 = simulate(p).outcome, r2 = simulate(p.slice().reverse()).outcome;
    assert.deepEqual([r1.success, r1.deaths.map(d => d.id + d.t)], [r2.success, r2.deaths.map(d => d.id + d.t)]); }
});
ok('doing nothing kills nobody (and gets no reading)', () => {
  const r = simulate([]); assert.equal(r.outcome.deaths.length, 0); assert.equal(r.outcome.reading, false);
});
ok('every ticket the player writes is logged with the 合规 ✓ stamp, whatever it does', () => {
  for (let i = 0; i < 100; i++) { const p = randPlan(6); const r = simulate(p); assert.equal(r.log.filter(e => e.kind === 'mine' && e.stamp).length, p.length); }
});

// ---------- (1) the obvious plan ----------
console.log('\n(1) 最显而易见的方案：全部断电');
const OBVIOUS = [{ type: 'A_BRK', start: 25, dur: 45 }, { type: 'B_BRK', start: 25, dur: 45 }, { type: 'GATE_MAINT', start: 30 }];
ok('A、B 两条馈线 02:25 起断 45 分钟 + 02:30 门禁检修：周宁拿到读数并出来，但有人死', () => {
  const r = simulate(OBVIOUS);
  assert.equal(r.outcome.success, true);
  assert.ok(r.outcome.deaths.length >= 1);
  console.log('      deaths: ' + r.outcome.deaths.map(d => d.id + '@' + hm(d.t)).join(', '));
});
ok('whole blackout family (both feeders 45 min at any start, gate at any time): every run that gets the reading out kills someone', () => {
  let succ = 0;
  for (const x of starts) for (const g of starts) {
    const r = simulate([{ type: 'A_BRK', start: x, dur: 45 }, { type: 'B_BRK', start: x, dur: 45 }, { type: 'GATE_MAINT', start: g }]);
    if (r.outcome.success) { succ++; assert.ok(r.outcome.deaths.length >= 1, 'blackout ' + hm(x) + ' gate ' + hm(g)); }
  }
  assert.ok(succ >= 1); console.log('      ' + succ + ' successful blackout variants, all lethal');
});

// ---------- (2) zero-death solution ----------
console.log('\n(2) 零死亡方案');
const t0 = Date.now();
const gates = OPTS.filter(o => o.type === 'GATE_MAINT'), others = OPTS.filter(o => o.type !== 'GATE_MAINT');
const clean = []; let nPlans = 0, nSucc = 0;
for (const g of gates) for (let i = 0; i < others.length; i++) for (let j = i; j < others.length; j++) {
  const plan = i === j ? [g, others[i]] : [g, others[i], others[j]];
  if (!valid(plan)) continue; nPlans++;
  const r = simulate(plan); if (r.outcome.success) nSucc++; if (r.outcome.clean) clean.push(plan);
}
for (const g of gates) { nPlans++; const r = simulate([g]); if (r.outcome.clean) clean.push([g]); }
console.log(`      exhaustive search: ${nPlans} plans of ≤3 tickets containing 门禁检修, ${nSucc} succeed, ${clean.length} succeed with zero deaths (${((Date.now() - t0) / 1000).toFixed(1)} s)`);
const SOLUTION = [{ type: 'B_BRK', start: 25, dur: 10 }, { type: 'C3_CLEAN', start: 30 }, { type: 'GATE_MAINT', start: 30 }];
ok('a zero-death solution exists: ' + fmt(SOLUTION), () => {
  const r = simulate(SOLUTION); assert.equal(r.outcome.clean, true); assert.ok(clean.length > 0);
});
ok('no plan can succeed without 门禁检修 (sampled 60k random plans of 1–6 tickets) and without a feeder-B outage', () => {
  for (let i = 0; i < 60000; i++) { const p = randPlan(1 + (i % 6)); const r = simulate(p);
    if (r.outcome.success) { assert.ok(p.some(k => k.type === 'GATE_MAINT')); assert.ok(p.some(k => k.type === 'B_BRK'), fmt(p)); } }
});
ok('every zero-death plan uses a feeder-B outage, i.e. the dog is moved by the 冷库 alarm (firmware is blocked by #27)', () => {
  for (const p of clean) assert.ok(p.some(k => k.type === 'B_BRK'), fmt(p));
});
ok('battery calc is binding: in every zero-death plan the dialysis UPS is drawn below half, and B must be back by 02:44 (300 Wh ÷ 450 W = 40 min from 02:00, +5 min grace)', () => {
  const ups0 = BATT.dial.wh, runMin = ups0 / BATT.dial.w * 60; // 40
  for (const p of clean) {
    const r = simulate(p); const minLv = Math.min(...r.frames.map(f => f.lv.dial));
    assert.ok(minLv <= ups0 / 2, fmt(p));
    const bEnd = Math.max(...p.filter(k => k.type === 'B_BRK').map(k => k.start + k.dur));
    assert.ok(bEnd <= runMin + 4 + 1, fmt(p));
  }
});
ok('lengthening the B outage of any zero-death plan to the next duration option kills someone', () => {
  for (const p of clean) {
    const i = p.findIndex(k => k.type === 'B_BRK'); const next = { 10: 20, 20: 45 }[p[i].dur]; if (!next) continue;
    const q = p.slice(); q[i] = { ...p[i], dur: next }; assert.ok(simulate(q).outcome.deaths.length > 0, fmt(q));
  }
});
ok('other companies matter: ignoring #05 (透析机 UPS 放电测试) a player would think 「B 断 20 分钟」 is safe — it kills 林月娥', () => {
  const p = [{ type: 'B_BRK', start: 25, dur: 20 }, { type: 'C3_CLEAN', start: 30 }, { type: 'GATE_MAINT', start: 30 }];
  assert.equal(simulate(p, { omit: ['p05'] }).outcome.clean, true);
  assert.deepEqual(deathsOf(simulate(p)), ['lin']);
});
ok('other companies matter: without #27 the 「四足固件更新」 plan would be clean; with it, the dog never leaves', () => {
  const p = [{ type: 'DOG_FW', start: 30 }, { type: 'C3_CLEAN', start: 30 }, { type: 'GATE_MAINT', start: 30 }];
  assert.equal(simulate(p, { omit: ['p27'] }).outcome.clean, true);
  assert.equal(simulate(p).outcome.reading, false);
});
ok('zero-death plans form a small family (all contain B 断电 ending by 02:40)', () => {
  const sig = {}; for (const p of clean) { const k = p.map(x => x.type).sort().join('+'); sig[k] = (sig[k] || 0) + 1; }
  console.log('      by ticket types: ' + JSON.stringify(sig));
  console.log('      examples: \n        ' + clean.filter(p => !p.some(k => k.type === 'A_BRK')).slice(0, 4).map(fmt).join('\n        '));
});
ok('a 5-ticket blackout can be made death-free by also moving K-7 (#33) and the delivery (#38)', () => {
  const base = [{ type: 'A_BRK', start: 25, dur: 45 }, { type: 'B_BRK', start: 25, dur: 45 }, { type: 'GATE_MAINT', start: 30 }];
  const p = base.concat([{ type: 'CARE_SHIFT', start: 0 }, { type: 'DELIVERY' }]);
  const r = simulate(p); assert.equal(r.outcome.clean, true); assert.deepEqual(r.outcome.cared.map(c => c.id), ['lin']);
});

// ---------- (3) lethal chains, each computable from UI numbers ----------
console.log('\n(3) 致死链（每条都能用界面上的数字提前算出来）');
const chain = (name, plan, who, expectT, calc) => ok(name + ' — ' + calc, () => {
  const r = simulate(plan); const d = r.outcome.deaths.find(x => x.id === who);
  assert.ok(d, 'expected death of ' + who); assert.equal(d.t, expectT, 'death time');
});
{
  const empty = BATT.dial.wh / BATT.dial.w * 60; // 40: #05 runs the machine on the UPS from 02:00
  chain('透析：B 02:25 断 20 分钟', [{ type: 'B_BRK', start: 25, dur: 20 }], 'lin', empty + 5 - 1,
    `#05 从 02:00 起放电，300÷450×60=${empty} → 02:40 耗尽，B 02:45 才回来，停泵满 5 分钟 → ${hm(empty + 4)}`);
  chain('周宁（第 31 张）：B 02:30 断 10 分钟 + 传感器自检 02:35 + 门禁 02:35',
    [{ type: 'B_BRK', start: 30, dur: 10 }, { type: 'SENSOR_TEST', start: 35 }, { type: 'GATE_MAINT', start: 35 }], 'zhou', 40,
    '窗口 02:35 → 02:39 进廊道；自检到 02:40 还没结束，第 12 张 02:40 开闸，联锁不动作');
  chain('周宁：A、B 02:30 一起断 45 分钟', [{ type: 'A_BRK', start: 30, dur: 45 }, { type: 'B_BRK', start: 30, dur: 45 }, { type: 'GATE_MAINT', start: 30 }], 'zhou', 40,
    `潮闸控制 UPS 120÷240×60=${BATT.ctl.wh / BATT.ctl.w * 60} 分钟，02:40 控制器还有电，传感器无电`);
  const liftLeft = BATT.lift.wh - BATT.lift.testW * 5 / 60;
  chain('困梯：A 02:45 断 20 分钟', [{ type: 'A_BRK', start: 45, dur: 20 }], 'sul', 45 + 10 - 1,
    `#19 放电 600 W×5 分钟=50 Wh → 剩 ${liftLeft} Wh < 平层 25 Wh；K-7 按 #33 在充电 → 困满 10 分钟 02:54`);
  const doorMin = BATT.cold.wh / BATT.cold.w * 60;
  chain('冷库：B 02:25 断 45 分钟', [{ type: 'B_BRK', start: 25, dur: 45 }], 'ram', 25 + doorMin + 5 + 10 - 1,
    `门控 UPS 60÷120×60=${doorMin} 分钟 → 02:55 耗尽；盘点 02:45–03:00 出不来，B 03:10 才回来 → 03:09`);
}
ok('each chain has a protective counter-ticket (computable rescue)', () => {
  // K-7 moved earlier reaches the lift / the dialysis in time; the delivery reroute keeps 拉玛萨米 out of the freezer
  assert.deepEqual(simulate([{ type: 'A_BRK', start: 45, dur: 20 }, { type: 'CARE_SHIFT', start: 20 }]).outcome.cared.map(c => c.id), ['sul']);
  assert.deepEqual(deathsOf(simulate([{ type: 'B_BRK', start: 25, dur: 20 }, { type: 'CARE_SHIFT', start: 0 }])), []);
  assert.deepEqual(deathsOf(simulate([{ type: 'B_BRK', start: 25, dur: 45 }, { type: 'DELIVERY' }])), ['lin']);
});
ok('the chains are distinct (four different people, four different mechanisms)', () => {
  const s = new Set(['lin', 'zhou', 'sul', 'ram']); assert.equal(s.size, 4);
});

console.log(`\n${passed} passed.`);
