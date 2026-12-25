import sys;sys.path.insert(0,'/home/claude/at')
import numpy as np,math,glt,silah
from PIL import Image,ImageDraw,ImageFilter,ImageChops
D='/home/claude/reset-night/godot/assets/arayuz/'; S=4; N=192*S
def yeni(w=N,h=N): im=Image.new('L',(w,h),0); return im,ImageDraw.Draw(im)
P=lambda *a:[(x*N/100,y*N/100) for x,y in a]
def cizgi(d,pts,w,f=255):
    q=P(*pts); w=w*N/100; d.line(q,fill=f,width=int(w),joint='curve')
    for x,y in (q[0],q[-1]): d.ellipse([x-w/2,y-w/2,x+w/2,y+w/2],fill=f)
def daire(d,x,y,r,f=255,w=None):
    x,y,r=x*N/100,y*N/100,r*N/100; d.ellipse([x-r,y-r,x+r,y+r],fill=f if w is None else None,outline=f if w else None,width=int(w*N/100) if w else 0)
def yay(d,x,y,r,a,b,w,f=255): x,y,r=x*N/100,y*N/100,r*N/100; d.arc([x-r,y-r,x+r,y+r],a,b,fill=f,width=int(w*N/100))
def kut(d,x0,y0,x1,y1,r=0,f=255): d.rounded_rectangle([x0*N/100,y0*N/100,x1*N/100,y1*N/100],r*N/100,fill=f)
def golge_ag(yol,W,H,eksen=(2,1),don=0,yon=-1,dolgu=.94):
    g=glt.G(yol); T=[]
    for n in g.j['nodes']:
        if 'mesh' in n:
            for p in g.j['meshes'][n['mesh']]['primitives']: V=g.acc(p['attributes']['POSITION']).astype(float); T.append(V[g.acc(p['indices']).reshape(-1,3)])
    T=np.concatenate(T); X=T[...,eksen[0]]*yon; Y=-T[...,eksen[1]]; c,s=math.cos(don),math.sin(don); X,Y=X*c-Y*s,X*s+Y*c
    k=min(W*dolgu/np.ptp(X),H*dolgu/np.ptp(Y)); X=(X-(X.max()+X.min())/2)*k+W/2; Y=(Y-(Y.max()+Y.min())/2)*k+H/2; im=Image.new('L',(W,H),0); d=ImageDraw.Draw(im)
    for x,y in zip(X,Y): d.polygon([(x[0],y[0]),(x[1],y[1]),(x[2],y[2])],fill=255,outline=255)
    return im
def insan(ad,fr,yaw,sil=None):
    import kisi,hareket,poz_bak,ust_bak as U
    from kisi import KEMIK,quat
    k,yz=poz_bak.kisiyi('survivor'); kr,T=hareket.LISTE[ad](); L,p=kr[int(fr*(len(kr)-1))]; kl={(b,'rotation'):(np.array([0.]),quat(L[b])[None]) for b in KEMIK}; kl[('pelvis','translation')]=(np.array([0.]),p[None]); U.AYAR.clear(); U.AYAR.update(sil=sil,ad=ad); W=U.poz(k,kl,0); A=[]
    for m,_x in yz: Q,_=kisi.bukul(k,m,W); A.append(Q[np.asarray(m['I']).reshape(-1,3)])
    if sil:
        g=glt.G('/home/claude/uret/silahlar/'+sil+'.glb'); G=W['hand_r']@silah.eloturt('shotgun')
        for n in g.j['nodes']:
            if 'mesh' in n:
                for q in g.j['meshes'][n['mesh']]['primitives']: V=g.acc(q['attributes']['POSITION']).astype(float); V=V@G[:3,:3].T+G[:3,3]; A.append(V[g.acc(q['indices']).reshape(-1,3)])
    T=np.concatenate(A); c,s=math.cos(yaw),math.sin(yaw); X=T[...,0]*c+T[...,2]*s; Y=-T[...,1]; k=min(N*.88/np.ptp(X),N*.88/np.ptp(Y)); X=(X-(X.max()+X.min())/2)*k+N/2; Y=(Y-(Y.max()+Y.min())/2)*k+N/2; im,d=yeni()
    for x,y in zip(X,Y): d.polygon([(x[0],y[0]),(x[1],y[1]),(x[2],y[2])],fill=255,outline=255)
    return im
