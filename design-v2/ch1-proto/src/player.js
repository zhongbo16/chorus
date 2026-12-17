// First-person controller for 陆遥: walk / sprint / crouch / jump / mantle, AABB collisions.
import * as THREE from 'three';
import { colliders, overlaps } from './physics.js';

const GRAV = 22, JUMP = 7.0, STEP = 0.45;
const ease = t => 1 - (1 - t) * (1 - t);

export class Player {
  constructor(camera, input) {
    this.camera = camera; this.input = input;
    camera.rotation.order = 'YXZ';
    this.pos = new THREE.Vector3(); this.vel = new THREE.Vector3();
    this.yaw = 0; this.pitch = 0;
    this.r = 0.3; this.standH = 1.72; this.crouchH = 1.08; this.height = this.standH;
    this.onGround = true; this.crouching = false; this.sprinting = false; this.moving = false;
    this.mantle = null; this.bobT = 0; this.bob = 0; this.sens = 0.0022;
  }

  spawn(x, y, z, yaw = 0) {
    this.pos.set(x, y, z); this.vel.set(0, 0, 0); this.yaw = yaw; this.pitch = 0;
    this.mantle = null; this.crouching = false; this.height = this.standH; this.onGround = true;
    this.syncCamera(0);
  }

  eyePos(out) { return out.set(this.pos.x, this.pos.y + this.height - 0.1, this.pos.z); }
  chestPos(out) { return out.set(this.pos.x, this.pos.y + this.height * 0.55, this.pos.z); }

  blockedAt(x, y, z, h) {
    const r = this.r;
    for (const c of colliders) if (overlaps(c, x - r, y + 0.02, z - r, x + r, y + h, z + r)) return true;
    return false;
  }

  look(dt) {
    const i = this.input;
    this.yaw -= i.mdx * this.sens; this.pitch -= i.mdy * this.sens;
    const k = 1.9 * dt;
    if (i.down('ArrowLeft')) this.yaw += k;
    if (i.down('ArrowRight')) this.yaw -= k;
    if (i.down('ArrowUp')) this.pitch += k;
    if (i.down('ArrowDown')) this.pitch -= k;
    this.pitch = Math.max(-1.45, Math.min(1.45, this.pitch));
  }

  update(dt) {
    this.look(dt);
    const i = this.input;
    if (this.mantle) {
      const m = this.mantle; m.t += dt / m.dur; const t = Math.min(1, m.t);
      const up = ease(Math.min(1, t / 0.6)), fw = ease(Math.max(0, (t - 0.35) / 0.65));
      this.pos.set(m.from.x + (m.to.x - m.from.x) * fw, m.from.y + (m.to.y - m.from.y) * up, m.from.z + (m.to.z - m.from.z) * fw);
      if (t >= 1) { this.mantle = null; this.onGround = true; this.vel.set(0, 0, 0); }
      this.syncCamera(dt);
      return;
    }

    // crouch (needs headroom to stand back up)
    if (i.down('KeyC') || i.down('ControlLeft')) this.crouching = true;
    else if (this.crouching && !this.blockedAt(this.pos.x, this.pos.y, this.pos.z, this.standH)) this.crouching = false;
    const th = this.crouching ? this.crouchH : this.standH;
    this.height += (th - this.height) * Math.min(1, dt * 12);

    const f = (i.down('KeyW') ? 1 : 0) - (i.down('KeyS') ? 1 : 0);
    const s = (i.down('KeyD') ? 1 : 0) - (i.down('KeyA') ? 1 : 0);
    this.sprinting = i.down('ShiftLeft') && f > 0 && !this.crouching;
    const speed = this.crouching ? 1.9 : this.sprinting ? 7.0 : 3.8;
    const sn = Math.sin(this.yaw), cs = Math.cos(this.yaw);
    let wx = -sn * f + cs * s, wz = -cs * f - sn * s;
    const len = Math.hypot(wx, wz); if (len > 0) { wx /= len; wz /= len; }
    const acc = this.onGround ? 14 : 2.5;
    this.vel.x += (wx * speed - this.vel.x) * Math.min(1, acc * dt);
    this.vel.z += (wz * speed - this.vel.z) * Math.min(1, acc * dt);

    if (i.pressed('Space')) {
      const dx = len > 0 ? wx : -sn, dz = len > 0 ? wz : -cs;
      if (!this.tryMantle(dx, dz) && this.onGround) { this.vel.y = JUMP; this.onGround = false; }
    } else if (i.down('Space') && !this.onGround && f > 0) {
      this.tryMantle(-sn, -cs);
    }

    this.vel.y = Math.max(-40, this.vel.y - GRAV * dt);
    this.moveAxis('x', this.vel.x * dt);
    this.moveAxis('z', this.vel.z * dt);
    this.moveY(this.vel.y * dt);
    this.moving = this.onGround && Math.hypot(this.vel.x, this.vel.z) > 0.5;
    this.syncCamera(dt);
  }

