import os,glob
from PIL import Image, ImageDraw, ImageFont
root=os.path.abspath(os.path.join(os.path.dirname(__file__),'..'))
font=ImageFont.truetype('/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',18,index=2) if os.path.exists('/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc') else None
names=['01_hawker','02_niches','03_noon','04_tunnel','05_seawall','06_newtown','07_blackout','08_coral','09_rehearsal','10_dawn']
titles=['01 熟食中心雨夜','02 公司骨灰楼','03 白昼的空城','04 地下货运隧道','05 风暴潮界碑','06 托管新城','07 2040 灯灭之夜','08 机器珊瑚与北岸','09 排练厅','10 日出海堤']
for kind,label in (('visible','可见光'),('thermal','热读')):
    tw,th,pad,cap=780,439,14,30
    W=2*tw+3*pad; H=5*(th+cap)+6*pad+40
    sh=Image.new('RGB',(W,H),(11,12,14)); d=ImageDraw.Draw(sh)
    d.text((pad,12),'齐声 CHORUS · 概念美术 · 场景十幅 · '+label,fill=(220,224,230),font=font)
    for i,n in enumerate(names):
        im=Image.open(f'{root}/shots/{n}_{kind}.png').convert('RGB').resize((tw,th),Image.LANCZOS)
        x=pad+(i%2)*(tw+pad); y=40+pad+(i//2)*(th+cap+pad)
        sh.paste(im,(x,y)); d.text((x,y+th+5),titles[i],fill=(170,176,186),font=font)
    sh.save(f'{root}/shots/sheet_{kind}.png'); print(kind,sh.size)
