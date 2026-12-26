"""Bütün kişileri üretir: python3 -I kisi_uret.py [ad...]  -> /home/claude/uret/kisiler/*.glb + önizleme"""
import sys,os;sys.path.insert(0,'/home/claude/at')
import kisi,numpy as np,glt
from PIL import Image,ImageDraw,ImageFont,ImageFilter
from concurrent.futures import ProcessPoolExecutor
RB='/home/claude/sk/microsoft_Microsoft-Rocketbox/Assets/Avatars/'; SK='/home/claude/sk/'; CIK='/home/claude/uret/kisiler/'; os.makedirs(CIK,exist_ok=True)
FONT='/home/claude/reset-night/godot/assets/fonts/BarlowCondensed-SemiBold.ttf'
rng=np.random.default_rng(20)
def gurultu(h,w,olc,tohum):
    r=np.random.default_rng(tohum); o=np.zeros((h,w)); 
    for k,a in ((olc,.6),(olc*2,.3),(olc*4,.15)): o+=a*np.asarray(Image.fromarray((r.random((max(2,h*k//1024),max(2,w*k//1024)))*255).astype(np.uint8)).resize((w,h),Image.BICUBIC)).astype(float)/255
    return (o-o.min())/(o.max()-o.min())
def ton(carp=(1,1,1),sat=1.,kir=.25,tohum=3,ust=None):
    """kumaş: renk çarpanı + doygunluk + düzensiz kir"""
    def f(im):
        a=np.asarray(im).astype(float)/255; g=a.mean(2,keepdims=True); a=g+(a-g)*sat; a=a*np.array(carp); n=gurultu(*a.shape[:2],9,tohum)[...,None]; n2=gurultu(*a.shape[:2],60,tohum+1)[...,None]
        a=a*(1-kir*np.clip(n*1.5-.35,0,1))*(.93+.14*n2); return Image.fromarray((np.clip(a,0,1)*255).astype(np.uint8))
    return f
def polis(yol):
    im=Image.open(yol).convert('RGB'); k=2048/667.
    for (x0,y0,x1,y1,rot) in ((290,286,345,309,0),(79,348,121,367,0),(550,346,591,366,0),(337,556,384,646,-90)):
        b=tuple(int(v*k) for v in (x0,y0,x1,y1)); c=im.crop(b); a=np.asarray(c).astype(float); m=a.mean(2)>85; m=np.asarray(Image.fromarray((m*255).astype(np.uint8)).filter(ImageFilter.MaxFilter(9)))>0; med=np.median(a[~m],0) if (~m).any() else a.mean((0,1)); a[m]=med+np.random.default_rng(1).normal(0,3,(int(m.sum()),1)); c=Image.fromarray(np.clip(a,0,255).astype(np.uint8)); w,h=c.size
        L=(h,w) if rot else (w,h); t=Image.new('L',L,0); d=ImageDraw.Draw(t); s=int(L[1]*.86); ft=ImageFont.truetype(FONT,s); bb=d.textbbox((0,0),'POLİS',font=ft)
        while bb[2]-bb[0]>L[0]*.92: s-=1; ft=ImageFont.truetype(FONT,s); bb=d.textbbox((0,0),'POLİS',font=ft)
        d.text(((L[0]-bb[2]-bb[0])/2,(L[1]-bb[3]-bb[1])/2),'POLİS',font=ft,fill=235)
        if rot: t=t.rotate(rot,expand=True)
        c.paste((225,228,230),(0,0),t); im.paste(c,b[:2])
    return im
def kamuflaj(im,guc=.55,tohum=31,seffaf=.0):
    """ten rengi parçaları kumaş yeşiline çevirir, üstüne kendi üretimimiz benekli desen basar"""
    a=np.asarray(im).astype(float)/255; h,w=a.shape[:2]; g=a@[.3,.59,.11]; sar=(a[...,0]-a[...,2])/np.maximum(a.max(-1),.05); m=np.clip((sar-.30)*7,0,1)*np.clip((g-.30)*9,0,1); m=np.asarray(Image.fromarray((m*255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(2))).astype(float)/255
    a=a*(1-m[...,None])+(g*.66)[...,None]*np.array([1.02,1.06,.90])*m[...,None]; g=a.mean(-1,keepdims=True)
    n=gurultu(h,w,16,tohum); n2=gurultu(h,w,30,tohum+4); n3=gurultu(h,w,70,tohum+9); q=n*.65+n2*.35
    ren=np.zeros((h,w,3))+[1.02,1.05,.92]; ren[q>.56]=[.62,.60,.50]; ren[(q<.40)]=[1.28,1.20,.96]; ren[(n2*.6+n3*.4)>.64]=[.42,.43,.40]; ren=np.stack([np.asarray(Image.fromarray((ren[...,i]*150).clip(0,255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.4))).astype(float)/150 for i in range(3)],-1)
    return Image.fromarray((np.clip(a*(1-guc+guc*ren)*1.12,0,1)*255).astype(np.uint8))
def rb(ad,tur='Adults',**o): return dict(rb=f'{RB}{tur}/{ad}/Export/{ad}.fbx',**o)
KISI={
 'survivor':dict(glb=SK+'soda0704_ZSodaG/assets/characters/tactical_b/scene.gltf',olcek=1.8/2.0265e6,kaydir={'HeadphonesT':(0,-.218,0)},yer={'Mil_Suit_R5':(0,0,1024,1024),'Mil_Suit_R5_Head':(1024,0,512,512),'GreenCap':(1536,0,512,512),'Mil_Suit_Pads__R5':(1024,512,512,512),'Mil_Suit_R5_Puches':(1536,512,512,512),'Mil_Suit_R5__Plate':(0,1024,1024,1024),'HeadphonesT':(1024,1024,512,512)},sz=(2048,2048),uc=15000,silah='rifle',renk={'Mil_Suit_R5':kamuflaj}),
 'swat':dict(glb=SK+'hugobertagna_bismilshot/jeu/assets/persos/swat.glb',yer={'swat_corps':(0,0,2048,1024),'swat_bras':(0,1024,1024,512)},sz=(2048,1536),uc=11000,silah='rifle'),
 'defender_f':rb('Police_Female_01','Professions',atla=('pistol','shotgun','machinegun'),yer={'m157_body':(0,0,1024,1024),'m157_head':(1024,0,512,512),'m157_helmet':(1536,0,512,512),'m157_equipment':(1024,512,512,512)},sz=(2048,1024),uc=9000,saydam='m157_opacity',polis='m157_body',silah='pistol'),
 'raider_punk':rb('Male_Adult_18',yer={'m023_body':(0,0,1024,1024),'m023_head':(1024,0,1024,1024)},sz=(2048,1024),renk={'m023_body':ton((.62,.63,.66),.4,.4,3),'m023_head':ton((.95,.95,.95),.9,.15,4)},silah='bat'),
 'raider_worker':rb('Construction_Male_05','Professions',yer=None,sz=(2048,1024),renk={'body':ton((.8,.85,.92),.62,.5,5)},silah='bat'),
 'raider_casual':rb('Male_Adult_20',yer=None,sz=(2048,1024),renk={'body':ton((1.35,1.25,1.05),.8,.4,6)},silah='bat'),
 'raider_punk_f':rb('Female_Adult_04',yer=None,sz=(2048,1024),renk={'body':ton((1.05,.95,.9),.85,.35,7)},silah='bat'),
 'raider_leather':rb('Male_Adult_04',yer=None,sz=(2048,1024),renk={'body':ton((1.25,1.22,1.2),.3,.35,8)},silah='shotgun'),
 'raider_denim':rb('Male_Adult_12',yer=None,sz=(2048,1024),renk={'body':ton((.95,.98,1.02),.75,.4,9)},silah='bottle'),
 'boss_suit':rb('Business_Male_01','Professions',yer=None,sz=(2048,1024),renk={'body':ton((1.35,1.35,1.4),.9,.12,10)},silah='shotgun'),
}
def kur(ad):
    c=KISI[ad]; sf=None
    if 'rb' in c:
        k=kisi.rocket(c['rb'],c.get('atla',()))
        if c.get('saydam'): sf=[y for y in k.yuz if c['saydam'] in y['ad']]; k.yuz=[y for y in k.yuz if c['saydam'] not in y['ad']]
        yer=c['yer']
        sac=[y for y in k.yuz if 'opacity' in y['ad']]; k.yuz=[y for y in k.yuz if 'opacity' not in y['ad']]
        if yer is None:
            yer={}; dg=[y['ad'] for y in k.yuz if 'body' not in y['ad'] and 'head' not in y['ad']]
            for y in k.yuz: yer[y['ad']]=(0,0,1024,1024) if 'body' in y['ad'] else ((1024,0,1024,512 if dg else 1024) if 'head' in y['ad'] else (1024+512*(dg.index(y['ad'])%2),512,512 if len(dg)>1 else 1024,512))
        for y in k.yuz:
            for a,f in (c.get('renk') or {}).items():
                if a in y['ad']: y['renk']=f
            if c.get('polis')==y['ad']: y['alb']=polis(y['alb'])
            y['kaba']=.95; y['parla']=.75
    else:
        k=kisi.glbden(c['glb'],c.get('olcek',1.),kaydir=c.get('kaydir',{})); yer=c['yer']
        for y in k.yuz:
            if y['ad'] in (c.get('renk') or {}): y['renk']=c['renk'][y['ad']]
    kisi.oturt(k); m,A,N,O=kisi.atlas(k,*c['sz'],yer); n0=len(m['I'])//3
    if c.get('uc') and n0>c['uc']:
        bas=k.eklem['neck_01'][1]; m=kisi.sade(m,c['uc'],1+1.2*(m['P'][:,1]>bas))
    yz=[(m,dict(ad='kisi',alb=A,nor=N,orm=O))]
    if 'rb' in c and sac:
        y=sac[0]; im=Image.open(y['alb']).convert('RGBA'); a=np.asarray(im).astype(float); print(ad,'sac',len(y['I'])//3,im.size,a[...,3].min(),a[...,3].max()); f=c.get('renk',{}).get('sac'); 
        if f: im=Image.merge('RGBA',(*f(im.convert('RGB')).split(),im.split()[3]))
        yz.append((dict(P=y['P'],N=y['N'],U=y['U'],W=y['W'],I=y['I']),dict(ad='sac',alb=im.resize((512,512),Image.LANCZOS),kaba=.8,kesik=True,cift=True)))
    if sf:
        y=sf[0]; yz.append((dict(P=y['P'],N=y['N'],U=y['U'],W=y['W'],I=y['I']),dict(ad='cam',renk=[.55,.62,.66,.28],kaba=.08,metal=0.,saydam=True,cift=True)))
    return k,yz,n0
def uret(ad):
    k,yz,n0=kur(ad); kisi.yaz(k,yz,CIK+ad+'.glb'); r=[]
    for a,t,y in (('idle-a',.3,.45),({'bat':'walk','rifle':'rifle-walk','shotgun':'rifle-walk','pistol':'pistol-walk','bottle':'walk'}[KISI[ad]['silah']],.3,2.7)):
        kl,T=kisi.klip(a); r.append(kisi.sahnele(k,yz,kl,T*t,y,(260,420),12))
    b=k.q['head'][1]+.06; kl,T=kisi.klip('idle-a'); r.append(kisi.sahnele(k,yz,kl,.2,.3,(260,420),14,14,2.2,b-.08))
    return ad,r,n0,sum(len(m['I'])//3 for m,_ in yz),k.tas,k.q['pelvis'][1],os.path.getsize(CIK+ad+'.glb')
if __name__=='__main__':
    ads=sys.argv[1:] or list(KISI)
    with ProcessPoolExecutor(4) as p: R=list(p.map(uret,ads))
    w=5; S=Image.new('RGB',(780*2 if len(R)>1 else 780,424*((len(R)+1)//2)))
    for i,(ad,r,n0,n1,ts,pel,by) in enumerate(R):
        for j,im in enumerate(r): S.paste(im,(780*(i%2)+260*j,424*(i//2)))
        ImageDraw.Draw(S).text((780*(i%2)+4,424*(i//2)+4),f'{ad} {n0}->{n1} tas{ts} kalca{pel:.3f} {by//1024}KB',fill=(255,255,0))
    S.save('/home/claude/kisiler.jpg',quality=90)
