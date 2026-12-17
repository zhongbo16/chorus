// Bootstrap: renderer + bloom, world, 陆遥, robots, 热读, interface toggle + 安 sync, 脑温 overheat,
// rain, audio, HUD, and the chapter script (story.js). Debug handle: window.__game.
// ch1 white-box: copied from the ch0 prototype and changed where it was hard-wired to chapter 0:
// the world and robots now come from the layout file (layout.js), the story from the script file
// (script.js), UI text from the script or, where the script has none, from defaults.js (ch0 wording).
// No rain (indoors). Lift between floors. Game clock. See README.md for the full list of changes.
import * as THREE from 'three';
import { EffectComposer } from 'three/addons/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/addons/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/addons/postprocessing/UnrealBloomPass.js';
import { OutputPass } from 'three/addons/postprocessing/OutputPass.js';
import { buildLayout, LightPool } from './layout.js';
import { Player } from './player.js';
import { Input } from './input.js';
import { RobotSystem } from './robots.js';
import { Thermal } from './thermal.js';
import { HUD } from './hud.js';
import { ScriptRunner } from './script.js';
import { UI1 } from './ui_ch1.js';
import { Audio } from './audio.js';
import { UI, BRAIN, SYNC, fmt } from './defaults.js';

const $ = id => document.getElementById(id);
const esc = s => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;');
const params = new URLSearchParams(location.search);
const loadJSON = async p => { const r = await fetch(p, { cache: 'no-store' }); if (!r.ok) throw new Error(`${p}: HTTP ${r.status}`); return r.json(); };
const [SCRIPT, LAYOUT] = await Promise.all([loadJSON('./data/ch1.json'), loadJSON('./data/nanbu_ch1_draft.json')]);
const IFACE = { ...UI, ...(SCRIPT.interface || {}) };

const canvas = $('c');
const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' });
renderer.setPixelRatio(Math.min(devicePixelRatio, 1.5));
renderer.setSize(innerWidth, innerHeight);
renderer.toneMapping = THREE.ACESFilmicToneMapping; renderer.toneMappingExposure = 1.1;

const scene = new THREE.Scene();
scene.background = new THREE.Color(0x090b16);
scene.fog = new THREE.FogExp2(0x0b0d1a, 0.011);
scene.add(new THREE.HemisphereLight(0x2a3050, 0x0a0a12, 0.6));
const camera = new THREE.PerspectiveCamera(72, innerWidth / innerHeight, 0.08, 4000);

const composer = new EffectComposer(renderer);
composer.addPass(new RenderPass(scene, camera));
const bloom = new UnrealBloomPass(new THREE.Vector2(innerWidth, innerHeight), 0.85, 0.5, 0.75);
composer.addPass(bloom); composer.addPass(new OutputPass());

let story = null;
const world = buildLayout(LAYOUT, scene, { clock: () => (story ? story.clock : 0) });
for (const w of world.warnings) console.warn('[layout]', w);
const lights = new LightPool(scene, world.lights, 8);
const thermal = new Thermal(scene);
const input = new Input(canvas);
const player = new Player(camera, input);
const S = world.spawn; player.spawn(S.x, S.y, S.z, S.yaw);

const robots = new RobotSystem(scene);
const RLINES = SCRIPT.robots?.lines || {};
for (const r of world.robots) {
  const bot = robots.add(r.type, r.path, { name: r.name, sentry: r.sentry, scan: r.scan, yaw: r.yaw, y: r.y });
  // ch1 gives lines per robot (robots.lines.louguan); robots without their own lines use the care robot's
  bot.lines = RLINES[r.key] || (r.type === 'care' ? Object.values(RLINES)[0] : null);
}

const hud = new HUD(), audio = new Audio(), ui = new UI1();
const game = { state: 'title', iface: true, brain: 0, lockout: false, pingT: 12, graceT: 0, blurT: 0, t: 0 };
const eyeV = new THREE.Vector3(), chestV = new THREE.Vector3();

