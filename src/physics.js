// Axis-aligned box colliders shared by the player, robots and line-of-sight checks.
import * as THREE from 'three';

export const colliders = [];
const _b = new THREE.Box3();

// occluder: blocks robot sight. climb: can be mantled onto.
export function addBox(x0, y0, z0, x1, y1, z1, o = {}) {
  const c = { min: { x: x0, y: y0, z: z0 }, max: { x: x1, y: y1, z: z1 }, occluder: o.occluder !== false, climb: o.climb !== false };
  colliders.push(c);
  return c;
}

export function addMeshCollider(mesh, o = {}) {
  mesh.updateWorldMatrix(true, false);
  _b.setFromObject(mesh);
  return addBox(_b.min.x, _b.min.y, _b.min.z, _b.max.x, _b.max.y, _b.max.z, o);
}

export function overlaps(c, x0, y0, z0, x1, y1, z1) {
  return c.min.x < x1 && c.max.x > x0 && c.min.y < y1 && c.max.y > y0 && c.min.z < z1 && c.max.z > z0;
}

// Slab test of the segment a + t*d (t in 0..1) against one box, without allocating.
function segHit(c, ax, ay, az, dx, dy, dz) {
  let t0 = 0, t1 = 1, ta, tb, t;
  if (Math.abs(dx) < 1e-9) { if (ax < c.min.x || ax > c.max.x) return false; }
  else { ta = (c.min.x - ax) / dx; tb = (c.max.x - ax) / dx; if (ta > tb) { t = ta; ta = tb; tb = t; } if (ta > t0) t0 = ta; if (tb < t1) t1 = tb; if (t0 > t1) return false; }
  if (Math.abs(dy) < 1e-9) { if (ay < c.min.y || ay > c.max.y) return false; }
  else { ta = (c.min.y - ay) / dy; tb = (c.max.y - ay) / dy; if (ta > tb) { t = ta; ta = tb; tb = t; } if (ta > t0) t0 = ta; if (tb < t1) t1 = tb; if (t0 > t1) return false; }
  if (Math.abs(dz) < 1e-9) { if (az < c.min.z || az > c.max.z) return false; }
  else { ta = (c.min.z - az) / dz; tb = (c.max.z - az) / dz; if (ta > tb) { t = ta; ta = tb; tb = t; } if (ta > t0) t0 = ta; if (tb < t1) t1 = tb; if (t0 > t1) return false; }
  return true;
}

export function segmentBlocked(a, b) {
  const dx = b.x - a.x, dy = b.y - a.y, dz = b.z - a.z;
  for (const c of colliders) if (c.occluder && segHit(c, a.x, a.y, a.z, dx, dy, dz)) return true;
  return false;
}
