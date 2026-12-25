"""Geometri yardımcıları: hepsi (P,N,U,I) döndürür; U metre cinsinden (kaplama ölçeği malzemede)."""
import numpy as np, glt
def R(yaw=0,pit=0,rol=0):
    a,b,c=np.radians([yaw,pit,rol]); Y=np.array([[np.cos(a),0,np.sin(a)],[0,1,0],[-np.sin(a),0,np.cos(a)]]); X=np.array([[1,0,0],[0,np.cos(b),-np.sin(b)],[0,np.sin(b),np.cos(b)]]); Z=np.array([[np.cos(c),-np.sin(c),0],[np.sin(c),np.cos(c),0],[0,0,1]]); return Y@X@Z
def don(g,t=(0,0,0),rot=None,olc=1.):
    P,N,U,I=g; P=P*olc
    if rot is not None: P=P@rot.T; N=N@rot.T
    return P+np.array(t,float),N,U,I
def kat(*gs):
    b=0;I=[]
    for g in gs: I.append(g[3]+b); b+=len(g[0])
    return np.concatenate([g[0] for g in gs]),np.concatenate([g[1] for g in gs]),np.concatenate([g[2] for g in gs]),np.concatenate(I)
def dort(a,b,c,d,nu=1,nv=1,uv=None):
    """dörtgen a(sol üst) b(sağ üst) c(sağ alt) d(sol alt), önden bakınca"""
    a,b,c,d=[np.array(x,float) for x in (a,b,c,d)]; P=[];U=[]; w=np.linalg.norm(b-a); h=np.linalg.norm(d-a); uv=uv or (0,0,w,h)
    for j in range(nv+1):
        for i in range(nu+1): s,t=i/nu,j/nv; P.append((a*(1-s)+b*s)*(1-t)+(d*(1-s)+c*s)*t); U.append([uv[0]+(uv[2]-uv[0])*s,uv[1]+(uv[3]-uv[1])*t])
    I=[]
    for j in range(nv):
        for i in range(nu): q=j*(nu+1)+i; I+=[q,q+nu+1,q+1,q+1,q+nu+1,q+nu+2]
    P=np.array(P); n=np.cross(d-a,b-a); n/=np.linalg.norm(n)+1e-12; return P,np.tile(n,(len(P),1)),np.array(U),np.array(I)
def kutu(c,s,yuz='xXyYzZ',pah=0.,u0=0.):
    """x X y Y z Z yüzleri; pah: köşe kırığı"""
    c=np.array(c,float); h=np.array(s,float)/2; g=[]; k=min(pah,h.min()*.9); x,y,z=h; 
    def f(n,u,v,hu,hv,hn):
        n,u,v=map(np.array,(n,u,v)); o=c+n*hn; hu-=k;hv-=k; q=dort(o-u*hu+v*hv,o+u*hu+v*hv,o+u*hu-v*hv,o-u*hu-v*hv); q[2][:]=q[2]+[u0+(o@np.abs(u))-hu,-(o@np.abs(v))-hv]; g.append(q)
    if 'X' in yuz: f((1,0,0),(0,0,-1),(0,1,0),z,y,x)
    if 'x' in yuz: f((-1,0,0),(0,0,1),(0,1,0),z,y,x)
    if 'Z' in yuz: f((0,0,1),(1,0,0),(0,1,0),x,y,z)
    if 'z' in yuz: f((0,0,-1),(-1,0,0),(0,1,0),x,y,z)
    if 'Y' in yuz: f((0,1,0),(1,0,0),(0,0,-1),x,z,y)
    if 'y' in yuz: f((0,-1,0),(1,0,0),(0,0,1),x,z,y)
    if k>0:
        ax=np.eye(3)
        for a in range(3):
            b,d=(a+1)%3,(a+2)%3
            for sb in (1,-1):
                for sd in (1,-1):
                    p=[]
                    for sa in (1,-1):
                        q=c+ax[a]*sa*(h[a]-k); p.append((q+ax[b]*sb*h[b]+ax[d]*sd*(h[d]-k),q+ax[b]*sb*(h[b]-k)+ax[d]*sd*h[d]))
                    A,B=p; r=dort(A[0],A[1],B[1],B[0]); n=ax[b]*sb+ax[d]*sd; n/=np.linalg.norm(n)
                    if r[1][0]@n<0: r=dort(A[1],A[0],B[0],B[1])
                    r[2][:]=r[2]+[u0+q.sum(),0]; g.append(r)
        for sx in (1,-1):
            for sy in (1,-1):
                for sz in (1,-1):
                    q=c+np.array([sx,sy,sz])*h; P=np.array([q-[0,sy*k,sz*k],q-[sx*k,0,sz*k],q-[sx*k,sy*k,0]]); n=np.array([sx,sy,sz])/3**.5; I=np.array([0,1,2]) if np.cross(P[1]-P[0],P[2]-P[0])@n>0 else np.array([0,2,1]); g.append((P,np.tile(n,(3,1)),P[:,:2]*1.,I))
    return kat(*g)
