"""CC0 kaplama getirici (Poly Haven + ambientCG aynaları). dok('asphalt_02') -> dict(alb,nor,rough,ao,disp,op) PIL ; kaynak kaydı tutar"""
import os,subprocess,json,fcntl
from PIL import Image
K='/home/claude/zuujis-cc0/'; IX='/tmp/cc0ix.json'
def _ix():
    if os.path.exists(IX): return json.load(open(IX))
    d={}
    for r in sorted(os.listdir(K)):
        if os.path.isdir(K+r+'/.git') and 'opengameart' not in r:
            for n in subprocess.run(['git','-C',K+r,'ls-tree','--name-only','HEAD'],capture_output=True,text=True).stdout.split():
                if '.' not in n and n!='previews': d.setdefault(n,r)
    json.dump(d,open(IX,'w')); return d
IXD=_ix()
def klasor(ad,k=1):
    r=IXD[ad]; acg='ambientcg' in r; s=(f'{ad}/{k}K-JPG' if acg else f'{ad}/{k}k'); d=f'{K}{r}/{s}'
    if not os.path.exists(d+'/.tamam'):
        with open('/tmp/cc0.kilit.'+r,'w') as kl:
            fcntl.flock(kl,fcntl.LOCK_EX)
            if not os.path.exists(d+'/.tamam'):
                subprocess.run(['git','-C',K+r,'checkout','-q','HEAD','--',s],timeout=50,capture_output=True)
                if os.path.isdir(d): open(d+'/.tamam','w').close()
    if not os.path.isdir(d): raise FileNotFoundError(d)
    with open('/home/claude/uret/kullanilan_cc0.txt','a') as f: f.write(f"{ad} | {'ambientCG' if acg else 'Poly Haven'}\n")
    return d
def dok(ad,k=1):
    d=klasor(ad,k); fs=[os.path.join(a,x) for a,_,b in os.walk(d) for x in b if x.lower().endswith(('.jpg','.png','.jpeg'))]
    def g(*s):
        for q in s:
            for f in fs:
                if q in os.path.basename(f):
                    try: return Image.open(f)
                    except Exception: return None
    r=dict(alb=g('_Color','_diff','_col_'),nor=g('_NormalGL','_nor_gl'),rough=g('_Roughness','_rough'),ao=g('_AmbientOcclusion','_ao_'),arm=g('_arm'),op=g('_Opacity','_alpha'),metal=g('_Metalness','_metal'),disp=g('_Displacement','_disp'))
    if r['arm'] is not None: a=r['arm'].convert('RGB').split(); r['ao'],r['rough'],r['metal']=a
    return r
