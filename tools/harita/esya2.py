"""İkinci eşya atlası (1.30.0): saha lambaları, cephane, kasalar, masa, sandalye, yangın merdiveni. Kaynak Poly Haven (CC0). al(ad) -> P,N,U(atlas),I"""
import sys,os;sys.path.insert(0,'/home/claude/at')
import cc0,glt,glob,numpy as np
from PIL import Image
D='/home/claude/uret/esya2/'; Q=2048
# ad: (kaynak, içeren parça adları, dışlanan, üçgen, atlas px, malzeme no)
L=dict(
 lamba_ayak=('flood_lights','standing_double_a',('cable',),1300,384,None), lamba_yer=('flood_lights','floor_double_a',(),700,0,None),
 cephane=('ammo_box','',(),300,256,None), kasa_k=('plastic_crate_01','',(),420,256,None), kasa_s=('plastic_crate_02','',(),420,256,None),
 cimento=('cement_bag','',(),220,256,None), saglik=('medical_box','',(),420,256,None), el_araba=('hand_truck','',(),620,256,None),
 alet=('metal_toolbox','',(),520,256,None), alet_araba=('tool_cart','',(),900,384,None), sandalye=('plastic_monobloc_chair_01','',(),520,256,None),
 masa_dis=('outdoor_table_chair_set_01','table',('chair_0',),420,256,1), sandalye_dis=('outdoor_table_chair_set_01','chair_01',(),480,256,0),
 saksi=('planter_box_01','',(),260,256,None), jant=('rusted_wheel_rim_01','',(),380,256,None), fici=('barrel_03','',(),420,384,None),
 toprak_torba=('compost_bags','leaning',(),360,256,None), balyoz=('sledgehammer_01','',(),260,128,None), masa=('metal_office_desk','',(),520,384,None),
 karyola=('old_bed_frame','',(),900,256,None), teneke=('can_rusted','',(),160,128,None), beyaz_bidon=('plastic_bottle_gallon','',(),320,128,None),
 yangin_ust=('modular_fire_escape','railing_middle',('platform',),700,0,0), yangin_merdiven=('modular_fire_escape','stairs',(),1100,384,0), yangin_plat=('modular_fire_escape','platform_middle',(),500,256,1),
 bank=('painted_wooden_bench','',(),360,256,None), levye=('crowbar_01','',(),160,128,None))
ORT={'lamba_yer':'lamba_ayak','yangin_ust':'yangin_merdiven'}   # aynı dokuyu paylaşır
def yer():
    x=y=h=0;r={}
    for k in sorted((k for k in L if L[k][4]),key=lambda k:-L[k][4]):
        s=L[k][4]
        if x+s>Q: x=0;y+=h;h=0
        r[k]=(x,y,s);x+=s;h=max(h,s)
    assert y+h<=Q,(y+h); [r.__setitem__(a,r[b]) for a,b in ORT.items()]; return r
def hazirla(k):
    a,ic,dis,n,s,mno=L[k]; d=cc0.klasor(a); g=glt.G(glob.glob(d+'/*.gltf')[0]); ms=g.mats(); Ps=[];Ns=[];Us=[];Is=[];b=0;mi=None; cam=[]
    for nm,m,P,N,U,I,_,_ in g.parts():
        if (ic and ic not in nm) or any(x in nm for x in dis) or (mno is not None and m!=mno): continue
        if 'glass' in ms[m]['name']: continue
        if mi is None: mi=m
        if m!=mi: continue
        Ps.append(P);Ns.append(N);Us.append(U);Is.append(I+b);b+=len(P)
    P,N,U,I=map(np.concatenate,(Ps,Ns,Us,Is)); I=glt.simplify(P,I,n); I,P,N,U=glt.compact(I,P,N,U); lo,hi=P.min(0),P.max(0); P=P-[(lo[0]+hi[0])/2,lo[1],(lo[2]+hi[2])/2]; m=ms[mi]
    np.savez(D+k+'.npz',P=P,N=N,U=np.clip(U-np.floor(U.min(0)+1e-4),0,1),I=I)
    if s:
        m['alb'].convert('RGB').resize((s,s),Image.LANCZOS).save(D+k+'_a.png'); (m['nor'].convert('RGB') if m['nor'] else Image.new('RGB',(8,8),(128,128,255))).resize((s,s),Image.LANCZOS).save(D+k+'_n.png')
        mr=np.asarray((m['mr'].convert('RGB') if m['mr'] else Image.new('RGB',(8,8),(255,int(m['rough']*255),0))).resize((s,s),Image.LANCZOS)).copy(); ao=m['ao']; mr[...,0]=np.asarray(ao.convert('RGB').resize((s,s)))[...,0] if ao else 255; Image.fromarray(mr).save(D+k+'_o.png')
    return k,len(I)//3,(hi-lo).round(2).tolist()
_Y=yer(); _c={}
def al(k):
    if k not in _c:
        z=np.load(D+k+'.npz'); x,y,s=_Y[k]; _c[k]=(z['P'],z['N'],(np.clip(z['U'],.004,.996)*s+[x,y])/Q,z['I'])
    return _c[k]
def atlas():
    A,N,O=Image.new('RGB',(Q,Q),(90,90,90)),Image.new('RGB',(Q,Q),(128,128,255)),Image.new('RGB',(Q,Q),(255,200,0))
    for k,(x,y,s) in _Y.items():
        if k in ORT: continue
        for im,e in ((A,'a'),(N,'n'),(O,'o')): im.paste(Image.open(D+f'{k}_{e}.png'),(x,y))
    return A,N,O
if __name__=='__main__':
    ks=[k for k in L if not os.path.exists(D+k+'.npz')] if 'hep' not in sys.argv else list(L); import multiprocessing as mp
    with mp.get_context('fork').Pool(4) as p:
        for r in p.imap_unordered(hazirla,ks): print(*r,flush=True)
    atlas()[0].resize((1024,1024)).save('/home/claude/t3/esya2.jpg')
