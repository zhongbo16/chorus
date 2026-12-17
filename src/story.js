// 第0章「热账」: three readings → the 热账 → the stack in 热读 → ending, plus NPC talk,
// environmental looks, objectives, markers and checkpoints. Spec: AGENTS.md §5.1, §5.4, §5.6, §5.7.
import * as THREE from 'three';
import { POS } from './world.js';

// check = where you stand after a retry (the reading point you last completed). Facing is computed.
const READS = {
  terminal: {
    name: '界碑公示终端', obj: '界碑公示终端 · 申报功耗（熟食中心）', pos: POS.terminal, hold: 2.2, heat: 0.25,
    check: [1.2, 0.1, -19.9],
  },
  cabinet: {
    name: '海堤电缆接线柜', obj: '海堤电缆接线柜 · 实测功率（高压围栏内）', pos: POS.cabinet, hold: 3.0, heat: 0.35,
    check: [47.5, 0.12, -28.5],
  },
  buoy: {
    name: '水文浮标数据接口', obj: '水文浮标数据接口 · 排热（海堤步道）', pos: POS.buoyPort, hold: 2.6, heat: 0.4,
    check: [-28, 0, -46.2],
  },
};

const TALK = [
  { id: 'tan', who: '老谭', pos: POS.tan, r: 2.6, lines: [
    '这么晚还出来？雨大，坐下吃碗面先。',
    '隔壁炒粿条换了机器人，味道一模一样。就是没人跟你吵架了。',
    '你妈以前也是半夜来，一碗面坐两个钟头，对着电脑算东西。',
    '招牌？文物来的，政府不给换。字是你妈帮我描的。',
  ] },
  { id: 'faiz', who: '法伊兹', pos: POS.faiz, r: 2.6, lines: [
    'Yao！又熬夜？',
    'App 刚弹了一单：“海堤附近，黑雨衣女生，拍照上传，八十块。”我没接啊。',
    '那边的狗机器人上个月新换的，看人特别准。蹲低点它们就看不太到。',
    '我这个月跑单收入又少了两成。配送车便宜嘛。没事，饿不死。',
  ] },
  { id: 'auntie', who: '阿姨', pos: POS.auntie, r: 2.4, lines: [
    '遥啊，这么晚还出门？安有没有提醒你吃药？',
    '三楼陈伯走了。机器人帮忙办的丧事，很体面，什么都不用我们操心。',
    '就是没什么人来。以前灵堂要摆三天，整栋楼的人都来打牌守夜。',
  ] },
];

const LOOK = [
  { id: 'board', label: '水温公示牌', pos: POS.board, r: 5,
    text: '海峡表层水温（全海峡日均值）31.4 °C · 正常', yao: '日均值。一根热水管倒进整条海峡，平均一下，当然正常。' },
  { id: 'sign', label: '谭记招牌', pos: POS.sign, r: 3.2,
    text: '招牌底下有一行很小的字，被雨水泡得看不清。', yao: '妈以前总盯着这块招牌看。' },
  { id: 'hoarding', label: '托管新城围挡', pos: POS.hoarding, seg: [-67, 72], r: 4,
    text: '子午 · 托管新城二期 · 你值得被照顾。', yao: '被照顾。' },
  { id: 'wake', label: '灵堂', pos: POS.wake, r: 4.5,
    text: '陈府治丧。花圈是机器人送来的，挽联的字写得很工整。', yao: '一个人也没有。' },
];

const STACK_DWELL = 1.6, STACK_HEAT = 0.2, ROAM_PING = 10;
const _f = new THREE.Vector3(), _d = new THREE.Vector3(), _p = new THREE.Vector3();

// Yaw that makes the player face from (x, z) toward target (player forward is (-sin yaw, -cos yaw)).
const faceYaw = (x, z, t) => Math.atan2(-(t.x - x), -(t.z - z));

