// Minimal recording mock of the THREE API surface that world.js uses (extraction tooling only).
const mkStack = () => { const o = {}; Error.captureStackTrace(o); return o.stack; };
function worldLine(stack) {
  const HELP = new Set(['add', 'box', 'plane', 'flat', 'point']);
  const out = [];
  for (const l of stack.split('\n')) {
    const m = l.match(/at (?:(\S+) \()?file:\/\/\/.*\/world\.js:(\d+):\d+/);
    if (!m) continue;
    const fn = m[1] || '<anon>';
    if (HELP.has(fn)) continue;
    out.push([fn.replace(/^.*\./, ''), +m[2]]);
  }
  return out;
}
class V3 { constructor(x = 0, y = 0, z = 0) { this.x = x; this.y = y; this.z = z; } set(x, y, z) { this.x = x; this.y = y; this.z = z; return this; } setScalar(s) { return this.set(s, s, s); } }
class Euler { constructor() { this.x = 0; this.y = 0; this.z = 0; } }
class Obj {
  constructor() { this.position = new V3(); this.rotation = new Euler(); this.scale = new V3(1, 1, 1); this.children = []; this.userData = {}; this.parent = null; this.visible = true; this.line = worldLine(mkStack()); }
  add(c) { c.parent = this; this.children.push(c); return this; }
}
export class Scene extends Obj { constructor() { super(); this.isScene = true; } }
export class Group extends Obj { constructor() { super(); this.kind = 'Group'; } }
export class Mesh extends Obj { constructor(geo, mat) { super(); this.kind = 'Mesh'; this.geometry = geo; this.material = mat; } }
export class InstancedMesh extends Obj {
  constructor(geo, mat, count) { super(); this.kind = 'InstancedMesh'; this.geometry = geo; this.material = mat; this.count = count; this.matrices = new Array(count).fill(null); }
  setMatrixAt(i, m) { this.matrices[i] = { p: [...m.p], ry: m.ry }; }
}
export class PointLight extends Obj { constructor(color, intensity, distance, decay) { super(); this.kind = 'PointLight'; this.color = color; this.intensity = intensity; this.distance = distance; this.decay = decay; } }
export class Matrix4 {
  constructor() { this.p = [0, 0, 0]; this.ry = 0; }
  makeTranslation(x, y, z) { this.p = [x, y, z]; this.ry = 0; return this; }
  makeRotationY(a) { this.ry = a; this.p = [0, 0, 0]; return this; }
  setPosition(x, y, z) { this.p = [x, y, z]; return this; }
}
class Geo { constructor(type, params) { this.type = type; this.params = params; this.offset = [0, 0, 0]; this.flat = false; }
  rotateX() { this.flat = true; return this; } translate(x, y, z) { this.offset = [x, y, z]; return this; } }
export class BoxGeometry extends Geo { constructor(w, h, d) { super('box', { w, h, d }); } }
export class PlaneGeometry extends Geo { constructor(w, h, ws = 1, hs = 1) { super('plane', { w, h }); const n = (ws + 1) * (hs + 1);
  this.attributes = { position: { count: n, getX: () => 0, getZ: () => 0 } }; } setAttribute() {} }
export class CylinderGeometry extends Geo { constructor(rt, rb, h, seg) { super('cylinder', { rt, rb, h, seg }); } }
export class SphereGeometry extends Geo { constructor(r, ws, hs) { super('sphere', { r }); } }
export class TorusGeometry extends Geo { constructor(R, r) { super('torus', { R, r }); } }
export class CapsuleGeometry extends Geo { constructor(r, l) { super('capsule', { r, l }); } }
export class Color { constructor() { this.r = 0; this.g = 0; this.b = 0; } multiplyScalar() { return this; } setScalar() { return this; } }
class Mat { constructor(kind, p = {}) { this.kind = kind; Object.assign(this, p); this.color = new Color(); this.color.hex = p.color; this.color.k = 1; this.color.multiplyScalar = k => { this.color.k *= k; return this.color; }; this.color.setScalar = k => { this.color.k = k; return this.color; }; } }
export class MeshStandardMaterial extends Mat { constructor(p) { super('standard', p); } }
export class MeshBasicMaterial extends Mat { constructor(p) { super('basic', p); } }
export class ShaderMaterial extends Mat { constructor(p) { super('shader', {}); } }
export class BufferAttribute { constructor() {} }
export const DoubleSide = 2, BackSide = 1, RepeatWrapping = 1000;
export const rec = o => o;
export { V3 as Vector3 };
