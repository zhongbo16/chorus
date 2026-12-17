// Robots are 齐声's eyes. They never hurt you: they notice, they care, they escort you home.
// Perception = camera cone + line of sight. Before every decision their compute spikes (visible in 热读).
import * as THREE from 'three';
import { colliders, segmentBlocked } from './physics.js';

export const TYPES = {
  care:     { name: '社区关怀员', speed: 1.3, engageSpeed: 3.1, range: 15, fov: 100, detect: 0.42, eye: 1.44, r: 0.38, escort: 'taxi',   escortTime: 14, pause: 1.8 },
  dog:      { name: '安保四足',   speed: 1.7, engageSpeed: 5.2, range: 20, fov: 90,  detect: 0.70, eye: 0.80, r: 0.45, escort: 'family', escortTime: 9,  pause: 2.2 },
  delivery: { name: '配送车',     speed: 2.6, engageSpeed: 0,   range: 10, fov: 80,  detect: 0.30, eye: 0.85, r: 0.5,  escort: null, pause: 0.8 },
  cleaner:  { name: '清洁机器人', speed: 0.9, engageSpeed: 0,   range: 9,  fov: 120, detect: 0.35, eye: 0.55, r: 0.55, escort: null, pause: 1.2 },
};

const EYE = { patrol: 0x52e3ff, think: 0x52e3ff, suspicious: 0xffb347, search: 0xffb347, engage: 0xff6fa8, escort: 0xff6fa8 };
const FAN = { patrol: [0x52e3ff, 0.07], think: [0x52e3ff, 0.07], suspicious: [0xffb347, 0.13], search: [0xffb347, 0.11], engage: [0xff6fa8, 0.16], escort: [0xff6fa8, 0.16] };

export const angDiff = (a, b) => { let d = a - b; while (d > Math.PI) d -= Math.PI * 2; while (d < -Math.PI) d += Math.PI * 2; return d; };
const std = (c, r = 0.5, m = 0.2) => new THREE.MeshStandardMaterial({ color: c, roughness: r, metalness: m });

function part(parent, geo, mat, x, y, z, temp) {
  const m = new THREE.Mesh(geo, mat); m.position.set(x, y, z); m.userData.temp = temp; parent.add(m); return m;
}

