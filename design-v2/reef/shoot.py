# 截图（第三版）：python3 shoot.py
# Playwright + /usr/bin/google-chrome，启动参数与 tickets/shoot.py 相同，另加 --proxy-server=http://127.0.0.1:9；代理环境变量已清掉。
import os, json, glob
for k in ['HTTP_PROXY','HTTPS_PROXY','http_proxy','https_proxy','ALL_PROXY','all_proxy','NO_PROXY','no_proxy']: os.environ.pop(k, None)
from playwright.sync_api import sync_playwright
ARGS=["--no-sandbox","--disable-background-networking","--disable-sync","--disable-component-update","--no-first-run","--disable-default-apps","--disable-domain-reliability","--disable-client-side-phishing-detection","--no-pings","--disable-breakpad","--disable-features=OptimizationHints,Translate,MediaRouter,AutofillServerCommunication,CertificateTransparencyComponentUpdater,SignInProfileCreation,ChromeSignin,PushMessaging","--google-base-url=http://127.0.0.1:9","--gaia-url=http://127.0.0.1:9","--lso-url=http://127.0.0.1:9","--proxy-server=http://127.0.0.1:9"]
HERE=os.path.dirname(os.path.abspath(__file__))
URL="file://"+HERE+"/index.html"
OUT=os.path.join(HERE,'shots')
for f in glob.glob(OUT+'/*.png'): os.remove(f)
def st(page, js): return page.evaluate("(()=>{const S=window.__reef.S(),C=window.__reef.C;"+js+"})()")
def shot(page, name, W, full=False):
    page.wait_for_timeout(250); page.screenshot(path=f'{OUT}/{W}_{name}.png', full_page=full)
# 截图用的走法：走显然的一侧，但避开亮灯（给热读留次数）；peek=True 时偷看巡检员并避开
POLICY="""const N=S.night,f=N.fork,L=C.LEVEL[f];let s=C.obvious(f)||'L';const o=s==='L'?'R':'L';
 if(L[s].lit&&!L[o].lit) s=o; if(PEEK&&N.here===s) s=o; return s;"""
def step(page, peek=False):
    s=st(page,"const PEEK="+('true' if peek else 'false')+";"+POLICY)
    page.keyboard.press('ArrowLeft' if s=='L' else 'ArrowRight'); page.wait_for_timeout(60)
report={}
def handle_overlays(page, W, shots_taken):
    if page.locator('#reveal.show').count():
        if 'reveal' not in shots_taken:
            shot(page,'5_reveal_log',W); shot(page,'5_reveal_log_full',W,True); shots_taken.add('reveal')
        page.click('#revgo'); page.wait_for_timeout(150); return True
    if page.locator('#nightend.show').count():
        page.click('#nego'); page.wait_for_timeout(200); return True
    return False
with sync_playwright() as p:
    b=p.chromium.launch(executable_path="/usr/bin/google-chrome",args=ARGS)
    for (W,H,mob) in [(1440,900,False),(390,844,True)]:
        ctx=b.new_context(viewport=dict(width=W,height=H),has_touch=mob,is_mobile=mob,device_scale_factor=1)
        page=ctx.new_page(); errs=[]; reqs=[]; taken=set()
        page.on('console', lambda m: errs.append(m.type+': '+m.text) if m.type in ('error','warning') else None)
        page.on('pageerror', lambda e: errs.append('pageerror: '+str(e)))
        page.on('request', lambda r: reqs.append(r.url) if not r.url.startswith(('file:','data:')) else None)
        page.goto(URL); page.wait_for_timeout(400)
        report[f'{W}_stations_on_title_map']=page.locator('#map rect.stn').count()
        shot(page,'1_title',W)
        page.click('#introcard'); page.wait_for_timeout(150)
        report[f'{W}_stations_before_first_move']=page.locator('#map rect.stn').count()
        for i in range(4): step(page)
        page.keyboard.press('n'); shot(page,'2_station_notebook',W); page.keyboard.press('n')
        # 第一夜：照习惯走完（会在站上被拦），拍第一次被拦和日志
        n=0
        while n<120 and 'caught1' not in taken:
            if handle_overlays(page,W,taken): continue
            if not st(page,"return S.night.status==='walking'"): page.wait_for_timeout(600); n+=1; continue
            before=st(page,"return S.night.catches")
            step(page); n+=1
            if st(page,"return S.night.catches")>before:
                shot(page,'4_stopped',W); taken.add('caught1')
        # 走完这一夜
        n=0
        while n<120 and st(page,"return S.nights.length")<2:
            if handle_overlays(page,W,taken): continue
            if st(page,"return S.night.status==='walking'"): step(page)
            else: page.wait_for_timeout(600)
            n+=1
        # 第二夜：走到第 5 岔口（巡检站），热读
        n=0
        while n<20 and st(page,"return S.night.status==='walking' && S.night.fork<4"):
            if handle_overlays(page,W,taken): continue
            step(page); n+=1
        report[f'{W}_n2_at_station']=st(page,"return {fork:S.night.fork+1, here:S.night.here, seen:S.night.seen}")
        if st(page,"return S.night.status==='walking' && !!S.night.here"):
            page.keyboard.press('t'); shot(page,'3_heat_guarded',W)
            # 照习惯走进去：被拦下，揭示之后的那一句
            s_=st(page,"return S.night.here"); page.keyboard.press('ArrowLeft' if s_=='L' else 'ArrowRight'); page.wait_for_timeout(120)
            shot(page,'4b_stopped_after_reveal',W)
        # 偷看巡检员，走到岸，拍终局
        nights=0
        while nights<10 and not page.locator('#final.show').count():
            n=0
            while st(page,"return S.night.status==='walking'") and n<80 and not page.locator('.ov.show').count():
                step(page, peek=True); n+=1
            page.wait_for_timeout(700)
            if page.locator('#final.show').count(): break
            handle_overlays(page,W,taken); handle_overlays(page,W,taken)
            nights+=1
        page.wait_for_selector('#final.show', timeout=4000)
        shot(page,'6_final',W); shot(page,'6_final_full',W,True)
        report[f'{W}_final']=st(page,"return {nights:S.nights.length, steps:S.log.length}")
        report[f'{W}_shots']=sorted(taken)
        report[f'{W}_errors']=errs; report[f'{W}_requests']=reqs
        ctx.close()
    b.close()
json.dump(report, open(os.path.join(OUT,'report.json'),'w'), ensure_ascii=False, indent=1)
print(json.dumps(report, ensure_ascii=False))
