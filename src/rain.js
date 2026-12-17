// Rain: a box of line-segment streaks that follows the camera. Drops under a roof footprint
// (world.roofs: { x0, x1, z0, z1, y }) and below its height are collapsed, so void decks and the
// hawker centre stay dry. Hidden in 热读 automatically (Thermal hides all Line objects).
import * as THREE from 'three';

export class Rain {
  constructor(scene, roofs, { count = 6000, half = 24, wind = [1.2, 0.6] } = {}) {
    this.roofs = roofs; this.n = count; this.half = half; this.wx = wind[0]; this.wz = wind[1];
    this.d = new Float32Array(count * 4); // x, y, z, fall speed
    for (let i = 0; i < count; i++) this.respawn(i, 0, 0, 0, true);
    this.pos = new Float32Array(count * 6);
    const geo = new THREE.BufferGeometry();
    this.attr = new THREE.BufferAttribute(this.pos, 3).setUsage(THREE.DynamicDrawUsage);
    geo.setAttribute('position', this.attr);
    const mat = new THREE.LineBasicMaterial({ color: 0x9fb2cc, transparent: true, opacity: 0.3, depthWrite: false });
    this.lines = new THREE.LineSegments(geo, mat);
    this.lines.frustumCulled = false;
    this.lines.raycast = () => {}; // keep the 热读 crosshair ray from testing thousands of segments
    scene.add(this.lines);
  }

  respawn(i, cx, cy, cz, anyHeight) {
    const d = this.d, k = i * 4, H = this.half;
    d[k] = cx + (Math.random() * 2 - 1) * H;
    d[k + 1] = anyHeight ? Math.random() * 20 : cy + 9 + Math.random() * 7;
    d[k + 2] = cz + (Math.random() * 2 - 1) * H;
    d[k + 3] = 9 + Math.random() * 4;
  }

  roofAbove(x, y, z) {
    for (const r of this.roofs) if (x > r.x0 && x < r.x1 && z > r.z0 && z < r.z1 && y < r.y) return r;
    return null;
  }

  // 0 = in the open, 1 = under a roof (for the audio mix)
  shelter(p) { return this.roofAbove(p.x, p.y + 1.5, p.z) ? 1 : 0; }

  update(dt, camera) {
    const c = camera.position, d = this.d, P = this.pos, H = this.half, H2 = H * 2, e = 0.045;
    const floor = Math.max(0, c.y - 9);
    for (let i = 0; i < this.n; i++) {
      const k = i * 4;
      let x = d[k] + this.wx * dt, y = d[k + 1] - d[k + 3] * dt, z = d[k + 2] + this.wz * dt;
      if (x - c.x > H) x -= H2; else if (x - c.x < -H) x += H2;
      if (z - c.z > H) z -= H2; else if (z - c.z < -H) z += H2;
      d[k] = x; d[k + 1] = y; d[k + 2] = z;
      if (y < floor) { this.respawn(i, c.x, c.y, c.z, false); x = d[k]; y = d[k + 1]; z = d[k + 2]; }
      const j = i * 6, v = d[k + 3];
      P[j] = x; P[j + 1] = y; P[j + 2] = z;
      if (this.roofAbove(x, y, z)) { P[j + 3] = x; P[j + 4] = y; P[j + 5] = z; continue; }
      P[j + 3] = x - this.wx * e; P[j + 4] = y + v * e; P[j + 5] = z - this.wz * e;
    }
    this.attr.needsUpdate = true;
  }
}
