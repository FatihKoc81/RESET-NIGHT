"""Hareketli/kurulabilir eşyalar -> assets/gercek/parcalar/*.glb (ortak dokular: ../harita/dokular)"""
import sys;sys.path.insert(0,'/home/claude/at')
from yapi import *; from harita import _ic; import cc0,glob
DP='/home/claude/reset-night/godot/assets/gercek/parcalar/'
class Yaz:
    def __init__(s): s.w=glt.W(); s.t={}; s.m={}
    def doku(s,u):
        if u not in s.t: s.w.j['images'].append(dict(uri='../harita/dokular/'+u,name=u.split('.')[0])); s.w.j['textures'].append(dict(sampler=0,source=len(s.w.j['images'])-1)); s.t[u]=len(s.w.j['textures'])-1
        return s.t[u]
    def mal(s,ad,isik=None):
        k=(ad,str(isik))
        if k in s.m: return s.m[k]
        if isik: m=dict(name='isik',pbrMetallicRoughness=dict(baseColorFactor=[*isik,1],metallicFactor=0,roughnessFactor=.4),emissiveFactor=list(isik),extensions={'KHR_materials_emissive_strength':dict(emissiveStrength=5.)}); s.w.j['extensionsUsed']=['KHR_materials_emissive_strength']
        else:
            m=dict(name=ad,pbrMetallicRoughness=dict(baseColorTexture=dict(index=s.doku(f'{ad}_alb.jpg')),metallicFactor=0,roughnessFactor=.75 if ad=='yazi' else 1.))
            if ad!='yazi': m['pbrMetallicRoughness']['metallicRoughnessTexture']=dict(index=s.doku(f'{ad}_orm.jpg')); m['normalTexture']=dict(index=s.doku(f'{ad}_nor.jpg'))
        s.w.j['materials'].append(m); s.m[k]=len(s.w.j['materials'])-1; return s.m[k]
    def dugum(s,ad,parcalar,t=(0,0,0),cocuk=()):
        """parcalar: [(g,malzeme,uvk/None,isik)]"""
        gr={}
        for g,mat,uvk,isik in parcalar:
            P,N,U,I=g; U=np.array(U,float)
            if uvk is not None: lo,hi=U.min(0),U.max(0); U=(U-lo)/np.maximum(hi-lo,1e-9); U=np.array(uvk[:2])+U*(np.array(uvk[2:])-uvk[:2])
            elif 'ol' in kap.K.get(mat,{}): U=U/kap.K[mat]['ol']
            gr.setdefault(s.mal(mat,isik),[]).append((P,N,U,I))
        V=[(k,kat(*v)) for k,v in gr.items()]; sc=sahne.Scene(); m0=sc.mat(dict(col=[.5,.5,.5,1],rough=1.,metal=0.))
        for k,g in V: sc.add(*g,m0)
        lo=min(g[0][:,1].min() for _,g in V); sahne.ground(sc,lo-.01,6,(.4,.4,.4)); pr=[]
        for k,g in V: o=sc.bake(g[0]+g[1]*.01,g[1],96,1,'ao',.9)[:,0]; C=np.repeat(np.clip(.25+.75*o,0,1)[:,None],4,1); C[:,3]=1; pr.append(s.w.prim(*g,k,C=C))
        s.w.j['meshes'].append(dict(name=ad,primitives=pr)); s.w.j['nodes'].append(dict(name=ad,mesh=len(s.w.j['meshes'])-1,translation=[float(x) for x in t])); i=len(s.w.j['nodes'])-1
        if cocuk: s.w.j['nodes'][i]['children']=list(cocuk)
        return i
    def kaydet(s,ad,kok): s.w.j['scenes'][0]['nodes']=list(kok); os.makedirs(DP,exist_ok=True); s.w.save(DP+ad+'.glb'); print(ad,sum(s.w.j['accessors'][p['indices']]['count']//3 for m in s.w.j['meshes'] for p in m['primitives']),end=' | ')
E_=lambda k,x=0,y=0,z=0,yaw=0,olc=1.: (don(esya.al(k),(x,y,z),R(yaw),olc),'esya',None,None)
Yz=lambda g,ad: (g,'yazi',_ic(kap.yz(ad)),None)
C_=lambda g,m='celik': (g,m,None,None)
def torba_g(x,y,z,yaw,r):
    P,N,U,I=torba_agi(); q=R(yaw+r.uniform(-4,4),r.uniform(-3,3),r.uniform(-3,3)); return (P*[r.uniform(.95,1.05),1,1]@q.T+[x,y,z],N@q.T,U+r.uniform(0,3,2),I),'kum',None,None
def hepsi():
    r=np.random.default_rng(3)
    y=Yaz(); g=don(silindir((0,0,0),.34,.52,20,.30,(1,0)),(0,0,-.10),R(0,90)); ic=don(silindir((0,0,0),.30,.02,20,kapak=(0,1)),(0,0,.40),R(0,90)); y.kaydet('projektor',[y.dugum('projektor',[C_(don(g,(0,0,0),R(180))),C_(don(kat(kutu((-.38,-.12,.0),(.05,.62,.10)),kutu((.38,-.12,0),(.05,.62,.10)),kutu((0,-.44,0),(.82,.06,.12)),silindir((0,-.62,0),.10,.18,10)),(0,0,-.05))),(don(ic,(0,0,0),R(180)),'yazi',None,(.92,.96,1.)),C_(don(kat(*[kutu((-.2+i*.1,0,0),(.014,.6,.03)) for i in range(5)]),(0,0,-.43)))])])
    # ikmal sandığı: kapağı ayrı
    d=cc0.klasor('wooden_military_crate'); g=glt.G(glob.glob(d+'/*.gltf')[0]); x0,y0,s=esya._Y['sandik']; gv=[];kp=[]
    for nm,m,P,N,U,I,_,_ in g.parts(): I=glt.simplify(P,I,900 if 'lid' not in nm else 420); I,P,N,U=glt.compact(I,P,N,U); (kp if 'lid' in nm else gv).append((P*1.32,N,(np.clip(U,.004,.996)*s+[x0,y0])/esya.Q,I))
    k=kat(*kp); mn=np.array([0,k[0][:,1].min(),k[0][:,2].min()]); k=(k[0]-mn,*k[1:]); y=Yaz(); l=y.dugum('Kapak',[(k,'esya',None,None)],mn); y.kaydet('sandik',[y.dugum('Sandik',[(kat(*gv),'esya',None,None),E_('bidon',.98,0,-.12,70),E_('koli',-1.02,0,.02,14,1.05)],cocuk=[l])])
    y=Yaz(); T=[]
    for sira in range(4):
        n=4 if sira%2==0 else 3
        for i in range(n):
            for zz in ((-.14,.14) if sira<2 else (0,)): T.append(torba_g((i-(n-1)/2)*.76,.15+sira*.265,zz,0,r))
    y.kaydet('siper_torba',[y.dugum('siper_torba',T)])
    y=Yaz(); y.kaydet('siper_beton',[y.dugum('siper_beton',[E_('bariyer',-.80,0,0,1,1.06),E_('bariyer2',.80,0,0,181,1.06)])])
    # taret: üç ayak + döner kafa
    y=Yaz(); ay=[]
    for a in (0,120,240): q=R(a); ay+=[cubuk((0,.86,0),q@np.array([0,.03,.62]),.026,8),cubuk((0,.42,0),q@np.array([0,.30,.42]),.012,6),don(kutu((0,.02,0),(.16,.04,.22),pah=.008),q@np.array([0,0,.62]),q)]
    ay+=[silindir((0,.38,0),.05,.56,12),silindir((0,.92,0),.13,.06,16)]
    kf=[kutu((0,.06,.02),(.24,.20,.52),pah=.02),kutu((0,.17,.06),(.10,.05,.36),pah=.01),kutu((.19,.02,.05),(.15,.20,.26),pah=.015),silindir((0,-.09,0),.07,.08,12),don(silindir((0,0,0),.022,.62,10),(0,.07,-.22),R(0,-90)),don(silindir((0,0,0),.036,.30,10),(0,.07,-.24),R(0,-90)),don(silindir((0,0,0),.032,.09,10),(0,.07,-.82),R(0,-90)),kutu((-.15,.06,-.12),(.07,.09,.16),pah=.01)]+[don(silindir((0,0,0),.040,.012,10),(0,.07,-.28-i*.045),R(0,-90)) for i in range(5)]
    l=y.dugum('Kafa',[C_(kat(*kf)),(don(silindir((0,0,0),.028,.01,10),(-.15,.06,-.20),R(0,-90)),'yazi',None,(.5,.8,1.))],(0,1.05,0)); y.kaydet('taret',[y.dugum('Ayak',[C_(kat(*ay))],cocuk=[l])])
    # büyük jeneratör (görev): kızak, gövde, ızgaralar, egzoz, pano
    y=Yaz(); gv=[kutu((0,.92,0),(2.7,1.36,1.22),pah=.03),kutu((0,1.65,0),(2.8,.07,1.32),pah=.015)]; kz=[kutu((0,.10,s*.52),(3.0,.18,.16),pah=.02) for s in (-1,1)]+[kutu((x,.10,0),(.14,.14,1.0)) for x in (-1.3,0,1.3)]; iz=[kutu((-1.05+i*.10,.95,.625),(.045,.90,.03)) for i in range(9)]+[don(kutu((0,0,0),(.02,.045,1.0)),(1.36,.55+i*.10,0)) for i in range(9)]
    eg=[silindir((.95,1.68,-.3),.055,.50,10),silindir((.95,2.12,-.3),.075,.10,10),boru([(.95,1.7,-.3),(.6,1.72,-.3),(.25,1.72,-.3)],.05,8),silindir((-.9,1.68,.2),.10,.05,12)]; pn=[kutu((.75,1.12,.62),(.86,.62,.06),pah=.01)]+[cubuk((x,.45,.63),(x,1.35,.63),.012,6) for x in (-.02,.10)]
    y.kaydet('jenerator',[y.dugum('jenerator',[(kat(*gv),'govde_boya',None,None),C_(kat(*kz,*iz,*eg)),C_(kat(*pn),'sac'),(dort((.42,1.36,.652),(.80,1.36,.652),(.80,1.10,.652),(.42,1.10,.652)),'yazi',kap.yz('ekran'),None),(dort((-1.2,.42,.618),(.2,.42,.618),(.2,.28,.618),(-1.2,.28,.618)),'yazi',kap.yz('ikaz'),None),Yz(kutu((1.04,1.28,.655),(.07,.07,.03)),'kirmizi'),Yz(kutu((1.04,1.14,.655),(.07,.07,.03)),'sari'),E_('bidon',-1.75,0,.25,40),E_('bidon',-1.72,0,-.15,110)])])
    # ahşap barikat (3 x 1.5)
    y=Yaz(); T=[]
    for i,(yy,rr) in enumerate(((.22,-2),(.55,3),(.88,-4),(1.22,2))): T.append(don(kutu((0,0,0),(3.0+r.uniform(-.2,.2),.20,.045),pah=.006,u0=i*.7),(r.uniform(-.06,.06),yy,.07+.012*i),R(0,0,rr)))
    for x in (-1.15,0,1.15): T+=[don(kutu((0,.72,0),(.12,1.5,.09),pah=.006),(x,0,0),R(0,r.uniform(-3,3),r.uniform(-4,4))),cubuk((x,1.1,-.02),(x,.03,-.62),.045,4)]
    T.append(don(kutu((0,0,0),(3.1,.18,.045),pah=.006),(0,.72,.13),R(0,0,24))); y.kaydet('barikat',[y.dugum('barikat',[C_(kat(*T),'ahsap')])])
    y=Yaz(); a=esya.al('varil'); y.kaydet('varil',[y.dugum('varil',[E_('varil',0,0,0,0,1.12)])])
    dokular('/home/claude/reset-night/godot/assets/gercek/harita/dokular/',['sac','govde_boya','celik','ahsap','kum','esya','yazi'])
if __name__=='__main__': hepsi(); print()
