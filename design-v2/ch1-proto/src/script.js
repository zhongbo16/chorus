// Script runner: plays a chapter from its JSON (format of godot/story/ch0.json as extended by
// story/NOTES.md §一) on top of a layout built by layout.js. New module; it replaces the hand-written
// story.js of chapter 0 and keeps its behaviour (reads by holding E, talk/look, markers, checkpoints,
// "answer the player first" queue, sequences that switch the robots off).
// Positions come from the layout (the script's pos fields are null and `place` is prose); a script
// entry is matched to a layout entry by key (reads.<key>, talk[].id, look[].id).
import * as THREE from 'three';
import { UI, fmt } from './defaults.js';
import { hhmm } from './layout.js';

const _f = new THREE.Vector3(), _d = new THREE.Vector3(), _p = new THREE.Vector3();
const faceYaw = (x, z, t) => Math.atan2(-(t.x - x), -(t.z - z));
const clockStr = s => { s = ((Math.floor(s) % 86400) + 86400) % 86400; return `${String(Math.floor(s / 3600)).padStart(2, '0')}:${String(Math.floor(s / 60) % 60).padStart(2, '0')}`; };
// step types this runner implements; anything else is shown as plain narration with a console warning
export const STEP_TYPES = ['pause', 'an', 'yao', 'sys', 'data', 'npc', 'listen', 'ping', 'ping_public', 'ping_label', 'phone', 'ledger', 'panel',
  'ticket', 'yao_if', 'phase', 'choice', 'branch', 'end', 'o3', 'jie', 'qi', 'copy', 'care_single'];
const WHO = { o3: '03', jie: '界碑', qi: '齐声', copy: '', care_single: '' };

export class ScriptRunner {
  // env: { game, hud, ui, audio, input, player, robots, camera, layout, script, ui_text, onEnd, figures }
  constructor(env) {
    this.env = env; const S = this.S = env.script, L = this.L = env.layout;
    this.keys = Object.keys(S.reads || {});
    this.reads = {}; this.missing = [];
    for (const k of this.keys) {
      const lr = L.reads[k];
      if (!lr) { this.missing.push(`reads.${k}`); continue; }
      const sr = S.reads[k];
      this.reads[k] = { id: k, name: sr.name, obj: sr.objective, pos: lr.pos, r: lr.r, hold: sr.hold ?? lr.hold, heat: sr.heat ?? lr.heat, check: lr.check,
        result: sr.result || [], guess: sr.guess, from: sr.available_from ? hhmm(sr.available_from) : null };
    }
    this.talk = (S.talk || []).map(t => L.talks[t.id] ? { ...t, pos: L.talks[t.id].pos, r: t.r ?? L.talks[t.id].r, anchor: L.talks[t.id].anchor } : (this.missing.push(`talk.${t.id}`), null)).filter(Boolean);
    this.look = (S.look || []).map(l => L.looks[l.id] ? { ...l, pos: L.looks[l.id].pos, r: l.r ?? L.looks[l.id].r, seg: L.looks[l.id].seg } : (this.missing.push(`look.${l.id}`), null)).filter(Boolean);
    this.done = Object.fromEntries(Object.keys(this.reads).map(k => [k, false]));
    this.flags = {}; this.unknownSteps = new Set();
    this.phase = 'read'; this.phaseName = null; this.last = null;
    this.queue = []; this.wait = 0; this.block = null;
    this.holdT = 0; this.holdId = null; this.talkIdx = {}; this.cool = {};
    this.heating = false; this.aim = null; this.hintShown = false;
    this.clock = hhmm(S.clock || '00:00'); this.clockRate = S.clock_rate ?? 1;
    // figures that only appear in a later phase (talk[].appear, a ch1 patch: see DATA_ISSUES.md)
    this.hiddenFig = [];
    for (const t of this.talk) if (t.appear) { const g = env.layout.byId.get(t.anchor); if (g) { g.parent?.remove(g); this.hiddenFig.push({ t, g }); } t.hidden = true; }
    this.walker = null;
  }

  get inSeq() { return this.phase === 'seq'; }
  get allRead() { return Object.values(this.done).every(Boolean); }
  clockText() { return clockStr(this.clock); }
  setClock(s) { this.clock = typeof s === 'string' ? hhmm(s) : s; }