// Models face +Z. Returns the group, a head pivot (for scanning) and the eye material.
function buildModel(type, robot) {
  const g = new THREE.Group();
  const head = new THREE.Group(); g.add(head);
  const eyeMat = new THREE.MeshBasicMaterial({ color: EYE.patrol, toneMapped: false });
  const hot = []; // compute module meshes whose temperature follows the spike
  if (type === 'care') {
    part(g, new THREE.CylinderGeometry(0.34, 0.4, 0.28, 20), std(0x23262d), 0, 0.14, 0, 40);
    part(g, new THREE.CapsuleGeometry(0.26, 0.5, 6, 16), std(0xe9edf2, 0.35, 0.05), 0, 0.82, 0, 33);
    for (const s of [-1, 1]) { const a = part(g, new THREE.CapsuleGeometry(0.06, 0.42, 4, 8), std(0xd5dae0, 0.4, 0.05), s * 0.34, 0.86, 0.03, 32); a.rotation.z = s * 0.12; }
    head.position.y = 1.42;
    hot.push(part(head, new THREE.SphereGeometry(0.21, 20, 14), std(0xf4f6f8, 0.3, 0.05), 0, 0, 0, 37));
    hot.push(part(head, new THREE.BoxGeometry(0.28, 0.06, 0.04), eyeMat, 0, 0.02, 0.19, 37));
  } else if (type === 'dog') {
    part(g, new THREE.BoxGeometry(0.42, 0.28, 0.95), std(0x2c3138, 0.45, 0.5), 0, 0.62, 0, 39);
    part(g, new THREE.BoxGeometry(0.3, 0.06, 0.6), std(0xffb347, 0.6, 0.1), 0, 0.78, -0.05, 34);
    for (const [x, z] of [[-0.2, 0.35], [0.2, 0.35], [-0.2, -0.35], [0.2, -0.35]]) part(g, new THREE.BoxGeometry(0.08, 0.5, 0.1), std(0x3a3f47, 0.5, 0.5), x, 0.25, z, 35);
    head.position.set(0, 0.8, 0.55);
    hot.push(part(head, new THREE.BoxGeometry(0.32, 0.18, 0.26), std(0x1d2026, 0.4, 0.5), 0, 0, 0, 38));
    hot.push(part(head, new THREE.BoxGeometry(0.26, 0.04, 0.02), eyeMat, 0, 0.02, 0.135, 38));
  } else if (type === 'delivery') {
    part(g, new THREE.BoxGeometry(0.72, 0.55, 0.95), std(0xe6ebef, 0.45, 0.05), 0, 0.5, 0, 33);
    part(g, new THREE.BoxGeometry(0.74, 0.08, 0.97), std(0x2fb5a0, 0.5, 0.05), 0, 0.8, 0, 33);
    part(g, new THREE.BoxGeometry(0.6, 0.12, 0.8), std(0x1b1e24), 0, 0.17, 0, 41);
    for (const z of [-0.33, 0, 0.33]) for (const x of [-0.38, 0.38]) { const w = part(g, new THREE.CylinderGeometry(0.11, 0.11, 0.08, 12), std(0x111111, 0.9), x, 0.11, z, 34); w.rotation.z = Math.PI / 2; }
    part(g, new THREE.CylinderGeometry(0.01, 0.01, 0.9, 4), std(0x999999), -0.28, 1.2, -0.35, 28);
    part(g, new THREE.SphereGeometry(0.05, 8, 6), new THREE.MeshBasicMaterial({ color: 0xff8a3d, toneMapped: false }), -0.28, 1.66, -0.35, 30);
    head.position.set(0, 0.55, 0.48);
    hot.push(part(head, new THREE.PlaneGeometry(0.5, 0.26), eyeMat, 0, 0, 0.001, 36));
  } else {
    part(g, new THREE.BoxGeometry(1.0, 0.36, 1.2), std(0xe3b337, 0.5, 0.1), 0, 0.26, 0, 33);
    part(g, new THREE.BoxGeometry(0.9, 0.08, 0.3), std(0x222222, 0.9), 0, 0.06, 0.6, 30);
    head.position.set(0, 0.5, 0.45);
    hot.push(part(head, new THREE.BoxGeometry(0.6, 0.06, 0.06), eyeMat, 0, 0, 0, 36));
  }
  for (const m of hot) { const base = m.userData.temp; m.userData.tempFn = () => base + robot.spike * 34; }
  return { group: g, head, eyeMat };
}

function makeFan(cfg) {
  const pivot = new THREE.Group();
  const fov = THREE.MathUtils.degToRad(cfg.fov);
  const geo = new THREE.CircleGeometry(cfg.range, 28, -Math.PI / 2 - fov / 2, fov);
  const mat = new THREE.MeshBasicMaterial({ color: 0x52e3ff, transparent: true, opacity: 0.07, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide, toneMapped: false });
  const m = new THREE.Mesh(geo, mat); m.rotation.x = -Math.PI / 2; m.position.y = 0.04; m.userData.noThermal = true;
  pivot.add(m); pivot.userData.mat = mat;
  return pivot;
}

const _eye = new THREE.Vector3();

export class Robot {
  constructor(scene, type, path, o = {}) {
    this.type = type; this.cfg = TYPES[type]; this.name = o.name || this.cfg.name;
    this.path = path.map(p => ({ x: p[0], z: p[1], look: p[2] }));
    this.sentry = !!o.sentry; this.scanAmp = o.scan ?? 0; this.baseYaw = o.yaw ?? 0;
    this.y0 = o.y ?? 0; // ch1: floor height (the building has a lobby at 0 m and floor 14 at 52 m)
    const m = buildModel(type, this); this.group = m.group; this.head = m.head; this.eyeMat = m.eyeMat;
    this.fan = makeFan(this.cfg); this.group.add(this.fan);
    scene.add(this.group);
    this.pos = new THREE.Vector3(); this.lastKnown = new THREE.Vector3(); this.target = new THREE.Vector3();
    this.reset();
  }

