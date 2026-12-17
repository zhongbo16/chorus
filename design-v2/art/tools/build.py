import os,sys
d=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','src')
order=['lib.js','draw.js','actors.js']+sorted(f for f in os.listdir(d) if f.startswith('scene'))+['extras.js','app.js']
js='\n'.join(open(os.path.join(d,f),encoding='utf8').read() for f in order if os.path.exists(os.path.join(d,f)))
js=js.replace("'use strict';","")
html=open(os.path.join(d,'page.html'),encoding='utf8').read().replace('/*JS*/',"'use strict';\n"+js)
open(os.path.join(d,'..','index.html'),'w',encoding='utf8').write(html)
print('built',len(html))
