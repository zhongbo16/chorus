// 南埠·东堤 one block, 2045, night, rain. North (-Z) is the strait; 北岸 glows on the far shore.
// Layout (metres): seawall z=-50 · promenade -50..-40 · coastal road -40..-30 · hawker centre x-2..10 z-22..-6
// Blk 47 (home) x-52..-8 z-1..11 · causeway x30..44 heading north · cable enclosure x46..53 z-50..-44.5
import * as THREE from 'three';
import { addBox, addMeshCollider } from './physics.js';
import * as TX from './textures.js';

export const POS = {
  spawn: { x: -26, y: 0, z: 2, yaw: -0.45 },
  terminal: new THREE.Vector3(1.2, 1.35, -20.9),
  cabinet: new THREE.Vector3(50.5, 1.1, -48.75),
  buoyPort: new THREE.Vector3(-28, 1.15, -49.4),
  tan: new THREE.Vector3(-1.15, 1.5, -19.8),
  faiz: new THREE.Vector3(22.5, 1.4, -28.3),
  auntie: new THREE.Vector3(-19, 1.0, 6.2),
  board: new THREE.Vector3(-12, 2.3, -41.2),
  sign: new THREE.Vector3(-0.02, 2.55, -19.8),
  hoarding: new THREE.Vector3(0, 1.6, 69.8),
  wake: new THREE.Vector3(-41, 1.2, 8.0),
  plant: new THREE.Vector3(-250, 60, -1200),
  westDC: new THREE.Vector3(-520, 40, -1190),
  eastDC: new THREE.Vector3(430, 40, -1190),
};

// Strait surface temperature (°C). The plume comes out of 北岸 next to the "desalination plant"
// and drifts east with the tide; the 南埠 side reads normal, which is why the public average looks fine.
export function seaTemp(x, z) {
  const sx = -250, sz = -1165, ex = 250, ez = -980;
  const vx = ex - sx, vz = ez - sz, L2 = vx * vx + vz * vz;
  let s = ((x - sx) * vx + (z - sz) * vz) / L2;
  const sRaw = s; s = Math.max(0, Math.min(1, s));
  const cx = sx + vx * s, cz = sz + vz * s, d = Math.hypot(x - cx, z - cz);
  const w = 30 + 170 * s;
  let warm = 8 * Math.exp(-1.6 * s) * Math.exp(-((d / w) ** 2));
  if (sRaw < 0) warm *= Math.exp(sRaw * 12);
  return 30.2 + warm;
}