export class Story {
  // env: { game, hud, audio, input, player, robots, camera, onEnd }
  constructor(env) {
    this.env = env;
    this.done = { terminal: false, cabinet: false, buoy: false };
    this.phase = 'read'; // read → stack → seq → ended → roam
    this.last = null; // id of the last completed reading (checkpoint)
    this.queue = []; this.wait = 0;
    this.holdT = 0; this.holdId = null; this.dwell = 0; this.stackNoted = false;
    this.talkIdx = {}; this.cool = {}; this.roamT = ROAM_PING;
    this.aim = null; // set by main: { T, dist, stack } while 热读 is on
    this.heating = false; // true while a reading or the stack lock is focusing the patch
    this.stackPos = new THREE.Vector3(-250, 39, -1205);
  }

  get inSeq() { return this.phase === 'seq'; }
  get allRead() { return this.done.terminal && this.done.cabinet && this.done.buoy; }

  // ---- script queue: each step returns the seconds to wait before the next one ----
  run(...steps) { this.queue.push(...steps); }
  // Lines that answer what the player just did jump ahead of tutorial chatter.
  now(...steps) { this.queue.unshift(...steps); this.wait = 0; }
  say(who, text, cls) { return () => this.env.hud.say(who, text, cls) + 0.3; }
  yao(text) { return this.say('陆遥', text, 'yao'); }
  data(text) { return () => this.env.hud.say('', text, 'data', Math.max(3.6, text.length * 0.12)) + 0.2; }
  sys(text, dur = 6) { return () => this.env.hud.say('', text, 'sys', dur) + 0.3; }
  // 安 talks through the interface: if it is off, she can't reach you.
  an(text) { return () => (this.env.game.iface ? this.env.hud.say('安', text, 'an') + 0.3 : 0); }
  pause(s) { return () => s; }
  act(fn, s = 0) { return () => { fn(); return s; }; }

  begin() {
    this.refreshObjectives();
    this.run(
      this.pause(0.8),
      this.an('遥，凌晨两点十分了。解读所的工单都结束了哦。'),
      this.yao('卫星海温说北岸多排了三倍的热。卫星数据可以被“校准”。我得自己量。'),
      this.sys('目标：亲手量三个读数。界碑公示终端、海堤电缆接线柜、水文浮标数据接口。走近后按住 E。'),
      this.sys('接口在线时，安每 12 秒把你的位置同步给社区机器人。按 Q 摘下接口可以避开同步，但没有标记，也不能读数。', 7),
    );
  }

  refreshObjectives() {
    const list = Object.keys(READS).map(k => ({ text: READS[k].obj, done: this.done[k] }));
    if (this.phase !== 'read') list.push({ text: '用热读（T）看北岸「淡化厂」的烟囱', done: this.phase !== 'stack' });
    if (this.phase === 'roam') list.push({ text: '权限已暂停 · 自由游荡', done: false });
    this.env.hud.objectives(list);
  }

  respawnPoint() {
    if (!this.last) return { ...POS.spawn };
    const [x, y, z] = READS[this.last].check;
    return { x, y, z, yaw: faceYaw(x, z, READS[this.last].pos) };
  }

  onRetry() {
    this.holdT = 0; this.holdId = null; this.dwell = 0; this.cool = {}; this.roamT = ROAM_PING;
    this.env.hud.progress(null); this.env.audio.holdTone(null);
  }

  roam() {
    this.phase = 'roam'; this.roamT = 3;
    this.refreshObjectives();
    this.run(this.sys('（你的权限已被暂停。附近的社区机器人会主动来关怀你。）'));
  }

