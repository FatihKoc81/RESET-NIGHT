import sys,glob
from PIL import Image,ImageDraw
# sayfa.py cikti.jpg klasör desen [genişlik]
cik,kl,des=sys.argv[1:4]; L=sorted(glob.glob(f'{kl}/{des}')); w=800; im=Image.open(L[0]); h=round(w*im.size[1]/im.size[0]); n=(len(L)+1)//2
W=Image.new('RGB',(w*2,h*n)); d=ImageDraw.Draw(W)
for i,f in enumerate(L): W.paste(Image.open(f).convert('RGB').resize((w,h)),((i%2)*w,(i//2)*h)); d.text(((i%2)*w+300,(i//2)*h+4),f.split('/')[-1][:-4],fill=(255,255,0))
W.save(cik,quality=87)
