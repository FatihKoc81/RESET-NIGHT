"""Gece göğü panoraması (kendi üretimimiz): alçak bulutlar alttan şehir ve yangın ışığıyla boyanır, ay bulut arkasında"""
import sys;sys.path.insert(0,'/home/claude/at')
import numpy as np; from PIL import Image; import glt,kisi_uret as ku
def fbm(x,y,okt=6,t=0):
    r=np.random.default_rng(t); S=np.zeros_like(x); a=.5; N=256; g=r.random((N,N))
    for o in range(okt):
        X=x*2**o+17.3*o; Y=y*2**o-9.1*o; i=np.floor(X).astype(int); j=np.floor(Y).astype(int); u=X-i; v=Y-j; u=u*u*u*(u*(u*6-15)+10); v=v*v*v*(v*(v*6-15)+10); q=lambda p,s: g[(j+s)%N,(i+p)%N]; S+=a*((q(0,0)*(1-u)+q(1,0)*u)*(1-v)+(q(0,1)*(1-u)+q(1,1)*u)*v); a*=.5
    return S
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def gok(W=2048,H=1024,safak=False):
    v,u=np.mgrid[0:H,0:W]; th=(v+.5)/H*np.pi; ph=(u+.5)/W*2*np.pi; y=np.cos(th); x=np.sin(th)*np.sin(ph); z=-np.sin(th)*np.cos(ph); h=np.clip(y,0,1); k=1/(h+.11); q=fbm(x*k*.55+3,z*k*.55+8,7,1); q2=fbm(x*k*1.5+13,z*k*1.5-4,6,2); c=ss(.33,.62,q*.72+q2*.30)
    az=np.arctan2(x,z); yk=lambda a,w: np.exp(-(((az-a+np.pi)%(2*np.pi)-np.pi)/w)**2)
    if safak: ust,uf=np.array([.20,.30,.50]),np.array([.95,.56,.34]); base=ust*(1-(1-h)**3)[...,None]+uf*((1-h)**3)[...,None]*(0.45+.75*yk(-1.1,1.2))[...,None]; bul=np.array([.80,.52,.42])*(.35+.8*(1-h)**2)[...,None]; C=base*(1-c[...,None]*.75)+bul*c[...,None]*.75
    else:
        base=np.array([.022,.034,.070])*(1+.5*(1-h))[...,None]+np.array([.110,.082,.078])*((1-h)**6)[...,None]
        ates=(.40+1.0*yk(2.4,.55)+.9*yk(-.6,.45)+.6*yk(-2.2,.5))*(1-h)**2.6; alt=np.array([.23,.115,.066])*ates[...,None]+np.array([.034,.043,.066]); golge=.30+1.25*ss(.25,.78,q2)
        r=np.random.default_rng(4); yl=np.zeros((H,W)); n=2600; yy=(np.arccos(r.uniform(.05,1,n))/np.pi*H).astype(int); yl[yy,r.integers(0,W,n)]=r.random(n)**5*.5; base=base+yl[...,None]*np.array([.9,.95,1.])
        md=np.array([.45,.80,.40]);md/=np.linalg.norm(md); m=x*md[0]+y*md[1]+z*md[2]; disk=ss(.99965,.99975,m); hale=np.exp((m-1)*900)*.35+np.exp((m-1)*60)*.10; ay=np.array([.75,.82,1.]); 
        C=base*(1-c[...,None])+alt*golge[...,None]*c[...,None]; C=C+ay*(disk*(1-c*.75)*1.2+hale*(.4+.6*(1-c)))[...,None]
    y0=y<0; yer=np.array([.012,.010,.011]) if not safak else np.array([.20,.15,.13]); f=ss(0,-.10,y)[...,None]; C=C*(1-f)+yer*f
    return C
def srgb(c): c=np.clip(c,0,1); return np.where(c<.0031308,c*12.92,1.055*c**(1/2.4)-.055)
if __name__=='__main__':
    import os; d='/home/claude/reset-night/godot/assets/gercek/harita/'; os.makedirs(d,exist_ok=True)
    for ad,s in (('gok_gece',False),('gok_safak',True)):
        c=gok(safak=s); k=1.8 if not s else 1.; r=np.random.default_rng(1).uniform(-.5,.5,c.shape); a=(srgb(c*k)*255+r).round().clip(0,255).astype(np.uint8); Image.fromarray(a).save(d+ad+'.jpg',quality=95,subsampling=0); glt.godot_import(d+ad+'.jpg','alb'); Image.fromarray((srgb(c*4 if not s else c)*255).astype(np.uint8)).resize((1024,512)).save(f'/home/claude/{ad}.jpg')
