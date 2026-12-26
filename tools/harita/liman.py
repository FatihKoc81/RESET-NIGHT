import sys;sys.path.insert(0,'/home/claude/at')
from karakol import *
from harita import _ic
from karakol import _orgu
CONT=[(-1,15,0,1,2),(12,12,90,2,1),(-12,9,90,0,2),(22,15,0,3,2),(-21,18,0,2,1),(7,3,0,1,1),(-6,0,0,2,2),(23,2,90,0,2),(-23,2,90,3,1),(-10,-10,90,1,2),(10,-10,90,3,2),(23,-14,0,2,1),(-23,-14,0,0,2)]
RENK=['kn_kirmizi','kn_mavi','kn_gri','kn_yesil']
kap.K['kn_gri']=dict(kap.K['konteyner'],renk=(1.35,1.05,.55))
def rihtim(h):
    for ix in range(6):
        for iz in range(5): w,d=70/6,62/5; x0,z0=-35+ix*w,-27+iz*d; h.ekle(dort((x0,G0,z0),(x0+w,G0,z0),(x0+w,G0,z0+d),(x0,G0,z0+d),1,1,(x0,z0,x0+w,z0+d)),'beton_zemin','lm',12,parca=f'zemin_{ix}_{iz}')
    for ix in range(8): x0=-96+ix*24; h.ekle(dort((x0,G0,35),(x0+24,G0,35),(x0+24,G0,60),(x0,G0,60),1,1,(x0,35,x0+24,60)),'asfalt','lm',4,parca=f'zemin_g_{ix}')
    for s in (-1,1):
        for i in range(3): a,b=sorted((s*35,s*96)); z0=-27+i*20.7; h.ekle(dort((a,G0,z0),(b,G0,z0),(b,G0,z0+20.7),(a,G0,z0+20.7),1,1,(a,z0,b,z0+20.7)),'beton_zemin','lm',4,parca=f'zemin_y{s}_{i}')
    # rıhtım duvarı: baba, usturmaça, kenar beton
    for i in range(8): h.ekle(kutu((0,0,0),(24,.96,.42),'xXYzZ',pah=.05),'beton_acik','lm',9,t=(-84+24*i,.43,-26.65))
    h.ekle(dort((96,G0,-27.0),(-96,G0,-27.0),(-96,-2.2,-27.0),(96,-2.2,-27.0),8,1),'beton','lm',3)
    for x in np.arange(-33,34,4.4): h.ekle(kat(*[don(silindir((0,0,0),.30-.0*j,.34,14,kapak=(1,1)),(0,-.25-j*.0,0),R(0,-90)) for j in range(1)]),'yazi',uvk=_ic(kap.yz('siyah')),t=(x,-.35,-27.0)); h.esya('lastik',x+1.6,-27.14,0,-.55,1.5)
    for i in range(-15,16,2): h.ekle(dort((-.9,.20,0),(.9,.20,0),(.9,-.20,0),(-.9,-.20,0)),'yazi',t=(i*2.15,.43,-26.425),uvk=kap.yz('ikaz'))
    for x in (-25,-13,13,25): h.ekle(kat(silindir((0,0,0),.36,.08,18),silindir((0,.08,0),.24,.34,16,.20),silindir((0,.42,0),.20,.10,16,.36),silindir((0,.52,0),.36,.10,16,.20)),'pas',t=(x,G0,-25.6)); h.ekle(boru([(x+np.cos(a)*(.27+a*.004),G0+.14+a*.012,-25.6+np.sin(a)*(.27+a*.004)) for a in np.linspace(0,14,44)]+[(x+.9,G0+.6,-26.2),(x+2.2,.95,-26.7),(x+3.4,1.6,-29.0)],.035,6),'kum')
    # çizgiler, raylar
    for x in (-27,-15,-3,3,15,27):
        for z in range(-23,31,4): cizgi(h,x,z,.12,2.55,0,'beyaz')
    for z in (-18,21):
        for x in (-18,0,18): cizgi(h,x,z,.2,9.2,90,'sari')
    for sx in (-1,1):
        for k in (-3.8,3.8):
            x=sx*18+k; h.ekle(kat(kutu((x-.045,G0+.012,-17.),(.05,.05,20),'xXY'),kutu((x+.12,G0+.004,-17.),(.03,.03,20),'xXY')),'celik')
    for x in (-11,-5,5,11): h.ekle(kutu((x,G0+.004,-24.6),(.7,.02,.5),'Y'),'izgara','lm',10)
    # yan duvarlar: beton blok + tel çit, güney: çit
    for s in (-1,1):
        for i in range(31): h.ekle(kutu((0,0,0),(1.94,1.0,.9),'xXYzZ',pah=.06,u0=i*1.3),'beton','lm',8,t=(s*34.5,G0+.5,-26+i*2.0),yaw=90+h.rng.uniform(-1,1)); 
        for i in range(31): h.ekle(kutu((0,0,0),(1.94,1.0,.9),'xXYzZ',pah=.06,u0=i*2.3),'beton','lm',8,t=(s*34.5+h.rng.uniform(-.05,.05),G0+1.51,-25+i*2.0 if i<30 else 34.),yaw=90+h.rng.uniform(-1.5,1.5))
        for z in (-20,-5,10,25): direk_kisa(h,s*34,z,-90*s)
    for x in np.arange(-33.4,34,1.72): h.esya('bariyer2' if h.rng.random()>.3 else 'bariyer',x,34.4,h.rng.uniform(-3,3)+(180 if h.rng.random()>.5 else 0),olc=1.25)
    h.ekle(_orgu(69,3.4),'tel_orgu',t=(0,G0,34.75),golge=False); h.ekle(kat(*[silindir((x,G0,34.75),.032,3.5,7) for x in np.arange(-34.5,35,3)],cubuk((-34.5,G0+3.4,34.75),(34.5,G0+3.4,34.75),.022,6),*[cubuk((-34.5,G0+3.5+.14*k,34.8+.1*k),(34.5,G0+3.5+.14*k,34.8+.1*k),.005,4) for k in range(1,4)]),'celik')