I={}
def ik(f): im,d=yeni(); r=f(im,d); I[f.__name__]=r or im
@ik
def ates(im,d):
    for x,y,h in((30,30,52),(50,18,64),(70,30,52)):
        d.polygon(P((x-7,y+16),(x-6.5,y+9),(x-3.5,y+3),(x,y),(x+3.5,y+3),(x+6.5,y+9),(x+7,y+16)),fill=255); kut(d,x-7,y+18,x+7,y+h-6,1); kut(d,x-8.4,y+h-4,x+8.4,y+h,1)
@ik
def nisan(im,d):
    daire(d,50,50,33,w=6); daire(d,50,50,4.4)
    for a in range(4):
        c,s=math.cos(a*math.pi/2),math.sin(a*math.pi/2); d.line(P((50+c*22,50+s*22),(50+c*45,50+s*45)),fill=255,width=int(6*N/100))
@ik
def sarjor(im,d):
    d.polygon(P((40,30),(60,30),(62,58),(68,80),(48,85),(41,60)),fill=255); d.line(P((44,40),(58.5,40)),fill=0,width=int(2.4*N/100)); d.line(P((44.6,50),(59.4,50)),fill=0,width=int(2.4*N/100)); d.line(P((46,60),(61,59)),fill=0,width=int(2.4*N/100)); d.line(P((48.5,70),(63.5,67.5)),fill=0,width=int(2.4*N/100))
    yay(d,50,50,42,200,340,6.5); d.polygon(P((81,22),(98,34),(80,44)),fill=255)
@ik
def molotof(im,d):
    d.polygon(P((38,50),(44,42),(44,30),(56,30),(56,42),(62,50),(62,88),(59,92),(41,92),(38,88)),fill=255); kut(d,42,60,58,78,2,0); d.polygon(P((50,2),(58,12),(57,24),(50,28),(43,24),(42,15),(47,13)),fill=255); d.polygon(P((50,13),(53,19),(50,25),(47,19)),fill=0)
@ik
def ilkyardim(im,d): kut(d,10,30,90,84,8); kut(d,34,18,66,34,6); kut(d,41,24,59,31,2,0); kut(d,44,40,56,74,1,0); kut(d,33,51,67,63,1,0)
@ik
def tara(im,d):
    daire(d,50,50,42,w=5); yay(d,50,50,27,0,360,3.6); d.pieslice([50*N/100-36*N/100]*2+[50*N/100+36*N/100]*2,-70,-20,fill=150); d.line(P((50,50),(50+36*math.cos(math.radians(-20)),50+36*math.sin(math.radians(-20)))),fill=255,width=int(4.5*N/100)); daire(d,50,50,5); daire(d,33,62,4.6); daire(d,62,31,4.6)
@ik
def fener(im,d):
    t=Image.new('L',(N,N),0); e=ImageDraw.Draw(t); kut(e,40,48,60,94,3); e.polygon(P((40,50),(33,36),(33,28),(67,28),(67,36),(60,50)),fill=255); kut(e,46,58,54,68,2,0)
    for a,b in(((50,18),(50,4)),((33,20),(26,8)),((67,20),(74,8))): cizgi(e,(a,b),5)
    return t.rotate(-38,resample=Image.BICUBIC)
@ik
def degistir(im,d):
    for s in(0,1):
        t,e=yeni(); yay(e,50,50,34,195,330,8); e.polygon(P((73,18),(92,40),(66,44)),fill=255); im.paste(ImageChops.lighter(im,t if not s else t.rotate(180)))
