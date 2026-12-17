import sys,base64,os,time
from playwright.sync_api import sync_playwright
root=os.path.abspath(os.path.join(os.path.dirname(__file__),'..'))
which=sys.argv[1:]  # scene indices (1-based) or 'all'
with sync_playwright() as p:
    b=p.chromium.launch(executable_path="/usr/bin/google-chrome",args=["--no-sandbox","--disable-background-networking","--disable-sync","--no-first-run","--disable-component-update","--disable-default-apps","--disable-domain-reliability","--disable-client-side-phishing-detection","--proxy-server=http://127.0.0.1:9","--no-pings","--disable-breakpad","--metrics-recording-only","--disable-features=OptimizationHints,Translate,MediaRouter,AutofillServerCommunication"])
    pg=b.new_page(viewport={'width':1440,'height':900})
    errs=[]
    pg.on('console',lambda m: errs.append(m.text) if m.type in('error','warning') else None)
    pg.on('pageerror',lambda e: errs.append(str(e)))
    pg.goto('file://'+root+'/index.html'); pg.wait_for_timeout(300)
    metas=pg.evaluate('CHORUS.SCENE_META.map(m=>m.id)')
    idx=range(1,11) if (not which or which==['all']) else [int(x) for x in which]
    for i in idx:
        t=time.time()
        r=pg.evaluate('''(i)=>{const t0=performance.now();const r=CHORUS.renderScene(CHORUS.SCENE_META[i]);return [r.vi.toDataURL('image/png'),r.th.toDataURL('image/png'),performance.now()-t0]}''',i-1)
        for k,name in ((0,'visible'),(1,'thermal')):
            open(f'{root}/shots/{metas[i-1]}_{name}.png','wb').write(base64.b64decode(r[k].split(',')[1]))
        print(metas[i-1],'%.0f ms'%r[2])
    print('ERR',errs)
    b.close()
