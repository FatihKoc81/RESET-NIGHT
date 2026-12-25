"""Menü plakaları (kendi üretimimiz): ana menünün çizik çelik + kızıl cam havası. Dokuz parçalı doku."""
import numpy as np,sys
from PIL import Image,ImageFilter
D='/home/claude/reset-night/godot/assets/arayuz/'
def gur(h,w,fx,fy,o=4,s=0):
    r=np.random.default_rng(s); a=np.zeros((h,w)); g=1.
    for i in range(o):
        k=r.random((max(2,int(h/fy*2**i))+2,max(2,int(w/fx*2**i))+2)); a+=g*np.asarray(Image.fromarray((k*255).astype('u1')).resize((w,h),3),float)/255; g*=.5
    return (a-a.min())/np.ptp(a)
def sdf(w,h,P):
    y,x=np.mgrid[0:h,0:w]+.5; d=np.full((h,w),1e9); nx=np.zeros((h,w)); ny=np.zeros((h,w)); n=len(P)
    for i in range(n):
        (x0,y0),(x1,y1)=P[i],P[(i+1)%n]; ex,ey=x1-x0,y1-y0; L=np.hypot(ex,ey); a,b=-ey/L,ex/L; q=(x-x0)*a+(y-y0)*b; m=q<d; d=np.where(m,q,d); nx=np.where(m,-a,nx); ny=np.where(m,-b,ny)
    return d,nx,ny