def direk_kisa(h,x,z,yaw):
    t=(x,G0,z); q=R(yaw); h.ekle(kat(silindir((0,2.0,0),.06,2.6,8,.045),boru([(0,4.5,0),(0,4.7,.1),(0,4.75,.5)],.03,6),don(kutu((0,0,0),(.22,.10,.42),pah=.03),(0,4.75,.62))),'celik',t=t,rot=q); h.renkli('sari_isik',dort((-.08,4.69,.80),(-.08,4.69,.46),(.08,4.69,.46),(.08,4.69,.80)),t=t,rot=q); p=np.array(t)+q@np.array([0,4.6,.62]); h.spot(p,(0,-1,0),(1.,.70,.40),18.,13,68)
def kafes(a,b,w,n,r=.05,m='turuncu_boya',yuk=None):
    """dikdörtgen kesitli kafes kiriş"""
    a,b=np.array(a,float),np.array(b,float); d=b-a; L=np.linalg.norm(d); d/=L; up=np.array([0,1.,0]) if abs(d[1])<.9 else np.array([0,0,1.]); x=np.cross(d,up); x/=np.linalg.norm(x); y=np.cross(x,d); yuk=yuk or w; k=[x*sx*w/2+y*sy*yuk/2 for sx,sy in ((-1,-1),(1,-1),(1,1),(-1,1))]; g=[cubuk(a+c,b+c,r,4) for c in k]
    for i in range(n):
        p,q=a+d*L*i/n,a+d*L*(i+1)/n
        for j in range(4): c,e=k[j],k[(j+1)%4]; g.append(cubuk(p+(c if i%2 else e),q+(e if i%2 else c),r*.55,4)); g.append(cubuk(q+c,q+e,r*.5,4))
    return kat(*g)
def vinc(h,x):
    """rıhtım vinci: çarpışma kutuları harbor._crane ile aynı (ayaklar x±3.8, z -23/-16)"""
    M='turuncu_boya'; g=[];c=[]
    for s in (-1,1):
        dx=x+s*3.8
        for z in (-23,-16):
            h.ekle(kat(kutu((dx,.30,z),(1.2,.5,1.9),pah=.06),kutu((dx,.72,z),(.9,.35,1.1),pah=.04)),M); h.ekle(kat(*[don(silindir((0,0,0),.24,.16,16),(dx+.08,.20,z+o),R(-90,0,0)@R(0,0,90)) for o in (-.62,.62)]),'pas'); h.ekle(dort((dx-.61 if s>0 else dx+.61,.52,z-.9*s),(dx-.61 if s>0 else dx+.61,.52,z+.9*s),(dx-.61 if s>0 else dx+.61,.12,z+.9*s),(dx-.61 if s>0 else dx+.61,.12,z-.9*s)),'yazi',uvk=kap.yz('ikaz'))
            h.ekle(kutu((dx,6.3,z),(.62,11.4,.62),'xXzZ',pah=.05),M,'lm',8); g.append(kutu((dx,11.9,z),(.9,.5,.9),pah=.04))
        g+=[cubuk((dx,1.2,-22.8),(dx,6.2,-16.2),.10,4),cubuk((dx,6.2,-16.2),(dx,11.2,-22.8),.10,4),kutu((dx,6.3,-19.5),(.36,.42,6.6)),kutu((dx,1.45,-19.5),(.36,.42,6.6))]
        h.ekle(kutu((dx,12.35,-24),(.72,1.15,29),pah=.03),M,'lm',5); 
        g+=[kafes((dx,12.9,-21),(dx,18.2,-21),.7,5,.05)]; g+=[cubuk((dx,18.1,-21),(dx,12.9,-37.5),.05,6),cubuk((dx,18.1,-21),(dx,12.9,-30),.05,6),cubuk((dx,18.1,-21),(dx,12.9,-10.5),.05,6)]; h.renkli('kirmizi_isik',silindir((dx,18.25,-21),.09,.16,8))
        g+=[kutu((dx+s*.62,12.95,-24),(.55,.05,29))]; c+=[cubuk((dx+s*.88,13.0+.5*k,-38.4),(dx+s*.88,13.0+.5*k,-9.6),.018,4) for k in (1,2)]+[cubuk((dx+s*.88,13.,z),(dx+s*.88,14.02,z),.016,4) for z in np.arange(-38,-9,2.4)]
    g+=[kutu((x,12.2,z),(7.2,.6,.5),pah=.03) for z in (-38,-29,-21,-16,-10)]+[cubuk((x-3.8,12.9,-21),(x+3.8,18.,-21),.05,4),cubuk((x+3.8,12.9,-21),(x-3.8,18.,-21),.05,4),kutu((x,18.1,-21),(7.9,.35,.45))]
    # merdiven
    dx=x+3.8; m=[]
    for i in range(4): y0,y1=1.2+i*2.75,1.2+(i+1)*2.75; z0,z1=(-22.2,-17.4) if i%2==0 else (-17.4,-22.2); m+=[kutu((dx+.95,y1,z1+(.35 if z1>z0 else -.35)),(.95,.05,.9))]+[cubuk((dx+.95+o,y0,z0),(dx+.95+o,y1,z1),.035,4) for o in (-.36,.36)]+[cubuk((dx+.95+o,y0+1,z0),(dx+.95+o,y1+1,z1),.018,4) for o in (-.4,.4)]+[kutu((dx+.95,y0+(y1-y0)*(j+.5)/11,z0+(z1-z0)*(j+.5)/11),(.72,.035,.24)) for j in range(11)]
    h.ekle(kat(*g),M); h.ekle(kat(*c,*m),'celik')
    # araba, kabin, halatlar, kanca
    h.ekle(kat(kutu((x,11.45,-21),(6.2,.5,2.2),pah=.04),kutu((x-1.6,11.95,-21),(1.8,.7,1.4),pah=.04),*[silindir((x+o,11.6,-20.6),.05,.05,6) for o in (-1,1)]),'celik'); h.ekle(kutu((x,8.75,-21),(5.8,.42,2.0),pah=.05),'sari_boya'); h.ekle(kat(*[cubuk((x+sx*2.3,8.9,-21+sz*.7),(x+sx*1.9,11.3,-21+sz*.7),.022,6) for sx in (-1,1) for sz in (-1,1)]),'pas'); h.renkli('sari',kat(*[kutu((x+sx*2.8,8.35,-21+sz*.9),(.14,.5,.14)) for sx in (-1,1) for sz in (-1,1)]))
    kb=[kutu((x+2.2,10.0,-15.6),(2.1,.16,2.3)),kutu((x+2.2,11.75,-15.6),(2.2,.14,2.4))]+[kutu((x+2.2+sx*.98,10.9,-15.6+sz*1.08),(.10,1.7,.10)) for sx in (-1,1) for sz in (-1,1)]; h.ekle(kat(*kb,kutu((x+2.2,10.35,-15.6),(2.0,.6,2.2),'xXzZ')),'beyaz_boya')
    for yw in (0,90,180,270): h.ekle(don(dort((-.92,.62,1.02),(.92,.62,1.02),(.92,-.42,1.02),(-.92,-.42,1.02)),(0,0,0),R(yw)),'yazi',t=(x+2.2,11.0,-15.6),uvk=kap.yz('p_kopru'))
    for z,ry in ((-14,180),(-25,0)):
        for s in (-1,1): p=(x+s*3.8,11.6,z); h.ekle(kutu(p,(.5,.3,.3),pah=.03),'celik'); h.renkli('beyaz_isik',kutu((p[0],p[1]-.16,p[2]),(.42,.03,.24)))
    h.spot((x,11.4,-13.6),euler(-62,180),(1.,.78,.50),70,28,48); h.spot((x,11.4,-25),euler(-75,0),(.96,.95,.88),40,26,54)
