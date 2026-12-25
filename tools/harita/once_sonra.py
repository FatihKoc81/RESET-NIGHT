"""Aynı açıdan önce (1.27.0) ve sonra (1.28.0) resimleri."""
from PIL import Image,ImageDraw,ImageFont
import os
E='/home/claude/cikti0/cikti/'; Y='/home/claude/c1b/cikti/'; H='/mnt/project-files/reset-night/gercekci-1.28.0/'; os.makedirs(H,exist_ok=True)
F='/home/claude/reset-night/godot/assets/fonts/Anton-Regular.ttf'
def ikili(ad,a,b,w=1600):
    A,B=[Image.open(p).convert('RGB') for p in (a,b)]; h=round(w*A.size[1]/A.size[0]); W=Image.new('RGB',(w,h*2+8),(150,20,20)); d=ImageDraw.Draw(W); f=ImageFont.truetype(F,46)
    for i,(im,t) in enumerate(((A,'ÖNCE'),(B,'SONRA'))):
        y=i*(h+8); W.paste(im.resize((w,h),Image.LANCZOS),(0,y)); b_=d.textbbox((0,0),t,font=f); x=w//2-(b_[2]//2); d.rectangle((x-18,y+h-78,x+b_[2]+18,y+h-12),fill=(12,12,14)); d.text((x,y+h-78),t,font=f,fill=(255,255,255) if i else (190,190,190))
    W.save(H+ad+'.jpg',quality=90); return W
if __name__=='__main__':
    for ad,n in (('once-sonra-karakol','oyun-01'),('once-sonra-liman','oyun-04'),('once-sonra-menu','menu-ana')): ikili(ad,E+n+'.jpg',Y+n+'.jpg')
    W=Image.new('RGB',(1600,1448)); [W.paste(Image.open(Y+f'gez-{n}.jpg').convert('RGB').resize((796,358),Image.LANCZOS),((i%2)*804,(i//2)*363)) for i,n in enumerate(('01-4','01-6','01-8','02-1','02-3','02-5','01-1','02-8'))]; W.save(H+'yeni-haritalar.jpg',quality=90)
    print(os.listdir(H))
    # Araba yakından: aynı kare, aynı yer.
    K=(860,270,1260,450)
    for t,D in (('a',E),('b',Y)): Image.open(D+'oyun-04.jpg').convert('RGB').resize((1600,720)).crop(K).resize((1600,720),Image.LANCZOS).save(f'/home/claude/k{t}.png')
    ikili('once-sonra-araba','/home/claude/ka.png','/home/claude/kb.png')
