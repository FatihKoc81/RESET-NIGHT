"""önce / sonra / rakip: karsi.py çıktı önce.jpg sonra.jpg rakip.jpg [yazı]. Rakip resmi yalnız karşılaştırma içindir, oyuna girmez."""
import sys
from PIL import Image,ImageDraw,ImageFont
o,a,b,c=sys.argv[1:5]; f=ImageFont.truetype('/home/claude/reset-night/godot/assets/fonts/BarlowCondensed-SemiBold.ttf' if __import__('os').path.exists('/home/claude/reset-night/godot/assets/fonts/BarlowCondensed-SemiBold.ttf') else __import__('glob').glob('/home/claude/reset-night/godot/assets/**/Barlow*.ttf',recursive=True)[0],44)
W=1600; r=[]
for p,t in ((a,'1.29.0'),(b,'1.30.0'),(c,sys.argv[5] if len(sys.argv)>5 else 'Rakip')):
    i=Image.open(p).convert('RGB'); w,h=i.size; H=720; k=max(W/w,H/h); i=i.resize((round(w*k),round(h*k)),Image.LANCZOS); x=(i.size[0]-W)//2; y=(i.size[1]-H)//2; i=i.crop((x,y,x+W,y+H)); d=ImageDraw.Draw(i,'RGBA'); tw=d.textlength(t,font=f); d.rectangle((0,H-64,tw+44,H),fill=(0,0,0,170)); d.text((22,H-60),t,font=f,fill=(255,255,255)); r.append(i)
S=Image.new('RGB',(W,H*3+16)); [S.paste(i,(0,n*(H+8))) for n,i in enumerate(r)]; S.save(o,quality=90)
