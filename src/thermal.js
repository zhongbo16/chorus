// 热读 / LWIR view: every mesh carries a temperature in °C (userData.temp, tempFn or tempAt);
// the view swaps materials for an ironbow palette. Information can be faked; heat can't.
import * as THREE from 'three';

export const T_LO = 24, T_HI = 60;
const STOPS = [[0, 0x05000f], [0.14, 0x1e0657], [0.3, 0x5a0b8a], [0.46, 0xa8166c], [0.6, 0xdc3a2a], [0.74, 0xf47b18], [0.87, 0xfcc52c], [1, 0xfffbe0]]
  .map(([t, c]) => [t, new THREE.Color(c)]);

export function ironbow(T, out = new THREE.Color()) {
  let t = (T - T_LO) / (T_HI - T_LO); t = Math.max(0, Math.min(1, t));
  for (let i = 1; i < STOPS.length; i++) {
    if (t <= STOPS[i][0]) { const [t0, c0] = STOPS[i - 1], [t1, c1] = STOPS[i]; return out.copy(c0).lerp(c1, (t - t0) / (t1 - t0)); }
  }
  return out.copy(STOPS[STOPS.length - 1][1]);
}

export class Thermal {
  constructor(scene) {
    this.scene = scene; this.on = false; this.cache = new Map(); this.dyn = [];
    this.bg = new THREE.Color(0x020008); this.fog = new THREE.FogExp2(0x05000f, 0.0045);
  }
  mat(T, fog) {
    const k = (Math.round(T * 2) / 2) + (fog ? 'f' : 'n');
    let m = this.cache.get(k);
    if (!m) { m = new THREE.MeshBasicMaterial({ color: ironbow(T), fog }); this.cache.set(k, m); }
    return m;
  }
  enable() {
    if (this.on) return;
    this.on = true; this.dyn.length = 0;
    this.saved = { bg: this.scene.background, fog: this.scene.fog };
    this.scene.background = this.bg; this.scene.fog = this.fog;
    this.scene.traverse(o => {
      if (o.isLine || o.isPoints || o.isSprite) { if (!o.userData.noThermal) { o.userData._vis = o.visible; o.visible = false; } return; }
      if (!o.isMesh || o.userData.noThermal) return;
      o.userData._mat = o.material;
      if (o.userData.thermalMat) o.material = o.userData.thermalMat;
      else if (o.userData.tempFn) { o.material = new THREE.MeshBasicMaterial({ color: ironbow(o.userData.tempFn()) }); this.dyn.push(o); }
      else o.material = this.mat(o.userData.temp ?? 28, !o.userData.noFog);
    });
  }
  disable() {
    if (!this.on) return;
    this.on = false;
    this.scene.background = this.saved.bg; this.scene.fog = this.saved.fog;
    for (const o of this.dyn) o.material.dispose();
    this.scene.traverse(o => {
      if (o.userData._vis !== undefined) { o.visible = o.userData._vis; delete o.userData._vis; return; }
      if (o.isMesh && o.userData._mat) { o.material = o.userData._mat; delete o.userData._mat; }
    });
    this.dyn.length = 0;
  }
  update() {
    if (!this.on) return;
    for (const o of this.dyn) ironbow(o.userData.tempFn(), o.material.color);
  }
}