@ik
def canta(im,d): kut(d,16,34,84,90,10); yay(d,50,34,17,180,360,6); kut(d,16,54,84,59,0,0); kut(d,42,50,58,66,3); kut(d,46,54,54,62,1,0)
@ik
def dur(im,d): kut(d,26,18,43,82,3); kut(d,57,18,74,82,3)
@ik
def sandik(im,d):
    d.polygon(P((8,50),(92,50),(88,90),(12,90)),fill=255); d.polygon(P((12,44),(26,16),(98,24),(92,44)),fill=255); kut(d,42,46,58,62,2,0); kut(d,46,50,54,58,1)
@ik
def kafa(im,d):
    d.ellipse([18*N/100,8*N/100,82*N/100,72*N/100],fill=255); kut(d,34,60,66,90,5); daire(d,37,42,9.5,0); daire(d,63,42,9.5,0); d.polygon(P((50,50),(55,60),(45,60)),fill=0)
    for x in(43,50,57): d.line(P((x,74),(x,92)),fill=0,width=int(2.6*N/100))
@ik
def kalp(im,d): daire(d,32,36,20); daire(d,68,36,20); d.polygon(P((14.5,46),(85.5,46),(50,88)),fill=255)
@ik
def geri(im,d): cizgi(d,((66,14),(30,50),(66,86)),11)
@ik
def kilit(im,d): kut(d,20,44,80,90,7); yay(d,50,42,21,180,360,8); kut(d,29,40,37,48,0); kut(d,63,40,71,48,0); daire(d,50,62,6,0); kut(d,47,62,53,76,1,0)
@ik
def onay(im,d): cizgi(d,((16,54),(40,78),(86,24)),12)
@ik
def yildiz(im,d): d.polygon(P(*[(50+(46 if i%2==0 else 19)*math.sin(i*math.pi/5),52-(46 if i%2==0 else 19)*math.cos(i*math.pi/5)) for i in range(10)]),fill=255)
@ik
def ses(im,d): d.polygon(P((10,38),(28,38),(52,16),(52,84),(28,62),(10,62)),fill=255); yay(d,52,50,20,-50,50,6); yay(d,52,50,36,-50,50,6)
I['sopa']=golge_ag('/home/claude/uret/silahlar/sopa.glb',N,N,(2,1),-.8) if __name__=='__main__' else None
if __name__=='__main__':
    I['egil']=insan('Crouch_Aim',.2,math.pi/2,'tufek'); I['kalk']=insan('Gun_Shoot',0,math.pi/2,'tufek'); I['yuvarlan']=insan('Roll',.42,math.pi/2); I['kos']=insan('Run',.3,math.pi/2)
    L='ates nisan sarjor egil kalk yuvarlan sopa molotof ilkyardim tara fener degistir canta dur sandik kafa kalp geri kilit onay yildiz ses kos'.split(); A=Image.new('L',(192*6,192*4),0)
    for i,a in enumerate(L): A.paste(I[a].resize((192,192),Image.LANCZOS),(192*(i%6),192*(i//6)))
    O=Image.new('RGBA',A.size,(255,255,255,0)); O.putalpha(A); O.save(D+'ikonlar.png'); print({a:i for i,a in enumerate(L)})
    G='tufek makineli kalas shotgun pistol sopa'.split(); B=Image.new('L',(384*2,144*3),0)
    for i,a in enumerate(G): B.paste(golge_ag(f'/home/claude/uret/silahlar/{a}.glb',384*S,144*S,dolgu=.92,don=-.52 if a=='pistol' else (math.pi/2 if a=='sopa' else 0)).resize((384,144),Image.LANCZOS),(384*(i%2),144*(i//2)))
    O=Image.new('RGBA',B.size,(255,255,255,0)); O.putalpha(B); O.save(D+'silah_ikon.png')
    V=Image.new('RGB',(1152,768+432),(40,46,54)); V.paste((255,255,255),(0,0),A); V.paste((255,255,255),(0,768),B); V.save('/tmp/ikon.jpg')