aa=lambda d:np.clip(d+.5,0,1)
def plaka(w,h,kes,tur='celik',hal='normal',pay=14,cer=5.,s=1,dolgu=1.):
    """kes: (sol üst, sağ üst, sağ alt, sol alt) pah; pay: gölge/parıltı boşluğu; 2x çizilir"""
    K=2; W,H=w*K,h*K; p=pay*K; a,b,c,e=[k*K for k in kes]; x0,y0,x1,y1=p,p,W-p,H-p
    P=[(x0+a,y0),(x1-b,y0),(x1,y0+b),(x1,y1-c),(x1-c,y1),(x0+e,y1),(x0,y1-e),(x0,y0+a)]; P=[q for i,q in enumerate(P) if q!=P[i-1]]
    d,nx,ny=sdf(W,H,P); y,x=np.mgrid[0:H,0:W]; u=(x-x0)/(x1-x0); v=(y-y0)/(y1-y0); f=cer*K
    R=np.random.default_rng(s); firca=gur(H,W,90*K,1.6*K,3,s); leke=gur(H,W,60*K,40*K,5,s+1); C=np.zeros((H,W,3)); basili=hal=='basili'; secili=hal=='secili'; kapali=hal=='kapali'
    if tur in('celik','panel','kart'):
        ust,alt=(np.array([.118,.135,.165]),np.array([.043,.050,.064])) if tur=='celik' else ((np.array([.062,.070,.088]),np.array([.030,.035,.046])) if tur=='panel' else (np.array([.085,.096,.118]),np.array([.045,.052,.066])))
        if basili: ust,alt=np.array([.30,.13,.07]),np.array([.17,.055,.035])
        if secili and tur!='panel': ust,alt=np.array([.22,.15,.10]),np.array([.10,.055,.04])
        C[:]=ust*(1-v[...,None])+alt*v[...,None]; C*=(.80+.40*leke*dolgu+.0)[...,None]; C+=((firca-.5)*(.055 if tur=='celik' else .022))[...,None]
        # çizikler
        z=np.zeros((H,W))
        for i in range(26 if tur=='celik' else 40):
            X,Y=R.uniform(x0,x1),R.uniform(y0,y1); an=R.normal(-.5,.35); L=R.uniform(10,90)*K; t=(x-X)*np.cos(an)+(y-Y)*np.sin(an); n=np.abs(-(x-X)*np.sin(an)+(y-Y)*np.cos(an)); z+=np.clip(1-n/(.55*K),0,1)*np.clip(1-np.abs(t)/L,0,1)*R.uniform(.02,.09)
        C+=z[...,None]*(1 if tur=='celik' else .45)
        if tur=='celik':
            C+=(np.clip(1-v/.46,0,1)**1.2*.05*(v<.46))[...,None]          # cam yansıması
            k=np.exp(-(((u-1.02)*(x1-x0)/(95*K))**2+((v-1.05)*1.25)**2)); C+=k[...,None]*np.array([.50,.05,.03])*(1.5 if (basili or secili) else 1.)
        else:
            C+=np.exp(-(v*(y1-y0)/(70*K)))[...,None]*np.array([.10,.018,.016])*(1 if tur=='panel' else .25)
    else:
        kir=dict(kizil=((.60,.030,.030),(.20,.004,.008),(1.,.30,.16)),altin=((.66,.37,.07),(.25,.10,.01),(1.,.86,.45)),yesil=((.14,.50,.24),(.03,.16,.07),(.6,1.,.6)))[tur]; k1,k2,k3=[np.array(q) for q in kir]
        C[:]=k1*(1-v[...,None])+k2*v[...,None]; C*=(.62+.75*leke)[...,None]
        # kırık cam yüzleri: rastgele çapraz dilimler
        for i in range(24):
            X=R.uniform(x0,x1); an=R.uniform(.7,2.2); n=(x-X)*np.sin(an)-(y-(y0+y1)/2)*np.cos(an); ge=R.uniform(8,70)*K; m=(n>0)&(n<ge); g=R.uniform(-.13,.20); C+=(m*g*(1-n/ge))[...,None]*k3; C+=(np.clip(1-np.abs(n)/(.8*K),0,1)*R.uniform(.05,.34))[...,None]*k3
        orta=np.exp(-((u-.5)/.36)**2-((v-.55)/.42)**2); C+=orta[...,None]*k1*.55
        ustc=np.clip(1-v/.42,0,1)*(v<.42); C+=(ustc*.17)[...,None]*k3; C+=(np.exp(-((v-.985)/.05)**2)*.5)[...,None]*k3*.8
        for i in range(70): X,Y=R.uniform(x0,x1),R.uniform(y0,y1); r=R.uniform(.6,2.)*K; C+=(np.exp(-((x-X)**2+(y-Y)**2)/(r*r))*R.uniform(.2,.9))[...,None]*k3
        if basili: C=C*1.45+k1*.25
        if secili: C=C*1.18
    ic=d-f; C*=(1-.62*np.exp(-np.clip(ic,0,None)/(7*K)))[...,None]                      # iç gölge
    # çerçeve: eğimli metal
    isik=np.clip(.5+.5*(-(nx*.45+ny*.9)),0,1); met=np.array([.60,.63,.67]) if tur not in('kizil',) else np.array([.86,.80,.80])
    if tur=='altin': met=np.array([.95,.78,.45])
    if secili: met=np.array([1.,.72,.32])
    if basili: met=np.array([1.,.60,.30])
    prof=np.sin(np.clip(d/f,0,1)*np.pi); F=met*(.16+.95*isik[...,None]**1.6)*(.70+.5*firca[...,None])*(.45+.75*prof[...,None]); F*=(.72+.5*leke)[...,None]
    if tur in('celik','panel','kart') and not(secili or basili):  # kenarda pas/kızıl vuruş
        kz=np.clip((u-.62)/.38,0,1)*np.clip((v-.35)/.65,0,1); F=F*(1-kz[...,None]*.85)+np.array([.86,.13,.08])*(.35+.8*prof[...,None])*kz[...,None]*.85
    m=(aa(f-d)*aa(d))[...,None]; C=C*(1-m)+F*m
    cz=(np.clip(1-np.abs(d-f-1.2*K)/(1.1*K),0,1))[...,None]; C=C*(1-cz*.75)
    ince=(np.clip(1-np.abs(d-f-4.2*K)/(.6*K),0,1))[...,None]; C+=ince*(.10 if tur!='kizil' else .20)*np.array([1,.9,.85])
    A=aa(d); A*= (.97 if tur in('panel',) else 1.)
    if kapali: g=C.mean(-1,keepdims=True); C=(g*.72+C*.28)*.62; A*=.86
    # gölge / parıltı
    di=np.clip(-d,0,None); par=dict(kizil=np.array([1.,.10,.05]),altin=np.array([1.,.6,.15])).get(tur,np.array([1.,.55,.2])); g=np.exp(-(di/(5.2*K))**1.3); guc=(.62 if tur in('kizil','altin') and not kapali else 0.)
    if secili: guc=.95
    if basili: guc=.8
    sh=np.exp(-(np.clip(-d+2*K,0,None)/(6*K))**2)*.55; O=np.zeros((H,W,4)); dis=1-A; 
    ga=np.maximum(sh*(1-guc),g*guc); O[...,3]=A+dis*np.where(A>0,ga,ga); O[...,:3]=np.where(A[...,None]>.02,C,par*guc*1.0)
    O[...,:3]=C*A[...,None]+(par*guc)*(1-A[...,None])
    bd=np.minimum.reduce([x,W-1-x,y,H-1-y])/(3*K); O[...,3]*=np.clip(bd,0,1)
    im=Image.fromarray((np.clip(O,0,1)*255+.5).astype('u1'),'RGBA'); return im
