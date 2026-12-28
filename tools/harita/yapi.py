"""Ortak yapı parçaları (karakol + liman + menü sahnesi)"""
import sys;sys.path.insert(0,'/home/claude/at')
from harita import *
from harita import _ic
import unity
def tduvar(h,a,b,yuk=4.2,yog=13,tel=True,lamba=True,ic=1):
    """2 m'lik prekast koruma duvarı (geniş tabanlı) + dikenli tel. a->b (x,z)"""
    a,b=np.array(a,float),np.array(b,float); L=np.linalg.norm(b-a); d=(b-a)/L; yaw=np.degrees(np.arctan2(-d[1],d[0])); n=max(1,round(L/2)); s=L/n; pr=[(.40,0),(.40,.22),(.17,.95),(.15,yuk-.04),(.11,yuk),(-.11,yuk),(-.15,yuk-.04),(-.17,.95),(-.40,.22),(-.40,0)]
    for i in range(n):
        c=a+d*s*(i+.5); g=ekst(pr,s-.035); g[2][:,0]+=h.rng.uniform(0,3); g[2][:,1]+=.35; h.ekle(g,'beton','lm',yog,t=(c[0],G0,c[1]),rot=R(yaw+h.rng.uniform(-.5,.5),h.rng.uniform(-.35,.35)))
        for q in (-.45,.45): h.ekle(boru([(q-.07,yuk-.02,0),(q-.06,yuk+.07,0),(q+.06,yuk+.07,0),(q+.07,yuk-.02,0)],.012,5),'pas',t=(c[0],G0,c[1]),yaw=yaw)
    m=(a+b)/2
    if tel:
        y=G0+yuk+.36; k=max(1,round(L/2))
        for r in ((0,90),(0,28),(0,-28)): g=dort((-L/2,.30,0),(L/2,.30,0),(L/2,-.30,0),(-L/2,-.30,0),k,1,(0,.004,k,.496)); h.ekle(g,'tel',t=(m[0],y,m[1]),rot=R(yaw)@R(0,r[1]-90 if r[1]==90 else r[1]),golge=False)
        for i in range(int(L/3)+1): c=a+d*min(L,i*3.+.05); h.ekle(kat(cubuk((0,yuk-.3,.13),(0,yuk+.62,.34),.02,4),cubuk((0,yuk-.3,-.13),(0,yuk+.62,-.34),.02,4)),'pas',t=(c[0],G0,c[1]),yaw=yaw)
def aplik(h,x,y,z,yaw,renk='sari_isik',c=(1,.67,.34),e=1.45,g='B',r=9.):
    """duvar lambası; yaw yönüne (+Z) bakar"""
    q=R(yaw); h.ekle(kutu((0,0,.05),(.20,.26,.10),pah=.015),'pas',t=(x,y,z),rot=q); h.renkli(renk,silindir((0,-.10,.13),.062,.17,10),t=(x,y,z),rot=q); h.ekle(kat(*[boru([(np.cos(t)*.075,.09,.13+np.sin(t)*.075),(np.cos(t)*.08,-.02,.13+np.sin(t)*.08),(np.cos(t)*.06,-.13,.13+np.sin(t)*.06)],.006,4) for t in np.linspace(0,2*np.pi,5)[:-1]]),'pas',t=(x,y,z),rot=q); p=np.array([x,y,z])+q@np.array([0,-.05,.34]); h.nokta(p,c,e,r,g,.08)
def torba_agi():
    """kum torbası: yassı, dikişli uçlar"""
    nu,nv=10,8; P=[];U=[]
    for j in range(nv+1):
        for i in range(nu+1):
            t=2*np.pi*j/nv; x=-1+2*i/nu; w=(1-abs(x)**3.2)**.42 if abs(x)<1 else 0; w=max(w,.22); P.append([x*.40,np.sin(t)*.155*(w**.7)*(1 if np.sin(t)>0 else .92),np.sign(np.cos(t))*abs(np.cos(t))**.75*.225*w]); U.append([i/nu*.8,j/nv*.9])
    I=[]
    for j in range(nv):
        for i in range(nu): q=j*(nu+1)+i; I+=[q,q+1,q+nu+1,q+1,q+nu+2,q+nu+1]
    P=np.array(P); _,w=np.unique(np.round(P*1000).astype(int),axis=0,return_inverse=True); w=w.reshape(-1); I=np.array(I); T=I.reshape(-1,3); f=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]); 
    if (f*P[T[:,0]]).sum()<0: I=T[:,::-1].reshape(-1); f=-f; T=I.reshape(-1,3)
    N=np.zeros((w.max()+1,3)); [np.add.at(N,w[T[:,k]],f) for k in range(3)]; N/=np.linalg.norm(N,axis=1,keepdims=True)+1e-9; return P,N[w],np.array(U),I