def pano(h,i,x,z):
    z-=1.5; t=(x,G0,z); h.ekle(kutu((0,.05,0),(1.7,.10,.86),pah=.02),'beton_acik',t=t); h.ekle(kat(kutu((0,1.0,0),(1.5,1.86,.66),pah=.025),kutu((0,1.98,.03),(1.6,.07,.80),pah=.015)),'sac',t=t); h.ekle(kat(*[kutu((s*.37,.98,.335),(.68,1.62,.025),pah=.008) for s in (-1,1)],*[kutu((s*.08,.98,.36),(.035,.20,.03)) for s in (-1,1)]),'govde_boya',t=t); h.ekle(dort((-.62,1.66,.352),(-.12,1.66,.352),(-.12,1.32,.352),(-.62,1.32,.352)),'yazi',t=t,uvk=kap.yz('ekran')); h.ekle(dort((.10,1.62,.352),(.66,1.62,.352),(.66,1.36,.352),(.10,1.36,.352)),'yazi',t=t,uvk=kap.yz('yanici'))
    for k in range(5): h.renkli(('yesil_isik','sari_isik','kirmizi_isik','sari_isik','yesil_isik')[k],silindir((-.56+k*.11,1.16,.35),.022,.0,8) if 0 else kutu((-.56+k*.11,1.18,.356),(.045,.045,.02)),t=t)
    h.ekle(kat(boru([(-.5,.1,-.2),(-.9,.05,-.2),(-1.6,.03,-.5),(-2.4,.03,-.3)],.035,6),boru([(-.5,.1,.0),(-.95,.05,.05),(-1.8,.03,.1),(-2.6,.03,.5)],.03,6)),'yazi',t=t,uvk=_ic(kap.yz('siyah'))); h.nokta((x,G0+1.6,z+.9),(.45,1.,.75),.5,3.5)
def govde_yuzey(kes,L,n=26,sx=1.):
    """gemi gövdesi: kes(s)->[(z,y)...] s=-1..1"""
    S=np.linspace(-1,1,n+1); K=np.array([[(s*L/2*1.0,y,z) for z,y in kes(s)] for s in S]); m=K.shape[1]; P=K.reshape(-1,3); I=[]
    for i in range(n):
        for j in range(m-1): q=i*m+j; I+=[q,q+m,q+1,q+1,q+m,q+m+1]
    I=np.array(I); N=glt.normals(P,I); 
    return P,N,np.stack([P[:,0],-P[:,1]],1),I
