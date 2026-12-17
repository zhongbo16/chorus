// Layout loader: builds a scene from any file in the nanbu layout schema (nanbu_ch0.schema.json),
// e.g. data/nanbu_ch1_draft.json or nanbu_ch0.json. New module for the ch1 white-box (not in the ch0 prototype).
//
// What it returns besides the meshes:
//   spawn, reads, talks, looks (keyed by `key`), robots (spawn + path, with floor height), lifts
//   (lift_gate markers paired by role), heat markers, lights (fed into a fixed-size pool), byId, stats.
// Conventions (README.md of the layout): pos = geometric centre, size = full extent before rotation,
// horizontal planes are [w, 0, d], rot_* in radians (Euler XYZ), temp_c = thermal temperature.
// Loader rules that the schema does not state (listed in DATA_ISSUES.md / README.md):
//   * a horizontal `ground` plane above y = 0.01 gets a thin walkable slab collider under it
//     (ch0 only had ground at y = 0, where the player controller clamps to the ground).
//   * `scatter` with scatter.per_instance_of = <instanced_prop id> becomes one Points cloud (status LEDs),
//     one point per instance of that prop, coloured by the `states` mix with a seeded RNG.
//   * a `marker` that carries temp_c and sits at the same pos as a prop is a heat source for that prop
//     (switched on by `active_from_clock`, if present).
import * as THREE from 'three';
import { addBox } from './physics.js';
import { screenTexture, rng, FONT } from './textures.js';

const v3 = a => new THREE.Vector3(a[0], a[1], a[2]);
const MAT_COLOR = {
  concrete: '#9aa3ad', concrete_dark: '#4a4f58', metal: '#8a929c', dark_metal: '#3b4048', tile_floor: '#2b2e33',
  asphalt: '#16171d', paver: '#2c2d33', pillar: '#5d6470', rail: '#7c838e', plastic_white: '#dfe4e8', table_top: '#6a5a48',
  leaf: '#1f4a2c', trunk: '#3a2c22', white: '#f2f2ee', fence_mesh: '#6c737d', puddle: '#0d1118', sea_water: '#04080f',
  glass: '#9fc4d6', poster: '#e9e4d8', plastic: '#d96a8a', figure_clothes: '#4c5560', hdb_facade_windows: '#5a6378',
};

function colorOf(e) {
  if (e.color) return e.color;
  const m = e.material || '';
  if (m.startsWith('solid_')) return '#' + m.slice(6);
  return MAT_COLOR[m] || '#7d8590';
}

function signTexture(e) {
  const [w, h] = e.size || [1, 0.3];
  const W = 512, H = Math.max(64, Math.min(1024, Math.round(512 * (h || 0.3) / (w || 1))));
  const lines = e.text || [];
  if (e.material === 'sign_painted') { // marker-pen handwriting on a nameplate: no frame, dark ink
    const c = document.createElement('canvas'); c.width = W; c.height = H;
    const g = c.getContext('2d'); g.fillStyle = '#c8ccd2'; g.fillRect(0, 0, W, H);
    g.fillStyle = '#1b2a6b'; g.textAlign = 'center'; g.textBaseline = 'middle';
    g.font = `italic 600 ${Math.floor(H * 0.7)}px ${FONT}`; g.fillText(lines.join(' '), W / 2, H / 2);
    const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; return t;
  }
  const s = Math.max(14, Math.min(64, Math.floor((H - 40) / Math.max(1, lines.length) / 1.5)));
  return screenTexture(lines.map((t, i) => ({ t, s, b: i === 0, c: e.material === 'sign_neon' ? '#ff9fd0' : '#dfe6ee' })), { w: W, h: H, pad: 16 });
}

