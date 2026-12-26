"""Sahne süsü (1.30.0): ağaç, ot, sarmaşık, yer/duvar izleri, ikinci eşya atlası, pankart, ağ, kablo"""
import sys;sys.path.insert(0,'/home/claude/at')
from yapi import *
from harita import _ic
import esya2,leke
kap.K['esya2']=dict(tur='esya',cephe=esya2.atlas)
kap.K['leke']=dict(tur='leke',cephe=lambda:(leke.atlas(),Image.new('RGB',(16,16),(128,128,255)),Image.new('RGB',(16,16),(255,190,0))))
kap.K['bitki']=dict(tur='tel',cephe=kap.K['leke']['cephe'])
kap.K['kabuk']=dict(a='bark_willow_02',ol=1.1,renk=(.62,.60,.58),doy=.5,tur='duvar',px=512)
def es2(h,ad,x,z,yaw=0,y=G0,olc=1.,rot=None): h.ekle(esya2.al(ad),'esya2',t=(x,y,z),olc=olc,rot=R(yaw) if rot is None else R(yaw)@rot)
def iz(h,ad,x,z,w,l=None,yaw=0,y=.004,ters=False):
    """yere yapışık iz (saydam)"""
    l=l or w; h.n_iz=getattr(h,'n_iz',0)+1; n=max(1,int(max(w,l)/2.2)); u=leke.lk(ad); u=(u[2],u[1],u[0],u[3]) if ters else u; h.ekle(dort((-w/2,0,-l/2),(w/2,0,-l/2),(w/2,0,l/2),(-w/2,0,l/2),n,n),'leke',t=(x,G0+y+(h.n_iz%5)*.0012,z),yaw=yaw,uvk=u,golge=False)
def duvar_izi(h,ad,c,w,hh,yaw=0,cik=.012):
    h.n_iz=getattr(h,'n_iz',0)+1; h.ekle(dort((-w/2,hh/2,cik),(w/2,hh/2,cik),(w/2,-hh/2,cik),(-w/2,-hh/2,cik),max(1,int(w/2)),max(1,int(hh/1.5))),'leke',t=(c[0],c[1],c[2]),rot=R(yaw)@np.diag([1,1,1]),uvk=leke.lk(ad),golge=False)
def kart(ad,w,hh,rot,c,alt=False):
    """bitki kartı: normali küre gibi dışa/yukarı bakar"""
    g=dort((-w/2,hh/2,0),(w/2,hh/2,0),(w/2,-hh/2,0),(-w/2,-hh/2,0)); u=np.array(leke.lk(ad)); U=u[:2]+(g[2]-g[2].min(0))/np.maximum(np.ptp(g[2],axis=0),1e-9)*(u[2:]-u[:2]); P=g[0]+([0,hh/2,0] if alt else 0); return don((P,g[1],U,g[3]),c,rot)
