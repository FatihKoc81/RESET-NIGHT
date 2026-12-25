"""Küçük eşyalar: Poly Haven modelleri (CC0) sadeleştirilir, dokuları 2048 tek atlasta toplanır. al(ad) -> P,N,U(atlas),I"""
import sys,os;sys.path.insert(0,'/home/claude/at')
import cc0,glt,glob,json,numpy as np
from PIL import Image
D='/home/claude/uret/esya/'; Q=2048
# ad: (kaynak, içeren, dışlanan, üçgen, atlas kare px)
L=dict(
 sandik=('wooden_military_crate','','',900,512), sandik_eski=('old_military_crate','_a','_b',900,512), sandik_tahta=('wooden_crate_02','','',600,384),
 varil=('Barrel_01','','',420,384), varil2=('Barrel_02','','',420,384), bidon=('metal_jerrycan_green','','',420,256), tup=('propane_tank','','',420,256),
 cop=('metal_trash_can','rust','',560,256), torba_cop=('trashbag','','',360,256), koli=('cardboard_box_01','','',420,256),
 bariyer=('concrete_road_barrier','','_02',620,512), bariyer2=('concrete_road_barrier_02','','',560,512), klima=('exterior_aircon_unit','exterior_aircon_unit','rusted',620,384),
 jenerator=('portable_generator','portable_generator','',1100,384), pano=('utility_box_02','','',420,384), pano2=('utility_box_01','','',380,256), sigorta=('power_box_01','box','door',420,256),
 kamera=('security_camera_01','','',420,256), musluk=('fire_hydrant','','aged',700,256), varil_soba=('barrel_stove','','',420,384), lastik=('old_tyre','','',360,256), ortulu=('covered_car','','',2200,512),
 simit=('lifebuoy','','',420,256), samandira=('ocean_buoy','','',900,256), tv=('Television_01','','',420,256))
def yer():
    """raf yerleşimi"""
    x=y=h=0; r={}
    for k in sorted(L,key=lambda k:-L[k][4]):
        s=L[k][4]
        if x+s>Q: x=0;y+=h;h=0
        r[k]=(x,y,s); x+=s; h=max(h,s)
    assert y+h<=Q,(y+h); return r
def hazirla(k):
    a,ic,dis,n,s=L[k]; d=cc0.klasor(a); g=glt.G(glob.glob(d+'/*.gltf')[0]); ms=g.mats(); Ps=[];Ns=[];Us=[];Is=[];b=0;mi=None
    for nm,m,P,N,U,I,_,_ in g.parts():
        if (ic and ic not in nm) or (dis and dis in nm) or ms[m]['mode']=='BLEND' or 'accessories' in ms[m]['name']: continue
        if mi is None: mi=m
        if m!=mi and k!='klima': continue
        Ps.append(P);Ns.append(N);Us.append(U);Is.append(I+b);b+=len(P)
    P,N,U,I=map(np.concatenate,(Ps,Ns,Us,Is)); I=glt.simplify(P,I,n); I,P,N,U=glt.compact(I,P,N,U); lo,hi=P.min(0),P.max(0); P=P-[(lo[0]+hi[0])/2,lo[1],(lo[2]+hi[2])/2]; m=ms[mi]
    np.savez(D+k+'.npz',P=P,N=N,U=np.clip(U,0,1),I=I); A=m['alb'].convert('RGB').resize((s,s),Image.LANCZOS); A.save(D+k+'_a.png'); (m['nor'].convert('RGB') if m['nor'] else Image.new('RGB',(8,8),(128,128,255))).resize((s,s),Image.LANCZOS).save(D+k+'_n.png')
    mr=np.asarray((m['mr'].convert('RGB') if m['mr'] else Image.new('RGB',(8,8),(255,int(m['rough']*255),0))).resize((s,s),Image.LANCZOS)).copy(); ao=m['ao']; mr[...,0]=np.asarray(ao.convert('RGB').resize((s,s)))[...,0] if ao else 255; Image.fromarray(mr).save(D+k+'_o.png'); return k,len(I)//3
_Y=yer(); _c={}
def al(k):
    if k not in _c:
        z=np.load(D+k+'.npz'); x,y,s=_Y[k]; _c[k]=(z['P'],z['N'],(np.clip(z['U'],.004,.996)*s+[x,y])/Q,z['I'])
    return _c[k]
def atlas():
    A,N,O=Image.new('RGB',(Q,Q),(90,90,90)),Image.new('RGB',(Q,Q),(128,128,255)),Image.new('RGB',(Q,Q),(255,200,0))
    for k,(x,y,s) in _Y.items():
        for im,e in ((A,'a'),(N,'n'),(O,'o')): im.paste(Image.open(D+f'{k}_{e}.png'),(x,y))
    return A,N,O
if __name__=='__main__':
    from concurrent.futures import ThreadPoolExecutor
    ks=[k for k in L if not os.path.exists(D+k+'_o.png')] if 'hep' not in sys.argv else list(L)
    import multiprocessing as mp
    with mp.get_context('fork').Pool(4) as p:
        for r in p.imap_unordered(hazirla,ks): print(*r,end=' | ')
    atlas()[0].resize((1024,1024)).save('/home/claude/esya.jpg')