def feribot(h,z=-34.):
    """çift başlı şehir hatları feribotu (kendi çizimimiz): siyah gövde, beyaz üst yapı, sarı baca"""
    B=5.35; L=44.; 
    def bw(s,y): u=abs(s); return B*max(.02,(1-u**(4.6-1.1*(1-y))))**.62
    def kes(yon):
        def f(s): 
            u=abs(s); sheer=.55*u**2.4; r=[]
            for y,k in ((2.15+sheer,1.0),(1.2+sheer*.7,.985),(.3,.95),(-.6,.88),(-1.4,.74)): r.append((yon*bw(s,k)*k,y))
            return r
        return f
    for yon in (1,-1):
        P,N,U,I=govde_yuzey(kes(yon),L); 
        if (N[:,2]*yon).mean()<0: I=I.reshape(-1,3)[:,::-1].reshape(-1); N=-N
        a=P[:,1].copy(); h.ekle((P,N,U,I),'siyah_boya','lm',4,t=(0,0,z),parca='gemi')
        ser=[]; S=np.linspace(-1,1,45); pt=[(s*L/2,2.0+.55*abs(s)**2.4,yon*(bw(s,1.)+.05)) for s in S]; h.ekle(boru(pt,.11,6),'pas',t=(0,0,z),parca='gemi'); pt=[(s*L/2,1.45+.5*abs(s)**2.4,yon*(bw(s,.99)+.02)) for s in S]; h.ekle(boru(pt,.06,5),'beyaz_boya',t=(0,0,z),parca='gemi')
    S=np.linspace(-1,1,31); P=[];I=[]
    for i,s in enumerate(S): b=bw(s,1.); P+=[(s*L/2,2.12+.55*abs(s)**2.4,-b),(s*L/2,2.12+.55*abs(s)**2.4,b)]; I+=[2*i,2*i+1,2*i+2,2*i+2,2*i+1,2*i+3] if i<30 else []
    P=np.array(P); I=np.array(I); h.ekle((P,np.tile([0,1.,0],(len(P),1)),P[:,[0,2]],I),'ahsap','lm',5,t=(0,0,z),parca='gemi')
    t=(0,0,z); W=lambda c,s,y='xXyYzZ',m='beyaz_boya',d=8,**k:h.ekle(kutu(c,s,y,**k),m,'lm',d,t=t,parca='gemi')
    # 1. güverte: kapalı salon; 2. güverte: salon + açık gezinti; köprüüstü iki uçta
    W((0,3.45,0),(31,2.6,8.7)); W((0,4.86,0),(35.5,.18,10.6),pah=.03); W((0,6.15,0),(25,2.4,7.4)); W((0,7.45,0),(29.5,.16,9.8),pah=.03)
    for s in (-1,1): W((s*9.2,8.65,0),(4.6,2.3,6.0)); W((s*9.2,9.88,0),(5.4,.14,6.9),pah=.03)
    for yon in (1,-1):
        for i in range(17):
            x=-14.4+i*1.8; h.ekle(don(dort((-.68,.48,0),(.68,.48,0),(.68,-.48,0),(-.68,-.48,0)),(x,3.75,yon*4.365),R(0 if yon>0 else 180)),'yazi',t=t,uvk=kap.yz(('p_sicak','p_oda','p_kopru','p_oda','p_karanlik')[(i*7+(yon>0))%5]),parca='gemi')
        for i in range(12): x=-11+i*2.0; h.ekle(don(dort((-.78,.52,0),(.78,.52,0),(.78,-.52,0),(-.78,-.52,0)),(x,6.35,yon*3.715),R(0 if yon>0 else 180)),'yazi',t=t,uvk=kap.yz(('p_oda','p_sicak','p_oda','p_kopru')[(i*5+1)%4]),parca='gemi')
        h.ekle(dort((-15.4*yon,2.42,yon*4.37),(15.4*yon,2.42,yon*4.37),(15.4*yon,2.16,yon*4.37),(-15.4*yon,2.16,yon*4.37)),'yazi',t=t,uvk=_ic(kap.yz('lacivert')),parca='gemi')
        # korkuluklar
        c=[]
        for y,x1,zz in ((4.95,17.4,5.2),(7.53,14.5,4.8),(2.3,17.5,5.0)):
            c+=[cubuk((-x1,y+k,yon*zz),(x1,y+k,yon*zz),.022 if k>1 else .013,5) for k in (.35,.7,1.05)]+[cubuk((x,y,yon*zz),(x,y+1.05,yon*zz),.018,4) for x in np.linspace(-x1,x1,int(x1*2/1.45)+1)]
        h.ekle(kat(*c),'beyaz_boya',t=t,parca='gemi')
        for x in (-13.5,-6.6,6.6,13.5): h.ekle(don(esya.al('simit'),(x,5.05,yon*5.26),R(0 if yon>0 else 180),.95),'esya',t=t,parca='gemi')
        # köprüüstü camları
        for s in (-1,1): h.ekle(don(dort((-2.1,.55,0),(2.1,.55,0),(2.1,-.55,0),(-2.1,-.55,0)),(s*9.2,9.0,yon*3.015),R(0 if yon>0 else 180)),'yazi',t=t,uvk=kap.yz('p_vitrin2'),parca='gemi')
        # tavan direkleri ve can filikaları
        h.ekle(kat(*[cubuk((x,2.3,yon*5.15),(x,4.8,yon*5.15),.05,6) for x in np.linspace(-17,17,9)],*[cubuk((x,4.95,yon*4.7),(x,7.4,yon*4.7),.045,6) for x in np.linspace(-14,14,8)]),'beyaz_boya',t=t,parca='gemi')
        for x in (-3.4,3.4): f=govde_yuzey(lambda s:[(.62*(1-s*s)**.5+.01,.42),(.55*(1-s*s)**.5+.01,.05),(0,-.22+.2*s*s),(-.55*(1-s*s)**.5-.01,.05),(-.62*(1-s*s)**.5-.01,.42)],3.8,10); f=(f[0],-f[1],f[2],f[3].reshape(-1,3)[:,::-1].reshape(-1)) if (f[1][:,1]).mean()>0 else f; h.ekle(don(f,(x,8.35,yon*4.2)),'turuncu_boya',t=t,parca='gemi'); h.ekle(kat(*[boru([(x+o,7.5,yon*3.9),(x+o,9.3,yon*3.95),(x+o,9.55,yon*4.25),(x+o,8.8,yon*4.25)],.045,5) for o in (-1.5,1.5)]),'beyaz_boya',t=t,parca='gemi')
    for s in (-1,1): h.ekle(don(dort((-2.8,.55,0),(2.8,.55,0),(2.8,-.55,0),(-2.8,-.55,0)),(s*11.52,9.0,0),R(90*s)),'yazi',t=t,uvk=kap.yz('p_vitrin2'),parca='gemi')
    # baca, direk, radar
    b=silindir((0,7.5,0),1.25,4.0,22,1.05,nh=3); b=(b[0]*[1.35,1,1],*b[1:]); h.ekle(b,'sari_boya',t=t,parca='gemi'); b=silindir((0,11.5,0),1.07,.7,22,1.03); h.ekle((b[0]*[1.35,1,1],*b[1:]),'siyah_boya',t=t,parca='gemi'); b=silindir((0,10.2,0),1.16,.22,22,1.14,(0,0)); h.renkli('kirmizi',(b[0]*[1.35,1,1],*b[1:]),t=t,parca='gemi')
    for s in (-1,1): h.ekle(kat(silindir((s*9.2,9.9,0),.10,5.2,8,.05),cubuk((s*9.2,13.2,-1.6),(s*9.2,13.2,1.6),.035,5),kutu((s*9.2,12.1,0),(.25,.16,1.7),pah=.03),*[boru(egri((s*9.2,15.,0),(s*x,7.6,zz),.1,4),.010,3) for x in (4.,14.) for zz in (-4,4)]),'beyaz_boya',t=t,parca='gemi'); h.renkli('beyaz_isik',silindir((s*9.2,15.1,0),.09,.18,8),t=t,parca='gemi')
    h.renkli('kirmizi_isik',kutu((0,9.2,3.2),(.2,.3,.2)),t=t,parca='gemi') if 0 else None
    for yon in (1,-1): h.ekle(don(dort((-3.4,.36,0),(3.4,.36,0),(3.4,-.36,0),(-3.4,-.36,0)),(0,1.45,yon*5.42) if 0 else (0,4.86+.0,yon*5.33),R(0 if yon>0 else 180)),'yazi',t=t,uvk=kap.yz('gemi'),parca='gemi')
    # güverte ışıkları
    for x in np.linspace(-15,15,9): h.renkli('sari_isik',kutu((x,4.74,4.9),(.5,.05,.12)),t=t,parca='gemi'); 
    for x in np.linspace(-14,14,7): h.nokta((x,4.45,z+4.75),(1.,.80,.52),2.6,8.)
    for x in np.linspace(-11,11,5): h.nokta((x,7.0,z+4.3),(1.,.82,.56),1.6,7.); h.renkli('sari_isik',kutu((x,7.34,4.3),(.5,.05,.12)),t=t,parca='gemi')
    # iskele rampası + kapı
    h.ekle(kat(kutu((0,0,0),(3.0,.08,3.6)),*[kutu((0,.05,-1.6+i*.4),(2.8,.03,.05)) for i in range(9)]),'celik',t=(0,1.35,-27.7),rot=R(0,-12)); h.ekle(kat(*[cubuk((s*1.5,1.1,-26.),(s*1.5,1.9,-29.3),.02,5) for s in (-1,1)],*[cubuk((s*1.5,2.1,-26.),(s*1.5,2.9,-29.3),.025,5) for s in (-1,1)],*[cubuk((s*1.5,1.1+.8*k/4,-26-3.3*k/4),(s*1.5,2.1+.8*k/4,-26-3.3*k/4),.018,4) for s in (-1,1) for k in range(5)]),'beyaz_boya')
    h.ekle(kat(*[kutu((s*3.6,G0+1.6,-26.25),(.22,3.3,.22),pah=.02) for s in (-1,1)],kutu((0,G0+3.3,-26.25),(7.6,.24,.3),pah=.02)),'celik'); h.levha('iskele',(0,G0+3.78,-26.2),3.4,.72,0,.10); h.nokta((0,G0+3.4,-25.3),(.9,.96,1.),2.2,8.)
