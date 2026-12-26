"""Işık hacmi: her ızgara noktasında gelen ışığın doğrusal küre açılımı (E(n)=a+b.n, renkli). Kişiler, araçlar ve pus bundan ışık alır."""
import sys;sys.path.insert(0,'/home/claude/at')
import numpy as np, harita
class Prob:
    def __init__(s,x0,x1,z0,z1,adim=1.25,ny=8,tavan=12.):
        s.x0,s.z0=x0,z0; s.nx=int(round((x1-x0)/adim))+1; s.nz=int(round((z1-z0)/adim))+1; s.x1=x0+(s.nx-1)*adim; s.z1=z0+(s.nz-1)*adim; s.ny=ny; s.tavan=tavan
        s.ys=np.maximum(tavan*(np.arange(ny)/(ny-1))**2,.10)-.05
    def nokta(s):
        y,z,x=np.meshgrid(s.ys,np.linspace(s.z0,s.z1,s.nz),np.linspace(s.x0,s.x1,s.nx),indexing='ij'); return np.stack([x,y,z],-1).reshape(-1,3)
    def pisir(s,h,spp=48,gok=harita.GECE,bounces=2,ay=None):
        P=s.nokta(); Ns=np.array([[1,0,0],[-1,0,0],[0,1,0],[0,-1,0],[0,0,1],[0,0,-1]],float); s.d={}
        for g in 'AB':
            sc=harita.ornek_sahne(h,g,gok if g=='A' else None)
            if g=='A' and ay: sc.sun(*ay)
            o=sc.bake(np.repeat(P,6,0),np.tile(Ns,(len(P),1)),spp,bounces).reshape(len(P),6,-1); E=o[...,:3]; ok=(o[...,3]>.8).mean(1)>.6
            a=E.mean(1); b=np.stack([(E[:,2*i]-E[:,2*i+1])/2 for i in range(3)],1)   # n,3eksen,3renk
            C=np.concatenate([a[:,None],b],1).reshape(s.ny,s.nz,s.nx,4,3); ok=ok.reshape(s.ny,s.nz,s.nx); s.d[g]=_dol(C,ok)
        return s
    def birlestir(s,B=1.): return s.d['A']+s.d['B']*B
def _dol(C,ok):
    C=C.copy(); ok=ok.copy(); C[~ok]=0
    for _ in range(12):
        if ok.all(): break
        S=np.zeros_like(C);W=np.zeros(ok.shape)
        for ax in range(3):
            for q in (1,-1):
                r=np.roll(C*ok[...,None,None],q,ax); w=np.roll(ok*1.,q,ax); sl=[slice(None)]*3; sl[ax]=0 if q==1 else -1; w[tuple(sl)]=0; r[tuple(sl)]=0; S+=r;W+=w
        m=~ok&(W>0); C[m]=S[m]/W[m][:,None,None]*.85; ok=ok|m
    return C
def ornekle(s,V,P):
    """V: ny,nz,nx,... üç doğrusal örnek (oyundaki doku örneğinin aynısı)"""
    fx=np.clip((P[...,0]-s.x0)/(s.x1-s.x0),0,1)*(s.nx-1); fz=np.clip((P[...,2]-s.z0)/(s.z1-s.z0),0,1)*(s.nz-1); fy=np.sqrt(np.clip((P[...,1]+.05)/s.tavan,0,1))*(s.ny-1); o=0
    ix,iy,iz=[np.minimum(f.astype(int),n-2) for f,n in ((fx,s.nx),(fy,s.ny),(fz,s.nz))]; ux,uy,uz=fx-ix,fy-iy,fz-iz
    ek=(None,)*(V.ndim-3)
    for a in (0,1):
        for b in (0,1):
            for c in (0,1): w=((ux if a else 1-ux)*(uy if b else 1-uy)*(uz if c else 1-uz)); o=o+V[iy+b,iz+c,ix+a]*w[(...,)+ek]
    return o
SEG=(0.,2.5,6.,11.,19.,33.,60.)
def yumusat(s,A,tavan=.9):
    """pus için: lambaya çok yakın noktalar kırpılır ve komşuya yayılır; az örnekle leke yapmaz"""
    l=A.max(-1,keepdims=True); B=A*np.minimum(1,tavan*np.tanh(l/tavan)/np.maximum(l,1e-6))
    for _ in range(2):
        for ax in (1,2): B=.25*np.roll(B,1,ax)+.5*B+.25*np.roll(B,-1,ax) if False else _k3(B,ax)
        B=_k3(B,0)
    return B
def _k3(B,ax):
    p=np.concatenate([np.take(B,[0],ax),B,np.take(B,[-1],ax)],ax); n=B.shape[ax]; return .25*np.take(p,np.arange(n),ax)+.5*np.take(p,np.arange(1,n+1),ax)+.25*np.take(p,np.arange(2,n+2),ax)
def pus(s,P,c,d,eye,yon,sig=.013,sabit=(.004,.006,.012),alb=.46,yuk=16.):
    """tek saçılma, sabit aralıklarda örnek (oyundaki gölgelendiriciyle aynı). P: yumuşatılmış a katsayısı"""
    T=np.ones(d.shape+(1,)); R=np.zeros(c.shape); d=d[...,None]
    for t0,t1 in zip(SEG[:-1],SEG[1:]):
        w=np.clip(d-t0,0,t1-t0); p=eye+yon*(t0+t1)*.5; g=sig*np.exp(-np.maximum(p[...,1:2],0)/yuk); k=np.exp(-g*w); L=ornekle(s,P,p)*alb+np.array(sabit); R+=T*(1-k)*L; T=T*k
    return c*T+R
def yaz_oyun(s,yol,gece=1.55,lamba=1.5,karart=2.4):
    """acik ve kapali elektrik için dört RGBA16F hacim: 3 küre açılımı + pus"""
    import json,struct
    with open(yol+'.bin','wb') as f:
        for A in (s.d['A']*gece+s.d['B']*lamba,s.d['A']*karart+s.d['B']*.015):
            a,x,y,z=[A[...,i,:] for i in range(4)]; q=yumusat(s,a)
            for t in (np.concatenate([a,x[...,0:1]],-1),np.concatenate([x[...,1:3],y[...,0:2]],-1),np.concatenate([y[...,2:3],z],-1),np.concatenate([q,q[...,:1]*0+1],-1)): f.write(np.clip(t,-60000,60000).astype('<f2').tobytes())
    json.dump(dict(n=[s.nx,s.ny,s.nz],min=[s.x0,s.z0],max=[s.x1,s.z1],tavan=s.tavan),open(yol+'.json','w'))