  moveAxis(axis, d) {
    if (d === 0) return;
    const p = this.pos, r = this.r;
    p[axis] += d;
    for (const c of colliders) {
      if (!overlaps(c, p.x - r, p.y + 0.01, p.z - r, p.x + r, p.y + this.height, p.z + r)) continue;
      const rise = c.max.y - p.y;
      if (rise > 0 && rise <= STEP && this.onGround && !this.blockedAt(p.x, c.max.y, p.z, this.height)) { p.y = c.max.y; continue; }
      p[axis] = d > 0 ? c.min[axis] - r - 0.001 : c.max[axis] + r + 0.001;
      this.vel[axis] = 0;
    }
  }

  moveY(d) {
    const p = this.pos, r = this.r;
    p.y += d;
    this.onGround = false;
    if (p.y <= 0) { p.y = 0; this.vel.y = 0; this.onGround = true; }
    for (const c of colliders) {
      if (!overlaps(c, p.x - r, p.y, p.z - r, p.x + r, p.y + this.height, p.z + r)) continue;
      if (d <= 0) { p.y = c.max.y; this.vel.y = 0; this.onGround = true; }
      else { p.y = c.min.y - this.height - 0.001; this.vel.y = 0; }
    }
    // stick to ground when walking down small steps
    if (!this.onGround && this.vel.y <= 0 && d > -0.2) {
      for (const c of colliders) if (overlaps(c, p.x - r, p.y - 0.06, p.z - r, p.x + r, p.y, p.z + r) && c.max.y <= p.y + 0.001) { this.onGround = true; break; }
    }
  }

  // Grab a ledge 0.5–2.1 m above the feet in the facing direction and climb onto it.
  tryMantle(dx, dz) {
    const p = this.pos;
    const px = p.x + dx * 0.55, pz = p.z + dz * 0.55;
    let best = null;
    for (const c of colliders) {
      if (!c.climb) continue;
      const rel = c.max.y - p.y;
      if (rel < 0.5 || rel > 2.1) continue;
      if (px < c.min.x - 0.05 || px > c.max.x + 0.05 || pz < c.min.z - 0.05 || pz > c.max.z + 0.05) continue;
      if (!best || c.max.y < best.max.y) best = c;
    }
    if (!best) return false;
    const tx = p.x + dx * 0.75, tz = p.z + dz * 0.75, ty = best.max.y;
    if (this.blockedAt(tx, ty, tz, this.crouchH)) return false;
    this.mantle = { t: 0, dur: 0.3 + (ty - p.y) * 0.12, from: p.clone(), to: new THREE.Vector3(tx, ty, tz) };
    this.vel.set(0, 0, 0);
    return true;
  }

  syncCamera(dt) {
    if (this.moving) this.bobT += dt * Math.hypot(this.vel.x, this.vel.z) * 1.7;
    const target = this.moving ? Math.sin(this.bobT) * 0.035 * (this.sprinting ? 1.6 : 1) : 0;
    this.bob += (target - this.bob) * Math.min(1, dt * 10);
    this.camera.position.set(this.pos.x, this.pos.y + this.height - 0.1 + this.bob, this.pos.z);
    this.camera.rotation.set(this.pitch, this.yaw, this.moving ? Math.sin(this.bobT * 0.5) * 0.004 : 0);
    const fov = this.sprinting && this.moving ? 80 : 72;
    if (Math.abs(this.camera.fov - fov) > 0.05) { this.camera.fov += (fov - this.camera.fov) * Math.min(1, dt * 6); this.camera.updateProjectionMatrix(); }
  }
}