def cevre_liman(h):
    for i,(x,z,yw,s) in enumerate(((-41,-15,0,2),(-41,-9,2,1),(-48,-12,90,3),(-42,2,1,2),(-49,6,90,2),(-42,14,-2,3),(-42,24,0,1),(41,-18,0,1),(41,-10,1,2),(48,-14,90,3),(42,0,0,3),(42,9,-1,1),(49,4,90,2),(42,20,2,2),(42,27,0,3))):
        for k in range(s): konteyner(h,x,k*2.61,z,yw+h.rng.uniform(-1.5,1.5),RENK[(i+k*3)%4],None,False)
    for ad,x,z,yw,y in (('Warehouse_1',-24,45.5,180,4),('LogisticTerminal_1',16,47,180,4),('Warehouse_3',-58,48,180,3),('Warehouse_1',62,46,180,3),('Building_1',-75,10,90,3),('Smth_2',74,8,-90,3),('Watertower_1',30,60,0,2.5),('Building_10_Material #2',-8,78,0,2)): bina(h,'i','Industrial_'+ad,x,z,yw,sinir=(33,33),yog=y)
    for ad,x,z,yw in (('Downtown_Residential_4',40,96,180),('Downtown_ModernOffice_5_B',-46,100,180),('Downtown_ModernOffice_4',4,128,180),('Downtown_ArtDeco_1',-90,86,180),('Downtown_ModernOffice_1',92,84,180)): bina(h,'d',ad,x,z,yw,sinir=(33,33),yog=2.2)
    h.levha('liman',(-24,G0+7.2,38.6),7.,1.15,180,.2); h.levha('depo1',(8,G0+5.6,38.95),3.2,.7,180); h.levha('depo2',(24,G0+5.6,38.95),3.2,.7,180); h.nokta((-24,G0+6.2,37.),(.85,.94,1.),2.4,9)
    for x in (-38,-12,8,28,52): sokak_lambasi(h,x,36.6,0,3.); 
    for x in (-52,-44,44,52): h.spot((x,13.,-20.),(0,-1,.25),(1.,.70,.38),70,30,60); h.ekle(kat(silindir((x,G0,-20.),.2,13,8,.12),kutu((x,13.05,-20),(1.6,.3,.5))),'celik'); h.renkli('sari_isik',kutu((x,12.88,-20),(1.4,.04,.4)))
