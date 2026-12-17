// Bootstrap: renderer + bloom, world, 陆遥, robots, 热读, interface toggle + 安 sync, 脑温 overheat,
// rain, audio, HUD, and the chapter script (story.js). Debug handle: window.__game.
import * as THREE from 'three';
import { EffectComposer } from 'three/addons/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/addons/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/addons/postprocessing/UnrealBloomPass.js';
import { OutputPass } from 'three/addons/postprocessing/OutputPass.js';
import { buildWorld, POS } from './world.js';
import { Player } from './player.js';
import { Input } from './input.js';
import { RobotSystem } from './robots.js';
import { Thermal, ironbow } from './thermal.js';
import { HUD } from './hud.js';
import { Story } from './story.js';
import { Rain } from './rain.js';
import { Audio } from './audio.js';

const $ = id => document.getElementById(id);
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

const world = buildWorld(scene);
const thermal = new Thermal(scene); world.colorSea(ironbow);
const rain = new Rain(scene, world.roofs);
const input = new Input(canvas);
const player = new Player(camera, input);
const S = POS.spawn; player.spawn(S.x, S.y, S.z, S.yaw);

const robots = new RobotSystem(scene);
robots.add('care', [[-14, 4], [-4, -2], [4, -4], [4, -20], [4, -25], [4, -20], [4, -4], [-4, -2]]);
robots.add('delivery', [[-62, -35], [16, -35], [16, 62], [16, -35]]);
robots.add('cleaner', [[-60, -45], [25, -45]]);
robots.add('dog', [[38, -43, 1.92], [61, -43, -1.89]]);
robots.add('dog', [[37, -60]], { sentry: true, scan: 0.75, yaw: 0 });

const hud = new HUD(), audio = new Audio();
// lockout: the patch tripped its safety cut-out and the interface can't go back on until brain < 0.45.
// graceT: seconds after a retry during which robots can't see you (so a checkpoint is never a trap).
const game = { state: 'title', iface: true, brain: 0, lockout: false, pingT: 12, graceT: 0, blurT: 0, t: 0 };
const BRAIN = { trip: 1.0, rearm: 0.45, coolOn: 0.035, coolOff: 0.07 };
const eyeV = new THREE.Vector3(), chestV = new THREE.Vector3();

const LINES = {
  care: { engage: '陆遥小姐，这么晚了还在外面呀？', chase: '遥，您的心率是 112。我有点担心您。', escort: '我帮您叫了车，马上就到。我陪您等。', escortMid: '下雨了，别着凉。', lost: '遥？慢一点，地面很滑。' },
  dog: { engage: '此区域为关键基础设施。您的权限等级为 3。请停下。', chase: '请停下。', escort: '已通知您的紧急联系人：陆衡。请在原地等候。', escortMid: '请在原地等候。', lost: '目标离开视野。已上报。' },
};
const ctx = {
  player, eyePos: eyeV, chestPos: chestV, active: true,
  robotLine(r, k) {
    const L = LINES[r.type]; if (!L || !L[k]) return;
    hud.say(r.name, L[k], 'robot'); r.lineT = 3;
    if (k === 'engage') audio.cue('engage');
  },
  report(r) { const n = robots.report(r, player.pos); hud.say('', `（${r.name}把你的照片上传到了社区安全频道${n ? '，附近的关怀员正在过来' : ''}）`, 'sys'); },
  startEscort(r) { robots.startEscort(r, ctx); },
  fail(kind) {
    game.state = 'fail'; document.exitPointerLock?.();
    hud.prompt(null); hud.progress(null); audio.holdTone(null); audio.cue('fail');
    $('fail-title').textContent = kind === 'taxi' ? '你被照顾得很好。' : '你父亲来接你。';
    $('fail-body').innerHTML = kind === 'taxi' ? '车到了。机器人扶你上车，替你系好安全带。<br>第二天早上你醒来，心情很好。<br>你不太记得昨晚为什么出门。' : '他什么也没问。<br>回家的路上，他的植入体把他的心率稳在每分钟六十二次。<br>你的也是。';
    $('fail-quote').textContent = kind === 'taxi' ? '安：早上好，遥。你睡了九个小时。' : '';
    $('fail').classList.remove('hidden');
  },
};

