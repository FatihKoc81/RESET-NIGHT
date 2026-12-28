"""Ortak dokuların kopyalarını siler (gercek_harita.gd ORTAK) ve elle yapılmış .import ayarlarını geri alır"""
import re,os,subprocess
R='/home/claude/reset-night/godot/'; s=open(R+'scripts/gercek_harita.gd').read(); b=s[s.index('const ORTAK'):]; b=b[:b.index('\n}')]
for a,_ in re.findall(r'"(\w+)": "(\w+)"',b):
    for e in ('.jpg','.jpg.import','.png','.png.import'):
        f=R+'assets/gercek/harita/dokular/'+a+e
        if os.path.exists(f): os.remove(f)
subprocess.run(['git','checkout','--','godot/assets/gercek/harita/dokular/esya_orm.jpg.import','godot/assets/gercek/harita/dokular/yazi_orm.jpg.import'],cwd='/home/claude/reset-night')
