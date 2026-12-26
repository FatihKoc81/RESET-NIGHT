"""Oyun kamerasından yerel ön izleme: yol izleyici + pus + ton + renk (Godot sonundaki zincirin aynısı)"""
import sys,time;sys.path.insert(0,'/home/claude/at')
import numpy as np
from PIL import Image
def agx(c):
    A=np.array([[0.544814746488245,0.140416948464053,0.0888104196149096],[0.373787398372697,0.754137554567394,0.178871756420858],[0.0813978551390581,0.105445496968552,0.732317823964232]]).T
    B=np.array([[1.96488741169489,-0.299313364904742,-0.164352742528393],[-0.855988495690215,1.32639796461980,-0.238183969428088],[-0.108898916004672,-0.0270845997150571,1.40253671195648]]).T
    # Godot C++: agx_contrast 1.25, agx_white 16.29
    k=1.25; w=16.29; om=1.; cp=.18; sm=om-cp
    toe=((1./cp)-1.)*cp**k; sl=(k*cp**(k-1)*toe)/((cp**k+toe)**2); W=w-cp; W=W*W/sm*sl
    c=np.maximum(c,0)@A.T; s=c-cp; q=sl*s; s=q*(1+s/W)/(1+q/sm)+cp; t=np.maximum(c,1e-9)**k; t=t/(t+toe); c=np.where(c<cp,t,s); return np.minimum(c,1)@B.T
def srgb(c): return np.maximum(1.055*np.maximum(c,0)**(1/2.4)-.055,0)
def pus(c,d,eye,z_dir,H=9.,s0=.016,renk=(.055,.075,.11)): 
    t=np.exp(-s0*np.minimum(d,140))[...,None]; return c*t+np.array(renk)*(1-t)
import kisi,poz_bak,hareket,harita,glt,kap
AR='/home/claude/reset-night/godot/assets/gercek/'
def figur(s,model,sil,klip,fr,x,z,yaw,y=-.05):
    """oyundaki kişi, hareketin bir karesinde"""
    k,yz=poz_bak.kisiyi(model); kr,T=hareket.LISTE[klip](); L,p=kr[min(len(kr)-1,int(round(fr*(len(kr)-1))))]; kl={(b,'rotation'):(np.array([0.]),hareket.quat(L[b])[None]) for b in hareket.KEMIK}; kl[('pelvis','translation')]=(np.array([0.]),p[None]); W=kisi.poz(k,kl,0)
    a=np.radians(yaw); M=np.array([[np.cos(a),0,np.sin(a),x],[0,1,0,y],[-np.sin(a),0,np.cos(a),z],[0,0,0,1]])
    for m,ml in yz:
        mt=s.mat(dict(col=ml.get('renk',[1,1,1,1]),rough=1 if 'orm' in ml else ml.get('kaba',.2),metal=1 if 'orm' in ml else 0,alb=ml.get('alb'),nor=ml.get('nor'),mr=ml.get('orm'),mode='BLEND' if ml.get('saydam') else ('MASK' if ml.get('kesik') else 'OPAQUE')),2048); P,N=kisi.bukul(k,m,W); s.add(P,N,m['U'],m['I'],mt,M)
    if sil and sil!='-':
        g=glt.G('/home/claude/uret/silahlar/'+sil+'.glb'); G=poz_bak.silah.eloturt('shotgun' if sil not in('pistol','sopa','sise') else sil); s.glb(g,M@W['hand_r']@G)
def araba(s,ad,x,z,yaw):
    a=np.radians(yaw); M=np.array([[np.cos(a),0,np.sin(a),x],[0,1,0,-.078],[-np.sin(a),0,np.cos(a),z],[0,0,0,1]]); s.glb(AR+f'araclar/{ad}.glb',M)
ARM=2.4
OYUN={ # oyuncu (x,z,yaw), bakış
 'kapi':((1.2,-1.,0),[('swat','tufek','Gun_Shoot',.0,4.3,1.5,-6),('defender_f','pistol','Idle_Gun_Shoot',0.,-3.6,2.4,8)],[('raider_worker','sopa','Run',.3,-.6,9.4,175),('raider_denim','shotgun','Gun_Shoot',0.,2.6,14.6,190),('raider_punk','sopa','Trot',.6,-2.6,12.6,170)]),
 'avlu':((4.,8.,205),[('defender_f','tufek','Gun_Shoot',0.,1.2,5.5,215)],[('raider_worker','sopa','Run',.3,-6.4,-9.4,30),('raider_denim','shotgun','Gun_Shoot',0.,-1.2,-12.2,20)]),
 'cadde':((-9.,27.,95),[('swat','tufek','Gun_Shoot',0.,-7.,29.5,95)],[('raider_worker','sopa','Run',.3,4.4,26.4,-90),('raider_punk','sopa','Trot',.6,8.,23.,-85),('raider_denim','shotgun','Gun_Shoot',0.,12.,29.,-90)])}
def kare(h,ad,sz=(1200,540),spp=20,gok=harita.GECE,ay=(harita.euler(-52,-28),(.10,.13,.20)),fov=60,guc=1.5,ek=None,kisiler=True):
    (x,z,yw),dost,dus=OYUN[ad]; sc=harita.ornek_sahne(h,'AB',gok)
    if ay: sc.sun(ay[0],ay[1],.02)
    a=np.radians(yw); f=np.array([np.sin(a),0,np.cos(a)]); r=np.cross(f,[0,1,0])
    if kisiler:
        figur(sc,'survivor','tufek','Gun_Shoot',0.,x,z,yw)
        for q in dost+dus: figur(sc,*q)
    if ek: ek(sc)
    e=np.array([x,1.72,z])-f*ARM+r*.52; hf=2*np.degrees(np.arctan(np.tan(np.radians(fov/2))*sz[0]/sz[1]))
    c=sc.render(e,e+f*10-np.array([0,.35,0]),hf,sz,spp,4,raw=True); return c,sc.derinlik

ARACLAR=[('devriye',6.5,3.,-75),('devriye',-9.5,2.5,15),('polis',-11,19,10),('yanik',25,25.5,17),('station',-26,27,-11.5),('taksi',-15.5,30.6,3),('minivan',-6.5,30.9,178),('hatchback',12,30.7,184),('station',20.5,19.8,-4)]
def araclar(sc): pass
