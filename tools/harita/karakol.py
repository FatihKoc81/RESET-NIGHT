import sys;sys.path.insert(0,'/home/claude/at')
from yapi import *
from sus import *
import sus as _sus
from harita import _ic
kap.K.update(kn_yesil=dict(kap.K['konteyner'],renk=(.62,.76,.50)),kn_kirmizi=dict(kap.K['konteyner'],renk=(1.05,.42,.30)),kn_mavi=dict(kap.K['konteyner'],renk=(.42,.66,.98)),kn_gri=dict(kap.K['konteyner'],renk=(1.15,1.12,1.05)),siva_yesil=dict(kap.K['siva'],renk=(.62,.66,.54)))
def zemin(h):
    # avlu 44x32 (11x8 parçalar), çevre
    for ix in range(4):
        for iz in range(4): x0,z0=-22+ix*11,-20+iz*8; h.ekle(dort((x0,G0,z0),(x0+11,G0,z0),(x0+11,G0,z0+8),(x0,G0,z0+8),1,1,(x0,z0,x0+11,z0+8)),'avlu','lm',14,parca=f'zemin_{ix}_{iz}')
    def alan(x0,x1,z0,z1,m,y=G0,ad='dis',yg=9):
        nx=max(1,round((x1-x0)/12)); nz=max(1,round((z1-z0)/12)); 
        for i in range(nx):
            for j in range(nz): a,b,c,d=x0+(x1-x0)*i/nx,x0+(x1-x0)*(i+1)/nx,z0+(z1-z0)*j/nz,z0+(z1-z0)*(j+1)/nz; h.ekle(dort((a,y,c),(b,y,c),(b,y,d),(a,y,d),1,1,(a,c,b,d)),m,'lm',yg,parca=f'zemin_{ad}_{i}_{j}')
    alan(-48,48,16.2,33.4,'asfalt',ad='cadde',yg=11); alan(-48,48,12,16,'parke',ad='kaldirim',yg=11); alan(-48,48,33.6,38,'parke',ad='kaldirim2',yg=8)
    for z in (16.1,33.5): h.ekle(kutu((0,G0-.02,z),(96,.10,.2),'YzZ'),'beton_acik','lm',6)
    alan(-48,-22,-38,12,'toprak',ad='bati',yg=6); alan(22,48,-38,12,'toprak',ad='dogu',yg=6); alan(-22,22,-38,-20,'toprak',ad='kuzey',yg=5)
    # yol çizgileri
    for x in range(-45,46,6): cizgi(h,x,24.8,.16,3.,90)
    for x in range(-40,41,8): cizgi(h,x,16.8,.12,7.9,90); cizgi(h,x,32.8,.12,7.9,90)
    for i in range(6): cizgi(h,-2.75+i*1.1,18.2+0*i,.5,2.6)   # kapı önü yaya şeridi
    for i in range(7): cizgi(h,0,9.2-i*3.,.14,1.7,0,'sari')
    for a in ((-15,-11.9,6,90),(-9,-11.9,0,0)): pass
    for z in (-11.9,-9.3): cizgi(h,-12,z,.14,6.,90,'sari')
    for x in (-15,-9): cizgi(h,x,-10.6,.14,2.6,0,'sari')
    for i in range(6): cizgi(h,-13.9+i*.76,-10.6,.13,2.5,42,'sari')
    cizgi(h,0,10.6,.3,7.6,90,'sari')
    for x in (12.5,15.5,18.5): cizgi(h,x,4.2,.12,5.,0,'beyaz')
def kapi(h):
    for s in (-1,1): h.ekle(kutu((s*4.6,G0+3.1,12),(1.2,6.2,1.4),'xXYzZ',pah=.05),'beton','lm',14); h.ekle(kutu((s*4.6,G0+.35,12),(1.36,.7,1.56),'xXYzZ',pah=.06),'beton_acik','lm',12); h.renkli('sari',kutu((s*3.985,G0+1.4,12.),(.03,.0,.0)) if 0 else kutu((s*4.6,G0+6.24,12),(1.3,.08,1.5)))
    for s in (-1,1): h.ekle(dort((s*4.6-.6,G0+1.35,12.712),(s*4.6+.6,G0+1.35,12.712),(s*4.6+.6,G0+.95,12.712),(s*4.6-.6,G0+.95,12.712)),'yazi',uvk=kap.yz('ikaz')); h.ekle(dort((s*4.6+.6,G0+1.35,11.288),(s*4.6-.6,G0+1.35,11.288),(s*4.6-.6,G0+.95,11.288),(s*4.6+.6,G0+.95,11.288)),'yazi',uvk=kap.yz('ikaz'))
    c=[]   # üst kafes kiriş
    for y in (5.55,6.25):
        for z in (11.6,12.4): c.append(kutu((0,G0+y,z),(8.2,.10,.10)))
    for i in range(9):
        x=-4+i
        for z in (11.6,12.4): c.append(cubuk((x,G0+5.55,z),(x+(.5 if i%2 else -.5)*(1 if abs(x)<4 else 0)+0,G0+6.25,z),.028,4)); 
        c.append(cubuk((x,G0+6.25,11.6),(x,G0+6.25,12.4),.028,4)); c.append(cubuk((x,G0+5.55,11.6),(x,G0+5.55,12.4),.028,4))
    h.ekle(kat(*c),'celik'); h.levha('karakol',(0,G0+5.9,12.56),5.2,.62,0,.10)
    for x in (-1.7,0,1.7): h.ekle(cubuk((x,G0+6.3,12.5),(x,G0+6.62,12.95),.018,6),'celik'); h.ekle(kutu((x,G0+6.62,12.98),(.34,.07,.16)),'celik'); 
    h.nokta((0,G0+6.45,13.15),(.92,.96,1.),1.3,6.)
    # kayar kapı (açık, içeride sola çekilmiş)
    g=[kutu((0,.22,0),(7.0,.14,.10)),kutu((0,3.1,0),(7.0,.10,.10)),kutu((-3.45,1.66,0),(.10,2.9,.10)),kutu((3.45,1.66,0),(.10,2.9,.10)),kutu((0,1.2,0),(7.,.07,.07))]+[cubuk((-3.2+i*.2,.28,0),(-3.2+i*.2,3.32,0),.013,5) for i in range(33)]+[cubuk((-3.4,.3,0),(3.4,3.05,0),.03,4)]
    h.ekle(kat(*g),'celik',t=(-8.4,G0,11.05)); h.levha('yasak',(-8.4,G0+1.9,11.12),1.5,.48,180); h.ekle(kutu((-4.4,G0+.02,11.05),(15.,.05,.12),'YzZ'),'pas')
    # bariyer kolu + kabin
    h.ekle(kutu((5.6,G0+.55,13.4),(.42,1.1,.42),'xXYzZ',pah=.03),'yazi',uvk=kap.yz('ikaz')); q=R(0,0,-62); h.ekle(don(kutu((0,1.7,0),(.10,3.6,.05)),(0,0,0),R(0,0,25)),'yazi',t=(5.6,G0+1.05,13.4),uvk=kap.yz('serit')); h.renkli('kirmizi_isik',silindir((5.6,G0+1.1,13.4),.05,.10,8))
    x,z=7.6,14.2   # nöbetçi kulübesi 2x2.6x2
    b=[kutu((0,.5,0),(2,1.0,2),'xXzZ'),kutu((0,2.42,0),(2,.36,2),'xXzZ')]+[kutu((sx*.93,1.6,sz*.93),(.14,1.3,.14)) for sx in (-1,1) for sz in (-1,1)]+[kutu((-.93,1.5,0),(.12,1.7,.1))]
    h.ekle(kat(*b),'siva','lm',16,t=(x,G0,z)); h.ekle(kutu((0,2.68,0),(2.4,.14,2.4),pah=.03),'celik',t=(x,G0,z)); h.ekle(kutu((0,.06,0),(2.3,.14,2.3),'xXYzZ',pah=.02),'beton_acik','lm',10,t=(x,G0,z))
    for yw in (0,90,180): h.ekle(dort((-.86,2.24,.985),(.86,2.24,.985),(.86,1.02,.985),(-.86,1.02,.985)),'yazi',t=(x,G0,z),rot=R(yw),uvk=kap.yz('p_jaluzi' if yw==90 else 'p_oda'))
    h.ekle(dort((-.45,2.2,1.012),(.45,2.2,1.012),(.45,.12,1.012),(-.45,.12,1.012)),'yazi',t=(x,G0,z),rot=R(-90),uvk=kap.yz('kapi_cam')); h.levha('dur',(x,G0+1.15+1.55,z+1.24),.0001,.0001) if 0 else None
    h.nokta((x,G0+2.45,z+1.5),(1.,.85,.6),1.4,6.); h.renkli('beyaz_isik',kutu((x,G0+2.56,z+1.08),(.7,.05,.10)))
    # DUR levhası
    h.ekle(cubuk((-5.9,G0,13.7),(-5.9,G0+2.5,13.7),.03,7),'celik'); a=np.linspace(np.pi/8,np.pi/8+2*np.pi,9)[:-1]; P=np.r_[[[0,0,0.]],np.stack([np.cos(a)*.36,np.sin(a)*.36,0*a],1)]; u=kap.yz('dur'); U=np.r_[[[.5,.5]],np.stack([.5+np.cos(a)*.52,.5-np.sin(a)*.52],1)].clip(0,1)*[u[2]-u[0],u[3]-u[1]]+u[:2]; T=np.array([[0,1+i,1+(i+1)%8] for i in range(8)]).reshape(-1); h.ekle((P,np.tile([0,0,1.],(9,1)),U,T),'yazi',t=(-5.9,G0+2.4,13.74))