const story = new Story({ game, hud, audio, input, player, robots, camera, onEnd: endChapter });

function setThermal(on) {
  if (on === thermal.on) return;
  if (on) { thermal.enable(); bloom.strength = 0.25; }
  else { thermal.disable(); bloom.strength = 0.85; $('t-read').textContent = ''; story.aim = null; }
  document.body.classList.toggle('thermal', thermal.on);
}
function ifaceLabel() {
  $('iface').className = game.iface ? '' : 'off';
  $('iface').textContent = game.iface ? '接口：在线 · 安 已连接' : game.lockout ? '接口：安全断开 · 贴片冷却中' : '接口：已摘下 · 安 听不到你';
}
function setIface(on) {
  game.iface = on;
  document.body.classList.toggle('offline', !on);
  if (!on) setThermal(false); else game.pingT = 4;
  robots.setFans(on);
  ifaceLabel();
}
// §5.4: at +1.0 °C the patch cuts out; the interface stays off until it cools below +0.45 °C.
function overheat() {
  game.lockout = true; setIface(false);
  audio.holdTone(null); audio.cue('overheat');
  game.blurT = 2.5; document.body.classList.add('overheat');
  hud.say('', '（脑温 +1.00 °C。贴片安全断开，接口被强制摘下。降到 +0.45 °C 以下才能重新戴上。）', 'sys', 6);
}
function start() {
  $('title').classList.add('hidden'); $('fail').classList.add('hidden'); $('pause').classList.add('hidden');
  game.state = 'play';
  // Chrome returns a promise that rejects when lock is refused (no gesture, iframe); dragging still works.
  try { canvas.requestPointerLock?.()?.catch?.(() => {}); } catch { /* older API throws */ }
  audio.start();
}
function pause() { game.state = 'paused'; $('pause').classList.remove('hidden'); audio.suspend(); audio.holdTone(null); }
function retry() {
  robots.reset();
  const s = story.respawnPoint(); player.spawn(s.x, s.y, s.z, s.yaw);
  game.brain = 0; game.lockout = false; game.graceT = 3;
  setThermal(false); setIface(true); game.pingT = 12;
  hud.clearSubs(); story.onRetry();
  start();
}
function endChapter() {
  game.state = 'end'; document.exitPointerLock?.();
  hud.prompt(null); hud.progress(null); audio.holdTone(null);
  $('endcard').classList.remove('hidden');
}
function roam() { $('endcard').classList.add('hidden'); story.roam(); start(); }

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

// 热读 crosshair: raycast every few frames. The stacks are ~13 m wide at 1.2 km (≈0.6°), so aiming
// within 1.3° of one counts as on it.
const ray = new THREE.Raycaster(); ray.far = 3000; const center = new THREE.Vector2();
const fwd = new THREE.Vector3(), tmp = new THREE.Vector3(), STACK_ASSIST = THREE.MathUtils.degToRad(1.3);
function thermalAim() {
  camera.getWorldDirection(fwd);
  for (const s of world.stacks) {
    s.getWorldPosition(tmp).sub(camera.position);
    if (fwd.angleTo(tmp) < STACK_ASSIST) return { T: s.userData.temp, dist: tmp.length(), stack: true };
  }
  ray.setFromCamera(center, camera);
  const hit = ray.intersectObjects(scene.children, true).find(h => h.object.isMesh && !h.object.userData.noThermal && h.object.visible);
  if (!hit) return null;
  const u = hit.object.userData, T = u.tempAt ? u.tempAt(hit.point) : u.tempFn ? u.tempFn() : u.temp;
  return T === undefined ? null : { T, dist: hit.distance, stack: !!u.isStack };
}

