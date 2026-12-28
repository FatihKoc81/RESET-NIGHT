"""HUD ve menü düğme plakaları (kendi üretimimiz): koyu cam/çelik, ince ışıklı kenar, çizik."""
import numpy as np
from PIL import Image,ImageFilter,ImageDraw
D='/home/claude/reset-night/godot/assets/arayuz/'; rng=np.random.default_rng(3)
def kay(a,ad): Image.fromarray((np.clip(a,0,1)*255+.5).astype('u1'),'RGBA').save(D+ad)
def yuvarlak(renk,ic,ad,parilti=0.):
    n=320; y,x=np.mgrid[0:n,0:n]; X=(x+.5-n/2)/(n/2); Y=(y+.5-n/2)/(n/2); r=np.hypot(X,Y); R=.80; aa=lambda d:np.clip(d*n/2+.5,0,1)
    A=np.zeros((n,n,4)); dis=aa(R-r); govde=np.array(ic)*(1.15-.5*r)[...,None]; ust=np.clip(-Y*.6+.25,0,1)*np.clip(1-r/R,0,1); govde=govde+ust[...,None]*.16
    halka=aa(R-r)*aa(r-(R-.045)); isik=.62+.38*np.clip(-Y/R,-1,1); golge=np.exp(-np.clip(r-R,0,9)**2/.012)*.55*(1-dis); hal=np.exp(-((r-R)/.07)**2)*parilti
    A[...,:3]=govde; A[...,3]=dis*.58; k=halka[...,None]; A[...,:3]=A[...,:3]*(1-k)+np.array(renk)*isik[...,None]*k; A[...,3]=np.maximum(A[...,3],halka*.95); ince=aa(R-.075-r)*aa(r-(R-.085)); A[...,3]=np.maximum(A[...,3],ince*.7); A[...,:3]=A[...,:3]*(1-ince[...,None]*.5)+np.array(renk)*ince[...,None]*.3
    d=(1-dis)[...,None]; A[...,:3]=A[...,:3]*(1-d)+np.array(renk)*hal[...,None]*d; A[...,3]=np.where(dis>0,A[...,3],np.maximum(golge*.8*(hal<.02),hal)); kay(A,ad)
yuvarlak((.80,.84,.88),(.06,.075,.095),'tus.png'); yuvarlak((1.,.70,.28),(.24,.13,.03),'tus_basili.png',.55); yuvarlak((1.,.36,.22),(.26,.045,.03),'tus_ates.png',.35); yuvarlak((1.,.62,.3),(.62,.13,.05),'tus_ates_basili.png',.9)
S=Image.new('RGB',(1280,320),(70,76,84)); [S.paste(Image.open(D+f),(320*i,0),Image.open(D+f)) for i,f in enumerate(('tus.png','tus_basili.png','tus_ates.png','tus_ates_basili.png'))]; S.save('/tmp/tus.jpg')