_TB=None
def torba(h,x,y,z,yaw,rol=0):
    global _TB; _TB=_TB or torba_agi(); r=h.rng; s=r.uniform(.94,1.05); q=np.diag([s,r.uniform(.92,1.06),r.uniform(.95,1.06)]); P,N,U,I=_TB; h.ekle((P@q.T,N,U+r.uniform(0,3,2),I),'kum',t=(x,y,z),rot=R(np.degrees(yaw)+r.uniform(-5,5),r.uniform(-3,3),rol+r.uniform(-3,3)))
def mevzi(h,cx,cz,yaw_deg):
    """map_environment._sandbag_nest ile aynı yerleşim: 9 sütun x 3 sıra (+ dağınık üst sıra)"""
    y0=np.radians(yaw_deg)
    for i in range(9):
        for sira in range(3):
            a=-1.15+2.3*(i+(.5 if sira==1 else 0))/8
            if sira==1 and i==8: continue
            l=np.array([np.sin(a)*2.2,np.cos(a)*2.2]); w=(cx+l[0]*np.cos(y0)+l[1]*np.sin(y0),cz-l[0]*np.sin(y0)+l[1]*np.cos(y0)); torba(h,w[0],G0+.15+sira*.275,w[1],y0+a)
            if sira==0: torba(h,w[0]-(w[0]-cx)*.13,G0+.14,w[1]-(w[1]-cz)*.13,y0+a+.05)
def konteyner(h,x,y,z,yaw,renk=(.3,.4,.3),yazi_=None,kapi=True):
    """6 x 2.6 x 2.44 m oluklu konteyner; renk: kap'ta konteyner_<ad> malzemesi"""
    q=R(yaw); W,H,D=6.0,2.6,2.44; t=(x,y+G0,z); mt=renk; k=.036
    def oluk(L,n):
        xs=[];zs=[]; s=L/n
        for i in range(n): o=-L/2+i*s; xs+=[o,o+s*.28,o+s*.42,o+s*.86]; zs+=[0,0,-k,-k]
        xs.append(L/2); zs.append(0); return np.array(xs),np.array(zs)
    def yuz(L,yaw2,off,n,y0=.17,y1=H-.13,nv=4):
        xs,zs=oluk(L,n); g=[]
        for i in range(len(xs)-1): g.append(dort((xs[i],y1,zs[i]),(xs[i+1],y1,zs[i+1]),(xs[i+1],y0,zs[i+1]),(xs[i],y0,zs[i]),1,nv,(xs[i],-y1,xs[i+1],-y0)))
        g=kat(*g); g[2][:]+=[off[0]+x*.37+z*.71,y*.3]; h.ekle(don(g,off,R(yaw2)),mt,t=t,rot=q)
    yuz(W-.2,0,(0,0,D/2-.02),20); yuz(W-.2,180,(0,0,-D/2+.02),20); yuz(D-.2,-90,(-W/2+.02,0,0),8)
    ram=[]
    for sx in (-1,1):
        for sz in (-1,1): ram.append(kutu((sx*(W/2-.05),H/2,sz*(D/2-.05)),(.11,H,.11)))
    for yy,hh in ((.085,.17),(H-.065,.13)):
        for sz in (-1,1): ram.append(kutu((0,yy,sz*(D/2-.05)),(W-.2,hh,.1)))
        for sx in (-1,1): ram.append(kutu((sx*(W/2-.05),yy,0),(.1,hh,D-.2)))
    ram.append(dort((-W/2,H-.02,-D/2),(W/2,H-.02,-D/2),(W/2,H-.02,D/2),(-W/2,H-.02,D/2),6,3)); h.ekle(kat(*ram),mt,t=t,rot=q)
    h.ekle(kat(*[kutu((sx*(W/2-.08),yy,sz*(D/2-.07)),(.18,.12,.17)) for sx in (-1,1) for sz in (-1,1) for yy in (.06,H-.06)]),'pas',t=t,rot=q)
    if kapi:   # +X ucu: iki kanat, kilit çubukları
        g=[dort((W/2-.03,H-.13,s+.56),(W/2-.03,H-.13,s-.56),(W/2-.03,.17,s-.56),(W/2-.03,.17,s+.56),2,4) for s in (-.57,.57)]; h.ekle(kat(*g),mt,t=t,rot=q); c=[]
        for zz in (-.95,-.30,.30,.95): c+=[cubuk((W/2+.02,.15,zz),(W/2+.02,H-.12,zz),.017,6)]+[kutu((W/2+.0,yy,zz),(.05,.05,.09)) for yy in (.3,1.05,1.7,2.3)]; 
        for zz in (-.95,-.30,.30,.95): c.append(kutu((W/2+.045,1.15,zz+(.12 if zz<0 else -.12)),(.02,.03,.28)))
        h.ekle(kat(*c),'celik',t=t,rot=q)
    if yazi_:
        ww,hh=yazi_[1:] if len(yazi_)>1 else (2.4,.5)
        for s in (1,-1): h.ekle(don(dort((-ww/2,hh/2,0),(ww/2,hh/2,0),(ww/2,-hh/2,0),(-ww/2,-hh/2,0)),(.6*s,1.75,s*(D/2+.012)),R(0 if s>0 else 180)),'yazi',t=t,rot=q,uvk=kap.yz(yazi_[0]))