  // ---- queue (same rules as ch0 story.js: steps return seconds to wait; now() jumps the queue) ----
  run(...steps) { this.queue.push(...steps); }
  now(...steps) { this.queue.unshift(...steps); this.wait = 0; }
  steps(list) { return (list || []).map(s => () => this.exec(s)); }

  say(who, text, cls, dur) { return this.env.hud.say(who, text, cls, dur) + 0.3; }
  exec(s) {
    const { hud, audio, game, ui } = this.env;
    const [type, ...a] = Array.isArray(s) ? s : [String(s)];
    switch (type) {
      case 'pause': return a[0] ?? 1;
      case 'an': return game.iface ? this.say('安', a[0], 'an') : 0;
      case 'yao': return this.say('陆遥', a[0], 'yao');
      case 'sys': return this.say('', a[0], 'sys', a[1] ?? 6);
      case 'data': return hud.say('', a[0], 'data', Math.max(3.6, a[0].length * 0.12)) + 0.2;
      case 'npc': return this.npc(a[0], a[1]);
      case 'listen': audio.cue('read'); return this.say('', a[0], 'listen', Math.max(3.6, a[0].length * 0.14));
      case 'ping': return game.iface ? this.say('', a[0], 'ping', 3.6) : 0;
      case 'ping_public': return this.say('', a[0], 'ping', 4);
      case 'ping_label': ui.label(a[0]); return 0.6;
      case 'phone': audio.cue('phone'); hud.phone(a[0], a[1]); return 5;
      case 'ledger': { const g = this.S.ledger; audio.cue('ledger'); hud.ledger(g.title, g.rows, g.gap, g.note); return 0.5; }
      case 'panel': { const g = (this.S.panels || {})[a[0]]; if (!g) return this.unknown(s); audio.cue('ledger'); hud.ledger(g.title, g.rows || [], g.gap, g.note); return 0.5; }
      case 'ticket': audio.cue('ledger'); ui.ticket(a[0], false); this.ticketShown = a[0]; return 1.0;
      case 'yao_if': { const hit = (a[0] || []).find(([k]) => k === '' || this.done[k] || this.flags[k]); return hit ? this.say('陆遥', hit[1], 'yao') : 0; }
      case 'phase': this.phaseName = a[0]; this.refreshObjectives(); return 0;
      case 'choice': return this.choice(a[0], a[1]);
      case 'branch': {
        const v = this.flags[a[0]], list = (a[1] || {})[String(v)];
        if (v === undefined) console.warn(`[script] branch on unset flag ${a[0]}`);
        if (list) this.queue.unshift(...this.steps(list));
        return 0;
      }
      case 'end': this.phase = 'ended'; this.env.onEnd(); return 0;
      case 'o3': case 'jie': case 'qi': case 'copy': case 'care_single': return this.say(WHO[type], a[a.length - 1], 'npc');
      default: return this.unknown(s);
    }
  }
  unknown(s) {
    const type = Array.isArray(s) ? s[0] : s;
    this.unknownSteps.add(type);
    console.warn(`[script] step type not implemented, shown as narration: ${type}`);
    const text = (Array.isArray(s) ? s.slice(1) : []).flat(3).filter(x => typeof x === 'string').join(' ');
    return text ? this.say('', text, 'sys', 4) : 0;
  }

  // A scripted NPC line by someone who walks in (陆衡): wait until he is close, at most 45 s
// (56 m of corridor at 1.4 m/s is 40 s).
  npc(who, text) {
    const w = this.walker;
    if (w && w.t.who === who && !w.arrived && !w.waitedOut) {
      let waited = 0;
      this.block = dt => { waited += dt; if (w.arrived || waited > 45) { w.waitedOut = true; return true; } return false; };
      this.queue.unshift(() => this.npc(who, text));
      return 0;
    }
    this.env.audio.cue('talk');
    return this.say(who, text, 'npc');
  }

  choice(id, opts) {
    const { ui } = this.env; let picked = null;
    ui.choice(opts.map(o => o[0]), i => { picked = i; });
    this.block = () => {
      if (picked === null) return false;
      this.flags[id] = picked;
      // the flag the branch reads is only written in the option's note ("flag ch1_forced = true")
      const m = /flag\s+([A-Za-z0-9_]+)\s*=\s*(\w+)/.exec(opts[picked][1] || '');
      if (m) this.flags[m[1]] = m[2] === 'true' ? true : m[2] === 'false' ? false : m[2];
      if (this.flags.ch1_forced === true && this.ticketShown) { ui.ticket(this.ticketShown, true); if (this.S.interface?.forced_read) ui.ticketExtra(this.S.interface.forced_read); }
      return true;
    };
    return 0;
  }