  // ---- what is in front of you ----
  pick() {
    const cam = this.env.camera, eye = cam.position;
    cam.getWorldDirection(_f);
    let best = null, bestA = Infinity;
    const consider = (kind, it, p) => {
      const hd = Math.hypot(p.x - eye.x, p.z - eye.z);
      if (hd > it.r) return;
      _d.set(p.x - eye.x, p.y - eye.y, p.z - eye.z).normalize();
      const a = Math.acos(Math.max(-1, Math.min(1, _f.dot(_d))));
      if (a < (hd < 1.2 ? 1.0 : 0.55) && a < bestA) { best = { kind, it }; bestA = a; }
    };
    for (const [id, r] of Object.entries(READS)) consider('read', { id, r: 2.0, ...r }, r.pos);
    for (const t of TALK) consider('talk', t, t.pos);
    for (const l of LOOK) {
      const p = l.seg ? _p.set(Math.max(l.seg[0], Math.min(l.seg[1], eye.x)), l.pos.y, l.pos.z) : l.pos;
      consider('look', l, p);
    }
    return best;
  }

  update(dt) {
    const { game, hud, audio, input } = this.env;
    this.heating = false;
    // scripted lines
    if (this.queue.length) {
      this.wait -= dt;
      while (this.wait <= 0 && this.queue.length) this.wait += this.queue.shift()() ?? 0;
    } else this.wait = 0;
    for (const k in this.cool) this.cool[k] -= dt; // per-target, so you can turn to the next person at once

    // after the chapter: caretakers keep coming to check on you, interface or not
    if (this.phase === 'roam') {
      this.roamT -= dt;
      if (this.roamT <= 0) { this.roamT = ROAM_PING; this.env.robots.ping(this.env.player.pos, 45); }
    }

    // the stack, seen through 热读
    const onStack = !!(this.aim && this.aim.stack);
    if (onStack && this.phase === 'read' && !this.stackNoted) {
      this.stackNoted = true;
      this.run(this.yao('北岸的烟囱……312 度？先把三个读数量完。'));
    }
    if (this.phase === 'stack' && onStack && game.iface) {
      this.dwell += dt; this.heating = true;
      game.brain += STACK_HEAT / STACK_DWELL * dt;
      if (this.dwell >= STACK_DWELL) this.ending();
    } else if (this.phase === 'stack') this.dwell = Math.max(0, this.dwell - dt * 2);

    if (this.inSeq) { hud.prompt(null); hud.progress(null); audio.holdTone(null); return; }

    // interaction
    const t = this.pick();
    const holdingRead = t && t.kind === 'read' && game.iface && !this.done[t.it.id];
    if (!holdingRead || this.holdId !== t.it.id) { this.holdT = 0; this.holdId = holdingRead ? t.it.id : null; }

    if (!t) hud.prompt(null);
    else if (t.kind === 'read') {
      if (this.done[t.it.id]) hud.prompt(`已读数 · ${t.it.name}`);
      else if (!game.iface) hud.prompt(game.lockout ? '贴片冷却中 · 不能读数' : '读数需要接口在线 · Q 戴上');
      else hud.prompt(`按住 E · 读数：${t.it.name}`);
    } else hud.prompt(`E · ${t.kind === 'talk' ? '交谈' : '查看'}：${t.kind === 'talk' ? t.it.who : t.it.label}`);

    if (holdingRead && input.down('KeyE')) {
      const r = t.it;
      this.holdT += dt; this.heating = true;
      game.brain += r.heat / r.hold * dt;
      hud.progress(this.holdT / r.hold); audio.holdTone(this.holdT / r.hold);
      if (this.holdT >= r.hold) { this.holdT = 0; this.complete(r.id); }
    } else {
      this.holdT = 0; audio.holdTone(null);
      hud.progress(this.phase === 'stack' && this.dwell > 0 ? this.dwell / STACK_DWELL : null);
    }

    if (t && t.kind !== 'read' && input.pressed('KeyE') && !(this.cool[t.it.id] > 0)) {
      if (t.kind === 'talk') {
        const i = this.talkIdx[t.it.id] ?? 0;
        this.talkIdx[t.it.id] = (i + 1) % t.it.lines.length;
        this.cool[t.it.id] = hud.say(t.it.who, t.it.lines[i], 'npc') * 0.5;
        audio.cue('talk');
      } else if (t.kind === 'look') {
        hud.say('', t.it.text, 'sys', 3.4);
        this.cool[t.it.id] = 4;
        this.now(this.pause(1.4), this.yao(t.it.yao));
      }
    }
  }

