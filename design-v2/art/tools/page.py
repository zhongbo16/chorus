import sys,os,base64,time
from playwright.sync_api import sync_playwright
root=os.path.abspath(os.path.join(os.path.dirname(__file__),'..'))
ARGS=["--no-sandbox","--disable-background-networking","--disable-sync","--no-first-run","--disable-component-update","--disable-default-apps","--disable-domain-reliability","--disable-client-side-phishing-detection","--proxy-server=http://127.0.0.1:9","--no-pings","--disable-breakpad","--metrics-recording-only","--disable-features=OptimizationHints,Translate,MediaRouter,AutofillServerCommunication"]
def run(width, out, extras=False, thermal=False):
    with sync_playwright() as p:
        b=p.chromium.launch(executable_path="/usr/bin/google-chrome",args=ARGS)
        pg=b.new_page(viewport={'width':width,'height':900}, device_scale_factor=1)
        errs=[]
        pg.on('console',lambda m: errs.append(m.type+': '+m.text) if m.type in('error','warning') else None)
        pg.on('pageerror',lambda e: errs.append('pageerror: '+str(e)))
        reqs=[]
        pg.on('request',lambda r: reqs.append(r.url) if not r.url.startswith(('file:','data:','blob:')) else None)
        t0=time.time()
        pg.goto('file://'+root+'/index.html'); 
        pg.wait_for_function('CHORUS.frames.length>0 && CHORUS.frames[0].done', timeout=20000)
        first=time.time()-t0
        H=pg.evaluate('document.body.scrollHeight')
        y=0
        while y<H:
            pg.evaluate(f'window.scrollTo(0,{y})'); pg.wait_for_timeout(250); y+=700
            H=pg.evaluate('document.body.scrollHeight')
        pg.wait_for_function('CHORUS.frames.every(f=>f.done)', timeout=60000)
        if thermal: pg.keyboard.press('t'); pg.wait_for_timeout(700)
        pg.evaluate('window.scrollTo(0,0)'); pg.wait_for_timeout(300)
        pg.screenshot(path=out, full_page=True)
        times=pg.evaluate('CHORUS.frames.map(f=>Math.round(f.ms||0))')
        if extras:
            r=pg.evaluate('''()=>{const w=document.getElementById('lineup-wrap');const v=w.querySelector('canvas.vi'),t=w.querySelector('canvas.th');const c=document.createElement('canvas');c.width=1600;c.height=1640;const g=c.getContext('2d');g.drawImage(v,0,0);g.drawImage(t,0,820);return c.toDataURL('image/png')}''')
            open(root+'/shots/lineup.png','wb').write(base64.b64decode(r.split(',')[1]))
            pg.add_style_tag(content='.bar{display:none!important}')
            pg.locator('#robot-list').screenshot(path=root+'/shots/robots.png')
            pg.locator('#script').screenshot(path=root+'/shots/colorscript.png')
        print(width,'first scene ms %.0f'%(first*1000),'frame ms',times)
        print('ERR',errs); print('EXTERNAL REQUESTS',reqs)
        b.close()
if __name__=='__main__':
    run(int(sys.argv[1]), sys.argv[2], extras=len(sys.argv)>3 and sys.argv[3]=='x', thermal=len(sys.argv)>3 and sys.argv[3]=='t')