  begin() {
    this.refreshObjectives();
    this.run(...this.steps(this.S.intro));
  }

  refreshObjectives() {
    this.env.hud.objectives(Object.keys(this.reads).map(k => ({ text: this.reads[k].obj, done: this.done[k] })));
  }

  respawnPoint() {
    const L = this.L;
    if (!this.last) return { ...L.spawn };
    const r = this.reads[this.last], [x, y, z] = r.check || [r.pos.x, r.pos.y - 1.2, r.pos.z];
    return { x, y, z, yaw: faceYaw(x, z, r.pos) };
  }
  onRetry() { this.holdT = 0; this.holdId = null; this.cool = {}; this.env.hud.progress(null); this.env.audio.holdTone(null); }
  roam() { this.phase = 'roam'; this.refreshObjectives(); }

  // ---- what is in front of you (ch0 story.js pick(), plus lifts) ----
  pick() {
    const cam = this.env.camera, eye = cam.position;
    cam.getWorldDirection(_f);
    let best = null, bestA = Infinity;
    const consider = (kind, it, p) => {
      if (Math.abs(p.y - eye.y) > 3.5) return; // other floor
      const hd = Math.hypot(p.x - eye.x, p.z - eye.z);
      if (hd > it.r) return;
      _d.set(p.x - eye.x, p.y - eye.y, p.z - eye.z).normalize();
      const a = Math.acos(Math.max(-1, Math.min(1, _f.dot(_d))));
      if (a < (hd < 1.2 ? 1.0 : 0.55) && a < bestA) { best = { kind, it }; bestA = a; }
    };
    if (this.phase === 'read' || this.phase === 'roam') {
      if (this.phase === 'read') for (const r of Object.values(this.reads)) consider('read', r, r.pos);
      for (const t of this.talk) if (!t.hidden) consider('talk', t, t.pos);
      for (const l of this.look) {
        const p = l.seg ? _p.set(Math.max(l.seg[0], Math.min(l.seg[1], eye.x)), l.pos.y, l.pos.z) : l.pos;
        consider('look', l, p);
      }
      for (const g of this.L.lifts) if (g.to) consider('lift', g, _p.copy(g.pos).setY(g.pos.y + 1.2).clone());
    }
    return best;
  }

  update(dt) {
    const { game, hud, audio, input, ui } = this.env;
    this.heating = false;
    if (game.state === 'play') this.clock += dt * this.clockRate;
    ui.clock(this.S.chapter, this.clockText());
    ui.poll(input); ui.update(dt);
    // scripted lines
    if (this.block) { if (this.block(dt)) this.block = null; }
    if (!this.block) {
      if (this.queue.length) {
        this.wait -= dt;
        while (!this.block && this.wait <= 0 && this.queue.length) this.wait += this.queue.shift()() ?? 0;
      } else this.wait = 0;
    }
    for (const k in this.cool) this.cool[k] -= dt;
    this.updateWalker(dt);

    if (this.inSeq || this.phase === 'ended') { hud.prompt(null); hud.progress(null); audio.holdTone(null); return; }

    const t = this.pick();
    const ready = t && t.kind === 'read' && !this.done[t.it.id] && !(t.it.from !== null && this.clock < t.it.from);
    const holdingRead = ready && game.iface && !this.block;
    if (!holdingRead || this.holdId !== t.it.id) { this.holdT = 0; this.holdId = holdingRead ? t.it.id : null; }

    if (t && t.kind === 'read' && !this.hintShown && this.S.interface?.listen_hint) { this.hintShown = true; hud.say('', this.S.interface.listen_hint, 'sys', 5); }
    if (!t) hud.prompt(null);
    else if (t.kind === 'read') {
      if (this.done[t.it.id]) hud.prompt(fmt(UI.read_done, t.it.name));
      else if (!game.iface) hud.prompt(game.lockout ? UI.need_cool : UI.need_online);
      else if (!ready) hud.prompt(`${t.it.name} · ${this.clockText()}`);
      else hud.prompt(fmt(UI.read_hold, t.it.name));
    } else if (t.kind === 'lift') hud.prompt(`E · ${t.it.label || '↕'}`);
    else hud.prompt(fmt(t.kind === 'talk' ? UI.talk : UI.look, t.kind === 'talk' ? t.it.who : t.it.label));

    if (holdingRead && input.down('KeyE')) {
      const r = t.it;
      this.holdT += dt; this.heating = true;
      game.brain += r.heat / r.hold * dt;
      hud.progress(this.holdT / r.hold); audio.holdTone(this.holdT / r.hold);
      if (this.holdT >= r.hold) { this.holdT = 0; this.complete(r.id); }
    } else { this.holdT = 0; audio.holdTone(null); hud.progress(null); }

    if (t && t.kind !== 'read' && input.pressed('KeyE') && !(this.cool[t.it.id] > 0)) {
      if (t.kind === 'talk') {
        const i = this.talkIdx[t.it.id] ?? 0;
        this.talkIdx[t.it.id] = (i + 1) % t.it.lines.length;
        this.cool[t.it.id] = hud.say(t.it.who, t.it.lines[i], 'npc') * 0.5;
        audio.cue('talk');
      } else if (t.kind === 'look') {
        hud.say('', t.it.text, 'sys', 3.4);
        this.cool[t.it.id] = 4;
        if (t.it.yao) this.now(() => 1.4, () => this.say('陆遥', t.it.yao, 'yao'));
      } else if (t.kind === 'lift') this.env.onLift(t.it);
    }
  }

