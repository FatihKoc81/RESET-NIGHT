"""Harita kaplamaları. K: ad -> dict(a=CC0 adı, ol=metre/karo, renk=çarpan, doy=doygunluk, kaba=(çarpan,ekle), tur, px)"""
import sys,os;sys.path.insert(0,'/home/claude/at')
import cc0,esya,kisi_uret as ku,numpy as np
from PIL import Image,ImageDraw,ImageFont,ImageFilter
K=dict(
 asfalt=dict(a='asphalt_02',ol=3.0,renk=(.80,.80,.82),doy=.4,tur='zemin'),
 avlu=dict(a='Asphalt031',ol=2.2,renk=(.74,.75,.77),doy=.3,tur='zemin'),
 parke=dict(a='brick_pavement_02',ol=2.2,renk=(1.05,1.03,1.0),doy=.5,tur='zemin'),
 beton_zemin=dict(a='concrete_floor_worn_02',ol=3.4,renk=(1.0,1.06,1.16),doy=.18,tur='zemin'),
 beyaz_boya=dict(a='rusty_painted_metal',ol=4.5,renk=(1.55,1.62,1.62),doy=.12,tur='duvar'),
 turuncu_boya=dict(a='rusty_painted_metal',ol=3.2,renk=(1.35,.80,.42),doy=.55,tur='duvar'),
 siyah_boya=dict(a='rusty_painted_metal',ol=4.5,renk=(.13,.15,.19),doy=.2,tur='duvar'),
 sari_boya=dict(a='rusty_painted_metal',ol=3.2,renk=(1.65,1.18,.35),doy=.35,tur='duvar'),
 toprak=dict(a='tarred_gravel',ol=2.6,renk=(.75,.74,.72),doy=.45,tur='zemin'),
 beton=dict(a='concrete_wall_006',ol=3.0,renk=(1.75,1.78,1.85),doy=.35,tur='duvar'),
 beton_acik=dict(a='dirty_concrete',ol=3.0,renk=(.82,.82,.82),doy=.5,tur='duvar'),
 siva=dict(a='painted_plaster_wall',ol=3.4,renk=(.80,.78,.70),doy=.5,tur='duvar'),
 oluklu=dict(a='corrugated_iron_02',ol=2.4,renk=(1.0,1.05,.92),doy=.6,tur='duvar',metal=.0),
 sac=dict(a='green_metal_rust',ol=2.2,renk=(1.0,1.0,1.0),doy=.55,tur='duvar'),
 celik=dict(a='rusty_painted_metal',ol=2.6,renk=(.42,.50,.56),doy=.18,tur='duvar'),
 pas=dict(a='rusty_metal_04',ol=2.0,renk=(.75,.72,.70),doy=.7,tur='duvar'),
 izgara=dict(a='metal_grate_rusty',ol=1.0,renk=(.5,.55,.6),doy=.2,tur='duvar',px=512),
 kepenk=dict(a='painted_metal_shutter',ol=1.7,renk=(.75,.75,.76),doy=.5,tur='duvar',px=512),
 konteyner=dict(a='container_side',ol=3.0,renk=(1.55,1.35,1.75),doy=.0,tur='duvar'),
 ahsap=dict(a='brown_planks_03',ol=1.8,renk=(.8,.78,.75),doy=.6,tur='duvar',px=512),
 kum=dict(a='Fabric026',ol=.8,renk=(.62,.54,.40),doy=.15,tur='duvar',px=512,gri=1),
 tugla=dict(a='brick_wall_001',ol=2.4,renk=(.8,.8,.8),doy=.7,tur='duvar'),
 esya=dict(tur='esya'), yazi=dict(tur='yazi'), tel=dict(tur='tel'),
)
def _renk(im,k,sz):
    a=np.asarray(im.convert('RGB').resize((sz,sz),Image.LANCZOS)).astype(float)/255; L=a@[.3,.59,.11]; a=L[...,None]*(1-k.get('doy',1))+a*k.get('doy',1)
    if k.get('gri'): a=a/a.mean()*.5
    return Image.fromarray((np.clip(a*k.get('renk',(1,1,1)),0,1)*255).astype(np.uint8))
