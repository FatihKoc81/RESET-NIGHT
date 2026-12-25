"""Otomatik tüfekler, ikinci sürüm: üçgen başına serpiştirilmiş doku yerine köşe rengi + kaynaklı yumuşak normaller,
yakın gölge (AO) ve döşenen çizik çelik / polimer dokusu. Kaynak: TGF 'tp' paketi (CC BY 4.0)."""
import sys,os,json;sys.path.insert(0,'/home/claude/at')
import numpy as np,glt,silah2
from PIL import Image,ImageFilter
OUT=sys.argv[1] if len(sys.argv)>1 else '/home/claude/uret/silah3/'; os.makedirs(OUT,exist_ok=True)
A={k:np.asarray(v).astype(float)/255 for k,v in silah2.TX.items()}
def kaynak(ad):
    g,_=silah2.AD[ad]; P,N,U,I=silah2.PR[g]; n0=len(I); Pm,Nm,Um,Im=silah2.PR.get(g+'_mag',(P[:0],N[:0],U[:0],I[:0]))
    P,U,I=np.concatenate([P,Pm]),np.concatenate([U,Um]),np.concatenate([I,Im+len(P)]); J=silah2.J[g]; S=np.array([-1,1,-1.]); o=np.array(J['gripR']['m'][12:15])
    return (P-o)*S,U,I.reshape(-1,3),n0//3
def ornek(im,U,T):
    """üçgenin içinden yedi noktanın ortancası"""
    H,W=im.shape[:2]; b=np.array([[1,1,1],[2,1,1],[1,2,1],[1,1,2],[3,2,1],[1,3,2],[2,1,3]],float); b/=b.sum(1,keepdims=True)
    uv=np.einsum('kj,tjc->tkc',b,U[T]); x=np.clip((uv[...,0]*W).astype(int),0,W-1); y=np.clip((uv[...,1]*H).astype(int),0,H-1); return np.median(im[y,x],1)
def yumusak(P,T,aci):
    """aynı yerdeki köşeleri kaynaklar, kırılma açısından sert kenarı korur: (üçgen,3) normaller"""
    _,w=np.unique(np.round(P/2e-4).astype(np.int64),axis=0,return_inverse=True); w=w.reshape(-1)[T]
    f=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]); al=np.linalg.norm(f,axis=1,keepdims=True); n=f/(al+1e-15); c=np.cos(np.radians(aci))
    from collections import defaultdict
    k=defaultdict(list)
    for t,r in enumerate(w):
        for v in r: k[v].append(t)
    R=np.zeros((len(T),3,3))
    for t,r in enumerate(w):
        for i,v in enumerate(r):
            q=np.array(k[v]); d=n[q]@n[t]; q=q[d>c]; s=(n[q]*np.minimum(al[q],4e-4)).sum(0); R[t,i]=s if np.linalg.norm(s)>1e-12 else n[t]
    return R/(np.linalg.norm(R,axis=2,keepdims=True)+1e-15),n,al[:,0]
def golge(P,T,Q,N,uzak=.045,isin=28):
    """yakın gölge: köşeden yarım küreye kısa ışınlar"""
    r=np.random.default_rng(3); a,b,c=P[T[:,0]],P[T[:,1]],P[T[:,2]]; e1,e2=b-a,c-a; out=np.zeros(len(Q)); D=r.normal(size=(isin,3)); D/=np.linalg.norm(D,axis=1,keepdims=True)
    for d in D:
        s=np.sign(N@d); s[s==0]=1; dd=d*s[:,None]; o=Q+N*6e-4
        h=np.cross(dd[0],e2); hit=np.zeros(len(Q),bool)
        for sg in (1,-1):
            m=np.where(s==sg)[0]
            if not len(m): continue
            dv=d*sg; h=np.cross(dv,e2); de=(e1*h).sum(1); ok=np.abs(de)>1e-14; inv=np.where(ok,1/np.where(ok,de,1),0)
            for i in range(0,len(m),400):
                q=m[i:i+400]; t=o[q][:,None]-a[None]; u=(t*h).sum(2)*inv; qq=np.cross(t,e1); v=(qq@dv)*inv; tt=(qq*e2).sum(2)*inv
                hit[q]|=((u>=0)&(v>=0)&(u+v<=1)&(tt>1e-5)&(tt<uzak)&ok).any(1)
        out+=hit*np.abs(N@d)*2
    return np.clip(1-out/isin,0,1)