  reset() {
    const p0 = this.path[0];
    this.pos.set(p0.x, this.y0, p0.z); this.yaw = this.baseYaw; this.wp = this.path.length > 1 ? 1 : 0;
    this.state = 'patrol'; this.wait = 0; this.det = 0; this.spike = 0; this.unseen = 99; this.headOff = 0;
    this.t = Math.random() * 10; this.cool = 0; this.stuck = 0; this.detour = 0; this.detourDir = 1; this.searchT = 0;
    this.seeing = false; this.seeDist = 0; this.lineT = 0;
    this.apply();
  }

  get lookYaw() { return this.yaw + this.headOff; }

  canSee(ctx) {
    const p = ctx.player, c = this.cfg;
    const tx = p.pos.x - this.pos.x, tz = p.pos.z - this.pos.z, dist = Math.hypot(tx, tz);
    if (dist > c.range || Math.abs(p.pos.y - this.y0) > 2.5) return false;
    const ang = Math.abs(angDiff(Math.atan2(tx, tz), this.lookYaw));
    if (ang > THREE.MathUtils.degToRad(c.fov) / 2 && dist > 1.6) return false;
    _eye.set(this.pos.x, this.y0 + c.eye, this.pos.z);
    if (segmentBlocked(_eye, ctx.eyePos) && segmentBlocked(_eye, ctx.chestPos)) return false;
    this.seeDist = dist;
    return true;
  }

  update(dt, ctx) {
    const c = this.cfg;
    this.t += dt; this.cool = Math.max(0, this.cool - dt); this.lineT = Math.max(0, this.lineT - dt);
    if (this.sentry && (this.state === 'patrol' || this.state === 'think')) this.headOff = Math.sin(this.t * 0.5) * this.scanAmp;
    else this.headOff *= Math.max(0, 1 - dt * 3);

    this.seeing = ctx.active && this.canSee(ctx);
    if (this.seeing) {
      this.unseen = 0; this.lastKnown.copy(ctx.player.pos);
      let rate = c.detect * (0.3 + 1.5 * (1 - this.seeDist / c.range));
      if (ctx.player.crouching) rate *= 0.45;
      if (ctx.player.sprinting) rate *= 1.35;
      if (this.state === 'engage' || this.state === 'escort') rate *= 2;
      this.det = Math.min(1.2, this.det + rate * dt);
    } else {
      this.unseen += dt;
      if (this.unseen > 1.2 && this.state !== 'engage' && this.state !== 'escort') this.det = Math.max(0, this.det - 0.18 * dt);
    }
    // the compute spike that precedes a decision
    if (this.seeing && this.det > 0.7 && this.det < 1 && this.state !== 'engage' && this.state !== 'escort') this.spike = Math.max(this.spike, (this.det - 0.7) / 0.3);
    this.spike = Math.max(0, this.spike - dt * 1.4);

    if ((this.state === 'patrol' || this.state === 'think') && this.det > 0.4) this.state = 'suspicious';

    switch (this.state) {
      case 'patrol': {
        if (this.sentry) { this.turnTo(this.baseYaw, dt); break; }
        const w = this.path[this.wp]; this.target.set(w.x, 0, w.z);
        if (this.moveTo(this.target, c.speed, dt)) { this.state = 'think'; this.wait = c.pause; }
        break;
      }
      case 'think': {
        this.wait -= dt;
        const w = this.path[this.wp];
        if (w.look !== undefined) this.turnTo(w.look, dt, 1.5);
        if (this.wait < 0.6) this.spike = Math.max(this.spike, 0.85);
        if (this.wait <= 0) { this.wp = (this.wp + 1) % this.path.length; this.state = 'patrol'; }
        break;
      }
      case 'suspicious': {
        this.turnTo(Math.atan2(this.lastKnown.x - this.pos.x, this.lastKnown.z - this.pos.z), dt, 3.5);
        if (this.det >= 1) this.onFull(ctx);
        else if (this.det < 0.15) this.state = 'patrol';
        else if (!this.seeing && this.unseen > 2.5 && c.escort) this.investigate(this.lastKnown);
        break;
      }
      case 'search': {
        if (this.searchT === 0) { if (this.moveTo(this.target, c.speed * 1.6, dt, 1.0)) this.searchT = 0.001; }
        else { this.searchT += dt; this.yaw += dt * 1.4 * Math.sin(this.searchT * 0.9 + 1); if (this.searchT > 5) this.state = 'patrol'; }
        if (this.det >= 1) this.onFull(ctx);
        else if (this.seeing && this.det > 0.4) this.state = 'suspicious';
        break;
      }
      case 'engage': {
        const tgt = this.seeing ? ctx.player.pos : this.lastKnown;
        this.target.set(tgt.x, 0, tgt.z);
        this.moveTo(this.target, c.engageSpeed, dt, 1.2);
        const d = Math.hypot(ctx.player.pos.x - this.pos.x, ctx.player.pos.z - this.pos.z);
        if (this.seeing && d < 1.9 && ctx.player.pos.y - this.y0 < 1.6) ctx.startEscort(this);
        else if (this.unseen > 4) { this.investigate(this.lastKnown); this.det = 0.6; }
        else if (this.seeing && this.lineT <= 0 && Math.random() < dt * 0.4) { ctx.robotLine(this, 'chase'); }
        break;
      }
      case 'escort': {
        this.target.set(ctx.player.pos.x, 0, ctx.player.pos.z);
        this.moveTo(this.target, c.engageSpeed, dt, 1.4);
        break;
      }
    }
    this.apply();
  }

