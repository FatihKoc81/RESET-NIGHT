import numpy as np
from PIL import Image,ImageFilter
rng=np.random.default_rng(5); D='/home/claude/reset-night/godot/assets/gercek/efekt/'
def gur(h,w,o=5,f=3,s=0):
    r=np.random.default_rng(s); a=np.zeros((h,w)); g=1.
    for i in range(o):
        n=f*2**i; k=r.random((max(2,int(n*h/w))+2,n+2)); a+=g*np.asarray(Image.fromarray((k*255).astype('u1')).resize((w,h),3),float)/255; g*=.55
    return (a-a.min())/np.ptp(a)
def renk(v):
    v=np.clip(v,0,1)[...,None]; c=np.array([[0,0,0],[.35,.05,.0],[.95,.34,.05],[1,.74,.30],[1,.97,.86]]); x=np.array([0,.18,.45,.72,1]); return np.stack([np.interp(v[...,0],x,c[:,i]) for i in range(3)],-1)
def kay(a,ad,q=92): Image.fromarray((np.clip(a,0,1)*255).astype('u1')).save(D+ad,**({'quality':q} if ad.endswith('jpg') else {}))
# yandan namlu alevi: 4 kare dikey, sol uç namlu
F=[]
for k in range(4):
    h,w=128,512; y,x=np.mgrid[0:h,0:w]; u=x/w; v=(y/h-.5)*2; n=gur(h,w,5,4,40+k); b=.62+.3*rng.random(); en=.62*np.sqrt(np.clip(u/.10,0,1))*np.clip(1-u/b,0,1)**.75+.02; m=np.abs(v+(n-.5)*.55*u)/en; c=np.clip(1-m,0,1)**.8*np.clip((b*1.1-u)/b,0,1)**.7*(0.55+.9*n); 
    core=np.exp(-((u-.10)/.10)**2-(v/.22)**2)*1.1; F.append(renk(c*1.15+core)*np.clip(u/.02,0,1)[...,None]*np.clip((1-u)/.05,0,1)[...,None]*np.clip((1-abs(v))/.1,0,1)[...,None])
kay(np.concatenate(F),'namlu_yan.jpg')
# mermi izi (parlayan çizgi): u boyunca kuyruk → baş
h,w=32,256; y,x=np.mgrid[0:h,0:w]; u=x/w; v=(y/h-.5)*2; t=np.exp(-(v/.28)**2)*u**1.6+np.exp(-(v/.8)**2)*u**2.5*.25; t*=np.clip((1-u)/.03,0,1); kay(np.stack([t,t,t],-1),'iz.jpg')
# kurşun deliği 2x2
H=np.zeros((256,256,4))
for k in range(4):
    s=128; y,x=np.mgrid[0:s,0:s]; X=(x-64)/64; Y=(y-64)/64; a=np.arctan2(Y,X); n=gur(s,s,4,5,70+k); r=np.hypot(X,Y)*(1+.35*(n-.5)*2+.12*np.sin(a*(5+k)+k)); hole=np.clip((.17-r)/.05,0,1); ring=np.clip((.46-r)/.22,0,1); c=np.zeros((s,s,4)); toz=.42+.35*n; c[...,:3]=(toz[...,None]*np.array([.62,.58,.53]))*(1-hole[...,None])*np.clip(.45+r[...,None]*1.6,0,1); c[...,3]=np.clip(ring*.95+hole,0,1); H[(k//2)*s:(k//2)*s+s,(k%2)*s:(k%2)*s+s]=c
kay(H,'delik.png')
# yerdeki kan 2x2
B=np.zeros((512,512,4))
for k in range(4):
    s=256; y,x=np.mgrid[0:s,0:s]; X=(x-128)/128; Y=(y-128)/128; n=gur(s,s,5,3,90+k); r=np.hypot(X*(1+.2*(k%2)),Y*(1+.2*(1-k%2))); m=np.clip((.42+.42*(n-.45)-r)/.05,0,1)
    for q in range(26):
        a=rng.random()*6.28; d=.45+rng.random()*.45; e=.012+rng.random()*.04; dx=X-np.cos(a)*d; dy=Y-np.sin(a)*d; L=dx*np.cos(a)+dy*np.sin(a); T=-dx*np.sin(a)+dy*np.cos(a); m=np.maximum(m,np.clip((1-np.hypot(L/(e*(1+2*rng.random())),T/e))*4,0,1))
    m*=np.clip((.97-r)/.08,0,1); c=np.zeros((s,s,4)); d=.55+.45*n; c[...,0]=.20*d; c[...,1]=.012*d; c[...,2]=.012*d; c[...,3]=m*.93; B[(k//2)*s:(k//2)*s+s,(k%2)*s:(k%2)*s+s]=c
kay(B,'kan_yer.png')