def direk(h,x,z,rotlar,yuk=7.0,c=(1.0,.88,.70),e=52.,r=26,a=56):
    """projektör direği: konik çelik direk, çapraz kol, LED projektörler. rotlar: [(rx,ry)]"""
    t=(x,G0,z); h.ekle(kat(silindir((0,0,0),.21,.05,12),silindir((0,.05,0),.105,yuk-.05,10,.065,(0,1),4)),'celik',t=t); h.ekle(kat(*[silindir((np.cos(k)*.16,.05,np.sin(k)*.16),.018,.05,6) for k in np.linspace(0,2*np.pi,5)[:-1]]),'pas',t=t); h.ekle(kutu((0,1.25,.13),(.22,.34,.12),pah=.01),'celik',t=t)
    for rx,ry in rotlar:
        q=R(ry); h.ekle(kutu((0,yuk+.02,0),(1.5,.08,.08)),'celik',t=t,rot=q)
        for sx in (-.52,.52):
            m=q@R(0,rx+25); p=np.array([x,G0+yuk+.10,z])+q@np.array([sx,.12,-.06]); h.ekle(kutu((0,0,0),(.46,.34,.12),pah=.02),'celik',t=p,rot=m); h.ekle(kat(*[kutu((-.18+i*.06,0,.085),(.012,.28,.05)) for i in range(7)]),'celik',t=p,rot=m); h.renkli('beyaz_isik',dort((.20,.14,-.064),(-.20,.14,-.064),(-.20,-.14,-.064),(.20,-.14,-.064)),t=p,rot=m)
        h.spot((x,G0+yuk+.02,z)+euler(rx,ry)*.25,euler(rx,ry),c,e,r,a)
def sokak_lambasi(h,x,z,yaw,e=2.6,c=(1.,.66,.34)):
    """konsollu sokak lambası; yaw yönüne (+Z) uzanır"""
    t=(x,G0,z); q=R(yaw); h.ekle(kat(silindir((0,0,0),.17,.55,10,.13,(0,1)),silindir((0,.5,0),.085,6.6,8,.05,(0,1),4),boru([(0,6.9,0),(0,7.35,.12),(0,7.6,.55),(0,7.66,1.5)],.038,7)),'celik',t=t,rot=q); h.ekle(don(kutu((0,0,0),(.26,.12,.62),pah=.04),(0,7.66,1.7)),'celik',t=t,rot=q); h.renkli('sari_isik',dort((-.10,7.595,1.92),(-.10,7.595,1.48),(.10,7.595,1.48),(.10,7.595,1.92)),t=t,rot=q)
    p=np.array(t)+q@np.array([0,7.5,1.7]); h.spot(p,(0,-1,0),c,e*14,19,70)