def esya_liman(h):
    e=h.esya
    for x,z,k,y in ((-33.2,-17,'varil',0),(-33.2,-16.2,'varil2',40),(-33.1,-8,'pano',90),(-33.3,1.5,'lastik',0),(-33.2,8.4,'sandik_tahta',88),(-33.2,18.5,'varil2',0),(-33.1,19.3,'cop',20),(33.2,-12.5,'pano2',-90),(33.2,-3,'varil',0),(33.2,-2.2,'varil',70),(33.1,6,'sandik',90),(33.1,7.8,'sandik',87),(33.2,16.5,'lastik',0),(33.1,27,'varil2',0),(-31,33.2,'torba_cop',0),(-30.4,33.3,'torba_cop',70),(-12,33.3,'cop',0),(9,33.2,'koli',10),(9.6,33.3,'koli',50),(26,33.2,'jenerator',0),(-20.5,-25.2,'samandira',0),(-30.5,-25.4,'simit',0)):
        if k=='simit': e(k,x,-26.40,0,.45); continue
        e(k,x,z,y,G0+(.8 if k=='samandira' else 0))
    e('lastik',-33.3,1.5,0,G0,rot=R(0,90)); e('lastik',-33.25,1.45,40,G0+.17,rot=R(0,90)); e('sandik',33.1,6.05,95,G0+.46); e('bidon',33.2,8.9,0); 
    # palet üstünde çuval/koli (konteyner yanlarına bitişik, küçük)
    for px,pz,yw in ((-10.3,5.3,5),(4.4,17.0,-6),(-24.6,20.2,3)): h.ekle(kat(*[kutu((-.55+i*.183,.13,0),(.10,.022,1.0)) for i in range(7)],*[kutu((0,.07,s*.42),(1.2,.10,.09)) for s in (-1,0,1)]),'ahsap',t=(px,G0,pz),yaw=yw); [e('koli',px-.28+.56*(i%2),pz-.22+.46*(i//2%2),h.rng.uniform(-6,6),G0+.15+.36*(i//4),1.05) for i in range(7)]
    for a,b,s in (((-26,G0+6.9,7),(-34,G0+4.6,10),.6),((26,G0+6.9,7),(34,G0+4.6,10),.6),((-18,G0+6.9,-24),(-14.2,12.,-23),.2),((18,G0+6.9,-24),(14.2,12.,-23),.2)): h.renkli('siyah',boru(egri(a,b,s,8),.014,4))
ARACLAR_L=[('devriye',-7,24,21.8),('yanik',18,6,-26.9),('polis',5.8,-15.5,22.9),('polis_suv',-9.6,-18.4,84),('sedan',-20.5,30.4,4),('minivan',21,30.8,177),('station',-9.,31.,183),('sedan_bordo',27.6,12.4,92),('yanik_minivan',-27.4,-9.2,74)]
def susle_liman(h):
    r=np.random.default_rng(5)
    for x,z,b,t in ((-30,37.4,7.5,41),(-17,38,7,42),(-3.5,37.5,7.6,43),(14,37.6,6.8,44),(30.5,37.4,7.6,45),(-46,33,8,46),(46,33.5,8,47)): agac(h,x,z,b,t,.95)
    for _ in range(110):
        k=r.integers(4); x,z=((r.choice([-33.85,33.85]),r.uniform(-25,33)),(r.uniform(-33,33),33.75),(r.uniform(-60,60),36.2),(r.choice([-1,1])*r.uniform(35.5,44),r.uniform(-24,30)))[k]; ot(h,x+r.normal(0,.10),z+r.normal(0,.10),r.uniform(.2,.6))
    for x,z,w,yw in ((-30,30,4.5,0),(-16,27,4,60),(3,30.5,4.5,20),(16,28,4,130),(29,20,4,200),(-28,12,4,80),(-4,6,3.8,10),(12,-3,3.8,300),(-15,-13,3.8,45),(27,-6,4,90),(0,19,3.8,170)): iz(h,'yaprak',x,z,w,w*.86,yw)
    for x,z,w,yw in ((-2.6,11.5,3.4,20),(5.6,7.0,3.2,140),(-9,16.8,3.2,260),(15.6,2.0,3.4,70),(-16,3.6,3.2,330),(19,-11,3.2,10),(-3,-4,3.2,60),(8.6,16.4,3.2,200),(-22,25,3.6,110),(24,24.5,3.6,15),(1,-13,3.2,280),(-27,-3,3.2,150)): iz(h,'cop',x,z,w,w*.86,yw)
    for x,z,w,l,yw,a in ((-7,24,2.8,2.6,0,'yag0'),(5.8,-15.4,2.4,2.2,40,'yag0'),(0,3.4,2.4,2.,100,'yag1'),(12,6.6,2.6,2.2,20,'yag0'),(-14,-2,2.8,2.4,60,'yag0'),(4,13,2.2,1.8,0,'yag1'),(-19,10.4,2.6,2.2,0,'yag0'),(18,6,6.4,6.,0,'is'),(-13.5,19.5,3.2,3.2,0,'is'),(13.5,19.5,3.2,3.2,40,'is'),(-27.4,-9.2,5.6,5.4,0,'is'),(-3.6,1.9,2.8,2.8,0,'is'),(8.4,-11.4,2.8,2.8,0,'is'),(2.6,-6.4,1.8,.9,30,'kan_iz'),(-4.6,9,1.9,.9,200,'kan_iz')): iz(h,a,x,z,w,l,yw)
    for x,z,l,yw in ((-1.,-10.,10,90),(2.6,24,10,84),(-15.6,24,10,10),(14,24.4,10,-6),(0,10,9,96),(-20,-20.6,10,3),(20,-20.6,10,182)): iz(h,'lastik_izi',x,z,l,3.4,yw)
    for x,z,l,yw,k in ((-6,12.8,5,30,0),(5,-3,5,110,1),(-17,-9.4,5,75,2),(14.4,12.8,4.6,160,0),(1,27.6,5.4,5,1),(-25.4,7.4,5,12,0),(26,5,5,-20,1),(-1.6,-17.4,5,40,2)): iz(h,f'catlak{k}',x,z,l,l*.30,yw)
    for x,z,k in ((2.8,1.0,0),(-8.4,-4.6,1),(15.2,15.4,0),(-17.4,14.2,1)): iz(h,f'rogar{k}',x,z,.9,.9,r.uniform(0,90),.006)
    for x,z,yw in ((-31.6,32,0),(31,31.6,40),(9.4,31.6,80)): iz(h,'karton',x,z,1.8,1.8,yw)
    # konteynerlere sprey yazılar
    for ad,c,yw,w,hh in (('yz_arinma',(-1.2,1.3,16.24),0,3.2,1.9),('yz_12',(22,1.3,13.76),180,2.6,1.1),('yz_kac',(-13.24,1.4,9.4),-90,2.2,1.4),('yz_x',(-7.8,1.2,1.24),0,.95,.95),('imza0',(8.4,1.2,4.24),0,2.6,1.3),('yz_gece',(-10,1.3,-6.95) if 0 else (-11.24,1.4,-10.),-90,3.4,.95),('yz_20',(24.24,1.4,2.),90,3.,.75),('imza2',(-21,1.2,16.76),180,2.4,1.2),('yz_x',(11.24,1.2,-9.0),90,1.,1.)): duvar_izi(h,ad,(c[0],G0+c[1],c[2]),w,hh,yw,.03)
    # yığınlar, aletler, sandalye, ağ altı
    X,Z=-28.6,24.6
    for sx,sz in ((-2.4,-1.7),(2.4,-1.7),(-2.4,1.9),(2.4,1.9)): h.ekle(cubuk((X+sx,G0,Z+sz),(X+sx,G0+2.75,Z+sz),.035,7),'celik'); engel(h,(X+sx,1.3,Z+sz),(.12,2.6,.12))
    ag_ort(h,((X-2.8,G0+2.72,Z-2.1),(X+2.8,G0+2.72,Z-2.1),(X+2.8,G0+2.72,Z+2.3),(X-2.8,G0+2.72,Z+2.3)),.30); h.nokta((X,G0+2.2,Z),(1.,.66,.34),1.5,6.)
    es2(h,'masa',X,Z+.6,180); engel(h,(X,.4,Z+.6),(2.,.8,.95)); es2(h,'cephane',X-.5,Z+.6,20,y=G0+.79); es2(h,'saglik',X+.4,Z+.65,10,y=G0+.79); es2(h,'sandalye',X+.2,Z-.6,15)
    for x,z,yw,q in ((-8.0,2.4,10,'kasa_k'),(4.0,4.9,-30,'kasa_s'),(10.2,8.2,40,'kasa_s'),(-13.6,5.4,0,'kasa_k'),(20.6,13.2,10,'kasa_k'),(-21,-12.4,30,'kasa_s'),(33.0,-9.0,88,'alet_araba'),(-33.0,-12,90,'alet_araba'),(33,12.2,-88,'el_araba'),(-33.2,5.,88,'el_araba'),(-32.8,22.,40,'toprak_torba'),(32.8,23.,-60,'toprak_torba'),(-33,-21,0,'fici'),(-32.4,-21.6,50,'fici'),(33,-20,0,'fici'),(32.9,1.8,20,'jant')): es2(h,q,x,z,yw)
    for i in range(7): es2(h,'cimento',32.7+.02*(i%2),19.6,90+(i%2)*4-2,G0+.02+.17*i)
    engel(h,(32.7,.6,19.6),(.8,1.2,.6)); engel(h,(33.,.45,-9.),(.8,.9,1.3)); engel(h,(-33.,.45,-12.),(.8,.9,1.3))
    for x,z,yw,e in ((-9.4,12.2,150,28),(15.4,-13.4,-60,28),(-15.6,-4.2,60,24),(9.2,24.6,200,30)): saha_lambasi(h,x,z,yw,e); engel(h,(x,.9,z),(.5,1.8,.5))
    bez(h,'pankart2',(-4.4,G0+5.6,15.),(-10.8,G0+5.6,9.),1.2,.2); bez(h,'pankart',(-7.6,G0+6.4,-26.2),(7.6,G0+6.4,-26.2),1.25,.25)
    for s in (-1,1): h.ekle(cubuk((s*7.7,G0,-26.2),(s*7.7,G0+6.5,-26.2),.06,8),'celik'); engel(h,(s*7.7,2,-26.2),(.2,4,.2))
    neon(h,'n_acik',(-24,G0+4.6,38.7),1.6,.75,180,(.15,1.,.55),2.2,8); neon(h,'n_tekel',(24,G0+4.4,38.7),2.6,.95,180,(.25,.45,1.),3.4,11); neon(h,'n_otel',(-3.2,G0+9.,44.),1.7,5.6,180,(1,.16,.09),6.,16,1.4)
    # ağ yığını ve şamandıra ışıkları: suya kırmızı/yeşil kılavuz
    for x,c,ad in ((-31,(1,.10,.07),'kirmizi_isik'),(31,(.12,1.,.45),'yesil_isik')): h.ekle(kat(silindir((x,G0,-26.3),.14,3.4,8,.09)),'celik'); h.renkli(ad,silindir((x,G0+3.4,-26.3),.13,.30,10)); h.nokta((x,G0+3.6,-25.7),c,3.2,11.,'A')
AY=((-52,-28),(.15,.21,.36)); FOV=52
def kur():
    h=Harita('liman'); h.engel=[]; rihtim(h)
    yz_=[('depo1',2.2,.5),None,('gumruk',2.6,.55),None,('depo2',2.2,.5)]
    for i,(x,z,yw,r,k) in enumerate(CONT):
        for l in range(k): konteyner(h,x,l*2.61,z,yw+(0 if l==0 else h.rng.uniform(-.8,.8)),RENK[(r+l)%4],yz_[(i+l)%5])
    for s in (-1,1): vinc(h,18*s); direk(h,18*s+s*8,7,[(-50,180+s*40)],c=(1.,.80,.54),e=58,a=42); direk(h,18*s,-24,[(-48,180-s*24)],c=(.84,.93,1.),e=52,a=44)
    for i,(x,z) in enumerate(((-18,-6),(18,-6),(4,22))): pano(h,i,x,z)
    for x in (-5.8,5.8):
        for z in (-20,8):
            for s in (-.84,.84): h.esya('bariyer' if s<0 else 'bariyer2',x+s,z,h.rng.uniform(-2,2)+(180 if s<0 else 0),olc=1.08)
    for x,z in ((-13.5,19.5),(13.5,19.5),(-3.65,1.85),(8.4,-11.5)): h.nokta((x,1.35,z),(1.,.42,.12),6.,11.,'A',.35)
    h.nokta((18+1.2,1.5,6.6),(1.,.42,.12),9.,14.,'A',.5)
    for x,y,z,yw in ((-1,2.2,16.3,0),(-12+1.3,2.2,9.5,90),(12-1.3,2.2,12,-90),(-6,2.2,1.32,0),(7,2.2,4.32,0),(-10+1.3,2.2,-10,90),(10-1.3,2.2,-10,-90)): aplik(h,x,y,z,yw)
    feribot(h); cevre_liman(h); esya_liman(h); susle_liman(h); h.gizli=[('/home/claude/reset-night/godot/assets/gercek/araclar/%s.glb'%a,arac_yer(x,z,y)) for a,x,z,y in ARACLAR_L]; return h
KAM=dict(oyun=((0,2.2,10.5),(0,2.0,-20)),guney=((0,2.2,2),(4,1.8,30)),bati=((6,2.2,-14),(-22,3,-4)),dogu=((-14,2.4,24),(20,2,0)),gemi=((-10,2.,-19),(8,5,-34)),vinc=((6,2,-8),(20,7,-22)))
if __name__=='__main__':
    import time; t=time.time(); h=kur(); print('üçgen',h.kac(),'parça',len(h.p),'ışık',len(h.isik),round(time.time()-t,1),'sn')
    if 'pisir' in sys.argv:
        import pickle,json,prob; q=28 if 'hizli' not in sys.argv else 12; ay=(euler(*AY[0]),AY[1],.03); KL='/home/claude/reset-night/godot/assets/gercek/harita/'
        pb=prob.Prob(-40,40,-40,40).pisir(h,64,GECE2,2,ay); prob.yaz_oyun(pb,KL+'liman_hacim'); print('hacim',round(time.time()-t,1),flush=True)
        json.dump(h.engel,open(KL+'liman_engel.json','w')); pisir(h,2048,q,3,GECE2,ay); pencere_yak(h); h.pano=dict(avlu=cubepano(h,(0,1.8,2),gok=GECE2)); pickle.dump(h,open('/home/claude/uret/liman.pkl','wb')); print('bitti',round(time.time()-t,1),flush=True)
        m=yaz(h,KL); dokular(KL+'dokular/',m); print('yazildi',round(time.time()-t,1))
    else:
        for k in sys.argv[1:]: bak(h,*KAM[k],72,(960,432),8,3.).save(f'/home/claude/l_{k}.jpg',quality=90); print(k,round(time.time()-t,1))