  investigate(p) { this.target.set(p.x, 0, p.z); this.state = 'search'; this.searchT = 0; }

  onFull(ctx) {
    if (this.cfg.escort) {
      if (this.state !== 'engage') { this.state = 'engage'; this.spike = 1; ctx.robotLine(this, 'engage'); }
    } else if (this.cool <= 0) {
      ctx.report(this); this.cool = 12; this.det = 0.3; this.state = 'patrol';
    }
  }

  turnTo(want, dt, rate = 3) { const d = angDiff(want, this.yaw); this.yaw += Math.sign(d) * Math.min(Math.abs(d), rate * dt); }

  moveTo(t, speed, dt, stop = 0.4) {
    const dx = t.x - this.pos.x, dz = t.z - this.pos.z, dist = Math.hypot(dx, dz);
    if (dist < stop) return true;
    let want = Math.atan2(dx, dz);
    if (this.detour > 0) { this.detour -= dt; want += this.detourDir * 1.1; }
    this.turnTo(want, dt, 3.2);
    const diff = Math.abs(angDiff(want, this.yaw));
    const k = diff < 0.5 ? 1 : diff < 1.3 ? 0.35 : 0;
    const step = Math.min(dist, speed * k * dt);
    if (step > 0) {
      const moved = this.slide(Math.sin(this.yaw) * step, Math.cos(this.yaw) * step);
      if (moved < step * 0.3) { this.stuck += dt; if (this.stuck > 0.5) { this.detour = 0.9; this.detourDir = Math.random() < 0.5 ? -1 : 1; this.stuck = 0; } }
      else this.stuck = 0;
    }
    return false;
  }

  slide(dx, dz) {
    const ox = this.pos.x, oz = this.pos.z;
    this.pos.x += dx; this.resolve('x', dx);
    this.pos.z += dz; this.resolve('z', dz);
    return Math.hypot(this.pos.x - ox, this.pos.z - oz);
  }

  resolve(axis, d) {
    const r = this.cfg.r, p = this.pos;
    for (const c of colliders) {
      if (c.max.y < this.y0 + 0.3 || c.min.y > this.y0 + 1.4) continue;
      if (c.min.x < p.x + r && c.max.x > p.x - r && c.min.z < p.z + r && c.max.z > p.z - r) {
        p[axis] = d > 0 ? c.min[axis] - r - 0.001 : c.max[axis] + r + 0.001;
      }
    }
  }

