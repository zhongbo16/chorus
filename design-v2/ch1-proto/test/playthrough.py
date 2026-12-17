#!/usr/bin/env python3
"""Automated playthrough of chapter 1 (headless Chrome + Playwright).

Starts a static server on 127.0.0.1 for this folder, plays from the title card to the end card and prints
numbered PASS/FAIL checks. Exit code 1 if any check fails.

Input used:
  real:   clicks (start button), keys W / Shift (walking), E (lift, hold-to-read), T (thermal), digit keys
          (magnitude guess, choice), R (retry after failure).
  hooks:  __game.player.yaw/pitch via __game.aimAt() (aiming; the headless browser has no usable mouse
          look), __game.game.graceT (robots look away while the test walks, as AGENTS.md suggests),
          __game.setClock('02:10') (stands in for the in-game wait), __game.player.spawn() (puts the
          player in front of the guide robot for the detection/failure check), __game.smokeLayout()
          (loads nanbu_ch0.json into a throwaway scene).
The browser runs with a dead proxy (127.0.0.1:9) except for 127.0.0.1/localhost, so it cannot reach
anything but this server; every request is also logged and checked.

Usage: python3 test/playthrough.py [--ch0 PATH_TO_nanbu_ch0.json] [--chrome PATH_TO_CHROME]
"""
import functools, http.server, json, math, os, statistics, sys, threading, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHOTS = os.path.join(ROOT, 'shots')
CH0_LAYOUT = '/home/claude/out/layout/nanbu_ch0.json'
if '--ch0' in sys.argv:
    CH0_LAYOUT = sys.argv[sys.argv.index('--ch0') + 1]
CHROME = '/usr/bin/google-chrome'
if '--chrome' in sys.argv:
    CHROME = sys.argv[sys.argv.index('--chrome') + 1]
PORT = 8791
BASE = f'http://127.0.0.1:{PORT}'
ARGS = ["--no-sandbox", "--disable-background-networking", "--disable-sync", "--disable-component-update", "--no-first-run",
        "--disable-default-apps", "--disable-domain-reliability", "--disable-client-side-phishing-detection", "--no-pings",
        "--disable-breakpad",
        "--disable-features=OptimizationHints,Translate,MediaRouter,AutofillServerCommunication,CertificateTransparencyComponentUpdater,SignInProfileCreation,ChromeSignin,PushMessaging",
        "--google-base-url=http://127.0.0.1:9", "--gaia-url=http://127.0.0.1:9", "--lso-url=http://127.0.0.1:9",
        "--proxy-server=http://127.0.0.1:9", "--proxy-bypass-list=127.0.0.1;localhost",
        "--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist",
        "--autoplay-policy=no-user-gesture-required"]


class Server:
    """Static server for the project folder. /test-data/nanbu_ch0.json maps to the read-only chapter 0 layout
    (used only by the loader smoke test; the game itself never asks for it)."""
    def __init__(self, root, port):
        extra = {'/test-data/nanbu_ch0.json': CH0_LAYOUT}

        class H(http.server.SimpleHTTPRequestHandler):
            def __init__(s, *a, **k): super().__init__(*a, directory=root, **k)
            def log_message(s, *a): pass
            def end_headers(s):
                s.send_header('Cache-Control', 'no-store'); super().end_headers()
            def do_GET(s):
                path = s.path.split('?')[0]
                if path in extra:
                    data = open(extra[path], 'rb').read()
                    s.send_response(200); s.send_header('Content-Type', 'application/json'); s.send_header('Content-Length', str(len(data))); s.end_headers(); s.wfile.write(data); return
                super().do_GET()

        class Q(http.server.ThreadingHTTPServer):
            allow_reuse_address = True
        self.srv = Q(('127.0.0.1', port), H)
        threading.Thread(target=self.srv.serve_forever, daemon=True).start()

    def stop(self):
        self.srv.shutdown()