def agac(h,x,z,boy=6.5,tohum=1,yap=1.,taban=None):
    """budaklı gövde + yaprak kümeleri"""
    r=np.random.default_rng(tohum); G=[];uc=[]
    def dal(p,d,L,rr,k):
        n=4 if k<2 else 3; q=[p]; dd=d.copy()
        for i in range(n): dd=dd+r.normal(0,.10+.05*k,3)+np.array([0,.05*k,0]); dd/=np.linalg.norm(dd); q.append(q[-1]+dd*L/n)
        q=np.array(q); 
        for i in range(n): G.append(cubuk(q[i],q[i+1]+(q[i+1]-q[i])*.03,rr*(1-.42*i/n),7 if k==0 else 5 if k==1 else 4,False,rr*(1-.42*(i+1)/n))) if k<3 else None
        if k>=2: uc.append(q[-1]); uc.append(q[len(q)//2])
        if k<3:
            m=(5,4,3)[k]; a0=r.uniform(0,6.28)
            for j in range(m):
                a=a0+j*2*np.pi/m+r.uniform(-.4,.4); e=r.uniform(.32,.70) if k==0 else r.uniform(.2,.75); s=np.array([np.cos(a),0,np.sin(a)]); nd=dd*(.55 if k==0 else .75)+s*e; nd/=np.linalg.norm(nd); t=r.uniform(.72,1.) if k==0 else r.uniform(.45,1.); idx=min(n-1,int(t*n)); b=q[idx]+(q[idx+1]-q[idx])*(t*n-idx); dal(b,nd,L*(r.uniform(.42,.60) if k==0 else r.uniform(.5,.7)),rr*.52,k+1)
    dal(np.zeros(3),np.array([r.normal(0,.05),1,r.normal(0,.05)]),boy*.52,boy*.020+.02,0); h.ekle(kat(*G),'kabuk',t=(x,G0,z)); uc=np.array(uc); m=uc.mean(0); K=[]
    for i,p in enumerate(uc):
        if r.random()>yap: continue
        s=r.uniform(.85,1.35)*boy/6.5; q=R(r.uniform(0,360),r.uniform(-50,50),r.uniform(0,360)); g=kart(f'dal{i%2}',s,s,q,p+r.normal(0,.12,3)); nn=(g[0]-m)*[1,1.2,1]; nn/=np.linalg.norm(nn,axis=1,keepdims=True)+1e-6; nn=nn*.8+[0,.45,0]; K.append((g[0],nn/np.linalg.norm(nn,axis=1,keepdims=True),g[2],g[3]))
    h.ekle(kat(*K),'bitki',t=(x,G0,z)); 
    if taban=='kare': h.ekle(kat(*[don(kutu((0,.09,.62),(1.40,.22,.16),pah=.02),(0,0,0),R(90*k)) for k in range(4)]),'beton_acik',t=(x,G0,z)); h.ekle(dort((-.56,.10,-.56),(.56,.10,-.56),(.56,.10,.56),(-.56,.10,.56)),'toprak',t=(x,G0,z)); [ot(h,x+r.uniform(-.45,.45),z+r.uniform(-.45,.45),r.uniform(.25,.5),y=.10) for _ in range(5)]

def ot(h,x,z,b=.5,y=0.):
    a=h.rng.uniform(0,180); K=[]
    for k in range(2): g=kart('ot',b*1.15,b,R(a+90*k,h.rng.uniform(-8,8)),(0,0,0),True); K.append((g[0],np.tile([0,1.,0],(4,1)),g[2],g[3]))
    h.ekle(kat(*K),'bitki',t=(x,G0+y-.01,z),golge=False)
def sarmasik(h,c,yaw,w,hh,n,tohum=1):
    """duvara tırmanan yaprak kümeleri: tabanda sık, yukarıda seyrek"""
    r=np.random.default_rng(tohum); K=[]
    for i in range(n): v=r.random()**1.7; x=(r.uniform(-.5,.5))*w*(1-.55*v)+np.sin(v*5+tohum)*.25; s=r.uniform(.55,.95); g=kart(f'dal{i%2}',s,s,R(r.uniform(-22,22),r.uniform(-22,22),r.uniform(0,360)),(x,v*hh,.07+r.uniform(0,.10))); K.append((g[0],np.tile([0,.35,.94],(4,1)),g[2],g[3]))
    h.ekle(kat(*K),'bitki',t=c,rot=R(yaw),golge=False)
def bez(h,ad,a,b,hh,sark=.35,atlas='yazi'):
    """iki nokta arasına gerili bez pankart"""
    a,b=np.array(a,float),np.array(b,float); n=14; e=egri(a,b,sark,n+1); d=b-a; d/=np.linalg.norm(d); nr=np.array([-d[2],0,d[0]]); P=[];U=[]
    for j in range(4):
        for i in range(n+1): q=e[i]-[0,hh*j/3,0]+nr*(np.sin(i*1.3+j*.7)*.07*(j/3)+np.sin(i*.5)*.10*(j/3)); P.append(q); U.append([i/n,j/3])
    I=[]; [I.extend([q,q+n+1,q+1,q+1,q+n+1,q+n+2]) for j in range(3) for i in range(n) for q in (j*(n+1)+i,)]
    P=np.array(P); I=np.array(I); f=np.cross(P[n+1]-P[0],P[1]-P[0]); s=1 if f@nr>0 else -1; N=np.tile(nr*s,(len(P),1)); h.ekle((P,N,np.array(U),I),atlas,uvk=kap.yz(ad)); I2=I.reshape(-1,3)[:,::-1].reshape(-1); h.ekle((P-N*.004,-N,np.array(U)*[-1,1]+[1,0],I2),atlas,uvk=kap.yz(ad)); h.renkli('siyah',kat(boru(e,.012,4),cubuk(a,a+[0,.0001,0]+(a-b)*0+[0,-hh,0],.012,4),cubuk(b,b+[0,-hh,0],.012,4)))
def ag_ort(h,p4,sark=.35,n=8):
    """dört köşeye gerili kamuflaj ağı"""
    a,b,c,d=[np.array(p,float) for p in p4]; P=[];U=[]
    for j in range(n+1):
        for i in range(n+1): s,t=i/n,j/n; q=(a*(1-s)+b*s)*(1-t)+(d*(1-s)+c*s)*t; q[1]-=sark*4*max(s*(1-s),t*(1-t))*(.7+.5*np.sin(i*2.1+j*1.7)*.4)*min(1,4*min(s*(1-s),t*(1-t))+.5); P.append(q); U.append([s,t])
    I=[]; [I.extend([q,q+n+1,q+1,q+1,q+n+1,q+n+2]) for j in range(n) for i in range(n) for q in (j*(n+1)+i,)]
    u=np.array(leke.lk('ag')); U=np.abs((np.array(U)*2.)%2-1); U=u[:2]+U*(u[2:]-u[:2]); h.ekle((np.array(P),np.tile([0,1.,0],(len(P),1)),U,np.array(I)),'bitki')
def saha_lambasi(h,x,z,yaw,e=20.,c=(.90,.96,1.),r=17,a=50,rx=-6):
    """üç ayaklı saha lambası (1,75 m)"""
    es2(h,'lamba_ayak',x,z,yaw); q=R(yaw); 
    for sx in (-.2,.2): h.renkli('beyaz_isik',don(dort((-.13,.09,0),(.13,.09,0),(.13,-.09,0),(-.13,-.09,0)),(sx,1.52,.16),R(0,8)),t=(x,G0,z),rot=q)
    p=np.array([x,G0+1.55,z])+q@np.array([0,0,.35]); h.spot(p,q@np.array([0,np.sin(np.radians(rx)),np.cos(np.radians(rx))]),c,e,r,a); h.nokta(p,c,.8,4.)
def neon(h,ad,c,w,hh,yaw=0,renk=(1,.2,.12),e=2.,r=8.,on=.5):
    q=R(yaw); h.ekle(dort((-w/2,hh/2,.09),(w/2,hh/2,.09),(w/2,-hh/2,.09),(-w/2,-hh/2,.09),max(1,int(w)),1),'yazi',t=c,rot=q,uvk=kap.yz(ad)); h.renkli('siyah',kutu((0,0,0),(w+.06,hh+.06,.16)),t=c,rot=q); h.nokta(np.array(c)+q@np.array([0,0,on]),renk,e,r)
def yangin_merdiveni(h,x,z,yaw,kat_=2,y0=3.4):
    q=R(yaw)
    for k in range(kat_):
        y=G0+y0+k*4.0; es2(h,'yangin_plat',x,z,yaw,y); w=q@np.array([0,0,0]); es2(h,'yangin_ust',x,z,yaw,y+.62)
        if k<kat_-1: es2(h,'yangin_merdiven',x,z,yaw+(180 if k%2 else 0),y+.55)