  apply() {
    const moving = this.state === 'patrol' || this.state === 'engage' || this.state === 'escort' || (this.state === 'search' && this.searchT === 0);
    this.group.position.set(this.pos.x, this.y0 + (this.type === 'care' && moving ? Math.sin(this.t * 6) * 0.01 : 0), this.pos.z);
    this.group.rotation.y = this.yaw;
    this.head.rotation.y = this.headOff;
    this.fan.rotation.y = this.headOff;
    this.eyeMat.color.setHex(EYE[this.state]).multiplyScalar(1.4 + this.spike * 2.5);
    const [col, op] = FAN[this.state];
    this.fan.userData.mat.color.setHex(col); this.fan.userData.mat.opacity = op;
  }
}

export class RobotSystem {
  constructor(scene) { this.scene = scene; this.list = []; this.escort = null; }
  add(type, path, o) { const r = new Robot(this.scene, type, path, o); this.list.push(r); return r; }
  reset() { this.escort = null; for (const r of this.list) r.reset(); }
  setFans(v) { for (const r of this.list) r.fan.visible = v; }
  maxDet() { let m = 0; for (const r of this.list) m = Math.max(m, Math.min(1, r.det)); return m; }
  anyEngaged() { return this.list.some(r => r.state === 'engage' || r.state === 'escort'); }

  // 安 syncs your position: nearby caretakers come to check on you.
  ping(pos, radius) {
    let n = 0;
    for (const r of this.list) {
      if (!r.cfg.escort || !(r.state === 'patrol' || r.state === 'think') || Math.abs(r.y0 - pos.y) > 2.5) continue;
      if (Math.hypot(r.pos.x - pos.x, r.pos.z - pos.z) < radius) { r.investigate(pos); r.spike = 1; n++; }
    }
    return n;
  }

  // A camera-only robot saw you and uploaded it: the nearest caretakers come looking.
  report(src, pos) {
    const near = this.list.filter(r => r.cfg.escort && r.state !== 'engage' && r.state !== 'escort' && Math.abs(r.y0 - pos.y) <= 2.5)
      .map(r => [r, Math.hypot(r.pos.x - pos.x, r.pos.z - pos.z)]).filter(([, d]) => d < 70).sort((a, b) => a[1] - b[1]).slice(0, 2);
    for (const [r] of near) { r.investigate(pos); r.det = Math.max(r.det, 0.35); r.spike = 1; }
    return near.length;
  }

  update(dt, ctx) {
    for (const r of this.list) r.update(dt, ctx);
    const e = this.escort;
    if (!e) return;
    const r = e.r, p = ctx.player.pos;
    const d = Math.hypot(r.pos.x - p.x, r.pos.z - p.z);
    e.t -= dt; e.lineT -= dt;
    if (d > 8 && !r.seeing) e.far += dt; else e.far = Math.max(0, e.far - dt * 0.5);
    if (d > 16 || e.far > 2.0) {
      this.escort = null; r.investigate(p); r.det = 0.7; ctx.robotLine(r, 'lost');
    } else if (e.t <= 0) {
      this.escort = null; ctx.fail(r.cfg.escort);
    } else if (e.lineT <= 0) { e.lineT = 4.5; ctx.robotLine(r, 'escortMid'); }
  }

  // Drop any escort or chase (used when a scripted beat starts): they go back to looking around.
  release() {
    this.escort = null;
    for (const r of this.list) if (r.state === 'engage' || r.state === 'escort') { r.investigate(r.lastKnown); r.det = 0.5; }
  }

  startEscort(r, ctx) {
    if (this.escort) return;
    r.state = 'escort';
    this.escort = { r, t: r.cfg.escortTime, far: 0, lineT: 4 };
    ctx.robotLine(r, 'escort');
  }
}