  markers() {
    if (this.phase !== 'read') return [];
    return Object.entries(this.reads).filter(([k, r]) => !this.done[k] && Math.abs(r.pos.y - this.env.player.pos.y) < 4).map(([id, r]) => ({ id, pos: r.pos, label: r.name }));
  }

  complete(id) {
    const { audio, hud, ui } = this.env, r = this.reads[id];
    this.done[id] = true; this.last = id;
    audio.holdTone(null); audio.cue('read'); hud.progress(null);
    this.refreshObjectives();
    const steps = [];
    if (r.guess && this.S.mental_mode === 'magnitude_guess') {
      const g = r.guess;
      // the guess comes first ("先猜数量级，再看"): the result waits until the player has picked
      steps.push(() => {
        let done = false;
        const head = (/（([^）]*数量级[^）]*)）/.exec(this.reads.idle?.obj || '') || [])[1] || '';
        ui.guess(head, g.raw, g.unit, g.answer, (i, ok) => { this.flags['guess_' + id] = ok; done = true; });
        this.block = () => done;
        return 0;
      });
    }
    steps.push(...this.steps(r.result));
    if (this.allRead) steps.push(() => { this.startSeq(); return 0; });
    this.now(...steps);
  }

  // all_read → ending → end card. Robots stop (ch1 robots.note: "陆衡出现后所有机器人暂时停止怀疑").
  startSeq() {
    this.phase = 'seq';
    this.env.robots.release();
    this.run(...this.steps(this.S.all_read), () => { this.startEnding(); return 0; }, ...this.steps(this.S.ending));
  }
  startEnding() {
    for (const h of this.hiddenFig) if (h.t.appear === 'ending') {
      this.env.layout.root.add(h.g); h.t.hidden = false;
      this.walker = { t: h.t, g: h.g, speed: 1.4, arrived: false };
    }
  }
  updateWalker(dt) {
    const w = this.walker; if (!w || w.arrived) return;
    const p = this.env.player.pos, g = w.g.position;
    const dx = p.x - g.x, dz = p.z - g.z, d = Math.hypot(dx, dz);
    w.g.rotation.y = Math.atan2(dx, dz);
    if (d < 2.2) { w.arrived = true; w.t.pos.set(g.x, w.t.pos.y, g.z); return; }
    const s = Math.min(d - 2.2, w.speed * dt);
    // stay in the corridor: walk along x first, then close in on z
    if (Math.abs(dx) > 0.3) g.x += Math.sign(dx) * s; else g.z += Math.sign(dz) * Math.min(s, Math.abs(dz));
    w.t.pos.set(g.x, w.t.pos.y, g.z);
    if (d < 3.5) w.arrived = true;
  }
}