def yap(ad):
    P,U,T,n0=kaynak(ad); R,n,al=yumusak(P,T,42); alb=ornek(A['baseColor'],U,T); mr=ornek(A['metallicRoughness'],U,T); metal=mr[:,2]>.45
    Q=P[T].reshape(-1,3); N=R.reshape(-1,3); _,i0,iv=np.unique(np.round(np.c_[Q/5e-4,N*3]).astype(int),axis=0,return_index=True,return_inverse=True); print(ad,len(Q),len(i0),flush=True); ao=golge(P,T,Q[i0],N[i0])[iv.reshape(-1)].reshape(-1,3)
    return P,T,R,n,al,alb,mr,metal,ao,n0
def yaz(ad):
    P,T,R,n,al,alb,mr,metal,ao,n0=yap(ad); w=glt.W(); oy=OUT.rstrip('/')
    for k in ('celik','polimer','ahsap'):
        for t in ('alb','orm','nor'): w.j['images'].append(dict(uri=f'silah_{k}_{t}.jpg',name=f'silah_{k}_{t}')); w.j['textures'].append(dict(sampler=0,source=len(w.j['images'])-1))
        i=len(w.j['images'])-3; w.j['materials'].append(dict(name='silah_'+k,pbrMetallicRoughness=dict(roughnessFactor=1.,metallicFactor=1.,baseColorTexture=dict(index=i),metallicRoughnessTexture=dict(index=i+1)),normalTexture=dict(index=i+2)))
    lin=np.where(alb<=.04045,alb/12.92,((alb+.055)/1.055)**2.4)
    # siyah parça siyah kalsın ama biçimi okunsun
    l=lin.mean(1,keepdims=True); lin=lin/np.maximum(l,1e-4)*np.clip(l,.0,1)**.72*.62+.006
    odun=(lin[:,0]>1.7*lin[:,2])&(ad!='agir'); lin=np.where((ad=='agir')&(lin[:,:1]>1.5*lin[:,2:3]),np.array([.040,.044,.026]),lin); lin=np.where(odun[:,None],np.array([.150,.066,.028])*(.7+.6*np.clip(l/.08,0,1)),np.where(metal[:,None],lin*1.9,lin*1.15)); tur=np.where(odun,2,np.where(metal,0,1))
    ex=np.abs(n).argmax(1); ax=np.array([[2,1],[2,0],[0,1]])[ex]; V=P[T]; uv=np.stack([np.take_along_axis(V,ax[:,None,[0]].repeat(3,1),2)[...,0],np.take_along_axis(V,ax[:,None,[1]].repeat(3,1),2)[...,0]],-1)/.22
    for j,(a,b,nm) in enumerate(((0,n0,ad),(n0,len(T),'Sarjor'))):
        pr=[]
        if a==b: continue
        for mi,sel in enumerate((tur==0,tur==1,tur==2)):
            q=np.where(sel[a:b])[0]+a
            if not len(q): continue
            C=np.concatenate([np.clip(lin[q][:,None]*(.25+.75*ao[q][...,None]**1.3),0,1),np.ones((len(q),3,1))],-1)
            D=np.concatenate([V[q],R[q],uv[q],C],-1).reshape(-1,12); _,i0,inv=np.unique(np.round(D*[2e4]*3+[0]*12 if False else np.round(D*np.array([2e4]*3+[120]*3+[2e3]*2+[255]*4))),axis=0,return_index=True,return_inverse=True); E=D[i0]
            pr.append(w.prim(E[:,:3],E[:,3:6],E[:,6:8],inv.reshape(-1),mi,C=E[:,8:12]))
        w.j['meshes'].append(dict(name=nm,primitives=pr)); w.j['nodes'].append(dict(name=nm,mesh=j))
    w.j['nodes'][0].update(dict(children=[1]) if len(w.j['nodes'])>1 else {}); w.j['scenes'][0]['nodes']=[0]; w.save(oy+'/'+ad+'.glb'); print(ad,len(T),'ucgen','metal %.2f'%metal.mean(),'ao %.2f'%ao.mean(),os.path.getsize(oy+'/'+ad+'.glb')//1024,'KB')
def bulut(n,k,r):
    """döşenen gürültü"""
    f=np.fft.rfft2(r.normal(size=(n,n))); fy=np.fft.fftfreq(n)[:,None]*n; fx=np.fft.rfftfreq(n)[None]*n; f*=np.exp(-((np.hypot(fx,fy)-k)/(k*.5+1))**2); a=np.fft.irfft2(f,(n,n)); return (a-a.mean())/a.std()
def doku():
    n=512; r=np.random.default_rng(5)
    for k in ('celik','polimer','ahsap'):
        ince,orta,iri=bulut(n,150,r),bulut(n,22,r),bulut(n,4,r); ciz=np.zeros((n,n))
        if k=='celik':
            for _ in range(130):
                x,y,a,L=r.integers(n),r.integers(n),r.normal(0,.35),r.integers(12,90)
                for t in range(L): ciz[int(y+t*np.sin(a))%n,int(x+t*np.cos(a))%n]=max(ciz[int(y+t*np.sin(a))%n,int(x+t*np.cos(a))%n],r.uniform(.3,1)*np.sin(np.pi*t/L))
        alb=np.clip(.80+.02*ince+.045*orta+.05*iri+.2*ciz,0,1); ro=(.40+.03*ince+.05*orta+.05*iri-.12*ciz) if k=='celik' else (.62+.05*ince+.03*orta); me=np.full((n,n),.72 if k=='celik' else 0.)
        h=(.25*ince+.12*orta-.8*ciz) if k=='celik' else (.55*ince+.1*orta); g=.10; dx=(np.roll(h,-1,1)-np.roll(h,1,1))*g; dy=(np.roll(h,-1,0)-np.roll(h,1,0))*g; nn=np.stack([-dx,dy,np.ones_like(h)],-1); nn/=np.linalg.norm(nn,axis=2,keepdims=True)
        if k=='ahsap':   # damar u boyunca (silahın boyu)
            f=np.fft.rfft2(r.normal(size=(n,n))); fy=np.fft.fftfreq(n)[:,None]*n; fx=np.fft.rfftfreq(n)[None]*n; cek=lambda ky,kx:(lambda q:(q-q.mean())/q.std())(np.fft.irfft2(f*np.exp(-(fx/kx)**2)*np.exp(-((np.abs(fy)-ky)/(ky*.6))**2),(n,n)))
            d1,d2=cek(26,2.2),cek(90,7); alb=np.clip(.74+.10*d1+.05*d2+.03*iri,0,1); ro=.46+.05*d1+.04*d2; me=np.zeros((n,n)); h=.35*d2+.2*d1; dx=(np.roll(h,-1,1)-np.roll(h,1,1))*g; dy=(np.roll(h,-1,0)-np.roll(h,1,0))*g; nn=np.stack([-dx,dy,np.ones_like(h)],-1); nn/=np.linalg.norm(nn,axis=2,keepdims=True)
        sv=lambda a,t:(Image.fromarray((np.clip(a,0,1)*255).astype(np.uint8)).save(f'{OUT}/silah_{k}_{t}.jpg',quality=90,subsampling=0),glt.godot_import(f'{OUT}/silah_{k}_{t}.jpg',t))
        sv(np.repeat(alb[...,None],3,2),'alb'); sv(np.stack([np.ones_like(ro),ro,me],-1),'orm'); sv(nn*.5+.5,'nor')
silah2.AD['agir']=('m249',512)
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    doku() if len(sys.argv)<3 else yaz(sys.argv[2])
