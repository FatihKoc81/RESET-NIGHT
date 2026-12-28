import sys;sys.path.insert(0,'/home/claude/at')
import kisi_uret as ku,kisi,numpy as np
from PIL import Image
R=[]
def ciz(P,C,I,x0,x1,y0,y1,H):
    s=H/(y1-y0); W=int((x1-x0)*s); Z=np.full((H,W),-9.); O=np.zeros((H,W))+.2; X=(P[:,0]-x0)*s; Y=(y1-P[:,1])*s
    for a,b,c in I:
        xs=X[[a,b,c]];ys=Y[[a,b,c]]; u0,u1=max(0,int(xs.min())),min(W-1,int(xs.max())+1); v0,v1=max(0,int(ys.min())),min(H-1,int(ys.max())+1)
        if u0>u1 or v0>v1: continue
        d=(ys[1]-ys[2])*(xs[0]-xs[2])+(xs[2]-xs[1])*(ys[0]-ys[2])
        if abs(d)<1e-9: continue
        gx,gy=np.meshgrid(np.arange(u0,u1+1),np.arange(v0,v1+1)); l0=((ys[1]-ys[2])*(gx-xs[2])+(xs[2]-xs[1])*(gy-ys[2]))/d; l1=((ys[2]-ys[0])*(gx-xs[2])+(xs[0]-xs[2])*(gy-ys[2]))/d; l2=1-l0-l1
        ic=(l0>=-.01)&(l1>=-.01)&(l2>=-.01); z=l0*P[a,2]+l1*P[b,2]+l2*P[c,2]; k=ic&(z>Z[v0:v1+1,u0:u1+1]); Z[v0:v1+1,u0:u1+1][k]=z[k]; O[v0:v1+1,u0:u1+1][k]=(l0*C[a]+l1*C[b]+l2*C[c])[k]
    return O
for ad in sys.argv[1:]:
    k,yz,_=ku.kur(ad); g=kisi.kapanma(yz); m=yz[0][0]; hy=k.q['head'][1]+.08
    S=kisi.sekil_bul(k,m['P']) if getattr(k,'sekil',None) else [0]
    for P in (m['P'],m['P']+S[0]): R.append(ciz(P,g[0],m['I'].reshape(-1,3),-.14,.14,hy-.2,hy+.12,560))
    R.append(ciz(m['P'],g[0],m['I'].reshape(-1,3),-.5,.5,0,1.9,560))
Image.fromarray((np.concatenate(R,1).clip(0,1)*255).astype(np.uint8)).save('/home/claude/t3/ao.jpg',quality=90)