HAL=('normal','basili','secili','kapali')
def dizi(ad,w,h,kes,tur,s,**k):
    r=[]
    for q in HAL: im=plaka(w,h,kes,tur,q,s=s,**k); im.save(D+(ad if q=='normal' else ad+'_'+q)+'.png'); r.append(im)
    return r
def bas(ad,im): im.save(D+ad+'.png'); return im
def kucuk(w,h,f,pay=0):
    """küçük parçalar: f(x,y,W,H) -> renk, saydamlık (2x)"""
    K=2; y,x=np.mgrid[0:h*K,0:w*K]+.5; C,A=f(x/K,y/K); O=np.dstack([np.clip(C,0,1),np.clip(A,0,1)]); return Image.fromarray((O*255+.5).astype('u1'),'RGBA')
def hap(x,y,w,h,r): qx,qy=np.abs(x-w/2)-w/2+r,np.abs(y-h/2)-h/2+r; return -(np.hypot(np.maximum(qx,0),np.maximum(qy,0))+np.minimum(np.maximum(qx,qy),0)-r)   # içeride +
def yuva(w,h,pay,r,dol=None):
    def f(x,y):
        d=hap(x-pay,y-pay,w-2*pay,h-2*pay,r); v=(y-pay)/(h-2*pay); C=np.zeros(x.shape+(3,))
        if dol is None: C[:]=np.array([.035,.04,.05])*(1+.6*v[...,None]); C+=np.clip(1-np.abs(d-.7)/.9,0,1)[...,None]*np.where(v>.5,.42,.16)[...,None]; A=aa(d*2)
        else:
            C[:]=np.array(dol)*(1.25-.75*v[...,None]); C+=(np.clip(1-np.abs(v-.24)/.2,0,1)*.35)[...,None]; C*=(1-.5*np.clip(1-d/1.6,0,1))[...,None]; g=np.exp(-np.clip(-d,0,None)/2.2)*.5; A=np.maximum(aa(d*2),g*(d<0)); 
        return C,A
    return kucuk(w,h,f)
def topuz(s,sic=False):
    def f(x,y):
        r=np.hypot(x-s/2,y-s/2); R=s/2-5; d=R-r; ny=(y-s/2)/np.maximum(r,.01); C=np.zeros(x.shape+(3,)); C[:]=(.62-.34*(y/s))[...,None]*np.array([.92,.95,1.]); kn=np.clip(1-np.abs(d-1.6)/1.8,0,1); C=C*(1-kn[...,None])+kn[...,None]*(.55-.45*ny)[...,None]
        c=np.clip((R*.52-r)*2,0,1)[...,None]; ic=np.array([1.,.33,.16] if sic else [.80,.09,.06])*(1.2-.6*(r/(R*.52))[...,None]); C=C*(1-c)+ic*c; hal=np.clip(1-np.abs(r-R*.56)/1.2,0,1)[...,None]; C=C*(1-hal*.8)
        sh=np.exp(-(np.clip(np.hypot(x-s/2,y-s/2-1.5)-R,0,None)/2.4)**2)*.6; A=np.maximum(aa(d*2),sh); C=C*aa(d*2)[...,None]+((np.array([1.,.35,.1]))*(1-aa(d*2)[...,None]) if sic else 0); return C,A
    return kucuk(s,s,f)
def salter(acik):
    w,h=92,46; Y=np.asarray(yuva(w,h,4,19,(.86,.12,.07) if acik else None).resize((w*2,h*2)),float)/255; T=np.asarray(topuz(42,acik),float)/255; O=Y.copy(); x0=(w-44)*2 if acik else 2*2; y0=2*2; p=O[y0:y0+84,x0:x0+84]; a=T[...,3:]; p[...,:3]=p[...,:3]*(1-a)+T[...,:3]*a; p[...,3:]=np.maximum(p[...,3:],a); return Image.fromarray((O*255).astype('u1'),'RGBA')