def pencere(h,ad,c,w,hh,yaw=0,denizlik=True,izg=False):
    """duvara gömülü pencere: kasa + cam (ışıklı atlas)"""
    q=R(yaw); h.ekle(dort((-w/2,hh/2,-.04),(w/2,hh/2,-.04),(w/2,-hh/2,-.04),(-w/2,-hh/2,-.04)),'yazi',t=c,rot=q,uvk=kap.yz(ad)); f=.06; h.ekle(kat(kutu((0,hh/2+f/2,.01),(w+2*f,f,.10)),kutu((-w/2-f/2,0,.01),(f,hh,.10)),kutu((w/2+f/2,0,.01),(f,hh,.10))),'celik',t=c,rot=q)
    if denizlik: h.ekle(kutu((0,-hh/2-.04,.07),(w+.24,.07,.22),pah=.012),'beton_acik',t=c,rot=q)
    if izg: h.ekle(kat(*[cubuk((-w/2+w*(i+.5)/8,-hh/2,.05),(-w/2+w*(i+.5)/8,hh/2,.05),.010,4) for i in range(8)],cubuk((-w/2,0,.05),(w/2,0,.05),.010,4)),'pas',t=c,rot=q)
def kule(h,x,z,ic,yuk=6.05):
    """gözetleme kulesi. ic: iç yöne bakan yaw (merdiven tarafı)"""
    t=(x,G0,z); c=[];b=1.3
    for sx in (-1,1):
        for sz in (-1,1): c+=[kutu((sx*b,yuk/2,sz*b),(.20,yuk,.05)),kutu((sx*b-.085*1,yuk/2,sz*b),(.03,yuk,.20)),kutu((sx*b+.085,yuk/2,sz*b),(.03,yuk,.20))]
    for s in (-1,1):
        for y0,y1 in ((.25,2.1),(2.1,3.95),(3.95,5.8)): c+=[cubuk((-b,y0,s*b),(b,y1,s*b),.035,4),cubuk((b,y0,s*b),(-b,y1,s*b),.035,4),cubuk((s*b,y0,-b),(s*b,y1,b),.035,4),cubuk((s*b,y0,b),(s*b,y1,-b),.035,4)]
        for yy in (2.1,3.95,5.8): c+=[cubuk((-b,yy,s*b),(b,yy,s*b),.045,4),cubuk((s*b,yy,-b),(s*b,yy,b),.045,4)]
    h.ekle(kat(*c),'celik',t=t); h.ekle(kat(*[kutu((sx*b,.12,sz*b),(.55,.26,.55),pah=.03) for sx in (-1,1) for sz in (-1,1)]),'beton_acik',t=t)
    h.ekle(kutu((0,yuk,0),(3.4,.10,3.4)),'izgara','lm',9,t=t); h.ekle(kat(*[kutu((0,yuk-.10,s*1.62),(3.4,.16,.09)) for s in (-1,1)],*[kutu((s*1.62,yuk-.10,0),(.09,.16,3.4)) for s in (-1,1)]),'celik',t=t)
    for k in range(4):   # parapet: oluklu sac + üstte kum torbası
        q=R(90*k); h.ekle(don(kutu((0,yuk+.55,1.62),(3.3,1.02,.05),'zZY'),(0,0,0),q),'oluklu','lm',12,t=t)
        for i in range(4): w=q@np.array([-1.2+i*.8,0,1.50]); torba(h,x+w[0],G0+yuk+1.18,z+w[2],np.radians(90*k))
    h.ekle(kat(*[kutu((sx*1.55,yuk+1.15,sz*1.55),(.10,2.3,.10)) for sx in (-1,1) for sz in (-1,1)]),'celik',t=t)
    ct=[]; r=2.05   # kırma çatı
    for k in range(4): q=R(90*k); ct.append(don(dort((-.12,yuk+2.95,.12),(.12,yuk+2.95,.12),(r,yuk+2.28,r),(-r,yuk+2.28,r),4,3),(0,0,0),q)); ct.append(don(dort((r,yuk+2.25,r),(.12,yuk+2.9,.12),(-.12,yuk+2.9,.12),(-r,yuk+2.25,r)),(0,0,0),q)); 
    h.ekle(kat(*ct),'oluklu',t=t); h.ekle(kat(*[don(kutu((0,yuk+2.27,r),(2*r+.05,.12,.04)),(0,0,0),R(90*k)) for k in range(4)]),'celik',t=t)
    q=R(ic); m=[cubuk((s*.24,0,b+.22),(s*.24,yuk+1.0,b+.22),.022,6) for s in (-1,1)]+[cubuk((-.24,.35+i*.32,b+.22),(.24,.35+i*.32,b+.22),.014,5) for i in range(18)]+[boru([(np.cos(a)*.42,2.4+i*.8,b+.22-np.sin(a)*-.62+.0) for a in np.linspace(0,np.pi,7)],.014,4) for i in range(5)]; h.ekle(kat(*m),'celik',t=t,rot=q)
    h.ekle(silindir((0,yuk+2.12,0),.12,.07,10),'celik',t=t); h.renkli('sari_isik',silindir((0,yuk+2.06,0),.085,.06,10),t=t); h.nokta((x,G0+yuk+1.95,z),(1,.72,.42),.75,6.5)