def komuta(h,x=-12,z=-15):
    t=(x,G0,z); W=lambda c,s,y='xXyYzZ':h.ekle(kutu(c,s,y),'siva','lm',16,t=t,parca='komuta')
    W((0,2.05,-3.4),(12,4.1,.4)); W((-5.8,2.05,0),(.4,4.1,6.4),'xXYy'); W((5.8,2.05,0),(.4,4.1,6.4),'xXYy'); W((-3.7,2.05,3.4),(4.6,4.1,.4)); W((3.7,2.05,3.4),(4.6,4.1,.4)); W((0,3.45,3.4),(2.8,1.3,.4),'yzZ')
    h.ekle(kutu((0,4.2,0),(12.5,.26,7.5),pah=.02),'beton_acik','lm',9,t=t,parca='komuta'); 
    for c,s in (((0,4.55,3.62),(12.5,.46,.22)),((0,4.55,-3.62),(12.5,.46,.22)),((-6.14,4.55,0),(.22,.46,7.0)),((6.14,4.55,0),(.22,.46,7.))): h.ekle(kutu(c,s,pah=.015),'siva','lm',10,t=t,parca='komuta')
    h.ekle(kat(kutu((-3.72,.38,3.63),(4.62,.76,.07),'xXYZ'),kutu((3.72,.38,3.63),(4.62,.76,.07),'xXYZ')),'beton_acik','lm',12,t=t,parca='komuta'); h.ekle(dort((-5.6,.02,-3.2),(5.6,.02,-3.2),(5.6,.02,3.2),(-5.6,.02,3.2)),'parke','lm',10,t=t,parca='komuta')
    # kapı kasası, saçak, basamak ışığı
    h.ekle(kat(kutu((-1.44,1.4,3.4),(.10,2.8,.50)),kutu((1.44,1.4,3.4),(.10,2.8,.50)),kutu((0,2.82,3.4),(2.98,.10,.50))),'celik',t=t); h.ekle(kutu((0,3.02,4.25),(3.6,.12,1.35),pah=.02),'beton_acik','lm',12,t=t,parca='komuta'); h.ekle(kat(cubuk((-1.6,3.9,3.62),(-1.6,3.1,4.8),.018,6),cubuk((1.6,3.9,3.62),(1.6,3.1,4.8),.018,6)),'celik',t=t); h.renkli('beyaz_isik',kutu((0,2.945,4.2),(1.3,.03,.16)),t=t); h.nokta((x,G0+2.8,z+4.2),(.95,.97,1.),2.2,8.)
    h.levha('komuta',(x,G0+3.62,z+3.66),3.4,.52,0,.06)
    for px,ad in ((-3.95,'p_jaluzi'),(3.85,'p_oda')): pencere(h,ad,(x+px,G0+2.15,z+3.61),1.8,1.15,izg=True); h.nokta((x+px,G0+2.1,z+4.3),(1,.88,.66),.55,4.5)
    pencere(h,'p_sicak',(x+6.01,G0+2.2,z-1.),1.5,1.1,90,izg=True); aplik(h,x+6.0,G0+2.9,z+1.8,90)
    h.esya('klima',x+6.32,z+.6,90,G0+2.55); h.esya('klima',x-1.95,z+3.86,0,G0+3.28) if 0 else None; h.esya('sigorta',x-1.75,z+3.66,0,G0+1.2); h.esya('pano2',x+5.2,z+3.9,0); h.esya('kamera',x+5.8,z+3.95,20,G0+3.7)
    for px in (-5.95,): h.ekle(boru([(px,4.4,3.72),(px,4.1,3.72),(px,.35,3.72),(px,.15,3.86)],.05,8),'celik',t=t)
    # içeri
    h.ekle(kat(kutu((0,.86,-1.5),(3.0,.07,1.0)),*[kutu((sx*1.4,.42,-1.5+sz*.42),(.06,.84,.06)) for sx in (-1,1) for sz in (-1,1)]),'ahsap',t=t)
    for i,px in enumerate((-.75,0.05,.85)): m=(x+px,G0+1.16,z-1.62); h.ekle(kutu((0,0,0),(.62,.42,.05),pah=.01),'celik',t=m,yaw=(i-1)*-14); h.ekle(dort((-.28,.18,.028),(.28,.18,.028),(.28,-.18,.028),(-.28,-.18,.028)),'yazi',t=m,yaw=(i-1)*-14,uvk=kap.yz('ekran')); h.ekle(kutu((px,.93,-1.62),(.2,.06,.14)),'celik',t=t); h.ekle(kutu((px,.90,-1.25),(.44,.025,.15)),'celik',t=t)
    h.nokta((x,G0+1.3,z-1.1),(.35,1.,.7),.35,3.); h.nokta((x,G0+3.6,z),(.85,.95,1.),3.2,8.5); h.renkli('beyaz_isik',kutu((0,4.0,0),(1.3,.05,.3)),t=t); h.renkli('beyaz_isik',kutu((-3.2,4.0,0),(1.3,.05,.3)),t=t)
    h.ekle(dort((-2.2,2.9,-3.18),(.2,2.9,-3.18),(.2,1.5,-3.18),(-2.2,1.5,-3.18)),'yazi',t=t,uvk=kap.yz('harita')); h.ekle(dort((1.,2.8,-3.18),(1.7,2.8,-3.18),(1.7,1.8,-3.18),(1.,1.8,-3.18)),'yazi',t=t,uvk=kap.yz('afis'))
    h.ekle(kat(*[kutu((-4.6,yy,-2.75),(1.5,.04,.6)) for yy in (.2,.8,1.4,2.0)],*[kutu((-4.6+sx*.73,1.02,-2.75+sz*.28),(.04,2.0,.04)) for sx in (-1,1) for sz in (-1,1)]),'celik',t=t)
    for i in range(6): h.esya('koli' if i%2 else 'sandik_eski',x-5.0+(i%3)*.42,z-2.75,h.rng.uniform(-8,8),G0+.22+.6*(i//2),.75)
    h.esya('sandik',x+4.7,z-2.6,3); h.esya('sandik',x+4.7,z-2.6,-4,G0+.46); h.esya('tv',x+3.6,z-2.9,10,G0+.0) if 0 else None
    # anten + çanak
    h.ekle(kat(cubuk((4.6,4.3,-2.4),(4.6,9.2,-2.4),.045,8,ust=.02),*[cubuk((4.6-.5,6.4+i*.5,-2.4),(4.6+.5,6.4+i*.5,-2.4),.010,5) for i in range(5)],*[boru(egri((4.6,8.2,-2.4),(4.6+a,4.35,-2.4+b),.05,4),.007,4) for a,b in ((1.4,.9),(-2.4,.7),(.2,3.9))]),'celik',t=t); h.renkli('kirmizi_isik',silindir((4.6,9.2,-2.4),.05,.10,8),t=t)
    a=np.linspace(0,1,6); D=[]; 
    for j in range(5): D.append(silindir((0,.22*a[j]**2,0),max(.02,.75*a[j]),.22*(a[j+1]**2-a[j]**2),18,.75*a[j+1],(0,0)))
    d=kat(*D); d=kat(d,(d[0]*[1,1,1]+[0,.004,0],-d[1],d[2],d[3].reshape(-1,3)[:,::-1].reshape(-1))); h.ekle(don(d,(-4,5.0,-2.2),R(20,55)),'siva',t=t); h.ekle(cubuk((-4,4.3,-2.2),(-4,5.05,-2.2),.04,7),'celik',t=t); h.ekle(kutu((-1.2,4.65,-1.0),(1.4,.7,1.1),pah=.02),'celik',t=t)
def kogus(h,x=11,z=-15.5):
    t=(x,G0,z); h.ekle(kutu((0,.16,0),(12.3,.34,6.7),'xXYzZ',pah=.02),'beton_acik','lm',9,t=t,parca='kogus'); h.ekle(kutu((0,1.95,0),(12,3.3,6.4),'xXzZ'),'oluklu','lm',13,t=t,parca='kogus')
    pr=[(3.55,3.55),(0,4.55),(-3.55,3.55),(-3.55,3.44),(0,4.42),(3.55,3.44)]; g=ekst([(3.62,3.50),(3.62,3.58),(0,4.62),(-3.62,3.58),(-3.62,3.50),(0,4.52)],12.8,kapak=False); g=(g[0],g[1],g[2][:,::-1].copy(),g[3]); h.ekle(g,'oluklu','lm',7,t=t,parca='kogus')
    for s in (-1,1): Pp=np.array([[s*6.0,3.55,3.2],[s*6.,3.55,-3.2],[s*6.,4.47,0]]); I=np.array([0,1,2]) if s>0 else np.array([0,2,1]); h.ekle((Pp,np.tile([s,0,0.],(3,1)),Pp[:,[2,1]],I),'oluklu','lm',8,t=t,parca='kogus')
    for i in range(5): px=-4.8+i*2.4; pencere(h,('p_sicak','p_jaluzi','p_oda','p_sicak','p_karanlik')[i],(x+px,G0+2.25,z+3.205),1.15,.85,izg=False); (h.nokta((x+px,G0+2.2,z+3.8),(1.,.74,.42),.42,4.) if i<4 else None)
    h.ekle(dort((-1.75,2.35,3.235),(-.65,2.35,3.235),(-.65,.30,3.235),(-1.75,.30,3.235)),'yazi',t=t,uvk=kap.yz('kapi')); h.ekle(kat(kutu((-1.8,1.35,3.23),(.09,2.1,.09)),kutu((-.6,1.35,3.23),(.09,2.1,.09)),kutu((-1.2,2.41,3.23),(1.3,.09,.09))),'celik',t=t); h.ekle(kutu((-1.2,.12,3.65),(1.6,.18,.7),'xXYzZ',pah=.02),'beton_acik','lm',12,t=t,parca='kogus')
    h.levha('kogus',(x-1.2,G0+2.86,z+3.25),1.3,.4,0,.04); aplik(h,x-2.15,G0+2.6,z+3.21,0); aplik(h,x+5.4,G0+2.9,z+3.21,0); aplik(h,x-6.01,G0+2.8,z+.5,-90)
    h.ekle(boru([(6.12,3.5,3.35),(6.12,.3,3.35),(6.12,.18,3.5)],.045,8),'celik',t=t); h.ekle(ekst([(3.60,3.44),(3.60,3.56),(3.74,3.56),(3.74,3.44)],12.8),'celik',t=t)
    for px in (-3.,2.5): h.ekle(kat(silindir((px,4.2,-1.),.13,.8,10,kapak=(0,0)),silindir((px,5.0,-1.),.22,.10,10,.03)),'celik',t=t)
    h.esya('klima',x+3.6,z+3.5,0,G0+2.92,.8); h.esya('sandik',x+3.2,z+3.85,4); h.esya('sandik',x+3.25,z+3.85,-3,G0+.46); h.esya('sandik_tahta',x+4.6,z+3.8,86); h.esya('cop',x-2.6,z+3.7,20); h.esya('musluk',x-5.4,z+3.6)
def tank(h,x,z):
    t=(x,G0+1.15,z); r=1.05;L=5.0; q=np.array([[1,0,0],[0,0,1],[0,-1,0]],float); g=[silindir((0,-L/2+.25,0),r,L-.5,28,nh=5,kapak=(0,0))]
    for s in (-1,1):
        for j in range(3): a0,a1=j/3*np.pi/2,(j+1)/3*np.pi/2; k=silindir((0,0,0),r*np.cos(a0),.32*(np.sin(a1)-np.sin(a0)),28,r*np.cos(a1),(0,0)); y=L/2-.25+.32*np.sin(a0); g.append(don(k,(0,y,0)) if s>0 else don(k,(0,-y,0),R(0,180)))
    h.ekle(kat(*g),'govde_boya',t=t,rot=q); h.ekle(kat(*[silindir((0,y-.04,0),r+.012,.08,28,kapak=(1,1)) for y in (-1.6,0,1.6)]),'celik',t=t,rot=q)
    for zz in (-1.6,1.6): h.ekle(kat(kutu((0,-.92,zz),(1.9,.46,.22),pah=.02)),'beton_acik',t=t)
    h.ekle(kat(silindir((0,1.0,.4),.24,.16,14),silindir((0,1.0,-1.2),.06,.35,8),boru([(0,1.3,-1.2),(.5,1.3,-1.2),(1.15,.9,-1.2),(1.2,-.9,-1.2)],.035,7)),'celik',t=t); 
    for s in (1,-1): h.ekle(don(dort((-.55,.23,0),(.55,.23,0),(.55,-.23,0),(-.55,-.23,0)),(s*1.065,.15,0),R(90*s)),'yazi',t=t,uvk=kap.yz('yanici'))
def yikinti(h,x,z,kac=26):
    """duvar gediği: kırık beton, demir, moloz"""
    r=np.random.default_rng(int(abs(x)*13+z*7)); s=np.sign(x)
    for k in (-1,1):   # kırık duvar uçları
        zz=z+k*3.0
        for i in range(5): y0=i*.8; w=r.uniform(.15,.75)*(1-i*.12); c=duz(kutu((0,y0+.4,0),(.34+(.3 if i==0 else 0),.82,w),pah=.05)); c=(c[0]+r.normal(0,.05,c[0].shape)*0+np.sin(c[0][:,[1,2,0]]*9+i)*.05,*c[1:]); h.ekle(c,'beton',t=(x,G0,zz-k*w/2+k*.02),yaw=r.uniform(-4,4))
        for i in range(7): y=r.uniform(.5,4.1); a=np.array([x+r.uniform(-.1,.1),G0+y,zz]); h.ekle(boru([a,a+[r.uniform(-.15,.15),r.uniform(-.1,.2),-k*r.uniform(.2,.5)],a+[r.uniform(-.4,.4),r.uniform(-.5,.3),-k*r.uniform(.5,1.0)]],.011,5),'pas')
    for i in range(kac):
        k=r.choice([-1,1]); p=(x+r.normal(0,.9),G0,z+k*r.uniform(1.9,3.3)); b=r.uniform(.12,.5)*(1.5 if i<5 else 1); g=duz(kutu((0,0,0),(b*r.uniform(1,2),b*r.uniform(.5,1),b*r.uniform(.8,1.5)),pah=b*.12)); P=g[0]*(1+.18*np.sin(g[0][:,[2,0,1]]*14/b*.3+i)); h.ekle((P,g[1],g[2],g[3]),'beton',t=(p[0],G0+b*.22,p[2]),rot=R(r.uniform(0,360),r.uniform(-25,25),r.uniform(-25,25)))
def cevre(h):
    # sokak sonu ve güney kordonu: beton bariyer + tel örgü (çarpışma kutuları aynı yerde)
    def cit(a,b,yuk=3.2):
        a,b=np.array(a,float),np.array(b,float); L=np.linalg.norm(b-a); d=(b-a)/L; yaw=np.degrees(np.arctan2(-d[1],d[0])); m=(a+b)/2; n=max(1,round(L/3))
        h.ekle(dort((-L/2,yuk,0),(L/2,yuk,0),(L/2,.05,0),(-L/2,.05,0),n,1,(0,.505,L/1.6,.505+0.0)) if 0 else _orgu(L,yuk),'tel_orgu',t=(m[0],G0,m[1]),yaw=yaw,golge=False)
        for i in range(n+1): c=a+d*L*i/n; h.ekle(kat(silindir((0,0,0),.032,yuk+.05,7),cubuk((0,yuk,0),(0,yuk+.42,.34),.02,5)),'celik',t=(c[0],G0,c[1]),yaw=yaw)
        h.ekle(kat(cubuk((-L/2,yuk,0),(L/2,yuk,0),.022,6),cubuk((-L/2,yuk/2,0),(L/2,yuk/2,0),.018,6),*[cubuk((-L/2,yuk+.14*(k+1),.11*(k+1)),(L/2,yuk+.14*(k+1),.11*(k+1)),.005,4) for k in range(3)]),'celik',t=(m[0],G0,m[1]),yaw=yaw)
    cit((-34.6,34.5),(34.6,34.5)); cit((-34.4,34.5),(-34.4,-34.4)); cit((34.4,-34.4),(34.4,34.5)); cit((-34.4,-34.5),(34.4,-34.5))
    for i,x in enumerate(np.arange(-33.4,34,1.72)): h.esya('bariyer2' if i%3 else 'bariyer',x,34.15,h.rng.uniform(-3,3)+(180 if i%2 else 0),olc=1.08)
    kl=['kn_kirmizi','kn_mavi','kn_gri','kn_yesil']
    for s in (-1,1):
        for i,zz in enumerate((-15.,-8.4,-1.8,4.8,11.2)): konteyner(h,s*33.2,0,zz,90+h.rng.uniform(-1.5,1.5),kl[(i+(s>0))%4],None,False); 
        for i,zz in enumerate((-14.4,-1.2,5.4)): konteyner(h,s*33.2,2.6,zz,90+h.rng.uniform(-2,2),kl[(i*2+1+(s>0))%4],None,False)
    # binalar
    bina(h,'d','Downtown_Residential_3',-30,55.5,180,yog=6); bina(h,'d','Downtown_BrownstoneOffice_2',8.5,45.6,90,yog=6); bina(h,'d','Downtown_Residential_2',46,54,180,yog=5)
    bina(h,'d','Downtown_ModernOffice_5_B',-27,-57,0,yog=4); bina(h,'d','Downtown_Residential_4',10,-56,0,yog=4); bina(h,'d','Downtown_ArtDeco_1',38,-52,0,yog=4)
    bina(h,'d','Downtown_BrownstoneOffice_1',-49,-8,90,yog=4); bina(h,'d','Downtown_Mall_1',-55,26,90,yog=4); bina(h,'d','Downtown_BrownstoneOffice_1',49,-10,-90,yog=4); bina(h,'d','Downtown_Residential_3',56,24,-90,yog=4)
    bina(h,'d','Downtown_ModernOffice_4',-4,-92,0,yog=2.2); bina(h,'d','Downtown_ModernOffice_5',62,-84,0,yog=2.2); bina(h,'d','Downtown_ModernOffice_1',-70,-60,30,yog=2.2)
kap.K['tel_orgu']=dict(tur='tel',ol=1.,cephe=lambda:(kap.al('tel')[0].crop((0,512,512,1024)),)+kap.al('tel')[1:])
def _orgu(L,y): return dort((-L/2,y,0),(L/2,y,0),(L/2,.04,0),(-L/2,.04,0),max(1,round(L/12)),1,(0,0,L/.55,(y-.04)/.55))
def dukkanlar(h):
    """güney binasının zemin katı: tabelalar, kepenkler, ışıklı vitrin"""
    z=38.0
    for i,(ad,x,acik) in enumerate((('eczane',-30,1),('firin',-23,0),('market',-15.5,1),('berber',-8.,0),('kiraathane',-1.,1),('lokanta',6.5,0),('terzi',14,0),('elektrik',21,0),('cicek',28.,1))):
        h.levha(ad,(x,G0+3.25,z-.12),4.2,.85,180,.16)
        if acik: h.ekle(dort((2.1,2.7,0),(-2.1,2.7,0),(-2.1,.35,0),(2.1,.35,0)),'yazi',t=(x,G0,z-.06),uvk=kap.yz('p_vitrin' if i%4 else 'p_vitrin2')); h.nokta((x,G0+2.2,z-1.3),(1.,.74,.42) if i%4 else (.66,.88,1.),5.,11)
        else: h.ekle(kutu((0,1.45,0),(4.2,2.7,.10),'xXYz'),'kepenk','lm',8,t=(x,G0,z-.05)); h.nokta((x,G0+3.2,z-1.0),(1.,.8,.55),.8,6)
        h.ekle(kat(kutu((-2.2,1.6,0),(.16,3.2,.2)),kutu((2.2,1.6,0),(.16,3.2,.2)),kutu((0,2.75,0),(4.5,.12,.2)),kutu((0,3.75,-.35),(4.6,.06,.75))),'celik',t=(x,G0,z-.08))
def esyalar(h):
    e=h.esya
    # duvar dipleri ve köşeler (çarpışma kutularının içinde ya da duvara bitişik)
    for x,z,k,y in ((-21.1,-17.6,'varil',10),(-21.05,-16.9,'varil2',80),(-20.4,-18.9,'varil',50),(-19.7,-19.2,'varil2',0),(-21.,-15.6,'lastik',0),(20.9,-13.2,'varil2',0),(20.9,-12.5,'varil',0),(-1.2,-19.1,'sandik_tahta',4),(1.6,-19.1,'sandik',0),(-3.0,-19.2,'pano',0),(4.3,-19.2,'pano2',0),(20.9,2.2,'sandik',88),(20.9,3.8,'sandik',92),(-20.9,-6.4,'pano',90),(21.,10.6,'torba_cop',0),(-15.2,11.1,'varil',0),(-14.5,11.15,'varil2',9),(-13.6,11.1,'koli',14),(13.2,11.1,'cop',0),(14.1,11.1,'torba_cop',50),(-16.9,-19.0,'jenerator',12)): e(k,x,z,y)
    e('sandik',20.9,2.25,85,G0+.46); e('koli',20.95,3.8,30,G0+.46); e('bidon',-20.95,-7.6,80); e('bidon',-20.95,-8.0,70); e('tup',-20.9,-5.4,0); e('koli',-13.62,11.12,50,G0+.33); e('lastik',-21.,-15.6,30,G0+.16,rot=R(0,90)); e('lastik',-20.95,-15.55,0,G0+0.,rot=R(0,90))
    for i in range(3): e('bidon',-14.7+i*.42,-.2+.1*i-.2,90+h.rng.uniform(-20,20))
    # palet üstünde torbalar
    for px,pz,yw in ((-9.6,-6.2,8),):
        h.ekle(kat(*[kutu((-.55+i*.183,.13,0),(.10,.022,1.0)) for i in range(7)],*[kutu((0,.07,s*.42),(1.2,.10,.09)) for s in (-1,0,1)]),'ahsap',t=(px,G0,pz),yaw=yw)
        for s in range(4):
            for i in range(4): torba(h,px+(-.27+.54*(i%2))*1.,G0+.28+s*.23,pz+(-.22+.44*(i//2)),np.radians(yw))
    # kablolar
    h.ekle(boru(np.c_[np.linspace(-1.9,-3.,14),np.full(14,G0+.02),np.linspace(-12.5,-19.1,14)+np.sin(np.linspace(0,7,14))*.15],.018,5),'yazi',uvk=_ic(kap.yz('siyah')))
    for a,b,s in (((-8,G0+6.9,10.8),(-19.5,G0+6.4,9.5),.8),((8,G0+6.9,10.8),(19.5,G0+6.4,9.5),.8),((-2,G0+6.9,-12.5),(-7.4,G0+5.2,-17.4),.4),((8,G0+6.9,10.8),(4.6,G0+6.2,12),.15),((-19.5,G0+6.4,9.5),(-24,G0+7.5,17.5),.5),((19.5,G0+6.4,-17.5),(17,G0+4.4,-15.5),.3)): h.renkli('siyah',boru(egri(a,b,s,9),.014,4))
    # afişler
    for x,z,yw in ((-9.,12.21,0),(10.2,12.21,0),(-14,12.21,0),(16.5,12.21,0)): h.ekle(don(dort((-.35,.5,0),(.35,.5,0),(.35,-.5,0),(-.35,-.5,0)),(0,1.9,0),R(yw)),'yazi',t=(x,G0,z),uvk=kap.yz('afis'))
    # cadde
    for x,z,k,y in ((-30,14.9,'torba_cop',0),(-29.4,14.7,'torba_cop',40),(-16.8,13.1,'pano',0),(20.2,13.1,'pano2',0),(27.,13.6,'musluk',0),(-12.6,36.6,'cop',0),(12.,36.8,'torba_cop',30),(12.6,36.6,'torba_cop',90),(-26.6,36.8,'koli',5)): e(k,x,z,y)
ARACLAR=[('devriye',6.5,3.,-75),('devriye',-9.5,2.5,15),('polis',-11,19,10),('yanik',25,25.5,17.2),('station',-26,27,-11.5),('taksi',-15.5,30.6,3),('minivan',-6.5,30.9,178),('hatchback',12,30.7,184),('station',20.5,19.8,-4),
 ('polis_suv',-14.4,9.2,86),('polis',12.2,9.3,-94),('sedan_bordo',3.4,31.1,181),('sedan',-27.5,17.9,2),('yanik_minivan',-19.6,24.2,64)]
def arac_yer(x,z,yaw): a=np.radians(yaw); return np.array([[np.cos(a),0,np.sin(a),x],[0,1,0,-.028],[-np.sin(a),0,np.cos(a),z],[0,0,0,1]])
def engel(h,c,s,yaw=0):
    """oyunda yeni çarpışma kutusu (assets/gercek/harita/karakol_engel.json)"""
    h.engel=getattr(h,'engel',[]); h.engel.append([round(float(v),3) for v in (*c,*s,yaw)])
def susle(h):
    r=np.random.default_rng(3)
    # --- ağaçlar: kaldırım dizisi, duvar arkası, avlu köşeleri
    for i,(x,z,b,t) in enumerate(((-26,13.3,6.6,1),(-19.4,13.5,7.2,2),(12.4,13.4,6.4,3),(26.2,13.4,7.0,4),(-34,36,7,5),(-19.2,35.7,6.6,6),(-4.6,35.8,7.4,7),(10.2,35.7,6.8,8),(17.6,35.8,7.2,9),(31.5,35.8,6.6,10),(20.2,6.6,5.6,11),(-20.4,-11.4,6.0,12))):
        agac(h,x,z,b,t,1.,'kare'); (engel(h,(x,1.5,z),(.36,3.,.36)) if z<34 else None)
    for x,z,b,t in ((-6,-24.5,9,21),(5,-26,10,22),(-17,-26,9,23),(17,-25,8.5,24),(30.4,-10,8,25),(30.2,6.5,8.5,26),(-30.4,-7,8,27),(-30.2,8,8.5,28)): agac(h,x,z,b,t,.9)
    # --- otlar: duvar ve kaldırım dipleri
    for _ in range(150):
        k=r.integers(6); x,z=((r.uniform(-21.4,21.4),-19.4),(r.choice([-21.35,21.35]),r.uniform(-19,11)),(r.uniform(-47,47),12.5),(r.uniform(-47,47),33.75),(r.uniform(-46,46),37.6),(r.choice([-1,1])*r.uniform(23,31),r.uniform(-30,11)))[k]
        if abs(x)<5 and 10<z<14 or (abs(abs(x)-21.35)<.1 and (abs(z+4)<3.2 or abs(z-4)<3.2)): continue
        ot(h,x+r.normal(0,.12),z+r.normal(0,.10),r.uniform(.22,.62))
    # --- sarmaşık
    for c,yw,w,hh,n,t in (((-21.80,G0,-5.6),90,4.5,3.6,46,1),((21.80,G0,-10.0),-90,3.,2.6,24,2),((6.,G0,-19.80),0,5.,3.4,44,3),((-24.5,G0,12.2),0,5.,3.6,40,4),((15.5,G0,12.2),0,4.4,3.3,34,5)): sarmasik(h,c,yw,w,hh,n,t)
    # --- yer izleri
    for x,z,w,yw in ((3,-14.6,5,20),(-8.,6.2,4.4,80),(16.4,5.4,4.6,10),(-18.6,-10.,4.6,140),(9,9.6,4.4,200),(-14.,8.6,5,30),(1.6,-6.4,4.6,300),(12.6,-13.2,4.4,60),(-25.6,15,5,0),(-18.6,15.,5,70),(12.8,15.1,5,190),(26,15.2,5,120),(-31,20,5,40),(-6,30.6,5,10),(8.4,31.2,5,160),(19,28,5,250),(-13.6,22.,5,210),(0.4,14.2,4.4,90),(30,30.6,5,30),(6.8,21.6,5,310)): iz(h,'yaprak',x,z,w,w*.86,yw)
    for x,z,w,yw in ((-3.4,5.6,3.4,20),(11.2,-1.2,3.6,140),(-13.4,-5.6,3.4,260),(4.8,-11.4,3.4,70),(18.4,.8,3.2,330),(-19,7.6,3.,10),(-4.6,14.6,3.4,60),(8.4,19.4,3.8,200),(-9,24.6,4,110),(-19.6,28.4,3.8,15),(14.6,22.8,3.8,280),(-29,24.2,4,150),(22.4,17.4,3.6,45),(1.6,28.4,3.8,220),(33,22,4,90)): iz(h,'cop',x,z,w,w*.86,yw)
    for x,z,w,l,yw,a in ((-9.2,2.6,2.6,2.4,0,'yag0'),(6.8,3.4,2.2,2.,40,'yag1'),(-10.8,18.6,2.4,2.2,0,'yag0'),(2.4,-3.4,2.2,1.8,100,'yag1'),(12.4,28.,2.6,2.2,20,'yag0'),(-15.6,30.4,2.8,2.4,60,'yag0'),(0.2,19.8,2.,1.8,0,'yag1'),(16.4,-7.2,2.4,2.,70,'yag0'),(14,18,3.4,3.4,0,'is'),(-15.5,-8.5,3.2,3.2,40,'is'),(25,25.5,6.4,6.,0,'is'),(-22,4,4.6,4.,0,'kum_leke'),(22,-4,4.6,4.,90,'kum_leke'),(-7,7.6,4.6,3.6,0,'kum_leke'),(7,7.6,4.6,3.6,180,'kum_leke'),(-4,-9.4,4.,3.2,0,'kum_leke'),(17,-3.8,3.6,4.2,0,'kum_leke'),(14.4,6.6,1.6,.8,30,'kan_iz'),(-2.4,17.6,1.9,.9,200,'kan_iz'),(8.6,24.6,2.,.9,80,'kan_iz')): iz(h,a,x,z,w,l,yw)
    for x,z,l,yw in ((-1.2,8.,9,90),(1.6,-1.2,9,86),(-4.6,22.8,10,10),(6.4,26.6,10,-6),(-16,25.6,10,3),(17,24.4,10,182),(-7.2,4.,7,60),(4.4,3.8,7,-58)): iz(h,'lastik_izi',x,z,l,3.4,yw)
    for x,z,l,yw,k in ((-6.4,-1.8,4.6,30,0),(8.8,-6.6,5,110,1),(-13,3.8,4.4,75,2),(4.2,6.6,4.,160,0),(-1,-15.8,4.6,5,1),(-11.6,21.,6,12,0),(10.8,23.4,6,-20,1),(-24.4,27.4,6,40,2),(21.8,30.6,5.6,170,0),(-2.4,25.6,5,95,2),(30.4,18.8,6,20,1)): iz(h,f'catlak{k}',x,z,l,l*.30,yw)
    for x,z,k in ((-4.4,27.6,0),(9.6,21.4,1),(-21.8,21.,0),(23.4,27.,1),(3.4,-8.6,1),(-14.2,-2.2,0)): iz(h,f'rogar{k}',x,z,.86,.86,r.uniform(0,90),.006)
    for x,z,yw in ((-12.6,35.4,0),(-20.6,-18.2,40),(19.4,-13.8,80),(-28.6,14.,10),(13.2,10.2,200),(-13.,10.2,20)): iz(h,'karton',x,z,1.8,1.8,yw)
    # --- duvar izleri ve yazılar
    for x in np.arange(-20.5,21.5,3.4): (duvar_izi(h,'sizinti',(x,G0+3.35,12.165),3.,1.5) if abs(x)>5.6 else None); duvar_izi(h,'sizinti',(x+.6,G0+3.35,-19.835),3.,1.5)
    for z in np.arange(-18,11,3.4): 
        if abs(z+4)>4: duvar_izi(h,'sizinti',(21.835,G0+3.35,z),3.,1.4,-90)
        if abs(z-4)>4: duvar_izi(h,'sizinti',(-21.835,G0+3.35,z),3.,1.4,90)
    for ad,x,y,w,hh in (('yz_arinma',-10.4,1.9,3.6,2.05),('yz_12',11.2,2.1,2.5,1.05),('yz_x',-6.9,1.9,1.3,1.3),('yz_kac',18.6,1.9,2.2,1.4),('imza0',-16.6,1.5,2.2,1.1),('imza2',14.7,1.3,2.2,1.1),('yz_kapali',-20.9,2.7,2.5,.6)): duvar_izi(h,ad,(x,G0+y,12.19),w,hh,0,.015)
    duvar_izi(h,'yz_gece',(17.4,G0+1.6,-19.80),3.6,1.0,0,.015); duvar_izi(h,'yz_20',(-21.80,G0+1.9,-16.6),3.,.75,90,.015); duvar_izi(h,'yz_x',(-5.5,G0+1.3,-2.24),1.5,1.5,0,.02); duvar_izi(h,'yz_kac',(16.24,G0+3.9,-10.5),2.2,1.4,-90,.02); duvar_izi(h,'yz_arinma',(33.2-1.24,G0+1.3,4.8),3.2,1.9,-90,.03); duvar_izi(h,'imza1',(-33.2+1.24,G0+1.3,-1.8),2.8,1.4,90,.03)
    for x,ad in ((-23,'imza0'),(6.5,'yz_x'),(14,'imza2'),(21,'yz_20')): duvar_izi(h,ad,(x,G0+1.5,37.87),2.6,1.25,180,.02)
    # --- avlu: ağ altında cephane masası, yaralı köşesi, aletler
    X,Z=-15.2,-8.6
    for sx,sz in ((-2.4,-1.7),(2.4,-1.7),(-2.4,1.9),(2.4,1.9)): h.ekle(cubuk((X+sx,G0,Z+sz),(X+sx,G0+2.75,Z+sz),.035,7),'celik'); engel(h,(X+sx,1.3,Z+sz),(.12,2.6,.12))
    ag_ort(h,((X-2.8,G0+2.72,Z-2.1),(X+2.8,G0+2.72,Z-2.1),(X+2.8,G0+2.72,Z+2.3),(X-2.8,G0+2.72,Z+2.3)),.30)
    es2(h,'masa',X-.6,Z-1.2,0); engel(h,(X-.6,.4,Z-1.2),(2.,.8,.95)); 
    for q in (('cephane',X-1.2,Z-1.2,20),('cephane',X-.95,Z-1.25,-10),('saglik',X-.2,Z-1.15,10)): es2(h,*q,y=G0+.79)
    es2(h,'sandalye',X-.5,Z-.2,165); es2(h,'sandalye',X+1.5,Z-.9,250); h.esya('sandik',X+1.7,Z-1.5,5); h.esya('sandik_eski',X+1.75,Z-1.5,-6,G0+.46); h.nokta((X,G0+2.3,Z),(1.,.66,.34),1.5,6.); h.renkli('sari_isik',silindir((X,G0+2.42,Z),.05,.10,8)); engel(h,(X+1.7,.45,Z-1.5),(1.0,.9,.6))
    es2(h,'karyola',18.2,7.8,92); es2(h,'saglik',17.,6.9,30); es2(h,'beyaz_bidon',16.9,8.3,0); engel(h,(18.2,.4,7.8),(2.,.8,.95))
    es2(h,'alet_araba',-20.6,-13.4,88); engel(h,(-20.6,.45,-13.4),(.8,.9,1.3)); es2(h,'alet',5.0,-19.0,10); es2(h,'el_araba',20.6,-15.4,-88); es2(h,'jant',-20.9,-4.0,30,rot=R(0,90)); es2(h,'balyoz',-21.2,-7.0,0,G0+.05,rot=R(0,12)); es2(h,'levye',3.9,-18.6,30,G0+.03,rot=R(0,90))
    for i in range(7): es2(h,'cimento',-19.6+.02*(i%2),-1.8+.02*i,90+(i%2)*4-2,G0+.02+.17*i)
    engel(h,(-19.6,.6,-1.8),(.8,1.2,.6))
    for x,z,yw in ((10.6,-12.4,20),(13.2,-9.8,-40),(-1.6,-8.2,10),(5.8,9.6,70),(-8.6,9.6,-20)): es2(h,'kasa_s' if z>0 else 'kasa_k',x,z,yw)
    for x,z,k in ((9.4,9.9,'teneke'),(9.7,9.8,'teneke'),(-3.2,-10.2,'teneke'),(15.6,8.6,'teneke')): es2(h,k,x,z,r.uniform(0,360))
    es2(h,'fici',-20.9,1.0,0); es2(h,'fici',-20.2,.55,70); es2(h,'toprak_torba',20.6,8.4,-90); es2(h,'bank',3.2,-17.7,0) if 0 else None; es2(h,'bank',6.2,-11.5,0); engel(h,(6.2,.45,-11.5),(1.2,.9,.5))
    for x in (17.2,18.6): es2(h,'saksi',x,-19.2,0)
    es2(h,'saksi',-13.9,-10.95,0); es2(h,'saksi',-10.1,-10.95,0)
    for x in (-13.9,-10.1): [ot(h,x+q,-10.95,.5,.34) for q in (-.28,0,.28)]
    # --- sahadaki taşınır lambalar (soğuk beyaz)
    for x,z,yw,e in ((9.6,-9.2,-62,26),(-10.6,-6.4,196,20),(9.4,17.0,-112,34),(-12.8,17.2,118,26)): saha_lambasi(h,x,z,yw,e); engel(h,(x,.9,z),(.5,1.8,.5))
    # --- cadde: devrik masa sandalye, saksı, bank, pankart, neon
    for x,z,yw in ((-2.6,36.2,0),(.4,36.5,20),(-13.8,36.4,0)): es2(h,'masa_dis',x,z,yw); es2(h,'sandalye_dis',x+.9,z+.1,-80); es2(h,'sandalye_dis',x-.9,z-.1,85)
    es2(h,'sandalye_dis',2.4,35.4,30,G0+.25,rot=R(0,88)); es2(h,'sandalye_dis',-11.8,35.3,120,G0+.25,rot=R(0,88)); es2(h,'sandalye',-22.4,36.2,10); es2(h,'sandalye',-23.6,36.4,-20)
    for x in (-27.6,-17.6,5.,15.8,26.): es2(h,'saksi',x,37.4,0); [ot(h,x+q,37.4,.55,.34) for q in (-.28,0,.28)]
    for x,z,yw in ((-23.6,13.0,0),(22.8,13.0,0),(8.2,36.,180)): es2(h,'bank',x,z,yw)
    engel(h,(-23.6,.45,13.),(1.2,.9,.5)); engel(h,(22.8,.45,13.),(1.2,.9,.5))
    bez(h,'pankart',(-17.5,G0+7.4,19),(-17.5,G0+7.4,30.5),1.45,.45); bez(h,'pankart2',(12.4,G0+7.6,30),(12.4,G0+7.6,20.5),1.45,.40); bez(h,'pankart2',(3.6,G0+5.3,11.2),(-3.6,G0+5.3,11.2),1.05,.12)
    for x,z0,z1 in ((-17.5,19,12.1),(-17.5,30.5,37.9),(12.4,20.5,12.1),(12.4,30,37.9)): h.renkli('siyah',boru(egri((x,G0+7.4,z0),(x,G0+7.9,z1),.1,5),.012,4))
    neon(h,'n_otel',(3.3,G0+7.2,37.6),1.35,4.5,180,(1,.16,.09),5.,13,1.2); neon(h,'n_kahve',(-1.,G0+4.5,37.6),2.7,.9,180,(1,.52,.14),2.6,9.); neon(h,'n_ecz',(-30,G0+4.6,37.6),2.9,.84,180,(1,.14,.10),3.,9); neon(h,'n_tekel',(9.6,G0+4.4,37.5),2.4,.88,180,(.25,.45,1.),3.2,10); neon(h,'n_acik',(-13.,G0+2.4,37.8),1.1,.5,180,(.15,1.,.55),1.2,5); neon(h,'n_24',(24.6,G0+4.4,37.5),2.2,.8,180,(1,.22,.65),2.8,9)
    yangin_merdiveni(h,-20.5,37.2,180,2,3.9); yangin_merdiveni(h,17.6,37.2,180,2,4.2)
    # --- kablolar
    for a,b,s in (((-28,G0+7.2,16.4),(-14,G0+7.2,16.4),.5),((-14,G0+7.2,16.4),(16,G0+7.2,16.4),.9),((16,G0+7.2,16.4),(30,G0+7.2,16.4),.5),((-21,G0+7.2,33.3),(1,G0+7.2,33.3),.8),((1,G0+7.2,33.3),(23,G0+7.2,33.3),.8),((-14,G0+7.2,16.4),(-21,G0+7.2,33.3),.7),((16,G0+7.2,16.4),(1,G0+7.2,33.3),.8)): h.renkli('siyah',boru(egri(a,b,s,11),.013,4))
    # çadır hattı ampulleri: kulübeden duvara
    for a,b in (((-2.6,G0+4.4,-6.6),(-8.,G0+3.9,-11.2)),((-8,G0+3.9,-11.2),(-15.2,G0+3.2,-11.1))):
        e=egri(a,b,.35,9); h.renkli('siyah',boru(e,.010,4)); h.renkli('sari_isik',kat(*[silindir(q-[0,.14,0],.035,.10,6) for q in e[1:-1:2]])); h.nokta(e[len(e)//2]-[0,.3,0],(1,.62,.28),.9,6.)
GECE2=((.040,.056,.100),(.100,.082,.082),(.022,.020,.020)); AY=((-52,-28),(.15,.21,.36)); FOV=52
def kur():
    h=Harita('karakol'); h.engel=[]; zemin(h)
    for a,b in (((-22,12),(-5.2,12)),((5.2,12),(22,12)),((22,-20),(22,-7)),((22,-1),(22,12)),((-22,-20),(-22,1)),((-22,7),(-22,12)),((-22,-20),(22,-20))): tduvar(h,a,b)
    yikinti(h,22,-4); yikinti(h,-22,4); kapi(h); kule(h,-19.5,9.5,180); kule(h,19.5,9.5,180); kule(h,19.5,-17.5,0); komuta(h); kogus(h)
    for m in ((-7,7.5,0),(7,7.5,0),(18.2,-4,-90),(-18.2,4,90),(-4,-9.5,0)): mevzi(h,*m)
    konteyner(h,17.5,0,-10.5,90,'kn_yesil'); konteyner(h,17.5,2.6,-10.5,90,'kn_kirmizi'); konteyner(h,-5.5,0,-3.5,0,'kn_mavi',('depo2',2.2,.5))
    tank(h,-17,-3.0) if 0 else None
    for z in (-3.0,-.6): tank2(h,-17.0,z)
    for x,z,y in ((-2.8,16,0),(3.2,18.6,0),(-2.6,21.4,0),(-9,14.6,12),(9.5,14.6,-12)):
        for s in (-.84,.84): q=R(y)@np.array([s,0,0]); h.esya('bariyer' if s<0 else 'bariyer2',x+q[0],z+q[2],y+h.rng.uniform(-2,2),olc=1.08)
    direk(h,-8,10.8,[(-50,200)]) if 0 else None
    direk(h,-8,10.8,[(-50,-34)],c=(1.,.80,.54),e=60,a=42); direk(h,8,10.8,[(-46,38)],c=(1.,.80,.54),e=60,a=42); direk(h,-2,-12.5,[(-54,168)],c=(.80,.91,1.),e=44,a=46)
    for sx in (-1,1):   # kapı dışını aydınlatan projektörler
        q=euler(-34,180+sx*16); p=np.array([sx*4.6,G0+6.55,12.75]); h.ekle(don(kutu((0,0,0),(.62,.40,.16),pah=.03),(0,0,0),R(-sx*16,34)),'celik',t=p); h.renkli('beyaz_isik',don(dort((-.27,.16,.085),(.27,.16,.085),(.27,-.16,.085),(-.27,-.16,.085)),(0,0,0),R(-sx*16,34)),t=p); h.spot(p+q*.35,q,(.86,.94,1.),46.,30,40)
    for x,z,yw in ((-28,16.4,0),(-14,16.4,0),(16,16.4,0),(30,16.4,0),(-21,33.3,180),(1,33.3,180),(23,33.3,180)): sokak_lambasi(h,x,z,yw,4.4,(1.,.57,.22))
    # avlu duvar lambaları (içeride sıcak, dışarıda kırmızı uyarı)
    for x in (-17.5,-11.5,11.5,16.5): aplik(h,x,G0+3.3,11.83,180)
    for z in (-15,-9.5,2.5,): aplik(h,21.83,G0+3.3,z,-90)
    for z in (-14,-8,-2.5): aplik(h,-21.83,G0+3.3,z,90)
    for x in (-19,-3.2,3.6): aplik(h,x,G0+3.3,-19.83,0)
    for x in (-18.5,-12.,-7.,12.5,18.5): aplik(h,x,G0+3.5,12.17,0,'kirmizi_isik',(1,.16,.10),1.0,'A',6.)
    # yanan variller ve yanmış araç: sürekli ışık
    for x,z in ((14,18),(-15.5,-8.5)): h.nokta((x,1.35,z),(1.,.42,.12),6.,11.,'A',.35)
    h.nokta((25.0+1.2,1.5,25.5-.4),(1.,.42,.12),9.,14.,'A',.5)
    h.ekle(kat(silindir((0,0,0),.16,.12,12),silindir((0,.1,0),.055,8.9,10,.035),silindir((0,9.0,0),.07,.10,10)),'celik',t=(-5.5,G0,-14.0))
    esyalar(h); cevre(h); dukkanlar(h); susle(h); h.gizli=[('/home/claude/reset-night/godot/assets/gercek/araclar/%s.glb'%a,arac_yer(x,z,y)) for a,x,z,y in ARACLAR]; return h
def tank2(h,x,z):
    n=len(h.p); tank(h,0,0)
    # map: silindir z yönünde yatık (rotation x 90)
    for p in h.p[n:]: p['P']=p['P']+[x,0,z]
KAM=dict(kapi=((0,2.2,-5),(0,1.6,12)),avlu=((0,2.4,9.5),(-4,1.4,-16)),dis=((-3,2.2,29),(2,1.8,8)),bati=((8,2.2,0),(-20,1.6,2)),dogu=((-8,2.2,-4),(20,1.8,-6)),sokak=((-26,2.,20),(20,2.4,30)))
if __name__=='__main__':
    import time; t=time.time(); h=kur(); print('üçgen',h.kac(),'parça',len(h.p),'ışık',len(h.isik),round(time.time()-t,1),'sn')
    if len(sys.argv)>1 and sys.argv[1]!='pisir':
        for k in sys.argv[1:]: bak(h,*KAM[k],72,(960,432),12,3.).save(f'/home/claude/k_{k}.jpg',quality=90); print(k,round(time.time()-t,1))

    if 'pisir' in sys.argv:
        import pickle,json,prob; q=28 if 'hizli' not in sys.argv else 12; ay=(euler(*AY[0]),AY[1],.03); KL='/home/claude/reset-night/godot/assets/gercek/harita/'
        pb=prob.Prob(-36,36,-36,40).pisir(h,64,GECE2,2,ay); pb.yaz_oyun(KL+'karakol_hacim') if hasattr(pb,'yaz_oyun') else prob.yaz_oyun(pb,KL+'karakol_hacim'); print('hacim',round(time.time()-t,1),flush=True)
        json.dump(h.engel,open(KL+'karakol_engel.json','w')); pisir(h,2048,q,3,GECE2,ay); pencere_yak(h); h.pano=dict(avlu=cubepano(h,(0,1.8,-2),gok=GECE2),cadde=cubepano(h,(0,1.8,24.5),gok=GECE2)); pickle.dump(h,open('/home/claude/uret/karakol.pkl','wb')); print('bitti',round(time.time()-t,1),flush=True)
        m=yaz(h,KL); dokular(KL+'dokular/',m); print('yazildi',round(time.time()-t,1))