_b={}
def al(ad):
    """(alb,nor,orm) PIL"""
    if ad in _b: return _b[ad]
    k=K[ad]; sz=k.get('px',1024)
    if ad=='esya': r=esya.atlas()
    elif ad=='yazi': r=yazi_atlas()
    elif ad=='tel': r=tel_atlas()
    elif 'cephe' in k: r=k['cephe']()
    else:
        t=cc0.dok(k['a']); alb=_renk(t['alb'],k,sz); nor=(t['nor'] or Image.new('RGB',(8,8),(128,128,255))).convert('RGB').resize((sz,sz),Image.LANCZOS); ro=(t['rough'].convert('L') if t['rough'] is not None else Image.new('L',(8,8),200)).resize((sz//2,sz//2)); ao=(t['ao'].convert('L') if t['ao'] is not None else Image.new('L',(8,8),255)).resize((sz//2,sz//2)); r=(alb,nor,Image.merge('RGB',(ao,ro,Image.new('L',ro.size,0))))
    _b[ad]=r; return r
F=ku.FONT
def yaz(d,t,x,y,w,h,renk,ft=.8,font=F):
    s=int(h*ft)
    while True:
        f=ImageFont.truetype(font,s); b=d.textbbox((0,0),t,font=f)
        if b[2]-b[0]<w*.92 or s<8: break
        s-=2
    d.text((x+(w-b[0]-b[2])/2,y+(h-b[1]-b[3])/2),t,font=f,fill=renk)
YZ={}   # ad -> (x0,y0,x1,y1) 0..1
def _yazi_yap():
    Q=2048; A=Image.new('RGB',(Q,Q),(40,40,42)); E=Image.new('L',(Q,Q),0); dA,dE=ImageDraw.Draw(A),ImageDraw.Draw(E); st=dict(x=0,y=0,h=0)
    def yer(ad,w,h):
        if st['x']+w>Q: st['x']=0; st['y']+=st['h']+4; st['h']=0
        x,y=st['x'],st['y']; st['x']+=w+4; st['h']=max(st['h'],h); assert y+h<=Q,(ad,y); YZ[ad]=((x+1)/Q,(y+1)/Q,(x+w-1)/Q,(y+h-1)/Q); return x,y
    def kir(x,y,w,h,g=.25,t=1):
        a=np.asarray(A.crop((x,y,x+w,y+h))).astype(float); n=ku.gurultu(h,w,max(3,w//60),t)[...,None]; n2=ku.gurultu(h,w,max(6,w//12),t+3)[...,None]; A.paste(Image.fromarray(np.clip(a*(1-g*n)*(1-g*.6*n2),0,255).astype(np.uint8)),(x,y))
    def tabela(ad,t,w,h,zemin,renk,isik=0,alt=None,ft=.78):
        x,y=yer(ad,w,h); dA.rectangle((x,y,x+w-1,y+h-1),fill=zemin); dA.rectangle((x+3,y+3,x+w-4,y+h-4),outline=tuple(int(c*.6+60) for c in zemin),width=3)
        if alt: yaz(dA,t,x,y,w,int(h*.66),renk,ft); yaz(dA,alt,x,y+int(h*.6),w,int(h*.36),renk,.7)
        else: yaz(dA,t,x,y,w,h,renk,ft)
        kir(x,y,w,h,.3,len(t)); 
        if isik: dE.rectangle((x,y,x+w-1,y+h-1),fill=isik)
    tabela('karakol','KARAKOL   •   GİRİŞ YASAK',1000,120,(18,38,92),(236,238,240),200)
    tabela('komuta','KOMUTA MERKEZİ',620,96,(222,224,222),(20,34,80),150)
    tabela('kogus','KOĞUŞ',300,96,(52,60,44),(214,212,196),0)
    tabela('dur','DUR',128,128,(170,20,18),(240,240,240)); tabela('yasak','ASKERÎ BÖLGE',400,128,(178,24,20),(240,236,228),0,'GİRMEK YASAKTIR')
    tabela('yanici','YANICI MADDE',300,128,(206,160,22),(20,18,14),0,'ATEŞLE YAKLAŞMA')
    for ad,t,z,r in (('eczane','ECZANE',(228,232,230),(196,16,22)),('firin','FIRIN',(120,44,14),(255,226,170)),('market','MAHALLE MARKETİ',(10,84,52),(250,240,120)),('berber','BERBER',(24,26,32),(230,232,236)),('kiraathane','KIRAATHANE',(26,64,36),(240,228,190)),('lokanta','LOKANTA',(140,20,20),(255,240,220)),('terzi','TERZİ',(40,52,96),(236,236,240)),('elektrik','ELEKTRİKÇİ',(222,168,18),(24,22,18)),('cicek','ÇİÇEKÇİ',(112,30,84),(255,228,240)),('gumruk','GÜMRÜK MÜDÜRLÜĞÜ',(18,38,92),(236,238,240)),('depo1','DEPO 1',(198,196,186),(30,32,36)),('depo2','DEPO 2',(198,196,186),(30,32,36)),('iskele','İSKELE 07',(18,60,92),(240,240,236)),('gemi','KARADENİZ  07',(226,228,226),(18,30,62)),('liman','LİMAN İŞLETMESİ',(18,60,92),(240,240,236))): tabela(ad,t,470,100,z,r,170 if ad not in ('depo1','depo2','gemi') else 0)
    def afis(ad,w,h):
        x,y=yer(ad,w,h); dA.rectangle((x,y,x+w,y+h),fill=(206,196,170)); dA.rectangle((x+8,y+8,x+w-8,y+int(h*.34)),fill=(150,16,14)); yaz(dA,'20 TEMMUZ',x+10,y+12,w-20,int(h*.28),(240,232,214),.8); yaz(dA,'ARINMA GECESİ',x+8,y+int(h*.38),w-16,int(h*.2),(24,20,18),.8); yaz(dA,'19:00 - 07:00',x+8,y+int(h*.58),w-16,int(h*.16),(24,20,18),.8); yaz(dA,'SOKAĞA ÇIKMAYIN',x+8,y+int(h*.76),w-16,int(h*.16),(150,16,14),.8); kir(x,y,w,h,.5,9)
    afis('afis',200,280)
    def pencere(ad,w,h,ic,isik,tip,cer=(70,72,70),n=2,t=3):
        x,y=yer(ad,w,h); dA.rectangle((x,y,x+w-1,y+h-1),fill=cer); b=9; rng=np.random.default_rng(t); gw=(w-b*(n+1))/n
        for i in range(n):
            gx=int(x+b+i*(gw+b)); g=np.linspace(1.15,.62,h-2*b)[:,None,None]*np.array(ic)[None,None]*np.ones((h-2*b,int(gw),1)); 
            if tip=='jaluzi': g*=(.45+.55*((np.arange(h-2*b)//7)%2))[:,None,None]
            elif tip=='perde': g*=(.62+.38*np.abs(np.sin(np.linspace(0,9*np.pi,int(gw)))))[None,:,None]
            elif tip=='oda': 
                for _ in range(3): qx=rng.integers(0,int(gw*.7)); qw=rng.integers(12,40); qy=int((h-2*b)*rng.uniform(.35,.7)); g[qy:,qx:qx+qw]*=.28
            A.paste(Image.fromarray(np.clip(g,0,255).astype(np.uint8)),(gx,y+b)); dE.rectangle((gx,y+b,gx+int(gw)-1,y+h-b-1),fill=isik)
        dA.line((x,y+h//3,x+w,y+h//3),fill=cer,width=6); dE.line((x,y+h//3,x+w,y+h//3),fill=0,width=6)
    pencere('p_sicak',220,170,(255,190,104),255,'perde',(56,56,52)); pencere('p_jaluzi',220,170,(226,232,220),230,'jaluzi',(60,62,62)); pencere('p_oda',220,170,(255,206,140),240,'oda',(60,60,58),2,5); pencere('p_karanlik',220,170,(16,20,26),0,'oda',(60,62,62)); pencere('p_vitrin',460,300,(255,216,150),225,'oda',(40,42,44),4,8); pencere('p_vitrin2',460,300,(214,232,240),215,'oda',(70,72,74),3,12); pencere('p_kopru',220,120,(150,200,220),90,'oda',(200,200,196),1,4); pencere('p_lomboz',120,120,(255,206,140),240,'perde',(200,200,196),1)
    x,y=yer('kapi',150,300); dA.rectangle((x,y,x+149,y+299),fill=(58,66,58)); dA.rectangle((x+10,y+10,x+139,y+289),fill=(74,84,72)); dA.rectangle((x+24,y+26,x+125,y+120),outline=(40,46,40),width=4); dA.rectangle((x+24,y+150,x+125,y+270),outline=(40,46,40),width=4); dA.rectangle((x+122,y+136,x+132,y+160),fill=(150,150,146)); kir(x,y,150,300,.45,4)
    x,y=yer('kapi_cam',150,300); dA.rectangle((x,y,x+149,y+299),fill=(64,66,68)); dA.rectangle((x+16,y+16,x+133,y+170),fill=(190,206,206)); dE.rectangle((x+16,y+16,x+133,y+170),fill=150); dA.rectangle((x+122,y+176,x+132,y+200),fill=(150,150,146)); kir(x,y,150,300,.3,5)
    x,y=yer('ekran',240,150); dA.rectangle((x,y,x+239,y+149),fill=(6,14,16)); rng=np.random.default_rng(2)
    for i in range(11): dA.line((x+10,y+12+i*12,x+10+int(rng.uniform(40,130)),y+12+i*12),fill=(60,220,150),width=4)
    dA.ellipse((x+150,y+30,x+228,y+108),outline=(60,220,150),width=3); dA.line((x+189,y+69,x+216,y+40),fill=(120,255,190),width=3); dE.rectangle((x,y,x+239,y+149),fill=235)
    x,y=yer('harita',300,220); dA.rectangle((x,y,x+299,y+219),fill=(196,190,160))
    for i in range(16): a=rng.uniform(0,1,4)*[290,210,290,210]; dA.line((x+a[0],y+a[1],x+a[2],y+a[3]),fill=(120,110,90),width=int(rng.integers(1,5)))
    for i in range(6): a=rng.uniform(20,200,2); dA.ellipse((x+a[0],y+a[1],x+a[0]+14,y+a[1]+14),outline=(180,20,20),width=3)
    x,y=yer('serit',256,64); 
    for i in range(-2,10): dA.polygon([(x+i*32,y+64),(x+i*32+16,y+64),(x+i*32+48,y),(x+i*32+32,y)],fill=(196,30,24))
    for i in range(-2,10): dA.polygon([(x+i*32+16,y+64),(x+i*32+32,y+64),(x+i*32+64,y),(x+i*32+48,y)],fill=(226,224,216))
    A2=A.crop((x,y,x+256,y+64)); A.paste(A2,(x,y)); kir(x,y,256,64,.4,6)
    x,y=yer('ikaz',256,64)
    for i in range(-2,10): dA.polygon([(x+i*32,y+64),(x+i*32+16,y+64),(x+i*32+48,y),(x+i*32+32,y)],fill=(222,170,20)); dA.polygon([(x+i*32+16,y+64),(x+i*32+32,y+64),(x+i*32+64,y),(x+i*32+48,y)],fill=(22,22,22))
    kir(x,y,256,64,.4,7)
    for ad,c,e in (('beyaz_isik',(255,250,238),255),('sari_isik',(255,196,110),255),('kirmizi_isik',(255,40,24),255),('yesil_isik',(70,255,120),255),('mavi_isik',(90,170,255),255),('kirmizi',(150,22,18),0),('sari',(200,150,24),0),('beyaz',(196,194,186),0),('siyah',(16,16,17),0),('gri',(96,98,100),0),('lacivert',(18,30,62),0),('govde',(150,152,148),0),('turuncu',(196,84,20),0)):
        x,y=yer(ad,40,40); dA.rectangle((x,y,x+39,y+39),fill=c); dE.rectangle((x,y,x+39,y+39),fill=e)
    def neon(ad,t,w,h,renk,dik=False,cer=True,ft=.80):
        """cam boru neon: beyaz çekirdek + renkli hale"""
        x,y=yer(ad,w,h); m=Image.new('L',(w,h),0); d=ImageDraw.Draw(m)
        if dik:
            k=h/len(t)
            for i,c in enumerate(t): f=ImageFont.truetype(F,int(k*.92)); b=d.textbbox((0,0),c,font=f); d.text(((w-b[0]-b[2])/2,i*k+(k-b[1]-b[3])/2),c,font=f,fill=255)
        else: yaz(d,t,8,6,w-16,h-12,255,ft)
        if cer: d.rounded_rectangle((5,5,w-6,h-6),12,outline=255,width=7)
        g=np.asarray(m).astype(float)/255; e=np.asarray(m.filter(ImageFilter.MinFilter(5)).filter(ImageFilter.GaussianBlur(1.2))).astype(float)/255; bl=np.asarray(m.filter(ImageFilter.GaussianBlur(9))).astype(float)/255; r=np.array(renk,float); im=np.array([10,10,12.])+r*(g*.95+bl*.30)[...,None]+(255-r)*(np.clip(e*1.2,0,1)*.62)[...,None]; A.paste(Image.fromarray(im.clip(0,255).astype(np.uint8)),(x,y)); E.paste(Image.fromarray((np.clip(g+bl*.6,0,1)*255).astype(np.uint8)),(x,y))
    neon('n_otel','OTEL',120,400,(255,42,26),True); neon('n_kahve','KAHVE',330,110,(255,150,40)); neon('n_acik','AÇIK',210,96,(40,255,150)); neon('n_tekel','TEKEL',300,110,(70,120,255)); neon('n_ecz','ECZANE',360,104,(255,36,30)); neon('n_24','24 SAAT',250,90,(255,60,170))
    x,y=yer('pankart',1100,150); dA.rectangle((x,y,x+1099,y+149),fill=(196,190,176)); dA.rectangle((x,y,x+1099,y+26),fill=(150,18,14)); dA.rectangle((x,y+124,x+1099,y+149),fill=(150,18,14)); yaz(dA,'20 TEMMUZ   ARINMA GECESİ   19:00 - 07:00',x+14,y+28,1070,94,(26,22,20),.86); kir(x,y,1100,150,.45,8)
    x,y=yer('pankart2',760,150); dA.rectangle((x,y,x+759,y+149),fill=(168,22,17)); yaz(dA,'SOKAĞA ÇIKMAYIN',x+14,y+14,732,120,(250,244,230),.86); kir(x,y,760,150,.30,9)
    print('yazi atlası dolu',st['y']+st['h'],'/',Q)
    S=Image.new('L',(Q,Q),255); z=YZ['kirmizi_isik']; ImageDraw.Draw(S).rectangle([int(v*Q) for v in z],fill=0)
    return A,Image.new('RGB',(16,16),(128,128,255)),Image.merge('RGB',(S,Image.new('L',(Q,Q),150),E))
_ya=[None]
def yazi_atlas():
    if _ya[0] is None: _ya[0]=_yazi_yap()
    return _ya[0]
def yz(ad):
    if not YZ: yazi_atlas()
    return YZ[ad]
def tel_atlas():
    """alfa: üst yarı dikenli halka tel (2 m), alt sol tel örgü (.8 m karo), alt sağ yol çizgisi aşınmış"""
    Q=1024; S=2; A=Image.new('L',(Q*S,Q*S),0); d=ImageDraw.Draw(A); C=Image.new('RGB',(Q,Q),(150,154,158)); H=512*S; W=Q*S; t=np.linspace(0,1,6000)
    for ph,k in ((0,9),(.5,8)):   # iki halka demeti
        x=(t+.055*np.sin(2*np.pi*(t*k+ph)))*W; y=H/2+np.cos(2*np.pi*(t*k+ph))*H*.46
        for ox in (-W,0,W): d.line(list(zip(x+ox,y)),fill=255,width=5*S)
        for i in range(0,6000,62):
            for ox in (-W,0,W): d.line((x[i]+ox-9*S,y[i]-7*S,x[i]+ox+9*S,y[i]+7*S),fill=255,width=3*S); d.line((x[i]+ox-9*S,y[i]+7*S,x[i]+ox+9*S,y[i]-7*S),fill=255,width=3*S)
    a=A.resize((Q,Q),Image.LANCZOS); T=Image.new('L',(512*S,512*S),0); d=ImageDraw.Draw(T); n=8; s=512*S/n
    for i in range(-n,2*n): d.line((i*s,0,i*s+512*S,512*S),fill=255,width=5*S); d.line((i*s,0,i*s-512*S,512*S),fill=255,width=5*S)
    a.paste(T.resize((512,512),Image.LANCZOS),(0,512)); g=ku.gurultu(512,512,40,3); g2=ku.gurultu(512,512,9,8); L=np.clip((.9-g*.55-g2*.35)*5,0,1); a.paste(Image.fromarray((L*255).astype(np.uint8)),(512,512)); C.paste((206,204,196),(512,512,1024,1024))
    im=C.copy(); im.putalpha(a); return im,Image.new('RGB',(16,16),(128,128,255)),Image.new('RGB',(16,16),(255,120,0))
if __name__=='__main__':
    yazi_atlas()[0].resize((1024,1024),Image.LANCZOS).save('/home/claude/yz.jpg'); t=tel_atlas()[0]; b=Image.new('RGB',t.size,(30,30,40)); b.paste(t,(0,0),t); b.save('/home/claude/tel.jpg'); print({k:v for k,v in list(YZ.items())[:3]})