const ctx = {
  player, eyePos: eyeV, chestPos: chestV, active: true,
  robotLine(r, k) {
    const L = r.lines; if (!L || !L[k]) return;
    hud.say(r.name, L[k], 'robot'); r.lineT = 3;
    if (k === 'engage') audio.cue('engage');
  },
  report(r) { const n = robots.report(r, player.pos); hud.say('', fmt(IFACE.report, r.name, n ? IFACE.report_more : ''), 'sys'); },
  startEscort(r) { robots.startEscort(r, ctx); },
  fail(kind) {
    game.state = 'fail'; document.exitPointerLock?.();
    hud.prompt(null); hud.progress(null); audio.holdTone(null); audio.cue('fail');
    // ch1 has one failure (fail.audit) and no mapping from robot escort kinds to it: use the chapter's own entry
    const F = SCRIPT.fail || {}, key = F[kind] ? kind : Object.keys(F).find(k => k !== 'retry');
    const f = F[key] || { title: '', body: [], quote: '' };
    game.failKind = key;
    $('fail-title').textContent = f.title;
    $('fail-body').innerHTML = (f.body || []).map(esc).join('<br>');
    $('fail-quote').textContent = f.quote || '';
    $('fail').classList.remove('hidden');
  },
};

story = new ScriptRunner({ game, hud, ui, audio, input, player, robots, camera, layout: world, script: SCRIPT, onEnd: endChapter, onLift: useLift });
for (const m of story.missing) console.warn('[script] no layout entry for', m);

function setThermal(on) {
  if (on === thermal.on) return;
  if (on) { thermal.enable(); bloom.strength = 0.25; }
  else { thermal.disable(); bloom.strength = 0.85; $('t-read').textContent = ''; story.aim = null; }
  document.body.classList.toggle('thermal', thermal.on);
}
function ifaceLabel() {
  $('iface').className = game.iface ? '' : 'off';
  $('iface').textContent = game.iface ? IFACE.online : game.lockout ? IFACE.lockout : IFACE.offline;
}
function setIface(on) {
  game.iface = on;
  document.body.classList.toggle('offline', !on);
  if (!on) setThermal(false); else game.pingT = SYNC.first;
  robots.setFans(on);
  ifaceLabel();
}
function overheat() {
  game.lockout = true; setIface(false);
  audio.holdTone(null); audio.cue('overheat');
  game.blurT = 2.5; document.body.classList.add('overheat');
  hud.say('', IFACE.overheat, 'sys', 6);
}
function start() {
  $('title').classList.add('hidden'); $('fail').classList.add('hidden'); $('pause').classList.add('hidden');
  game.state = 'play';
  try { canvas.requestPointerLock?.()?.catch?.(() => {}); } catch { /* older API throws */ }
  audio.start(); audio.setShelter(1); // indoors: the ch0 rain bed, muffled as under a roof
}
function pause() { game.state = 'paused'; $('pause').classList.remove('hidden'); audio.suspend(); audio.holdTone(null); }
function retry() {
  robots.reset();
  const s = story.respawnPoint(); player.spawn(s.x, s.y, s.z, s.yaw);
  game.brain = 0; game.lockout = false; game.graceT = 3;
  setThermal(false); setIface(true); game.pingT = SYNC.every;
  hud.clearSubs(); story.onRetry();
  start();
}
function endChapter() {
  game.state = 'end'; document.exitPointerLock?.();
  hud.prompt(null); hud.progress(null); audio.holdTone(null); setThermal(false);
  $('endcard').classList.remove('hidden');
}
function roam() { $('endcard').classList.add('hidden'); ui.hideAll(); $('ledger').classList.add('hidden'); story.roam(); start(); }
// Lift: the layout pairs two lift_gate markers by role; E at one puts you at the other, facing away from the doors.
function useLift(g) {
  const to = g.to; if (!to) return;
  robots.release(); setThermal(false);
  player.spawn(to.pos.x, to.pos.y, to.pos.z, to.yaw ?? player.yaw);
  game.graceT = Math.max(game.graceT, 1.5); audio.cue('on');
}