def odak():
    K=2; w,h,p=200,110,12; W,H=w*K,h*K; P=[(p*K+18*K,p*K),(W-p*K-6*K,p*K),(W-p*K,p*K+6*K),(W-p*K,H-p*K-18*K),(W-p*K-18*K,H-p*K),(p*K+6*K,H-p*K),(p*K,H-p*K-6*K),(p*K,p*K+18*K)]; d,_,_=sdf(W,H,P); g=np.exp(-np.abs(d+1.)/(4.5*K))*.55; c=np.clip(1-np.abs(d+1.)/(1.6*K),0,1); O=np.zeros((H,W,4)); O[...,:3]=np.array([1.,.93,.82]); O[...,3]=np.maximum(g*(d<8),c); bd=np.minimum.reduce([*np.mgrid[0:H,0:W][::-1],W-1-np.mgrid[0:H,0:W][1],H-1-np.mgrid[0:H,0:W][0]])/(4*K); O[...,3]*=np.clip(bd,0,1); return Image.fromarray((O*255).astype('u1'),'RGBA')
def rozet(kz):
    K=2; s=64; S=s*K; c=S/2; R=27*K; P=[(c+R*np.sin(np.pi/3*i+np.pi/6)*1.,c-R*np.cos(np.pi/3*i+np.pi/6)) for i in range(6)]; d,nx,ny=sdf(S,S,P); y,x=np.mgrid[0:S,0:S]; v=y/S; C=np.zeros((S,S,3)); C[:]=(np.array([.62,.05,.035]) if kz else np.array([.115,.13,.16]))*(1.3-.95*v[...,None]); C+=gur(S,S,40,30,4,3)[...,None]*.06; f=3*K; m=(aa(f-d)*aa(d))[...,None]; lit=np.clip(.5-.5*(nx*.45+ny*.9),0,1)[...,None]; F=np.array([.95,.6,.5] if kz else [.7,.74,.8])*(.18+.95*lit**1.5); C=C*(1-m)+F*m; sh=np.exp(-(np.clip(-d,0,None)/(3.2*K))**2)*.6; O=np.dstack([C*aa(d)[...,None],np.maximum(aa(d),sh*(d<0))]); return Image.fromarray((np.clip(O,0,1)*255).astype('u1'),'RGBA')
if __name__=='__main__':
    T=[dizi('plaka_kizil',480,118,(20,8,20,8),'kizil',7,cer=5.),dizi('plaka_celik',320,92,(18,6,18,6),'celik',11,cer=3.6),dizi('plaka_altin',280,92,(16,6,16,6),'altin',5,cer=4.)]
    pn=bas('panel',plaka(480,320,(30,12,30,12),'panel','normal',cer=4.2,s=21)); k=[bas(n,plaka(280,130,(18,8,18,8),'kart',q,cer=2.6,s=31)) for q,n in zip(('normal','secili','kapali'),('kart','kart_secili','kart_kapali'))]
    U=[bas('hap',plaka(150,64,(10,4,10,4),'kart','normal',cer=2.2,s=33,pay=8)),bas('yol',yuva(60,20,3,7)),bas('dolu_kizil',yuva(60,20,3,7,(.92,.13,.07))),bas('dolu_altin',yuva(60,20,3,7,(.98,.64,.16))),bas('dolu_mavi',yuva(60,20,3,7,(.18,.55,.92))),bas('dolu_yesil',yuva(60,20,3,7,(.28,.74,.34))),bas('topuz',topuz(44)),bas('topuz_basili',topuz(44,True)),bas('salter_acik',salter(True)),bas('salter_kapali',salter(False)),bas('odak',odak()),bas('rozet',rozet(False)),bas('rozet_kizil',rozet(True)),bas('giris',plaka(200,80,(10,4,10,4),'kart','kapali',cer=2.4,s=35,pay=8)),bas('giris_odak',plaka(200,80,(10,4,10,4),'kart','secili',cer=2.4,s=35,pay=8))]
    S=Image.new('RGB',(2000,1500),(52,46,46)); y=6
    for r in T:
        x=6
        for a in r: a=a.resize((a.width//2,a.height//2),Image.LANCZOS); S.paste(a,(x,y),a); x+=a.width+6
        y+=120
    S.paste(pn,(6,y),pn); x=980
    for a in k: S.paste(a,(x,y),a); y+=265
    x,y=6,1080
    for a in U:
        if x+a.width>1990: x=6; y+=170
        S.paste(a,(x,y),a); x+=a.width+12
    S.save('/tmp/plaka.jpg',quality=92)
