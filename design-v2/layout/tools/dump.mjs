import * as THREE from './three.mjs';
import { log } from './physics.mjs';
import { buildWorld } from './world.js';
import fs from 'fs';
const scene = new THREE.Scene();
const W = buildWorld(scene);
const matInfo = m => { if (Array.isArray(m)) return m.map(matInfo); if (!m) return null;
  return { kind: m.kind, hex: m.color && m.color.hex !== undefined ? m.color.hex : null, k: m.color ? m.color.k : 1, rough: m.roughness ?? null, metal: m.metalness ?? null, map: m.map ? (m.map.tex ? m.map : 'tex') : null, emissiveMap: !!m.emissiveMap, transparent: !!m.transparent, opacity: m.opacity ?? null }; };
const ser = (o, depth = 0) => {
  const r = { kind: o.kind, line: o.line, pos: [o.position.x, o.position.y, o.position.z], rot: [o.rotation.x, o.rotation.y, o.rotation.z], scale: [o.scale.x, o.scale.y, o.scale.z], temp: o.userData.temp ?? null, noFog: !!o.userData.noFog, isStack: !!o.userData.isStack, hasTempAt: !!o.userData.tempAt };
  if (o.geometry) { r.geo = { type: o.geometry.type, params: o.geometry.params, offset: o.geometry.offset, flat: o.geometry.flat }; r.mat = matInfo(o.material); }
  if (o.kind === 'InstancedMesh') { r.count = o.count; r.inst = o.matrices; }
  if (o.kind === 'PointLight') Object.assign(r, { color: o.color, intensity: o.intensity, distance: o.distance, decay: o.decay });
  if (o.kind === 'Group') r.children = o.children.map(c => ser(c, depth + 1));
  r.id = o._id; return r; };
const id = new Map(); let n = 0;
const tag = o => { o._id = n++; id.set(o._id, o); o.children.forEach(tag); };
tag(scene);
const top = scene.children.map(c => ser(c));
const idOf = o => o._id;
const colliders = log.map(e => e.kind === 'addBox' ? { src: 'addBox', line: e.line, min: e.min, max: e.max, opts: e.opts } : { src: 'meshCollider', line: e.line, mesh: idOf(e.mesh), opts: e.opts });
const blinkers = W.blinkers.map(b => ({ mesh: idOf(b.m), period: b.period, duty: b.duty, phase: b.phase ?? 0 }));
const flicker = W.flicker.map(f => idOf(f));
fs.writeFileSync(process.argv[2], JSON.stringify({ top, colliders, blinkers, flicker, roofs: W.roofs, stacks: W.stacks.map(idOf), sea: idOf(W.sea) }, null, 1));
console.log('top', top.length, 'colliders', colliders.length, 'blinkers', blinkers.length, 'roofs', W.roofs.length);