  // markers for the HUD (only drawn while the interface is online)
  markers() {
    if (this.phase === 'read') return Object.entries(READS).filter(([k]) => !this.done[k]).map(([id, r]) => ({ id, pos: r.pos, label: r.name }));
    if (this.phase === 'stack') return [{ id: 'stack', pos: this.stackPos, label: '北岸 · 淡化厂烟囱', far: true }];
    return [];
  }

  complete(id) {
    const { audio } = this.env, d = this.done;
    d[id] = true; this.last = id;
    audio.holdTone(null); audio.cue('read'); this.env.hud.progress(null);
    this.refreshObjectives();
    const steps = [];
    if (id === 'terminal') steps.push(
      this.data('界碑 · 北岸联合集群 · 申报功耗 40.2 MW · 电网购电 40.2 MW · 合规 ✓'),
      this.yao('账面对得上。'),
    );
    if (id === 'cabinet') steps.push(
      this.data('电缆接线柜 · 三相 132 kV × 179 A'),
      this.data('P = √3 · V · I ≈ 41.0 MW'),
      this.yao(d.terminal ? '……也对得上。电是诚实的。' : '41 兆瓦。电是诚实的。'),
    );
    if (id === 'buoy') steps.push(
      this.data('水文浮标 07 · 距北岸排放口 180 m · 羽流温升 +3.8 °C · 断面流量 ≈ 7,800 kg/s'),
      this.data('Q = ṁ · c · ΔT = 7,800 × 3.99 kJ/(kg·K) × 3.8 K ≈ 118 MW'),
      this.yao(d.cabinet ? '118？进去的电只有 41。' : d.terminal ? '118？申报的电只有 40。' : '118 兆瓦的热。进去的电是多少？'),
    );
    if (this.allRead) steps.push(this.pause(0.6), this.act(() => this.showLedger(), 0.5),
      this.yao('账是平的。每一条记录都对得上。只有物理对不上。'),
      this.act(() => { this.phase = 'stack'; this.refreshObjectives(); }),
      this.sys('新目标：用热读（T）看北岸「淡化厂」的烟囱。', 5));
    this.now(...steps);
  }

  showLedger() {
    this.env.audio.cue('ledger');
    this.env.hud.ledger('热账 · 北岸联合集群', [
      ['申报功耗 · 界碑公示', '40.2 MW'],
      ['电缆实测 · √3·V·I', '41.0 MW ✓', 'ok'],
      ['排热 · ṁ·c·ΔT', '118 MW ✗', 'bad'],
    ], ['无来源的热', '≈ 77 MW'], '账是平的。每一条记录都对得上。只有物理对不上。');
  }

  ending() {
    const { robots, hud, audio } = this.env;
    this.phase = 'seq'; this.dwell = 0;
    hud.progress(null);
    robots.release(); // nobody escorts you through the reveal
    this.refreshObjectives();
    this.now(
      this.yao('数据中心的余热不到 60 度。312 度——那是在烧东西。'),
      this.yao('有人在北岸自己发电。77 兆瓦，不上电网，不进账。'),
      this.yao('它在算什么？'),
      this.pause(0.8),
      this.an('遥……解读所刚刚暂停了你的权限。说是为了保障你的身心健康。'),
      this.an('我也觉得你该回家了。'),
      this.act(() => { audio.cue('phone'); hud.phone('未知联系人 · 宁海数据（清算中）', '你妈妈在 2040 年发现过同样的东西。'); }, 5),
      this.act(() => { this.phase = 'ended'; this.env.onEnd(); }),
    );
  }
}