def main():
    from playwright.sync_api import sync_playwright
    for k in ('HTTP_PROXY', 'HTTPS_PROXY', 'http_proxy', 'https_proxy', 'ALL_PROXY', 'all_proxy'):
        os.environ.pop(k, None)
    os.makedirs(SHOTS, exist_ok=True)
    script = json.load(open(os.path.join(ROOT, 'data', 'ch1.json'), encoding='utf-8'))
    results = []
    errors, outside, warnings = [], [], []

    def check(name, ok, detail=''):
        results.append((name, bool(ok), detail))
        print(f'{len(results):2d}. {"PASS" if ok else "FAIL"}  {name}' + (f'  -- {detail}' if detail else ''), flush=True)
        return ok

    srv = Server(ROOT, PORT)
    with sync_playwright() as p:
        b = p.chromium.launch(executable_path=CHROME, args=ARGS)
        pg = b.new_page(viewport={'width': 960, 'height': 540})
        pg.on('console', lambda m: errors.append(m.text[:300]) if m.type == 'error' else (warnings.append(m.text[:200]) if m.type == 'warning' else None))
        pg.on('pageerror', lambda e: errors.append('pageerror: ' + str(e)[:300]))
        pg.on('request', lambda r: None if r.url.startswith(BASE + '/') else outside.append(r.url))
        kb = pg.keyboard
        ev = pg.evaluate

        def wait_for(js, timeout=60, step=0.1):
            t0 = time.time()
            while time.time() - t0 < timeout:
                try:
                    v = ev(js)
                except Exception as e:  # page busy
                    v = None
                if v:
                    return v
                if ev('__game.game.state') == 'paused':
                    pg.click('#resume')
                time.sleep(step)
            return None

        def pos():
            return ev('[__game.player.pos.x, __game.player.pos.y, __game.player.pos.z]')

        def logged(text):
            return f"window.__log.some(l => l.includes({json.dumps(text)}))"

        def subs_text():
            return ev("[...document.querySelectorAll('#subs .line')].map(e => e.textContent).join('\\n')")

        seen_lines = []

        def watch_subs():
            for line in subs_text().split('\n'):
                if line and line not in seen_lines:
                    seen_lines.append(line)

        def walk_to(x, z, sprint=True, tol=0.45, timeout=120):
            t0 = time.time()
            kb.down('KeyW')
            if sprint:
                kb.down('Shift')
            try:
                while time.time() - t0 < timeout:
                    px, py, pz = pos()
                    d = math.hypot(x - px, z - pz)
                    if d < tol:
                        return True
                    ev(f'__game.player.yaw = Math.atan2(-({x} - __game.player.pos.x), -({z} - __game.player.pos.z)); __game.player.pitch = 0')
                    if sprint and d < 2.5:
                        kb.up('Shift'); sprint = False
                    watch_subs()
                    time.sleep(0.03)
                return False
            finally:
                kb.up('KeyW')
                if sprint:
                    kb.up('Shift')

        def hold_read(target, until_js, timeout=60):
            ev(f'__game.aimAt({target[0]}, {target[1]}, {target[2]})')
            time.sleep(0.3)
            kb.down('KeyE')
            ok = wait_for(until_js, timeout)
            kb.up('KeyE')
            return ok

        def answer_guess(answer):
            if not wait_for("!document.getElementById('modal').classList.contains('hidden') && document.getElementById('modal').className === 'guess'", 20):
                return None, None
            labels = ev("[...document.querySelectorAll('#modal button')].map(b => b.textContent)")
            pick = None
            for i, lab in enumerate(labels):
                rng = lab.split(' ', 1)[1].split(' ')[0]
                lo, hi = (float(v) for v in rng.split('–'))
                if lo <= answer < hi:
                    pick = i
            kb.press(f'Digit{pick + 1}')
            wait_for("document.getElementById('modal').classList.contains('hidden')", 10)
            return pick, labels

        def thermal_read(target):
            # let the player come to rest first (walking keeps sliding for a few frames), then aim
            wait_for('Math.hypot(__game.player.vel.x, __game.player.vel.z) < 0.02', 10)
            ev(f'__game.aimAt({target[0]}, {target[1]}, {target[2]})')
            if not ev('__game.thermal.on'):
                kb.press('KeyT')
            wait_for("(t => t ? t : null)(document.getElementById('t-read').textContent)", 10)
            f0 = ev('__game.story.env.game.t')
            wait_for(f'__game.game.t > {f0} + 0.6', 20)  # a few 6-frame refreshes of the read-out
            v = ev("document.getElementById('t-read').textContent")
            try:
                return float(v.split(' ')[0])
            except Exception:
                return None

        # ---------------------------------------------------------------- title
        pg.goto(BASE + '/index.html')
        ok = wait_for("document.getElementById('start').textContent.length > 0 && !!window.__game", 60)
        check('title card shows ch1.json title text', ok and ev("document.querySelector('#title .sub').textContent") == script['title']['sub']
              and ev("document.getElementById('start').textContent") == script['title']['start'],
              ev("document.querySelector('#title .sub').textContent") if ok else 'page did not start')
        nraw = ev('__game.world.stats')
        check('18,000 corridor niches are instanced (6 InstancedMesh of 3,000, plus the 400-niche wall)',
              ev("[...__game.world.byId.values()].filter(o => o.isInstancedMesh && /niches_/.test(o.name)).reduce((a, o) => a + o.count, 0)") == 18000
              and ev("[...__game.world.byId.values()].filter(o => o.isInstancedMesh && /niches_/.test(o.name)).length") == 6,
              f"stats {nraw}")
        ev("""(() => { window.__log = [];
          new MutationObserver(ms => { for (const m of ms) for (const n of m.addedNodes) if (n.nodeType === 1) __log.push(n.textContent); }).observe(document.getElementById('subs'), { childList: true });
          const ph = document.getElementById('phone');
          new MutationObserver(() => { if (!ph.classList.contains('hidden')) __log.push('PHONE:' + ph.textContent); }).observe(ph, { attributes: true, childList: true }); })()""")
        pg.click('#start')
        time.sleep(1.0)
        ev('__game.game.graceT = 1e9')  # robots look away while the test walks
        intro_sys = script['intro'][1][1]
        check('intro plays (sys line from ch1.json intro)', wait_for(logged(intro_sys), 30))

        # lobby screenshot
        ev('__game.aimAt(-46, 1.3, 3)')
        time.sleep(1.2)
        pg.screenshot(path=os.path.join(SHOTS, '01_lobby.png'))

        # ---------------------------------------------------------------- lift
        ev('__game.aimAt(-40, 1.2, -7)')
        time.sleep(0.4)
        prompt = ev("document.getElementById('prompt').textContent")
        kb.press('KeyE')
        ok = wait_for('__game.player.pos.y > 50', 10)
        check('lift: E at the lobby lift gate puts the player on floor 14', ok, f'prompt "{prompt}", y={pos()[1]:.1f}')

        # ---------------------------------------------------------------- walk to corridor B east end (real W/Shift)
        route = [(-12, 0), (-12, -4.3), (-3, -4.3), (-3, 0), (45, 0)]
        ok = all(walk_to(x, z) for x, z in route)
        check('walk lift hall → hub → corridor B (real W/Shift keys)', ok, f'pos {[round(v, 2) for v in pos()]}')
        # corridor in visible light
        ev('__game.perf.dts.length = 0')
        ev('__game.aimAt(60, 53.4, -0.2)')
        time.sleep(4.0)
        dts = ev('__game.perf.dts.slice()')
        pg.screenshot(path=os.path.join(SHOTS, '02_corridor_visible.png'))
        ok = walk_to(58.75, -0.62, sprint=False)
        check('reach the idle niche B-0417 at the east end', ok, f'pos {[round(v, 2) for v in pos()]}, clock {ev("__game.story.clockText()")}')

        # ---------------------------------------------------------------- read 1: idle niche
        idle = ev('__game.story.reads.idle.pos.toArray()')
        active = ev('__game.story.reads.active.pos.toArray()')
        ticket = ev('__game.story.reads.ticket.pos.toArray()')
        order = []
        ok = hold_read(idle, "document.getElementById('modal').className === 'guess'", 40)
        pick, labels = answer_guess(script['reads']['idle']['guess']['answer'])
        check('idle read: hold E → magnitude guess appears first (mental_mode magnitude_guess)', ok and pick is not None, f'options {labels}, picked {pick}')
        res_line = script['reads']['idle']['result'][1][1]
        ok = wait_for(logged(res_line), 30)
        if ev('__game.story.done.idle'):
            order.append('idle')
        check('idle read result shows (data line from ch1.json)', ok, res_line)

        # ---------------------------------------------------------------- thermal before 02:10
        clock_before = ev('__game.story.clockText()')
        lower = lambda q: [q[0] - 0.04, q[1] - 0.08, q[2]]  # below the nameplate and the 02:10 note
        t_before = thermal_read(lower(active))
        check('thermal at B-0388 before 02:10 is 29 ± 0.5 °C', t_before is not None and abs(t_before - 29) <= 0.5, f'{t_before} °C at clock {clock_before}')
        kb.press('KeyT')
        ev(f'__game.aimAt({active[0]}, {active[1]}, {active[2]})')
        time.sleep(0.4)
        prompt = ev("document.getElementById('prompt').textContent")
        kb.down('KeyE'); time.sleep(1.5); kb.up('KeyE')
        check('active niche cannot be read before 02:10', not ev('__game.story.done.active') and ev("document.getElementById('modal').classList.contains('hidden')"), f'prompt "{prompt}"')

        # ---------------------------------------------------------------- 02:10
        ev("__game.setClock('02:10')")
        time.sleep(0.3)
        t_plate = thermal_read(active)
        t_after = thermal_read(lower(active))
        t_neigh = thermal_read(lower(idle))
        check('thermal at B-0388 after 02:10 is 33 ± 0.5 °C, neighbour B-0417 still 29', t_after is not None and abs(t_after - 33) <= 0.5 and t_neigh is not None and abs(t_neigh - 29) <= 0.5,
              f'B-0388 {t_after} °C (its nameplate {t_plate} °C), B-0417 {t_neigh} °C, clock {ev("__game.story.clockText()")}')
        # thermal screenshot: step back down the corridor, warm niche in frame and under the crosshair
        kb.press('KeyT')
        walk_to(56.2, 0.2, sprint=False)
        t_far = thermal_read(lower(active))
        pg.screenshot(path=os.path.join(SHOTS, '03_corridor_thermal_0210.png'))
        kb.press('KeyT')
        check('thermal view screenshot has the warm niche under the crosshair (33 °C)', t_far is not None and abs(t_far - 33) <= 0.5, f'{t_far} °C from 2.8 m')
        walk_to(58.9, -0.62, sprint=False)

        # ---------------------------------------------------------------- read 2: active niche
        ok = hold_read(active, "document.getElementById('modal').className === 'guess'", 40)
        pick, labels = answer_guess(script['reads']['active']['guess']['answer'])
        res_line = script['reads']['active']['result'][2][1]
        yao_line = script['reads']['active']['result'][4][1][0][1]
        ok2 = wait_for(logged(yao_line), 150)
        if ev('__game.story.done.active'):
            order.append('active')
        pg.screenshot(path=os.path.join(SHOTS, '04_clamp_reading.png'))
        ok3 = ev(logged(res_line))
        check('active read after 02:10: guess, then result and the yao_if line for "idle read first"', ok and pick is not None and ok2 and ok3,
              f'guess shown {bool(ok)}, options {labels}, picked {pick}, result line {bool(ok3)}, yao_if line {bool(ok2)}: {yao_line}')

        # ---------------------------------------------------------------- detection + failure + retry
        ev('__game.game.graceT = 0')
        ev('(() => { const r = __game.robots.list.find(r => r.name === "导览员"); r.reset(); __game.player.spawn(r.pos.x + 3.2, 52, r.pos.z + 0.01, 0); __game.aimAt(r.pos.x, 53.2, r.pos.z); window.__detMax = 0; })()')
        det_ok = wait_for('(window.__detMax = Math.max(window.__detMax, __game.robots.maxDet())) > 0.2', 40)
        check('a robot (导览员) seeing the player raises detection', det_ok, f'max detection {ev("window.__detMax"):.2f}, detect bar opacity {ev("document.getElementById(\'detect\').style.opacity")}')
        esc_seen = wait_for("!document.getElementById('escort').classList.contains('hidden') && document.getElementById('escort').textContent", 60)
        ok = wait_for("!document.getElementById('fail').classList.contains('hidden')", 120)
        ftitle = ev("document.getElementById('fail-title').textContent")
        pg.screenshot(path=os.path.join(SHOTS, '05_fail_escort.png'))
        check('being escorted ends in the failure screen (fail.audit)', ok and ftitle == script['fail']['audit']['title'], f'escort bar "{esc_seen}", title "{ftitle}"')
        kb.press('KeyR')
        wait_for("document.getElementById('fail').classList.contains('hidden')", 10)
        time.sleep(0.5)
        chk = ev('__game.world.reads.active.check')
        px, py, pz = pos()
        check('R retries at the last reading point (active check_pos)', math.hypot(px - chk[0], pz - chk[2]) < 0.5 and abs(py - 52) < 0.3, f'pos {[round(v, 2) for v in (px, py, pz)]}, check_pos {chk}')
        ev('__game.game.graceT = 1e9')

        # ---------------------------------------------------------------- read 3: ticket
        ok = hold_read(ticket, "!document.getElementById('ticket').classList.contains('hidden')", 40)
        if ev('__game.story.done.ticket'):
            order.append('ticket')
        lab = script['reads']['ticket']['result'][1][1]
        ok2 = wait_for(f"document.getElementById('ticket').textContent.includes({json.dumps(lab)})", 10)
        check('ticket read shows the ticket panel with the grey ping_label', ok and ok2 and script['reads']['ticket']['result'][0][1]['lines'][0] in ev("document.getElementById('ticket').textContent"))
        check('objectives completed in order idle → active → ticket', order == ['idle', 'active', 'ticket'] and ev("[...document.querySelectorAll('#obj-list li')].every(l => l.classList.contains('done'))"), str(order))

        # ---------------------------------------------------------------- all_read: ledger + choice
        ok = wait_for("!document.getElementById('ledger').classList.contains('hidden') && document.getElementById('ledger').textContent", 40)
        check('ledger panel (ch1.json ledger) appears after all reads', ok and script['ledger']['title'] in (ok or ''))
        ok = wait_for("document.getElementById('modal').className === 'choice'", 40)
        opts = ev("[...document.querySelectorAll('#modal button')].map(b => b.textContent)")
        kb.press('Digit1')
        time.sleep(0.5)
        flags = ev('__game.story.flags')
        branch_line = script['all_read'][-1][2]['true'][0][1]
        ok2 = wait_for(logged(branch_line), 40)
        check('choice records its flag (option 1 → ch1_forced = true) and plays the branch', ok and flags.get('ch1_forced') is True and flags.get('ch1_second_line') == 0 and ok2, f'options {opts}, flags {flags}')

        # ---------------------------------------------------------------- ending with 陆衡
        lu_line = script['ending'][2][2]
        ok = wait_for(logged(lu_line), 200)
        lh = ev("(g => g ? [g.position.x, g.position.y, g.position.z] : null)(__game.story.walker && __game.story.walker.g)")
        if lh:
            ev(f'__game.aimAt({lh[0]}, {lh[1] + 1.5}, {lh[2]})')
        time.sleep(0.8)
        pg.screenshot(path=os.path.join(SHOTS, '06_ending_lu_heng.png'))
        d = math.hypot(lh[0] - pos()[0], lh[2] - pos()[2]) if lh else -1
        check('ending: 陆衡 walks in and speaks (ch1.json ending)', ok and lh and d < 4.0, f'陆衡 at {d:.1f} m')
        ok = wait_for(logged(script['ending'][9][2]), 150)
        check('ending phone message (ch1.json) appears', ok)

        # ---------------------------------------------------------------- end card
        ok = wait_for("!document.getElementById('endcard').classList.contains('hidden')", 150)
        time.sleep(0.8)
        pg.screenshot(path=os.path.join(SHOTS, '07_endcard.png'))
        check('end card appears with ch1.json endcard text', ok and ev("document.getElementById('e-title').textContent") == script['endcard']['title'])

        # ---------------------------------------------------------------- loader smoke test with chapter 0
        try:
            r = ev("__game.smokeLayout('/test-data/nanbu_ch0.json')")
            check('nanbu_ch0.json loads through the layout loader without exceptions', r and r['entities'] == 722 and r['spawn'], json.dumps(r, ensure_ascii=False)[:300])
        except Exception as e:
            check('nanbu_ch0.json loads through the layout loader without exceptions', False, str(e)[:300])

        unknown = ev('[...__game.story.unknownSteps]')
        check('every step type in ch1.json is implemented', not unknown, str(unknown))
        time.sleep(0.5)
        check('no console errors', not errors, '; '.join(errors[:5]))
        check('no requests to anything but the local server', not outside, '; '.join(outside[:5]))
        b.close()
    srv.stop()

    if dts:
        ms = sorted(x * 1000 for x in dts)
        print(f'frame time (headless SwiftShader, 960x540, corridor B looking east): median {statistics.median(ms):.0f} ms, p95 {ms[int(len(ms) * 0.95) - 1]:.0f} ms over {len(ms)} frames')
    if warnings:
        print('console warnings:', len(warnings), '| first:', warnings[0])
    failed = [r for r in results if not r[1]]
    print(f'\n{len(results) - len(failed)} passed, {len(failed)} failed')
    return 1 if failed else 0


if __name__ == '__main__':
    sys.exit(main())