def cop_yigini(h,x,z,n=3):
    for i in range(n): a=h.rng.uniform(0,6.28); h.esya('torba_cop',x+np.cos(a)*.42*(i>0),z+np.sin(a)*.35*(i>0),h.rng.uniform(0,360),olc=h.rng.uniform(1.0,1.35))
def cizgi(h,x,z,w,l,yaw=0,ad='beyaz',y=.006):
    """aşınmış yol çizgisi (alfa)"""
    n=max(1,int(l/1.2)); g=dort((-w/2,0,-l/2),(w/2,0,-l/2),(w/2,0,l/2),(-w/2,0,l/2),1,n,(0,0,1,1)); o=h.rng.uniform(0,.3,2); g[2][:]=np.array([.51,.51])+(o+g[2]*[min(.6,w/2.4),min(.68,l/6)])*.47; h.ekle(g,'tel' if ad=='beyaz' else 'tel_sari',t=(x,G0+y,z),yaw=yaw,golge=False)
# ---------------------------------------------------- çevre binaları (Daniel Zhabotinsky, CC BY 4.0)
BS=dict(d='Downtown_Buildings_Set_-_Low_Poly_model',i='Industrial_Buildings_Set_-_Low_poly_models'); _S={}
def binalar(k):
    if k not in _S: _S[k]=unity.seti(UN+BS[k])
    return _S[k]
def bina(h,k,ad,x,z,yaw,sinir=(36,36),yog=5.,y=0.,olc=1.,kes=True,maxy=None):
    """ön yüzü sınır içinden görünen üçgenler tutulur"""
    cs=np.array([[a,b,c] for a in (-sinir[0],0,sinir[0]) for b in (1.,9.) for c in (-sinir[1],0,sinir[1])],float); pr=[]
    for P,N,U,I,m in binalar(k)[ad]:
        P=np.stack([P[:,0],-P[:,2],P[:,1]],1); N=np.stack([N[:,0],-N[:,2],N[:,1]],1); pr.append([P*olc,N,U,I,m['name']])
    A=np.concatenate([p[0] for p in pr]); lo,hi=A.min(0),A.max(0); o=np.array([(lo[0]+hi[0])/2,lo[1],(lo[2]+hi[2])/2]); q=R(yaw)
    for P,N,U,I,n in pr:
        P=(P-o)@q.T+[x,G0+y,z]; N=N@q.T; T=I.reshape(-1,3); f=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]); f=np.where(((f*N[T].mean(1)).sum(1)<0)[:,None],-f,f)
        if kes: g=np.zeros(len(T),bool); [g.__ior__((f*(c-P[T[:,0]])).sum(1)>0) for c in cs]; T=T[g]
        # sarım yönünü normale uydur
        ff=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]); t=(ff*N[T].mean(1)).sum(1)<0; T=np.where(t[:,None],T[:,::-1],T); mt=cephe_mal(k,n)
        if len(T): I2,P2,N2,U2=glt.compact(T,P,N,U); h.p.append(dict(P=P2,N=N2,U=U2,I=I2,mat=mt,mod='lm',yog=yog,parca='bina_%d_%d'%(round(x/20),round(z/20)),golge=True,cephe=True))
    return hi-lo