// title card, end card, failure button from the script
{
  const T = SCRIPT.title || {};
  $('title').querySelector('.logo').innerHTML = `${esc(T.logo || '')} <span>${esc(T.logo_en || '')}</span>`;
  $('title').querySelector('.sub').textContent = T.sub || '';
  $('t-body').innerHTML = (T.body || []).map(p => `<p>${esc(p)}</p>`).join('');
  $('start').textContent = T.start || '';
  $('t-ctl').innerHTML = `${UI.controls}<br>${esc(T.controls || '')}`;
  const E = SCRIPT.endcard || {};
  $('e-sub').textContent = E.sub || ''; $('e-title').textContent = E.title || '';
  $('e-body').innerHTML = (E.body || []).map(esc).join('<br>'); $('e-dim').textContent = E.dim || ''; $('roam').textContent = E.button || '';
  $('retry').textContent = SCRIPT.fail?.retry || '';
  $('keys').textContent = UI.keys; $('pause-t').textContent = UI.paused; $('resume').textContent = UI.resume;
  document.title = `${T.logo || ''} ${T.logo_en || ''} · ${SCRIPT.chapter || ''}`;
}

$('start').onclick = () => { start(); story.begin(); };
$('resume').onclick = start;
$('retry').onclick = retry;
$('roam').onclick = roam;
document.addEventListener('pointerlockchange', () => {
  if (!document.pointerLockElement && game.state === 'play' && input.wasLocked) pause();
  input.wasLocked = !!document.pointerLockElement;
});
addEventListener('resize', () => { camera.aspect = innerWidth / innerHeight; camera.updateProjectionMatrix(); renderer.setSize(innerWidth, innerHeight); composer.setSize(innerWidth, innerHeight); });
setIface(true);

// 热读 crosshair: raycast every few frames (indoors: 80 m is the longest sight line).
const ray = new THREE.Raycaster(); ray.far = 80; const center = new THREE.Vector2();
function thermalAim() {
  ray.setFromCamera(center, camera);
  const hit = ray.intersectObjects(scene.children, true).find(h => h.object.isMesh && !h.object.userData.noThermal && h.object.visible);
  if (!hit) return null;
  const u = hit.object.userData, T = u.tempAt ? u.tempAt(hit.point) : u.tempFn ? u.tempFn() : u.temp;
  return T === undefined ? null : { T, dist: hit.distance, id: u.id };
}

