"""Karakter ekranındaki küçük resimleri oyundaki gerçek modellerle değiştirir."""
import sys
from PIL import Image,ImageDraw,ImageFilter
kl,hedef=sys.argv[1],'/home/claude/reset-night/godot/assets/ui/menu/characters.jpg'
im=Image.open('/home/claude/chars_eski.jpg').convert('RGB'); s=im.size[0]/928
for ad,(x,y,w,h) in (('survivor',(51,62,92,63)),('defender_f',(157,62,92,63)),('swat',(51,133,92,63)),('raider_punk_f',(157,133,92,63))):
    x0,y0,x1,y1=[round(v*s) for v in (x+2,y+2,x+w-2,y+h-2)]; W,H=x1-x0,y1-y0
    p=Image.open(f'{kl}/portre-{ad}.png').convert('RGB'); r=p.size[0]/p.size[1]; q=W/H
    if r>q: d=round(p.size[1]*q); a=(p.size[0]-d)//2; p=p.crop((a,0,a+d,p.size[1]))
    else: d=round(p.size[0]/q); p=p.crop((0,0,p.size[0],d))
    p=p.resize((W,H),Image.LANCZOS)
    m=Image.new('L',(W*4,H*4),0); ImageDraw.Draw(m).rounded_rectangle((0,0,W*4-1,H*4-1),radius=int(6*s*4),fill=255); m=m.resize((W,H),Image.LANCZOS); im.paste(p,(x0,y0),m)
im.save(hedef,quality=92,subsampling=0); im.save('/home/claude/chars.jpg',quality=88)