function geometryFor(shape, size) {
  const [sx, sy, sz] = size || [1, 1, 1];
  switch (shape) {
    case 'plane': return sy === 0 ? new THREE.PlaneGeometry(sx || 0.01, sz || 0.01).rotateX(-Math.PI / 2) : new THREE.PlaneGeometry(sx || 0.01, sy || 0.01);
    case 'sphere': return new THREE.SphereGeometry(Math.max(sx, sy, sz) / 2, 20, 14);
    case 'cylinder': return new THREE.CylinderGeometry(sx / 2, sx / 2, sy, 20);
    case 'torus': { const tube = Math.max(0.005, Math.min(sx, sy, sz) / 2); return new THREE.TorusGeometry(Math.max(0.01, sx / 2 - tube), tube, 8, 24); }
    case 'capsule': { const r = Math.min(sx, sz) / 2; return new THREE.CapsuleGeometry(r, Math.max(0, sy - 2 * r), 4, 10); }
    default: return new THREE.BoxGeometry(sx || 0.01, sy || 0.01, sz || 0.01);
  }
}

export function buildLayout(data, scene, opts = {}) {
  const addCollider = opts.addCollider ?? ((x0, y0, z0, x1, y1, z1, o) => addBox(x0, y0, z0, x1, y1, z1, o));
  const clock = opts.clock ?? (() => Infinity);
  const L = {
    meta: data.meta || {}, root: new THREE.Group(), byId: new Map(), entities: data.entities || [],
    spawn: null, reads: {}, talks: {}, looks: {}, robots: [], lifts: [], heat: [], lights: [], markers: {}, figures: {},
    stats: { entities: 0, meshes: 0, instanced: 0, instances: 0, points: 0, colliders: 0, lights: 0, skipped: {} },
    warnings: [],
  };
  L.root.name = 'layout:' + (L.meta.chapter || '?');
  scene.add(L.root);
  const mats = new Map();
  const matFor = (e, override) => {
    const col = override || colorOf(e);
    const glass = e.material === 'glass' || e.transparent;
    const sign = e.type === 'sign' && e.text;
    const key = sign ? null : [col, !!e.emissive, e.emissive_gain, glass, e.no_fog, e.type === 'sky'].join('|');
    if (key && mats.has(key)) return mats.get(key);
    let m;
    if (sign) m = new THREE.MeshBasicMaterial({ map: signTexture(e), side: THREE.DoubleSide, toneMapped: false });
    else if (e.type === 'sky') m = new THREE.MeshBasicMaterial({ color: col === '#7d8590' ? '#0a0d1c' : col, side: THREE.BackSide, fog: false });
    else if (e.emissive) m = new THREE.MeshBasicMaterial({ color: new THREE.Color(col).multiplyScalar(e.emissive_gain ?? 1.4), toneMapped: false, fog: !e.no_fog });
    else if (glass) m = new THREE.MeshStandardMaterial({ color: col, transparent: true, opacity: 0.22, roughness: 0.1, metalness: 0.1, depthWrite: false, side: THREE.DoubleSide });
    else m = new THREE.MeshStandardMaterial({ color: col, roughness: 0.78, metalness: /metal/.test(e.material || '') ? 0.35 : 0.05, side: e.shape === 'plane' ? THREE.DoubleSide : THREE.FrontSide, fog: !e.no_fog });
    if (key) mats.set(key, m);
    return m;
  };
  const collide = (o, e, box3) => {
    const b = box3 || new THREE.Box3().setFromObject(o);
    addCollider(b.min.x, b.min.y, b.min.z, b.max.x, b.max.y, b.max.z, { climb: e.collide?.climb !== false, occluder: e.collide?.occluder !== false });
    L.stats.colliders++;
  };
  const place = (o, e) => {
    o.position.copy(v3(e.pos));
    o.rotation.set(e.rot_x || 0, e.rot_y || 0, e.rot_z || 0);
  };
  const tag = (o, e) => {
    o.name = e.id; o.userData.id = e.id;
    if (e.temp_c !== undefined) o.userData.temp = e.temp_c;
    if (e.no_fog) o.userData.noFog = true;
    L.byId.set(e.id, o); L.root.add(o);
    return o;
  };
  const partsGroup = (e) => {
    const g = new THREE.Group();
    for (const p of e.parts || []) {
      const m = new THREE.Mesh(geometryFor(p.shape, p.size), matFor({ ...e, type: 'part', text: null, emissive: false }, p.color));
      m.position.copy(v3(p.pos)); m.rotation.set(p.rot_x || 0, p.rot_y || 0, p.rot_z || 0);
      m.userData.temp = p.temp_c ?? e.temp_c; g.add(m); L.stats.meshes++;
    }
    return g;
  };

  // first pass: instanced props (scatter can refer to them)
  const instSrc = new Map();
  for (const e of L.entities) if (e.type === 'instanced_prop') instSrc.set(e.id, e);

  for (const e of L.entities) {
    L.stats.entities++;
    try {
      switch (e.type) {
        case 'ground': case 'prop': case 'building': case 'sign': case 'sky': case 'sea': {
          let o;
          if (e.shape === 'group' || (e.parts && e.shape !== 'figure')) { o = partsGroup(e); place(o, e); }
          else { o = new THREE.Mesh(geometryFor(e.shape, e.size), matFor(e)); place(o, e); L.stats.meshes++; }
          tag(o, e);
          if (e.type === 'sea' && e.temp_field) o.userData.temp = e.temp_field.base_c;
          if (e.blink) o.userData.blink = e.blink;
          if (e.collide) collide(o, e);
          else if (e.type === 'ground' && e.shape === 'plane' && (e.size?.[1] ?? 0) === 0 && e.pos[1] > 0.01) {
            // walkable slab for an upper floor (see header)
            const [sx, , sz] = e.size, [x, y, z] = e.pos;
            addCollider(x - sx / 2, y - 0.3, z - sz / 2, x + sx / 2, y, z + sz / 2, { climb: false, occluder: false });
            L.stats.colliders++;
          }
          break;
        }
        case 'collider': {
          const [sx, sy, sz] = e.size, [x, y, z] = e.pos;
          addCollider(x - sx / 2, y - sy / 2, z - sz / 2, x + sx / 2, y + sy / 2, z + sz / 2, { climb: e.collide?.climb !== false, occluder: e.collide?.occluder !== false });
          L.stats.colliders++;
          break;
        }
        case 'instanced_prop': {
          const insts = e.instances || [];
          const im = new THREE.InstancedMesh(geometryFor(e.shape, e.size), matFor(e), insts.length);
          const m4 = new THREE.Matrix4(), q = new THREE.Quaternion(), one = new THREE.Vector3(1, 1, 1), up = new THREE.Vector3(0, 1, 0);
          insts.forEach((it, i) => {
            q.setFromAxisAngle(up, it.rot_y || 0);
            im.setMatrixAt(i, m4.compose(v3(it.pos), q, one));
            if (e.collide) { const [sx, sy, sz] = e.size, [x, y, z] = it.pos; addCollider(x - sx / 2, y - sy / 2, z - sz / 2, x + sx / 2, y + sy / 2, z + sz / 2, { climb: e.collide.climb !== false, occluder: e.collide.occluder !== false }); L.stats.colliders++; }
          });
          im.instanceMatrix.needsUpdate = true; im.computeBoundingSphere(); im.computeBoundingBox?.();
          tag(im, e);
          if (e.count !== undefined && e.count !== insts.length) L.warnings.push(`${e.id}: count ${e.count} != ${insts.length} instances`);
          L.stats.instanced++; L.stats.instances += insts.length;
          break;
        }
        case 'scatter': {
          const sc = e.scatter || {}, R = rng(sc.seed ?? 1);
          const src = sc.per_instance_of ? instSrc.get(sc.per_instance_of) : null;
          if (src) { // status LEDs: one point per instance of the referenced prop, on its front face
            const n = src.instances.length, pos = new Float32Array(n * 3), col = new Float32Array(n * 3);
            const states = Object.entries(sc.states || { on: 1 });
            const palette = { amber_in_liquidation: '#ffb347', green_active: '#47ff8a', dark_deregistered: null };
            const c = new THREE.Color();
            let k = 0;
            src.instances.forEach((it, i) => {
              let r = R(), s = states[states.length - 1][0];
              for (const [name, p] of states) { if (r < p) { s = name; break; } r -= p; }
              const hex = name2col(palette, s);
              const ry = it.rot_y || 0, off = (src.size?.[2] ?? 0.04) / 2 + 0.004;
              pos[k * 3] = it.pos[0] + 0.07; pos[k * 3 + 1] = it.pos[1] - 0.1; pos[k * 3 + 2] = it.pos[2] + Math.cos(ry) * off;
              if (hex) { c.set(hex); col[k * 3] = c.r * 2; col[k * 3 + 1] = c.g * 2; col[k * 3 + 2] = c.b * 2; k++; }
            });
            const g = new THREE.BufferGeometry();
            g.setAttribute('position', new THREE.BufferAttribute(pos.slice(0, k * 3), 3));
            g.setAttribute('color', new THREE.BufferAttribute(col.slice(0, k * 3), 3));
            const pts = new THREE.Points(g, new THREE.PointsMaterial({ size: 0.022, vertexColors: true, toneMapped: false }));
            pts.raycast = () => {}; // never picked by the 热读 crosshair (the LEDs have no temperature of their own)
            tag(pts, e); pts.userData.temp = src.temp_c; L.stats.points += k;
            if (e.count !== undefined && e.count !== n) L.warnings.push(`${e.id}: count ${e.count} != ${n} instances of ${src.id}`);
          } else { // generic random scatter (ch0 puddles): flat patches in the given ranges
            const n = e.count || 0, xr = sc.x_range || [e.pos[0] - 1, e.pos[0] + 1], zr = sc.z_range || [e.pos[2] - 1, e.pos[2] + 1];
            const wr = sc.w_range || [1, 1], dr = sc.d_range || [1, 1];
            const im = new THREE.InstancedMesh(new THREE.PlaneGeometry(1, 1).rotateX(-Math.PI / 2), matFor(e), n);
            const m4 = new THREE.Matrix4();
            for (let i = 0; i < n; i++) {
              const lerp = (a, t) => a[0] + (a[1] - a[0]) * t;
              m4.makeRotationY(R() * Math.PI).scale(new THREE.Vector3(lerp(wr, R()), 1, lerp(dr, R()))).setPosition(lerp(xr, R()), e.pos[1], lerp(zr, R()));
              im.setMatrixAt(i, m4);
            }
            im.instanceMatrix.needsUpdate = true; im.computeBoundingSphere();
            tag(im, e); L.stats.instanced++; L.stats.instances += n;
          }
          break;
        }
        case 'figure': {
          const g = partsGroup(e); place(g, e); tag(g, e); L.figures[e.id] = g;
          break;
        }
        case 'light': {
          const l = e.light || {};
          L.lights.push({ id: e.id, pos: v3(e.pos), color: new THREE.Color(l.color || '#ffffff'), intensity: l.intensity ?? 10, distance: l.distance_m ?? 10, decay: l.decay ?? 1.7 });
          L.stats.lights++;
          break;
        }
        case 'player_spawn': L.spawn = { x: e.pos[0], y: e.pos[1], z: e.pos[2], yaw: e.yaw_rad ?? 0 }; break;
        case 'reading_point':
          L.reads[e.key] = { id: e.id, key: e.key, name: e.name, pos: v3(e.pos), r: e.interact_radius_m ?? 2.0, hold: e.hold_s, heat: e.brain_heat, check: e.check_pos, objective: e.objective, anchor: e.anchor };
          break;
        case 'talk_point':
          L.talks[e.key] = { id: e.id, key: e.key, who: e.who, pos: v3(e.pos), r: e.radius_m ?? 2.4, lines: e.lines, anchor: e.anchor };
          break;
        case 'look_point':
          L.looks[e.key] = { id: e.id, key: e.key, label: e.label, pos: v3(e.pos), r: e.radius_m ?? 3, text: e.look_text, yao: e.yao, seg: e.seg_x, anchor: e.anchor, targets: e.targets };
          break;
        case 'robot_spawn': {
          const path = L.entities.find(p => p.id === e.path_ref);
          const pts = path ? path.points.map(p => p.look_yaw_rad !== undefined ? [p.pos[0], p.pos[2], p.look_yaw_rad] : [p.pos[0], p.pos[2]]) : [[e.pos[0], e.pos[2]]];
          if (!path) L.warnings.push(`${e.id}: path_ref ${e.path_ref} missing`);
          L.robots.push({ id: e.id, key: (e.role || '').replace(/^robot_/, ''), type: e.robot_type, name: e.robot_name, y: e.pos[1], path: pts, sentry: !!e.sentry, scan: e.scan_amp_rad ?? 0, yaw: e.yaw_rad ?? 0 });
          break;
        }
        case 'waypoint_path': break; // consumed by robot_spawn
        case 'marker': {
          L.markers[e.id] = e;
          if (e.role === 'lift_gate') L.lifts.push({ id: e.id, pos: v3(e.pos), label: e.label, r: e.interact_radius_m ?? 2.0, yaw: e.exit_yaw_rad });
          if (e.temp_c !== undefined) L.heat.push(e);
          break;
        }
        case 'roof': L.stats.skipped.roof = (L.stats.skipped.roof || 0) + 1; break; // rain shelter; no rain indoors
        default:
          L.stats.skipped[e.type] = (L.stats.skipped[e.type] || 0) + 1;
          L.warnings.push(`unknown entity type ${e.type} (${e.id})`);
      }
    } catch (err) {
      L.warnings.push(`${e.id}: ${err.message}`);
      throw err;
    }
  }

  // heat sources: a marker with temp_c on top of a prop makes that prop's temperature follow the clock
  for (const h of L.heat) {
    const target = L.entities.find(p => p.id !== h.id && (p.type === 'prop' || p.type === 'sign') && p.size && p.shape === 'box' && p.pos.every((v, i) => Math.abs(v - h.pos[i]) < 0.01));
    const o = target && L.byId.get(target.id);
    if (!o) { L.warnings.push(`${h.id}: no prop at its position to heat`); continue; }
    const base = o.userData.temp ?? 28, from = h.active_from_clock ? hhmm(h.active_from_clock) : -Infinity;
    o.userData.tempFn = () => (clock() >= from ? h.temp_c : base);
    h.target = target.id;
  }
  // lifts pair by role across levels (schema gap: no lift type)
  for (const a of L.lifts) a.to = L.lifts.find(b => b !== a && Math.abs(b.pos.y - a.pos.y) > 2) || null;
  if (!L.spawn) L.warnings.push('no player_spawn');
  return L;
}

function name2col(pal, s) { return s in pal ? pal[s] : '#ffb347'; }
export function hhmm(s) { const [h, m] = String(s).split(':').map(Number); return h * 3600 + m * 60; }

// A fixed pool of point lights moved to the N layout lights nearest the camera, so the shader's light
// count never changes (41 point lights in one forward pass would be slow, and toggling them recompiles).
export class LightPool {
  constructor(scene, lights, n = 8) {
    this.lights = lights; this.pool = [];
    for (let i = 0; i < Math.min(n, lights.length); i++) { const p = new THREE.PointLight(0xffffff, 0, 10, 1.7); scene.add(p); this.pool.push(p); }
    this.t = 0;
  }
  update(cam, force) {
    if (!force && (this.t++ % 10)) return;
    const d = this.lights.map(l => [l, l.pos.distanceToSquared(cam) + (Math.abs(l.pos.y - cam.y) > 4 ? 1e6 : 0)]).sort((a, b) => a[1] - b[1]);
    this.pool.forEach((p, i) => { const l = d[i][0]; p.position.copy(l.pos); p.color.copy(l.color); p.intensity = l.intensity; p.distance = l.distance; p.decay = l.decay; });
  }
}