const prevState = new Map();
let frameN = 0;
const perf = { dts: [] };
const clock = new THREE.Clock();
function frame() {
  const rawDt = clock.getDelta();
  const dt = Math.min(rawDt, 0.05);
  perf.dts.push(rawDt); if (perf.dts.length > 600) perf.dts.shift();
  game.t += dt; frameN++;
  if (game.state === 'play') {
    if (input.pressed('Escape') && !document.pointerLockElement) pause();
    if (input.pressed('KeyQ') && !story.inSeq && story.phase !== 'ended') {
      if (game.iface) { setIface(false); audio.cue('off'); hud.say('', IFACE.took_off, 'sys'); }
      else if (game.lockout) hud.say('', fmt(IFACE.cooling, game.brain.toFixed(2)), 'sys', 3);
      else { setIface(true); audio.cue('on'); }
    }
    if (input.pressed('KeyT') && game.iface) { setThermal(!thermal.on); audio.cue('thermal'); }

    game.graceT = Math.max(0, game.graceT - dt);
    ctx.active = game.graceT <= 0 && !story.inSeq && story.phase !== 'ended';
    player.update(dt);
    player.eyePos(eyeV); player.chestPos(chestV);
    robots.update(dt, ctx);
    for (const r of robots.list) {
      if (prevState.get(r) !== r.state && r.state === 'suspicious' && game.iface) audio.cue('sus');
      prevState.set(r, r.state);
    }

    if (thermal.on && frameN % 6 === 0) {
      const a = story.aim = thermalAim();
      $('t-read').textContent = a && a.T > -10 ? `${a.T.toFixed(1)} °C` : '';
    }
    story.update(dt);
    hud.update(dt);

    if (game.iface && !story.inSeq && story.phase === 'read') {
      game.pingT -= dt;
      if (game.pingT <= 0) {
        game.pingT = SYNC.every;
        robots.ping(player.pos, SYNC.radius);
        $('ping').classList.remove('go'); void $('ping').offsetWidth; $('ping').classList.add('go');
        audio.cue('ping');
      }
    }
    if (!story.heating) game.brain = Math.max(0, game.brain - dt * (game.iface ? BRAIN.coolOn : BRAIN.coolOff));
    if (game.iface && game.brain >= BRAIN.trip) overheat();
    if (game.lockout && game.brain < BRAIN.rearm) {
      game.lockout = false; ifaceLabel();
      hud.say('', IFACE.rearmed, 'sys', 4);
    }
    if (game.blurT > 0) { game.blurT -= dt; if (game.blurT <= 0) document.body.classList.remove('overheat'); }
  } else if (game.state === 'fail' && input.pressed('KeyR')) retry();
  else if (game.state === 'end' && (input.pressed('Enter') || input.pressed('NumpadEnter'))) roam();

  lights.update(camera.position);
  thermal.update();
  for (const o of world.byId.values()) if (o.userData.blink) { const b = o.userData.blink; o.visible = ((game.t + (b.phase || 0)) % b.period_s) / b.period_s < b.duty; }

  // HUD
  const det = robots.maxDet();
  $('detect').style.opacity = game.iface && det > 0.02 ? 1 : 0;
  $('detect').querySelector('i').style.width = (det * 100) + '%';
  $('brain').querySelector('i').style.width = Math.min(100, game.brain * 100) + '%';
  $('brain').classList.toggle('lock', game.lockout);
  $('brain-v').textContent = `+${game.brain.toFixed(2)}°C`;
  const e = robots.escort;
  $('escort').classList.toggle('hidden', !e);
  if (e) $('escort').textContent = fmt(IFACE.escort_bar[e.r.cfg.escort] || IFACE.escort_bar.taxi, Math.ceil(e.t));
  hud.markers(game.iface && game.state === 'play' ? story.markers() : [], camera, player.pos);
  composer.render();
  input.endFrame();
  requestAnimationFrame(frame);
}

// Debug / test hooks (README: "调试"). setClock('02:10') stands in for waiting; smokeLayout() builds any
// layout file into a throwaway scene without touching the game's colliders.
async function smokeLayout(url) {
  const data = await loadJSON(url);
  const sc = new THREE.Scene(); let n = 0;
  const L = buildLayout(data, sc, { addCollider: () => { n++; } });
  renderer.compile(sc, camera);
  return { entities: L.stats.entities, meshes: L.stats.meshes, instanced: L.stats.instanced, instances: L.stats.instances, colliders: n, lights: L.stats.lights, reads: Object.keys(L.reads).length, talks: Object.keys(L.talks).length, looks: Object.keys(L.looks).length, robots: L.robots.length, spawn: !!L.spawn, skipped: L.stats.skipped, warnings: L.warnings };
}
window.__game = { game, player, robots, thermal, scene, camera, world, story, hud, audio, ui, lights, perf, setThermal, setIface, smokeLayout,
  setClock: s => story.setClock(s), aimAt(x, y, z) { const e = player.eyePos(new THREE.Vector3()); player.yaw = Math.atan2(-(x - e.x), -(z - e.z)); player.pitch = Math.atan2(y - e.y, Math.hypot(x - e.x, z - e.z)); } };
frame();