def cephe_mal(k,n):
    ad='c_'+re.sub(r'(_\d+)$','',n).replace('Downtown_','').replace('Industrial_','E_').replace(' ','').replace('#','')
    if ad not in kap.K: kap.K[ad]=dict(tur='cephe',cephe=lambda k=k,n=n:_cephe(k,n))
    return ad
def _cephe(k,n):
    g=[m for S in [binalar(k)] for v in S.values() for *_,m in v if m['name']==n][0]; A=g['alb'].convert('RGB'); sz=2048 if ('Facade_FLR_2_0' in n or 'Firstfloor_FLR_2_4' in n) and 'Modern' not in n else 1024; A=A.resize((sz,sz),Image.LANCZOS); a=np.asarray(A.resize((512,512),Image.BOX)).astype(float)/255
    L=a@[.3,.59,.11]; m=(L<.20)&((a[...,0]-a[...,2])<.022)
    M=Image.fromarray((m*255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(7)).filter(ImageFilter.MaxFilter(3)) if 'acade' in n or 'loor' in n or 'indow' in n or 'nternational' in n else Image.new('L',(512,512),0)
    if k=='d' and 'loor' not in n: A=Image.fromarray((np.clip((np.asarray(A)/255.)**.86*1.08,0,1)*255).astype(np.uint8))
    z2=sz//2; M=M.resize((sz//2,sz//2),Image.BILINEAR); r=np.where(np.asarray(M)>127,45,205).astype(np.uint8)
    # kabartma: parlaklıktan yaklaşık normal
    q=np.asarray(A.convert('L').resize((sz//2,sz//2),Image.LANCZOS).filter(ImageFilter.GaussianBlur(.8))).astype(float)/255; dx=(np.roll(q,-1,1)-np.roll(q,1,1))*2.2; dy=(np.roll(q,-1,0)-np.roll(q,1,0))*2.2; nn=np.stack([-dx,dy,np.ones_like(q)],-1); nn/=np.linalg.norm(nn,axis=-1,keepdims=True)
    return A,Image.fromarray(((nn*.5+.5)*255).astype(np.uint8)),Image.merge('RGB',(Image.new('L',M.size,255),Image.fromarray(r),M))
from PIL import ImageFilter
kap.K['tel_sari']=dict(tur='tel',cephe=lambda:_telsari())
def _telsari():
    a,n,o=kap.al('tel'); q=np.asarray(a).copy(); q[512:,512:,:3]=(196,140,30); return Image.fromarray(q),n,o
def pencere_yak(h,oran=.32,tohum=5):
    """bina cephelerinde cam bileşenlerini bul, bir kısmını yak: lmB'ye pencere rengi yazılır"""
    H,W=h.kaplama.shape; mk=np.zeros((H,W),np.float32); tri=[]
    for p in h.p:
        if not p.get('cephe'): continue
        M=np.asarray(kap.al(p['mat'])[2])[...,2].astype(np.float32)/255
        if M.max()<.5: continue
        T=p['I'].reshape(-1,3); u=p['U2'][T]*[W,H]; uu=p['U'][T]
        for a,b in zip(u,uu):
            x0,y0=np.floor(a.min(0)).astype(int); x1,y1=np.ceil(a.max(0)).astype(int); D=(a[1,0]-a[0,0])*(a[2,1]-a[0,1])-(a[1,1]-a[0,1])*(a[2,0]-a[0,0])
            if abs(D)<1e-6: continue
            X,Y=np.meshgrid(np.arange(x0,x1)+.5,np.arange(y0,y1)+.5); v=((X-a[0,0])*(a[2,1]-a[0,1])-(Y-a[0,1])*(a[2,0]-a[0,0]))/D; w=((a[1,0]-a[0,0])*(Y-a[0,1])-(a[1,1]-a[0,1])*(X-a[0,0]))/D; g=(v>=0)&(w>=0)&(v+w<=1)
            if not g.any(): continue
            q=b[0]+v[g][:,None]*(b[1]-b[0])+w[g][:,None]*(b[2]-b[0]); s=M.shape[0]; mk[Y[g].astype(int),X[g].astype(int)]=M[(np.floor(q[:,1]*s)%s).astype(int),(np.floor(q[:,0]*s)%s).astype(int)]
    m=mk>.5; et=np.where(m,np.arange(H*W).reshape(H,W),-1)
    for _ in range(80):   # en büyük komşu etiketi yay
        y=et.copy()
        for ax,s in ((0,1),(0,-1),(1,1),(1,-1)): y=np.maximum(y,np.roll(et,s,ax))
        y=np.where(m,y,-1)
        if (y==et).all(): break
        et=y
    k,inv,say=np.unique(et[m],return_inverse=True,return_counts=True); r=np.random.default_rng(tohum); yan=(r.random(len(k))<oran)&(say>=10); rn=np.array([[1.,.62,.30],[1.,.74,.46],[.95,.86,.70],[.62,.78,1.]])[r.choice(4,len(k),p=[.42,.33,.17,.08])]*r.uniform(.25,1.25,(len(k),1)); rn=np.where(yan[:,None],rn,[.004,.005,.008]); h.lmB[...,:3][m]=rn[inv.reshape(-1)]*1.1; print('pencere',len(k),'yanan',int(yan.sum()))

def cubepano(h,c,W=1024,spp=14,gok=None):
    """c noktasından eşdikdörtgen yansıma haritası (kod()'lanmış RGB)"""
    sc=ornek_sahne(h,'AB',gok or GECE); sc.sun((-.45,-.8,-.4),(.10,.13,.20),.02); H=W//2; v,u=np.mgrid[0:H,0:W]; th=(v+.5)/H*np.pi; ph=(u+.5)/W*2*np.pi-np.pi; D=np.stack([np.sin(th)*np.sin(ph),np.cos(th),-np.sin(th)*np.cos(ph)],-1); O=np.zeros((H,W,3)); n=W//4
    for ax,up in (((1,0,0),(0,1,0)),((-1,0,0),(0,1,0)),((0,0,1),(0,1,0)),((0,0,-1),(0,1,0)),((0,1,0),(0,0,1)),((0,-1,0),(0,0,-1))):
        ax=np.array(ax,float); f=sc.render(c,np.array(c)+ax,90,(n,n),spp,3,raw=True,up=up); x=np.cross(ax,up); y=np.cross(x,ax); d=D@ax; m=(d>0)&(np.abs(D@x)<=d*1.0001)&(np.abs(D@y)<=d*1.0001); X=((D@x)[m]/d[m]+1)/2*n; Y=(1-(D@y)[m]/d[m])/2*n; O[m]=f[np.clip(Y.astype(int),0,n-1),np.clip(X.astype(int),0,n-1)]
    return kod(np.minimum(O,ARALIK))
def ay_golgesi(h,d):
    """lmA alfa: ay ışığı sabit gölge maskesi (1=ay görür)"""
    sc=ornek_sahne(h,''); sc.sun(d,(1,1,1),.03); m=h.kaplama>=0; p=h.pn[m]; N=p[:,3:]/(np.linalg.norm(p[:,3:],axis=1,keepdims=True)+1e-9); L=-np.array(d,float);L/=np.linalg.norm(L); q=np.where((N@L)[:,None]>.05,N,L); o=sc.bake(p[:,:3]+N*.004,np.tile(L,(len(p),1)),8,1); a=np.zeros(h.kaplama.shape); a[m]=np.clip(o[:,0]*np.pi,0,1)
    for _ in range(3): b=np.maximum.reduce([np.roll(a,s,x) for s in (1,-1) for x in (0,1)]); a=np.where(m,a,b)
    h.ay=a
kap.K['govde_boya']=dict(kap.K['celik'],renk=(1.35,1.38,1.30),doy=.35)