def silindir(c,r,h,n=16,ust=None,kapak=(1,1),nh=1,uvw=None):
    """dikey silindir/koni; c taban merkezi"""
    ust=r if ust is None else ust; c=np.array(c,float); a=np.linspace(0,2*np.pi,n+1); ca,sa=np.cos(a),np.sin(a); P=[];N=[];U=[];I=[]; eg=(r-ust)/max(h,1e-6)
    for j in range(nh+1):
        t=j/nh; q=r+(ust-r)*t; P.append(np.stack([ca*q,np.full(n+1,h*t),-sa*q],1)); m=np.stack([ca,np.full(n+1,eg),-sa],1); N.append(m/np.linalg.norm(m,axis=1,keepdims=True)); U.append(np.stack([a*max(r,ust) if uvw is None else a/(2*np.pi)*uvw,np.full(n+1,-h*t)],1))
    for j in range(nh):
        for i in range(n): q=j*(n+1)+i; I+=[q,q+1,q+n+1,q+1,q+n+2,q+n+1]
    g=[(np.concatenate(P)+c,np.concatenate(N),np.concatenate(U),np.array(I))]
    for k,(yy,rr,s) in enumerate(((0,r,-1),(h,ust,1))):
        if kapak[k] and rr>0: q=np.concatenate([[[0,yy,0]],np.stack([ca[:-1]*rr,np.full(n,yy),-sa[:-1]*rr],1)]); T=[[0,1+i,1+(i+1)%n] if s>0 else [0,1+(i+1)%n,1+i] for i in range(n)]; g.append((q+c,np.tile([0,s,0.],(n+1,1)),q[:,[0,2]]*1.,np.array(T).reshape(-1)))
    return kat(*g)
def cubuk(a,b,r,n=8,kapak=True,ust=None):
    """a->b arası silindir (n=4: köşeli profil)"""
    a,b=np.array(a,float),np.array(b,float); d=b-a; L=np.linalg.norm(d); d/=L; x=np.cross(d,[0,1,0]) if abs(d[1])<.99 else np.array([1.,0,0]); x/=np.linalg.norm(x); z=np.cross(x,d); g=silindir((0,0,0),r,L,n,ust,(kapak,kapak)); M=np.stack([x,d,z],1)
    if n==4: g=duz(g)
    return don(g,a,M)
def duz(g):
    P,N,U,I=g; P=P[I];U=U[I]; T=P.reshape(-1,3,3); n=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); n/=np.linalg.norm(n,axis=1,keepdims=True)+1e-12; return P,np.repeat(n,3,0),U,np.arange(len(P))
def boru(pts,r,n=6):
    """çoklu doğru boyunca boru (kablo, korkuluk)"""
    P=np.array(pts,float); D=np.gradient(P,axis=0); D/=np.linalg.norm(D,axis=1,keepdims=True)+1e-12; up=np.array([0,1.,0]) if abs(D[:,1]).max()<.98 else np.array([1.,0,.1]); X=np.cross(D,up); X/=np.linalg.norm(X,axis=1,keepdims=True)+1e-9; Z=np.cross(X,D); a=np.linspace(0,2*np.pi,n+1); L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]
    V=(P[:,None]+r*(X[:,None]*np.cos(a)[None,:,None]+Z[:,None]*np.sin(a)[None,:,None])); N=(V-P[:,None])/r; U=np.stack(np.broadcast_arrays(a[None]*r,L[:,None]),-1); I=[]
    for j in range(len(P)-1):
        for i in range(n): q=j*(n+1)+i; I+=[q,q+n+1,q+1,q+1,q+n+1,q+n+2]
    g=(V.reshape(-1,3),N.reshape(-1,3),U.reshape(-1,2).copy(),np.array(I)); T=g[0][g[3].reshape(-1,3)]; f=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0])
    if (f*g[1][g[3].reshape(-1,3)[:,0]]).sum()<0: g=(g[0],g[1],g[2],g[3].reshape(-1,3)[:,::-1].reshape(-1))
    return g
def ekst(prof,L,kapali=True,kapak=True,sert=True):
    """(z,y) profilini X boyunca -L/2..L/2 uzatır; profil saat yönünün tersine (dışarı normal)"""
    p=np.array(prof,float); n=len(p); g=[]; s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(np.r_[p,p[:1]],axis=0),axis=1))]
    for i in range(n if kapali else n-1):
        a,b=p[i],p[(i+1)%n]; P=np.array([[-L/2,a[1],a[0]],[L/2,a[1],a[0]],[L/2,b[1],b[0]],[-L/2,b[1],b[0]]]); d=b-a; nn=np.array([0,-d[0],d[1]]); nn/=np.linalg.norm(nn)+1e-12; I=np.array([0,1,2,0,2,3])
        if np.cross(P[1]-P[0],P[2]-P[0])@nn<0: I=I.reshape(-1,3)[:,::-1].reshape(-1)
        g.append((P,np.tile(nn,(4,1)),np.array([[0,-s[i]],[L,-s[i]],[L,-s[i+1]],[0,-s[i+1]]]),I))
    if kapak:
        for sx in (1,-1):
            c=np.array([p[:,0].mean(),p[:,1].min()*.85+p[:,1].max()*.15]) if len(p)>4 else p.mean(0); P=np.concatenate([[[sx*L/2,c[1],c[0]]],np.stack([np.full(n,sx*L/2),p[:,1],p[:,0]],1)]); T=np.array([[0,1+i,1+(i+1)%n] for i in range(n)]); f=np.cross(P[T[0,1]]-P[0],P[T[0,2]]-P[0])[0]
            if f*sx<0: T=T[:,::-1]
            g.append((P,np.tile([sx,0,0.],(n+1,1)),P[:,[2,1]]*[1,-1],T.reshape(-1)))
    return kat(*g)
def egri(a,b,sark,n=10):
    a,b=np.array(a,float),np.array(b,float); t=np.linspace(0,1,n)[:,None]; P=a*(1-t)+b*t; P[:,1]-=(sark*4*t*(1-t))[:,0]; return P