export function buildWorld(scene) {
  const W = { roofs: [], blinkers: [], flicker: [], sea: null };
  const std = (color, roughness = 0.85, metalness = 0, extra = {}) => new THREE.MeshStandardMaterial({ color, roughness, metalness, ...extra });
  const glow = (color, k = 1, extra = {}) => { const m = new THREE.MeshBasicMaterial({ color, toneMapped: false, ...extra }); m.color.multiplyScalar(k); return m; };
  const M = {
    asphalt: std(0x16171d, 0.3, 0.3),
    paver: std(0x2c2d33, 0.42, 0.15),
    tileFloor: std(0x5b5f68, 0.5, 0.05),
    concrete: std(0x575c68, 0.9),
    concreteDark: std(0x34373f, 0.9),
    pillar: std(0x8e93a0, 0.8),
    metal: std(0x8a929e, 0.4, 0.7),
    darkMetal: std(0x2b2f36, 0.5, 0.6),
    rail: std(0x7c8592, 0.45, 0.7),
    plasticW: std(0xd8dde4, 0.6),
    tableTop: std(0xcfd2d6, 0.35, 0.05),
    leaf: std(0x163322, 0.9),
    trunk: std(0x4a3a2c, 0.9),
    white: std(0xe8e8e8, 0.7),
    fence: std(0x9aa3ad, 0.5, 0.6, { transparent: true, opacity: 0.28, side: THREE.DoubleSide, depthWrite: false }),
    puddle: std(0x07080c, 0.04, 0.9),
    sea: std(0x04080f, 0.1, 0.65),
  };

  function add(geo, mat, x, y, z, temp = 28, parent = scene) { const m = new THREE.Mesh(geo, mat); m.position.set(x, y, z); m.userData.temp = temp; parent.add(m); return m; }
  function box(w, h, d, mat, x, y, z, o = {}) {
    const m = add(new THREE.BoxGeometry(w, h, d), mat, x, y + h / 2, z, o.temp ?? 28, o.parent);
    if (o.collide !== false) addMeshCollider(m, o);
    return m;
  }
  function plane(w, h, mat, x, y, z, ry = 0, temp = 28) { const m = add(new THREE.PlaneGeometry(w, h), mat, x, y, z, temp); m.rotation.y = ry; return m; }
  function flat(w, d, mat, x, y, z, temp = 28) { const m = add(new THREE.PlaneGeometry(w, d), mat, x, y, z, temp); m.rotation.x = -Math.PI / 2; return m; }
  function point(color, intensity, dist, x, y, z) { const l = new THREE.PointLight(color, intensity, dist, 1.7); l.position.set(x, y, z); scene.add(l); return l; }
  function signMat(tex, k = 1.25) { const m = new THREE.MeshBasicMaterial({ map: tex, toneMapped: false }); m.color.setScalar(k); return m; }

  // ---------------- sky ----------------
  const sky = add(new THREE.SphereGeometry(2600, 32, 16), new THREE.ShaderMaterial({
    side: THREE.BackSide, depthWrite: false, fog: false,
    vertexShader: 'varying vec3 vP; void main(){ vP = normalize(position); gl_Position = projectionMatrix * modelViewMatrix * vec4(position,1.0); }',
    fragmentShader: `varying vec3 vP; void main(){
      float h = clamp(vP.y, 0.0, 1.0);
      vec3 top = vec3(0.006,0.007,0.02);
      vec3 hor = vec3(0.05,0.04,0.08);
      float north = smoothstep(0.1, 1.0, -vP.z);
      hor = mix(hor, vec3(0.22,0.09,0.16), north * 0.85);
      float g = pow(1.0 - h, 7.0);
      gl_FragColor = vec4(mix(top, hor, g), 1.0); }`,
  }), 0, 0, 0, -20);
  sky.userData.noFog = true;

  // ---------------- ground, roads ----------------
  flat(420, 300, M.asphalt, 0, 0, 100, 31);
  flat(420, 10, M.paver, 0, 0.004, -45, 30.5);                    // promenade
  box(82, 0.12, 3, M.paver, -29, 0, -28.5, { temp: 30 });            // sidewalk west of N-S road
  box(55, 0.12, 3, M.paver, 47.5, 0, -28.5, { temp: 30 });           // sidewalk east
  const dashGeo = new THREE.BoxGeometry(3, 0.01, 0.14), dashMat = glow(0xcfd3d8, 0.35);
  const dashes = new THREE.InstancedMesh(dashGeo, dashMat, 60); dashes.userData.temp = 30;
  const dm = new THREE.Matrix4(); let di = 0;
  for (let x = -68; x < 74 && di < 60; x += 6) { dm.makeTranslation(x, 0.006, -35); dashes.setMatrixAt(di++, dm); }
  for (let z = -24; z < 68 && di < 60; z += 6) { dm.makeRotationY(Math.PI / 2).setPosition(16, 0.006, z); dashes.setMatrixAt(di++, dm); }
  dashes.count = di; scene.add(dashes);
  for (let i = 0; i < 8; i++) box(3, 0.012, 0.5, glow(0xd8dce0, 0.3), 4, 0, -39 + i * 1.2, { collide: false, temp: 30 }); // zebra
  const pr = TX.rng(7);
  for (let i = 0; i < 26; i++) {
    const p = flat(1.5 + pr() * 3.5, 1 + pr() * 2.5, M.puddle, -65 + pr() * 135, 0.012, -48 + pr() * 18, 29);
    p.rotation.z = pr() * Math.PI;
  }

  // ---------------- sea, seawall, buoy ----------------
  const seaGeo = new THREE.PlaneGeometry(3200, 1150, 128, 46);
  seaGeo.rotateX(-Math.PI / 2); seaGeo.translate(0, -1.6, -625);
  const sp = seaGeo.attributes.position, seaT = new Float32Array(sp.count);
  for (let i = 0; i < sp.count; i++) seaT[i] = seaTemp(sp.getX(i), sp.getZ(i));
  const sea = add(seaGeo, M.sea, 0, 0, 0, 30.2);
  sea.userData.tempAt = p => seaTemp(p.x, p.z);
  sea.userData.noFog = true;
  W.sea = sea;

  for (const [xa, xb] of [[-110, 30], [44, 110]]) {
    const w = xb - xa, cx = (xa + xb) / 2;
    box(w, 2.9, 1, M.concrete, cx, -2, -50.5, { temp: 30 });
    box(w, 0.06, 0.07, M.rail, cx, 1.95, -50.92, { collide: false, temp: 29 });
    box(w, 0.05, 0.05, M.rail, cx, 1.45, -50.92, { collide: false, temp: 29 });
    addBox(xa, 0.9, -51.1, xb, 2.6, -50.82, { climb: false, occluder: false });
    const posts = new THREE.InstancedMesh(new THREE.BoxGeometry(0.06, 1.1, 0.06), M.rail, Math.ceil(w / 2));
    for (let i = 0; i < posts.count; i++) { dm.makeTranslation(xa + 1 + i * 2, 1.45, -50.92); posts.setMatrixAt(i, dm); }
    posts.userData.temp = 29; scene.add(posts);
  }
  // public buoy data port on the promenade + the buoy out in the water
  box(0.6, 1.1, 0.45, M.darkMetal, -28, 0, -49.5, { temp: 34 });
  plane(0.42, 0.26, signMat(TX.screenTexture([{ t: '水文浮标网络', s: 40, b: true, c: '#9fe8ff' }, { t: '公共数据接口 · 07', s: 30, c: '#9fb3c8' }], { w: 512, h: 300, border: '#3d6a80' }), 0.9), -28, 0.95, -49.27, 0, 35);
  add(new THREE.CylinderGeometry(0.7, 0.9, 1.2, 12), std(0xd9a23a, 0.6), -28, -1.4, -78, 30.5);
  const buoyLight = add(new THREE.SphereGeometry(0.15, 8, 6), glow(0xffcc55, 3), -28, -0.4, -78, 33);
  W.blinkers.push({ m: buoyLight, period: 2.5, duty: 0.2 });
  // far buoys near 北岸
  for (const [x, z] of [[-230, -1000], [-60, -1040], [120, -990], [330, -1050]]) {
    const b = add(new THREE.SphereGeometry(1.2, 8, 6), glow(0xffcc55, 3, { fog: false }), x, -0.5, z, 33);
    b.userData.noFog = true; W.blinkers.push({ m: b, period: 2.5 + Math.random(), duty: 0.2 });
  }

  // ---------------- promenade furniture ----------------
  function lamp(x, z, face, color = 0xcfe3ff, light = 0) {
    box(0.18, 6, 0.18, M.darkMetal, x, 0, z, { temp: 29 });
    box(0.1, 0.1, 1.4, M.darkMetal, x, 5.95, z + face * 0.65, { collide: false, temp: 29 });
    add(new THREE.BoxGeometry(0.35, 0.08, 0.5), glow(color, 2.2), x, 5.88, z + face * 1.3, 55);
    if (light) point(color, light, 26, x, 5.6, z + face * 1.3);
  }
  for (const [x, l] of [[-45, 0], [-28, 55], [-5, 0], [10, 45], [25, 0]]) lamp(x, -40.6, -1, 0xcfe3ff, l);
  for (const [x, l] of [[-50, 0], [-20, 60], [8, 0], [40, 55], [62, 0]]) lamp(x, -29.4, -1, 0xffa860, l);
  for (const x of [-40, -20, 0, 20]) {
    box(1.8, 0.45, 0.5, M.concreteDark, x, 0, -41.6, { temp: 29 });
    box(1.8, 0.5, 0.08, M.concreteDark, x, 0.45, -41.4, { collide: false, temp: 29 });
  }
  function palm(x, z) {
    box(0.4, 6.5, 0.4, M.trunk, x, 0, z, { temp: 27 });
    const c = add(new THREE.SphereGeometry(1.8, 10, 6), M.leaf, x, 6.6, z, 26.5); c.scale.set(1.3, 0.35, 1.3);
  }
  for (const x of [-55, -38, -18, 2, 18]) palm(x, -48.3);
  function rainTree(x, z) {
    box(0.6, 4.5, 0.6, M.trunk, x, 0, z, { temp: 27 });
    const c = add(new THREE.SphereGeometry(4, 12, 8), M.leaf, x, 6.2, z, 26.5); c.scale.set(1, 0.5, 1);
  }
  for (const z of [3, 24, 46, 64]) rainTree(10.6, z);

  // water temperature board: technically true
  box(0.12, 3, 0.12, M.darkMetal, -13.4, 0, -41.3, { temp: 29 });
  box(0.12, 3, 0.12, M.darkMetal, -10.6, 0, -41.3, { temp: 29 });
  plane(3, 1.4, signMat(TX.screenTexture([
    { t: '海峡表层水温（全海峡日均值）', s: 30, c: '#ffcf8a' },
    { t: '31.4 °C  · 正常', s: 74, b: true, c: '#ffd27a' },
    { t: '珊瑚白化预警 3 级 · 禁止垂钓', s: 28, c: '#ff8a6a' },
  ], { w: 640, h: 300, bg: '#120c06', border: '#5a3a1a', pad: 26 }), 1.1), -12, 2.3, -41.22, 0, 36);
  plane(3, 1.4, M.darkMetal, -12, 2.3, -41.36, Math.PI, 29);

  // ---------------- causeway + checkpoint ----------------
  box(14, 0.6, 1100, M.asphalt, 37, -0.6, -601, { collide: false, temp: 31 });
  for (const x of [30.2, 43.8]) box(0.4, 1.1, 1100, M.concrete, x, 0, -601, { temp: 30, climb: false });
  for (const x of [46.5, 48.5]) { const p = add(new THREE.CylinderGeometry(0.8, 0.8, 1100, 12), M.darkMetal, x, -0.9, -601, 29); p.rotation.x = Math.PI / 2; } // water mains
  for (let z = -90; z > -1140; z -= 45) {
    box(0.15, 5, 0.15, M.darkMetal, 30.6, 0, z, { collide: false, temp: 29 });
    add(new THREE.BoxGeometry(0.6, 0.08, 0.3), glow(0xffb070, 2), 31.2, 5, z, 50);
  }
  box(2, 7, 2, M.concreteDark, 31, 0, -64, { temp: 30 });
  box(2, 7, 2, M.concreteDark, 43, 0, -64, { temp: 30 });
  box(14, 1.2, 1.6, M.concreteDark, 37, 6.2, -64, { collide: false, temp: 30 });
  plane(11, 0.9, signMat(TX.neonSign('海峡条约 · 中立区关卡', { color: '#d8e2ec', sub: '界碑监测中 · 无条约通行证禁止进入', w: 1024, h: 120, size: 64 }), 1.0), 37, 6.8, -63.18, 0, 38);
  box(10, 0.16, 0.16, std(0xd04848, 0.5), 37, 0.95, -64, { collide: false, temp: 29 });
  addBox(30, 0, -64.6, 44, 9, -63.4, { climb: false, occluder: false });
  box(3, 2.6, 2.6, M.concrete, 41, 0, -68, { collide: false, temp: 31 });
  point(0xe8eef5, 70, 28, 37, 6.5, -61);

  // ---------------- cable enclosure (critical infrastructure) ----------------
  const fence = (x0, z0, x1, z1) => {
    const w = Math.max(0.05, x1 - x0), d = Math.max(0.05, z1 - z0);
    box(w, 2.3, d, M.fence, (x0 + x1) / 2, 0, (z0 + z1) / 2, { temp: 28, occluder: false, climb: false });
  };
  fence(46, -44.5, 53, -44.45); fence(52.95, -50, 53, -44.5); fence(45.95, -50, 46, -47.6); fence(45.95, -46.0, 46, -44.5);
  for (const [x, z] of [[46, -44.5], [53, -44.5], [46, -47.6], [46, -46], [53, -50], [46, -50], [49.5, -44.5]]) box(0.08, 2.4, 0.08, M.rail, x, 0, z, { collide: false, temp: 29 });
  plane(1.6, 0.8, signMat(TX.screenTexture([{ t: '⚡ 高压危险', s: 44, b: true, c: '#ffd23f' }, { t: '关键基础设施 · 权限 4 级以上', s: 28, c: '#ffe9a0' }], { w: 512, h: 240, bg: '#2a2000', border: '#ffd23f', pad: 26 }), 0.9), 49.5, 1.5, -44.42, 0, 29);
  const cab = box(1.8, 2.1, 0.8, std(0x5c6670, 0.5, 0.5), 50.5, 0, -49.4, { temp: 52 });
  add(new THREE.BoxGeometry(0.5, 0.06, 0.02), glow(0x5effa0, 2), 50.0, 1.7, -48.99, 50);
  const led = add(new THREE.BoxGeometry(0.06, 0.06, 0.02), glow(0xff5050, 3), 51.0, 1.7, -48.99, 50);
  W.blinkers.push({ m: led, period: 1.1, duty: 0.5 });
  box(5.5, 0.3, 0.4, M.darkMetal, 46.8, 0, -49.8, { collide: false, temp: 47 }); // cable tray toward the causeway
  point(0xffa860, 40, 18, 49.5, 3.8, -45.2);
  void cab;

  // ---------------- HDB blocks ----------------
  function hdb({ x0, x1, z0, z1, floors = 14, num, seed, color = 0x58607a, corridor = '+z' }) {
    const w = x1 - x0, d = z1 - z0, cx = (x0 + x1) / 2, cz = (z0 + z1) / 2, VH = 4.4, FH = 2.9, H = floors * FH;
    const mk = o => std(color, 0.92, 0, { emissive: 0xffffff, emissiveIntensity: 1.15, emissiveMap: TX.windowTexture(o) });
    const longCols = Math.max(4, Math.round(w / 3.2)), endCols = Math.max(2, Math.round(d / 3.2));
    const win = mk({ cols: longCols, rows: floors, seed, lit: 0.42 });
    const cor = mk({ cols: longCols, rows: floors, seed: seed + 7, corridor: true });
    const end = mk({ cols: endCols, rows: floors, seed: seed + 3, lit: 0.25 });
    const roof = std(0x3a3d45, 0.95);
    const slab = new THREE.Mesh(new THREE.BoxGeometry(w, H, d), [end, end, roof, M.concreteDark, corridor === '+z' ? cor : win, corridor === '+z' ? win : cor]);
    slab.position.set(cx, VH + H / 2, cz); slab.userData.temp = 30.5; scene.add(slab); addMeshCollider(slab);
    const nx = Math.max(1, Math.round((w - 1.2) / 6)), step = (w - 1.2) / nx;
    for (let i = 0; i <= nx; i++) for (const pz of [z0 + 0.6, z1 - 0.6]) box(0.7, VH, 0.7, M.pillar, x0 + 0.6 + i * step, 0, pz, { temp: 30 });
    box(3.2, VH, 4, M.concreteDark, cx, 0, cz, { temp: 31 });
    plane(1.1, 2.1, glow(0x9fb8c8, 0.7), cx, 1.05, cz + 2.01, 0, 31);
    plane(1.1, 2.1, glow(0x9fb8c8, 0.7), cx, 1.05, cz - 2.01, Math.PI, 31);
    const numTex = TX.paintedText(num);
    for (const s of [-1, 1]) {
      const p = plane(7, 7, new THREE.MeshStandardMaterial({ map: numTex, transparent: true, roughness: 0.9, emissive: 0xffffff, emissiveMap: numTex, emissiveIntensity: 0.18 }), s > 0 ? x1 + 0.03 : x0 - 0.03, VH + H - 6, cz, s * Math.PI / 2, 30);
      void p;
    }
    box(6, 3.2, 4.5, M.concrete, cx, VH + H, cz, { collide: false, temp: 29 });
    const lightMat = glow(0xeafff4, 1.8);
    for (let px = x0 + 3; px < x1 - 2; px += 6) for (const pz of [cz - 3, cz + 3]) add(new THREE.BoxGeometry(1.2, 0.05, 0.14), lightMat, px, VH - 0.03, pz, 42);
    flat(w, d, M.tileFloor, cx, 0.006, cz, 30);
    W.roofs.push({ x0, x1, z0, z1, y: VH });
    return { cx, cz, VH, H };
  }
  hdb({ x0: -52, x1: -8, z0: -1, z1: 11, floors: 15, num: '47', seed: 11, color: 0x5a6378, corridor: '-z' });
  hdb({ x0: -52, x1: -8, z0: 39, z1: 51, floors: 13, num: '48', seed: 23, color: 0x6a5f58 });
  hdb({ x0: 26, x1: 64, z0: -14, z1: -2, floors: 12, num: '50', seed: 31, color: 0x566a66, corridor: '-z' });
  hdb({ x0: 26, x1: 64, z0: 34, z1: 46, floors: 16, num: '52', seed: 41, color: 0x5d5a70 });
  point(0xe8fff4, 30, 20, -22, 4.0, 5);
  point(0xdff6ff, 26, 20, 45, 4.0, -8);
  // vending machine under Blk 50 (ice is the hot commodity)
  box(1.1, 2, 0.8, std(0x1c3550, 0.4, 0.2), 29, 0, -3.2, { temp: 38 });
  plane(0.9, 1.4, signMat(TX.screenTexture([{ t: '冰', s: 150, b: true, c: '#bff3ff' }, { t: '冰袋 · 冰水', s: 34, c: '#9fe8ff' }, { t: '电解质饮料', s: 30, c: '#9fe8ff' }], { w: 300, h: 460, bg: '#0a2236', border: '#5fd3ff', pad: 30 }), 1.2), 29, 1.15, -2.79, 0, 34);

  // ---------------- void deck of Blk 47: auntie, and a wake ----------------
  box(1.1, 0.75, 1.1, M.concrete, -19, 0, 5, { temp: 30 });
  for (const [dx, dz] of [[0, 1.0], [1.0, 0], [-1.0, 0]]) box(0.42, 0.45, 0.42, M.concrete, -19 + dx, 0, 5 + dz, { collide: false, temp: 30 });
  box(10, 0.06, 7, M.white, -41, 3.7, 5.5, { collide: false, temp: 29 });           // white canopy
  box(2.2, 0.85, 0.6, M.white, -41, 0, 8.5, { temp: 29 });                          // altar table
  plane(0.6, 0.8, std(0x15171b, 0.6), -41, 1.3, 8.19, Math.PI, 29);                 // framed photo
  for (const x of [-41.6, -40.4]) { const c = add(new THREE.BoxGeometry(0.06, 0.18, 0.06), glow(0xffc070, 3), x, 0.95, 8.25, 60); W.flicker.push(c); }
  for (const x of [-43.6, -38.4]) { const t = add(new THREE.TorusGeometry(0.55, 0.12, 8, 24), std(0xf2f2ee, 0.8), x, 1.4, 8.6, 27); void t; box(0.05, 1, 0.05, M.rail, x, 0, 8.6, { collide: false, temp: 28 }); }
  plane(1.2, 0.5, signMat(TX.neonSign('陈府治丧', { color: '#e8e8e0', w: 512, h: 200, size: 110 }), 0.55), -41, 2.6, 8.9, Math.PI, 28);
  const chairs = new THREE.InstancedMesh(new THREE.BoxGeometry(0.45, 0.85, 0.45), M.plasticW, 18);
  let ci = 0; for (let r = 0; r < 3; r++) for (let c = 0; c < 6; c++) { dm.makeTranslation(-44 + c * 1.2, 0.425, 3 + r * 1.3); chairs.setMatrixAt(ci++, dm); }
  chairs.userData.temp = 28; scene.add(chairs);
  point(0xffd9a0, 14, 12, -41, 3.0, 6);

  // ---------------- hawker centre ----------------
  const hx0 = -2, hx1 = 10, hz0 = -22, hz1 = -6;
  box(12, 0.1, 16, M.tileFloor, 4, 0, -14, { temp: 30 });
  box(13, 0.4, 17, M.concreteDark, 4, 5.0, -14, { collide: false, temp: 30 });
  for (const px of [hx0 + 0.2, hx1 - 0.2]) for (const pz of [hz0 + 0.2, -14, hz1 - 0.2]) box(0.4, 5, 0.4, M.pillar, px, 0, pz, { temp: 30 });
  for (let z = -20; z <= -8; z += 4) for (const x of [2, 6]) add(new THREE.BoxGeometry(0.12, 0.06, 1.6), glow(0xe6fff2, 2.2), x, 4.75, z, 45);
  point(0xd8f5ff, 30, 16, 4, 4.4, -18); point(0xd8f5ff, 30, 16, 4, 4.4, -10);
  point(0xffa070, 16, 10, 0.8, 2.6, -15); point(0x7aa2ff, 16, 10, 7.2, 2.6, -13);
  W.roofs.push({ x0: hx0 - 0.5, x1: hx1 + 0.5, z0: hz0 - 0.5, z1: hz1 + 0.5, y: 5 });
  const westStalls = [
    { n: '谭记云吞面', c: '#ffb347', sub: '1987 · 文化遗产招牌 · 不可更换' }, { n: '南埠沙爹', c: '#ff5a5a', sub: 'SATAY · 炭烤' },
    { n: '海南鸡饭', c: '#ffe066', sub: 'CHICKEN RICE' }, { n: '印度煎饼', c: '#5ee6d0', sub: 'ROTI PRATA · 24h' }];
  const eastStalls = [
    { n: '炒粿条 · 24h', c: '#7aa2ff', sub: '机器人掌勺 · 子午餐饮', robot: true }, { n: '椰浆饭', c: '#ff6fa8', sub: 'NASI LEMAK' },
    { n: '凉茶', c: '#9cff8a', sub: 'HERBAL TEA' }, { n: '招租', c: '#8a93a8', sub: 'TO LET · 空档' }];
  const zc = [-19.8, -16.2, -12.6, -9.0];
  for (let i = 0; i < 4; i++) {
    for (const side of [-1, 1]) {
      const s = side < 0 ? westStalls[i] : eastStalls[i];
      const back = side < 0 ? -1.9 : 9.9, cnt = side < 0 ? -0.35 : 8.35, sx = side < 0 ? -0.02 : 8.02, mid = side < 0 ? -1.05 : 9.05;
      box(0.2, 3, 3.6, M.concreteDark, back, 0.1, zc[i], { temp: 30 });
      for (const dz of [-1.8, 1.8]) box(1.9, 3, 0.12, M.concrete, mid, 0.1, zc[i] + dz, { temp: 30 });
      box(0.55, 1.0, 3.4, std(0x9aa1a8, 0.4, 0.4), cnt, 0.1, zc[i], { temp: 31 });
      const sign = plane(3.3, 0.9, signMat(TX.neonSign(s.n, { color: s.c, sub: s.sub }), 1.3), sx, 2.55, zc[i], side < 0 ? Math.PI / 2 : -Math.PI / 2, 38);
      if (i === 3 && side > 0) { sign.material.color.setScalar(0.35); W.flicker.push(sign); }
      if (!(i === 3 && side > 0)) {
        box(0.6, 0.9, 0.8, M.darkMetal, side < 0 ? -1.4 : 9.4, 0.1, zc[i] - 0.6, { collide: false, temp: 78 }); // stove: hot
        add(new THREE.BoxGeometry(0.4, 0.04, 0.4), glow(0xff7a2a, 2.5), side < 0 ? -1.4 : 9.4, 1.03, zc[i] - 0.6, 90);
      }
      if (s.robot) {
        const arm = add(new THREE.BoxGeometry(0.15, 1.2, 0.15), std(0xdfe3e8, 0.4, 0.3), 9.3, 1.6, zc[i] + 0.4, 44); arm.rotation.z = 0.6;
        add(new THREE.BoxGeometry(0.5, 0.12, 0.12), std(0xdfe3e8, 0.4, 0.3), 8.95, 2.05, zc[i] + 0.4, 44);
      }
    }
  }
  for (const tx of [2.1, 5.9]) for (const tz of [-18.6, -14.9, -11.2, -7.6]) {
    box(1.1, 0.74, 1.1, M.tableTop, tx, 0.1, tz, { temp: 29 });
    for (const [dx, dz] of [[0.8, 0], [-0.8, 0], [0, 0.8], [0, -0.8]]) add(new THREE.CylinderGeometry(0.17, 0.17, 0.45, 10), M.tableTop, tx + dx, 0.32, tz + dz, 29);
  }
  // 界碑 public terminal (treaty monitor publishes declared loads)
  box(1.0, 1.9, 0.45, M.darkMetal, 1.2, 0.1, -21.3, { temp: 36 });
  plane(0.82, 1.02, signMat(TX.screenTexture([
    { t: '界碑 · 条约公示', s: 38, b: true, c: '#e6edf3' }, { t: '---' },
    { t: '北岸联合集群', s: 30, c: '#9fb3c8' }, { t: '申报功耗  40.2 MW', s: 34, b: true }, { t: '电网购电  40.2 MW', s: 34, b: true },
    { t: '---' }, { t: '状态：合规 ✓', s: 32, c: '#7fe0b0' }, { t: '下次核查：44 代训练开始前', s: 24, c: '#8a96a3' },
  ], { border: '#c6d0da' }), 0.95), 1.2, 1.35, -21.07, 0, 37);

  // ---------------- people ----------------
  function human({ x, z, yaw = 0, coat = 0x3a4a6a, pants = 0x22252b, skin = 0xc89a7a, hair = 0x16120f, seated = false, apron = false, collide = true }) {
    const g = new THREE.Group(); g.position.set(x, 0, z); g.rotation.y = yaw; scene.add(g);
    const hipY = seated ? 0.47 : 0.9;
    if (seated) { for (const s of [-1, 1]) { add(new THREE.BoxGeometry(0.15, 0.15, 0.5), std(pants), s * 0.1, 0.47, 0.22, 31, g); add(new THREE.BoxGeometry(0.13, 0.45, 0.14), std(pants), s * 0.1, 0.23, 0.45, 31, g); } }
    else for (const s of [-1, 1]) add(new THREE.BoxGeometry(0.15, 0.88, 0.17), std(pants), s * 0.1, 0.44, 0, 31, g);
    add(new THREE.CapsuleGeometry(0.2, 0.42, 6, 12), std(coat, 0.8), 0, hipY + 0.36, 0, 31.5, g);
    if (apron) add(new THREE.BoxGeometry(0.36, 0.5, 0.05), std(0xe9e4d8), 0, hipY + 0.2, 0.19, 31, g);
    for (const s of [-1, 1]) { const a = add(new THREE.CapsuleGeometry(0.06, 0.48, 4, 8), std(coat, 0.8), s * 0.26, hipY + 0.33, 0.04, 32, g); a.rotation.x = seated ? -0.5 : -0.15; }
    add(new THREE.SphereGeometry(0.13, 16, 12), std(skin, 0.7), 0, hipY + 0.82, 0, 34.5, g);
    const h = add(new THREE.SphereGeometry(0.137, 16, 10, 0, Math.PI * 2, 0, Math.PI * 0.55), std(hair, 0.9), 0, hipY + 0.84, -0.01, 33, g); void h;
    if (collide) addBox(x - 0.3, 0, z - 0.3, x + 0.3, 1.75, z + 0.3);
    return g;
  }
  human({ x: -1.15, z: -19.8, yaw: Math.PI / 2, coat: 0x4c5560, apron: true, skin: 0xc49272, hair: 0x8d8d8d, collide: false }); // 老谭
  human({ x: -19, z: 6.15, yaw: Math.PI, coat: 0x8a4f6a, pants: 0x3a3340, seated: true, skin: 0xcf9f80, hair: 0x2a2420, collide: false }); // 阿姨
  human({ x: 22.4, z: -28.3, yaw: -Math.PI / 2, coat: 0x1f6f5c, pants: 0x1c1f26, skin: 0x9c6b4c, hair: 0x0d0b0a }); // 法伊兹
  human({ x: 5.9, z: -14.15, yaw: Math.PI, coat: 0x6a6a72, seated: true, skin: 0xbf8f70, hair: 0x9a9a9a, collide: false }); // a night-shift diner
  // 法伊兹's e-bike
  const bike = new THREE.Group(); bike.position.set(23.8, 0, -28.4); scene.add(bike);
  add(new THREE.BoxGeometry(0.12, 0.25, 1.3), std(0x22262c, 0.5, 0.5), 0, 0.62, 0, 30, bike);
  for (const z of [-0.6, 0.6]) { const wl = add(new THREE.TorusGeometry(0.32, 0.05, 8, 20), std(0x111111, 0.9), 0, 0.34, z, 30, bike); wl.rotation.y = Math.PI / 2; }
  add(new THREE.BoxGeometry(0.5, 0.45, 0.5), std(0x1f6f5c, 0.6), 0, 1.0, -0.55, 30, bike);
  add(new THREE.BoxGeometry(0.3, 0.12, 0.5), std(0x30343a, 0.5, 0.3), 0, 0.5, 0.1, 38, bike); // battery, warm
  addBox(23.5, 0, -29.1, 24.1, 1.3, -27.7);

  // ---------------- boundaries: hoarding for 托管新城 phase II ----------------
  const posterTex = TX.posterTexture({ title: '子午 · 托管新城 二期', sub: '你值得被照顾。', foot: '2046 年交付 · 全托管生活 · 搬迁补贴已开放登记' });
  posterTex.wrapS = THREE.RepeatWrapping; posterTex.repeat.set(145 / 12, 1);
  const hoard = new THREE.MeshStandardMaterial({ map: posterTex, roughness: 0.7, emissive: 0xffffff, emissiveMap: posterTex, emissiveIntensity: 0.12 });
  plane(145, 3.2, hoard, 2.5, 1.6, 69.9, Math.PI, 29);
  addBox(-70, 0, 69.9, 75, 6, 70.6, { climb: false });
  for (const [x0, x1] of [[-70.6, -70], [75, 75.6]]) {
    addBox(x0, 0, -50, x1, 6, 70, { climb: false, occluder: false });
    const xm = (x0 + x1) / 2;
    for (let z = -46; z < 70; z += 2.2) box(0.6, 0.9, 2, std(0xd6d6d0, 0.7), xm, 0, z, { collide: false, temp: 29 });
    for (const z of [-35, -20, 0, 20, 40, 60]) { const b = add(new THREE.SphereGeometry(0.12, 8, 6), glow(0xffa020, 3), xm, 1.05, z, 40); W.blinkers.push({ m: b, period: 1.2, duty: 0.5, phase: z * 0.1 }); }
  }

  // ---------------- background skyline ----------------
  const ntMats = [1, 2, 3].map(s => std(0xb9c3cc, 0.3, 0.2, { emissive: 0xffffff, emissiveIntensity: 0.9, emissiveMap: TX.newtownTexture({ seed: s }) }));
  const roofMat = std(0x2a2d33, 0.9);
  const tower = (x, z, w, h, d, mi) => { const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), [ntMats[mi], ntMats[mi], roofMat, roofMat, ntMats[mi], ntMats[mi]]); m.position.set(x, h / 2, z); m.userData.temp = 27; scene.add(m); };
  [[-50, 120, 24, 110, 24, 0], [-10, 135, 22, 92, 22, 1], [30, 118, 26, 125, 26, 2], [70, 140, 22, 100, 22, 0], [-90, 150, 24, 80, 24, 1], [110, 115, 24, 95, 24, 2]]
    .forEach(([x, z, w, h, d, i]) => tower(x, z, w, h, d, i));
  const crane = (x, z, h) => {
    box(1.2, h, 1.2, std(0xc9a227, 0.6, 0.4), x, 0, z, { collide: false, temp: 28 });
    box(40, 1.2, 1.2, std(0xc9a227, 0.6, 0.4), x + 12, h, z, { collide: false, temp: 28 });
    const l = add(new THREE.SphereGeometry(0.6, 8, 6), glow(0xff2020, 3), x + 32, h + 1, z, 30); W.blinkers.push({ m: l, period: 1.6, duty: 0.4 });
  };
  crane(5, 100, 120); crane(85, 128, 105);
  const oldMats = [5, 6].map(s => std(0x4b505c, 0.9, 0, { emissive: 0xffffff, emissiveIntensity: 0.9, emissiveMap: TX.windowTexture({ cols: 10, rows: 14, seed: s, lit: 0.3 }) }));
  for (const [x, z, w, d, h, i] of [[-110, -10, 14, 40, 42, 0], [-115, 40, 14, 40, 38, 1], [115, -10, 14, 40, 45, 1], [118, 40, 14, 40, 36, 0], [-60, 95, 40, 12, 40, 0], [60, 95, 40, 12, 44, 1]]) {
    const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), oldMats[i]); m.position.set(x, h / 2, z); m.userData.temp = 30; scene.add(m);
  }
  // 子午 tower on the skyline (滨湾)
  const zw = new THREE.Group(); zw.position.set(260, 0, 520); scene.add(zw);
  add(new THREE.BoxGeometry(40, 300, 40), std(0x0c0d12, 0.3, 0.6, { fog: false }), 0, 150, 0, 29, zw).userData.noFog = true;
  for (const x of [-12, 0, 12]) { const s = add(new THREE.BoxGeometry(0.8, 290, 0.5), glow(0x8c6cff, 0.55, { fog: false }), x, 150, -20.3, 30, zw); s.userData.noFog = true; }
  const ring = add(new THREE.TorusGeometry(16, 1, 8, 48), glow(0xb08cff, 1.2, { fog: false }), 0, 305, 0, 40, zw); ring.rotation.x = Math.PI / 2; ring.userData.noFog = true;

  // ---------------- 北岸 (north shore, ~1.15 km away) ----------------
  const NZ = -1180, nf = { fog: false };
  const land = add(new THREE.BoxGeometry(3000, 6, 220), std(0x07080c, 1, 0, nf), 0, -3.5, NZ - 60, 29); land.userData.noFog = true;
  const hall = (x, w, h, d, strip, temp) => {
    const m = add(new THREE.BoxGeometry(w, h, d), std(0x0b0c11, 0.8, 0.2, nf), x, h / 2, NZ - d / 2 + 10, temp); m.userData.noFog = true;
    for (let k = 0; k < 3; k++) { const s = add(new THREE.BoxGeometry(w * 0.92, 0.7, 0.3), glow(strip, 0.6, nf), x, h * (0.3 + k * 0.25), NZ + 10.3, temp + 2); s.userData.noFog = true; }
    const top = add(new THREE.SphereGeometry(0.9, 6, 4), glow(0xff2a2a, 3, nf), x, h + 1, NZ - 10, 30); top.userData.noFog = true;
    W.blinkers.push({ m: top, period: 1.8, duty: 0.35, phase: x * 0.01 });
  };
  for (let i = 0; i < 6; i++) hall(-720 + i * 70, 60, 22 + (i % 3) * 7, 70, 0xa98cff, 41);   // 齐声 · 子午
  for (let i = 0; i < 2; i++) hall(-120 + i * 70, 60, 26, 70, 0xa98cff, 41);
  for (let i = 0; i < 6; i++) hall(160 + i * 75, 64, 25 + (i % 2) * 9, 70, 0xff8a6a, 39);   // 长庚系
  // the "desalination plant". Declared: uses the cluster's low-grade waste heat.
  const plant = add(new THREE.BoxGeometry(110, 24, 60), std(0x0f1014, 0.8, 0.2, nf), -250, 12, NZ - 20, 46); plant.userData.noFog = true;
  for (let k = 0; k < 4; k++) { const l = add(new THREE.BoxGeometry(4, 2, 0.5), glow(0xffa860, 1.5, nf), -290 + k * 26, 16, NZ + 10.3, 50); l.userData.noFog = true; }
  W.stacks = [];
  for (const dx of [-25, 0, 25]) {
    const st = add(new THREE.CylinderGeometry(5, 6.5, 78, 16), std(0x121318, 0.8, 0.2, nf), -250 + dx, 39, NZ - 25, 312);
    st.userData.noFog = true; st.userData.isStack = true; W.stacks.push(st);
    const l = add(new THREE.SphereGeometry(1, 6, 4), glow(0xff2a2a, 3, nf), -250 + dx, 80, NZ - 25, 60); l.userData.noFog = true;
    W.blinkers.push({ m: l, period: 1.4, duty: 0.4, phase: dx * 0.03 });
  }

  // sea in 热读: per-vertex temperature field, colored with the thermal palette
  W.colorSea = ironbow => {
    const col = new Float32Array(sp.count * 3), c = new THREE.Color();
    for (let i = 0; i < sp.count; i++) { ironbow(seaT[i], c); col[i * 3] = c.r; col[i * 3 + 1] = c.g; col[i * 3 + 2] = c.b; }
    seaGeo.setAttribute('color', new THREE.BufferAttribute(col, 3));
    sea.userData.thermalMat = new THREE.MeshBasicMaterial({ vertexColors: true, fog: false });
  };
  return W;
}