const prevState = new Map();
let frameN = 0;
const clock = new THREE.Clock();
function frame() {
  const dt = Math.min(clock.getDelta(), 0.05);
  game.t += dt; frameN++;
  if (game.state === 'play') {
    if (input.pressed('Escape') && !document.pointerLockElement) pause();
    if (input.pressed('KeyQ') && !story.inSeq) {
      if (game.iface) { setIface(false); audio.cue('off'); hud.say('', '（接口已摘下。安听不到你了。）', 'sys'); }
      else if (game.lockout) hud.say('', `（贴片还在冷却：+${game.brain.toFixed(2)} °C，要降到 +${BRAIN.rearm} °C 以下。）`, 'sys', 3);
      else { setIface(true); audio.cue('on'); hud.say('安', '你刚才断线了。没事吧？', 'an'); }
    }
    if (input.pressed('KeyT') && game.iface) { setThermal(!thermal.on); audio.cue('thermal'); }

    game.graceT = Math.max(0, game.graceT - dt);
    ctx.active = game.graceT <= 0 && !story.inSeq;
    player.update(dt);
    player.eyePos(eyeV); player.chestPos(chestV);
    robots.update(dt, ctx);
    for (const r of robots.list) {
      if (prevState.get(r) !== r.state && r.state === 'suspicious' && game.iface) audio.cue('sus');
      prevState.set(r, r.state);
    }

    if (thermal.on && frameN % 6 === 0) {
      const a = story.aim = thermalAim();
      $('t-read').textContent = a && a.T > -10 ? `${a.T.toFixed(1)} °C` + (a.dist > 300 ? ` ±${Math.round(a.dist / 30)}（雨衰减）` : '') : '';
    }
    story.update(dt);
    hud.update(dt);

    if (game.iface && !story.inSeq) {
      game.pingT -= dt;
      if (game.pingT <= 0) {
        game.pingT = 12;
        const n = robots.ping(player.pos, 30);
        $('ping').classList.remove('go'); void $('ping').offsetWidth; $('ping').classList.add('go');
        audio.cue('ping');
        if (n) hud.say('安', '我把你的位置同步给社区机器人了。下雨天，它们会照看你。', 'an');
      }
    }
    // no cooling while the patch is actively focusing, so each reading adds its full 0.25–0.4 (§5.4)
    if (!story.heating) game.brain = Math.max(0, game.brain - dt * (game.iface ? BRAIN.coolOn : BRAIN.coolOff));
    if (game.iface && game.brain >= BRAIN.trip) overheat();
    if (game.lockout && game.brain < BRAIN.rearm) {
      game.lockout = false; ifaceLabel();
      hud.say('', '（贴片已冷却。按 Q 重新戴上接口。）', 'sys', 4);
    }
    if (game.blurT > 0) { game.blurT -= dt; if (game.blurT <= 0) document.body.classList.remove('overheat'); }
  } else if (game.state === 'fail' && input.pressed('KeyR')) retry();
  else if (game.state === 'end' && (input.pressed('Enter') || input.pressed('NumpadEnter'))) roam();

  if (game.state !== 'paused') rain.update(dt, camera);
  if (frameN % 10 === 0) audio.setShelter(rain.shelter(player.pos));
  thermal.update();
  for (const b of world.blinkers) b.m.visible = ((game.t + (b.phase || 0)) % b.period) / b.period < b.duty;
  for (const f of world.flicker) f.visible = Math.random() > 0.04;

  // HUD
  const det = robots.maxDet();
  $('detect').style.opacity = game.iface && det > 0.02 ? 1 : 0;
  $('detect').querySelector('i').style.width = (det * 100) + '%';
  $('brain').querySelector('i').style.width = Math.min(100, game.brain * 100) + '%';
  $('brain').classList.toggle('lock', game.lockout);
  $('brain-v').textContent = `+${game.brain.toFixed(2)}°C`;
  const e = robots.escort;
  $('escort').classList.toggle('hidden', !e);
  if (e) $('escort').textContent = (e.r.cfg.escort === 'taxi' ? '被关怀中 · 车辆到达 ' : '已通知家属 · 到达 ') + Math.ceil(e.t) + 's · 跑出视线可以甩开';
  hud.markers(game.iface && game.state === 'play' ? story.markers() : [], camera, player.pos);
  composer.render();
  input.endFrame();
  requestAnimationFrame(frame);
}
window.__game = { game, player, robots, thermal, scene, camera, world, story, hud, audio, rain };
frame();
