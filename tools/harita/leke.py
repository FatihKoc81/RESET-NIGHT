"""Yer ve duvar izleri + bitki kartları: tek 2048 RGBA atlas. Yazılar ve lekeler kendi çizimimiz, yaprak, çatlak, sızıntı, karton ambientCG (CC0)."""
import sys,os;sys.path.insert(0,'/home/claude/at')
import cc0,numpy as np,kisi_uret as ku
from PIL import Image,ImageDraw,ImageFont,ImageFilter
Q=2048; D='/home/claude/uret/leke/'; LK={}
FN='/home/claude/reset-night/godot/assets/fonts/'
rg=np.random.default_rng(11)
def gur(h,w,s,t): return ku.gurultu(h,w,s,t)
def rgba(ad,sz=None):
    d=cc0.dok(ad); a=d['alb'].convert('RGB'); a.putalpha(d['op'].convert('L').resize(a.size)); return a.resize(sz,Image.LANCZOS) if sz else a
def parcalar(ad,k=16):
    """opaklık haritasındaki ayrı parçalar"""
    im=rgba(ad); s=np.asarray(im.getchannel('A').resize((256,256)))>100; et=np.where(s,np.arange(65536).reshape(256,256),-1)
    for _ in range(300):
        y=et.copy()
        for ax,q in ((0,1),(0,-1),(1,1),(1,-1)): y=np.maximum(y,np.roll(et,q,ax))
        y=np.where(s,y,-1)
        if (y==et).all(): break
        et=y
    o=[]
    for v,c in zip(*np.unique(et[et>=0],return_counts=True)):
        if c<60: continue
        Y,X=np.nonzero(et==v); f=im.size[0]/256; b=(int(X.min()*f)-3,int(Y.min()*f)-3,int((X.max()+1)*f)+3,int((Y.max()+1)*f)+3); o.append((c,im.crop(b)))
    return [x for _,x in sorted(o,key=lambda t:-t[0])][:k]
def serp(w,h,pr,n,bmin,bmax,koyu=(.7,1.1),don=True,yog=None):
    S=Image.new('RGBA',(w,h),(0,0,0,0))
    for i in range(n):
        p=pr[rg.integers(len(pr))]; s=rg.uniform(bmin,bmax)/max(p.size); q=p.resize((max(2,int(p.size[0]*s)),max(2,int(p.size[1]*s*rg.uniform(.6,1)))),Image.LANCZOS)
        if don: q=q.rotate(rg.uniform(0,360),expand=True,resample=Image.BICUBIC)
        a=np.asarray(q).astype(float); a[...,:3]*=rg.uniform(*koyu); q=Image.fromarray(a.clip(0,255).astype(np.uint8),'RGBA')
        if yog is None: x,y=rg.uniform(0,w-q.size[0]),rg.uniform(0,h-q.size[1])
        else: r=yog*np.sqrt(rg.random()); t=rg.uniform(0,6.28); x=w/2+np.cos(t)*r*w/2-q.size[0]/2; y=h/2+np.sin(t)*r*h/2-q.size[1]/2
        x,y=int(np.clip(x,2,w-q.size[0]-2)),int(np.clip(y,2,h-q.size[1]-2)); g=Image.new('RGBA',S.size,(0,0,0,0)); 
        gl=Image.new('RGBA',q.size,(0,0,0,0)); gl.putalpha(q.getchannel('A').point(lambda v:int(v*.20))); g.paste(gl,(min(x+1,w-q.size[0]),min(y+2,h-q.size[1]))); S.alpha_composite(g.filter(ImageFilter.GaussianBlur(1))); g=Image.new('RGBA',S.size,(0,0,0,0)); g.paste(q,(x,y)); S.alpha_composite(g)
    return S
def leke(w,h,renk,alfa,esik=.5,t=1,olc=8):
    v,u=np.mgrid[0:h,0:w]; r=np.hypot((u-w/2)/(w/2),(v-h/2)/(h/2)); n=gur(h,w,max(4,w//olc),t); n2=gur(h,w,max(3,w//40),t+5); a=np.clip((1.05-r*1.25+(n-.5)*1.2+(n2-.5)*.25-esik+.35)*2.2,0,1); im=np.zeros((h,w,4)); im[...,:3]=np.array(renk)*(.75+.5*n2[...,None]); im[...,3]=a*alfa*255*(.6+.4*n2); im[...,3]*=np.clip((1-r)*9,0,1); return Image.fromarray(im.clip(0,255).astype(np.uint8),'RGBA')
def yazi(t,w,h,renk,font='Anton-Regular.ttf',sprey=True,alt=None,akma=7,kal=.95):
    S=4; W,H=w,h; A=Image.new('L',(W,H),0); d=ImageDraw.Draw(A); sat=t.split('\n'); hh=int(H*.86/len(sat))
    for i,s in enumerate(sat):
        fs=int(hh*.9)
        while True:
            f=ImageFont.truetype(FN+font,fs); b=d.textbbox((0,0),s,font=f)
            if b[2]-b[0]<W*.92: break
            fs-=2
        d.text(((W-(b[2]-b[0]))/2-b[0],H*.04+i*hh+(hh-(b[3]-b[1]))/2-b[1]),s,font=f,fill=255)
    if sprey:
        a=np.asarray(A).astype(float)/255; n1,n2=gur(H,W,max(6,H//6),3)-.5,gur(H,W,max(6,H//6),4)-.5; V,U=np.mgrid[0:H,0:W]; a=a[np.clip(V+n1*H*.03,0,H-1).astype(int),np.clip(U+n2*H*.03,0,W-1).astype(int)]; A=Image.fromarray((a*255).astype(np.uint8)); ince=A.filter(ImageFilter.GaussianBlur(2.2)); genis=A.filter(ImageFilter.GaussianBlur(9)); a=np.maximum(np.clip(np.asarray(ince)/255.*1.5-.18,0,1),np.asarray(genis)/255.*.38); yy=(np.asarray(A)>128)
        for _ in range(akma):
            xs=np.nonzero(yy.any(0))[0]; x=int(rg.choice(xs)); y0=int(np.nonzero(yy[:,x])[0].max()); L=int(rg.uniform(.08,.30)*H); y1=min(H-2,y0+L); g=np.linspace(1,.55,max(1,y1-y0))[:,None]; a[y0:y1,max(0,x-2):x+2]=np.maximum(a[y0:y1,max(0,x-2):x+2],g)
        a*=.74+.26*gur(H,W,5,9)
    else: a=np.asarray(A)/255.*(.55+.45*np.clip((gur(H,W,9,8)-.25)*3,0,1))
    im=np.zeros((H,W,4)); im[...,:3]=renk; im[...,3]=a*255*kal; return Image.fromarray(im.clip(0,255).astype(np.uint8),'RGBA')
def yap():
    IM={}
    def koy(ad,im): IM[ad]=im
    kur,yes=parcalar('LeafSet011'),parcalar('LeafSet001')+parcalar('LeafSet010'); 
    # ağaç yaprak kümesi: sık, koyu yeşil
    for i in range(2):
        s=serp(440,440,parcalar('LeafSet001'),240 if i==0 else 170,34,62,(.30,.85),yog=.96); koy(f'dal{i}',s)
    ot=parcalar('Foliage006')+parcalar('Foliage001')
    G=Image.new('RGBA',(300,300),(0,0,0,0))
    for i in range(54):
        p=ot[rg.integers(len(ot))]; p=p.rotate(90,expand=True) if p.size[0]>p.size[1] else p; hh=int(rg.uniform(110,280)); q=p.resize((max(6,int(p.size[0]*hh/p.size[1]*.8)),hh)); a=np.asarray(q).astype(float); a[...,:3]*=rg.uniform(.45,.95)*np.array([1.,.95,.7]); q=Image.fromarray(a.clip(0,255).astype(np.uint8),'RGBA').rotate(rg.uniform(-28,28),expand=True,resample=Image.BICUBIC); L=Image.new('RGBA',G.size,(0,0,0,0)); L.paste(q,(int(np.clip(rg.normal(150,48),40,260)-q.size[0]/2),298-q.size[1])); G.alpha_composite(L)
    koy('ot',G)
    koy('yaprak',serp(512,440,kur+yes[:4],230,11,21,(.40,1.0)))
    # kâğıt: gazete, el ilanı
    kag=[]
    for i in range(5):
        w,h=(96,132); im=Image.new('RGBA',(w,h),tuple(int(v) for v in rg.uniform(178,214)*np.array([1,.98,.92]))+(255,)); d=ImageDraw.Draw(im)
        if i<3:
            f=ImageFont.truetype(FN+'Anton-Regular.ttf',17); d.text((6,4),['ARINMA','20 TEMMUZ','SİRENLER'][i],font=f,fill=(30,28,28)); d.rectangle((6,30,46,62),fill=(96,94,92))
            for y in range(32,126,6): d.line((52 if y<64 else 6,y,90,y),fill=(120,116,110))
        else: d.rectangle((0,0,w,44),fill=(150,20,16)); d.text((6,8),'KAYIP' if i==3 else 'DİKKAT',font=ImageFont.truetype(FN+'Anton-Regular.ttf',24),fill=(236,230,214)); d.rectangle((22,52,74,100),fill=(110,106,100)); [d.line((12,y,84,y),fill=(110,104,98)) for y in range(108,128,6)]
        kag.append(im)
    koy('cop',serp(512,440,kag*3+parcalar('CardboardSet001')[:4]+kur[:6]*2,44,8,30,(.40,.95)))
    koy('karton',serp(300,300,parcalar('CardboardSet001'),7,90,150,(.6,.95)))
    cr=parcalar('AsphaltDamageSet001',4)
    for i,p in enumerate(cr[:3]): q=np.asarray(p.resize((500,150))).astype(float); q[...,:3]=q[...,:3].mean(-1,keepdims=True)*.22; q[...,3]*=.85; koy(f'catlak{i}',Image.fromarray(q.astype(np.uint8),'RGBA'))
    koy('yag0',leke(256,256,(9,9,11),.80,t=2)); koy('yag1',leke(256,200,(12,11,12),.72,t=8,olc=5)); koy('is',leke(400,400,(8,7,7),.92,.38,t=5,olc=6)); koy('kum_leke',leke(400,300,(88,76,58),.55,.45,t=7,olc=5))
    for i,ad in enumerate(('ManholeCover001','ManholeCover009')): m=rgba(ad,(220,220)); a=np.asarray(m).astype(float); a[...,:3]=a[...,:3]*.42+a[...,:3].mean(-1,keepdims=True)*.12; koy(f'rogar{i}',Image.fromarray(a.clip(0,255).astype(np.uint8),'RGBA'))
    s=np.asarray(rgba('Leaking003',(512,300))).astype(float); s[...,:3]=s[...,:3]*.25; s[...,3]*=.9; koy('sizinti',Image.fromarray(s.clip(0,255).astype(np.uint8),'RGBA'))
    # lastik izi: iki kavisli şerit
    im=np.zeros((256,512,4)); v,u=np.mgrid[0:256,0:512]
    for o in (-56,56): c=128+o+np.sin(u/512*2.6+.3)*20; b=np.clip((15-np.abs(v-c))/4,0,1)*(.55+.45*(np.sin(u*.55+np.abs(v-c)*.5)>-.3)); im[...,3]=np.maximum(im[...,3],b)
    im[...,3]*=np.clip(np.minimum(u,511-u)/90,0,1)*(.35+.65*gur(256,512,22,6))*.70*255; im[...,:3]=(10,10,11); koy('lastik_izi',Image.fromarray(im.astype(np.uint8),'RGBA'))
    # duvar yazıları (kendi sözlerimiz)
    koy('yz_arinma',yazi('ARINMA\nBAŞLADI',470,270,(176,16,12))); koy('yz_kac',yazi('KAÇ',300,190,(176,16,12),akma=6)); koy('yz_20',yazi('20 TEMMUZ',520,130,(206,202,190))); koy('yz_gece',yazi('GECE BİZİM',560,150,(28,28,32))); koy('yz_12',yazi('12 SAAT',360,150,(208,152,22))); koy('yz_kapali',yazi('SOKAK KAPALI',480,110,(214,208,196),sprey=False))
    # çarpı ve sayaç çizikleri
    c=Image.new('L',(200,200),0); d=ImageDraw.Draw(c); d.line((24,30,176,170),fill=255,width=20); d.line((172,26,30,176),fill=255,width=19); n=np.zeros((200,200,4)); n[...,:3]=(140,14,11); n[...,3]=np.asarray(c.filter(ImageFilter.GaussianBlur(2.5)))*(.42+.42*gur(200,200,8,4)); koy('yz_x',Image.fromarray(n.clip(0,255).astype(np.uint8),'RGBA'))
    g=rgba('GraffitiSet001'); 
    for i,b in enumerate(((0,0,512,256),(512,512,1024,768),(0,768,512,1024))): q=np.asarray(g.crop(b).resize((360,180))).astype(float); q[...,:3]*=.55; koy(f'imza{i}',Image.fromarray(q.clip(0,255).astype(np.uint8),'RGBA'))
    # kamuflaj ağı
    n1=gur(300,300,26,5); n2=gur(300,300,12,9); im=np.zeros((300,300,4)); m=(n1*.6+n2*.4); im[...,:3]=np.where((n1>.5)[...,None],(58,62,38),(82,74,50))*(.7+.6*n2[...,None]); im[...,3]=np.where(m>.40,255,0); v,u=np.mgrid[0:300,0:300]; ip=((u%20)<2)|((v%20)<2); im[ip,3]=255; im[ip&(m<=.40),:3]=(40,42,30); koy('ag',Image.fromarray(im.clip(0,255).astype(np.uint8),'RGBA'))
    k=leke(512,220,(70,6,4),.86,.42,t=12,olc=4); koy('kan_iz',k)
    A=Image.new('RGBA',(Q,Q),(0,0,0,0)); raf=[]; yy=0
    for ad,im in sorted(IM.items(),key=lambda t:-t[1].size[1]):
        w,h=im.size
        for r in raf:
            if r[0]+w<=Q and h<=r[2]: break
        else: r=[0,yy,h]; raf.append(r); yy+=h+6; assert yy<=Q+6,(ad,yy)
        A.paste(im,(r[0],r[1])); LK[ad]=((r[0]+1.5)/Q,(r[1]+1.5)/Q,(r[0]+w-1.5)/Q,(r[1]+h-1.5)/Q); r[0]+=w+6
    print('atlas dolu',yy); return A
def _kb(q,s):
    for ax in (0,1): c=np.cumsum(np.pad(q,[(s+1,s) if a==ax else (0,0) for a in (0,1)],mode='edge'),ax); n=q.shape[ax]; q=(np.take(c,np.arange(2*s+1,n+2*s+1),ax)-np.take(c,np.arange(0,n),ax))/(2*s+1)
    return q
_a=[None]
def atlas():
    if _a[0] is None:
        import json
        if os.path.exists(D+'leke.png') and os.path.exists(D+'leke.json'): _a[0]=Image.open(D+'leke.png').convert('RGBA'); LK.update({k:tuple(v) for k,v in json.load(open(D+'leke.json')).items()})
        else:
            a=yap()
            # saydam kenar rengi: komşu renk taşar, mipmap'te siyah hale olmaz
            c=np.asarray(a).astype(float); r=c[...,:3]*c[...,3:]/255; w=c[...,3:]/255; R0,W0=r.copy(),w.copy()
            for s in (2,6,16): im=lambda q: np.stack([_kb(q[...,i],s) for i in range(q.shape[-1])],-1); br,bw=im(R0),im(W0); m=w<.02; r=np.where(m,br,r); w=np.where(m,bw,w)
            o=c.copy(); o[...,:3]=np.where(c[...,3:]>250,c[...,:3],np.clip(r/np.maximum(w,1e-4),0,255)); _a[0]=Image.fromarray(o.clip(0,255).astype(np.uint8),'RGBA'); _a[0].save(D+'leke.png'); json.dump(LK,open(D+'leke.json','w'))
    return _a[0]
def lk(ad):
    atlas(); return LK[ad]
if __name__=='__main__':
    import glob; [os.remove(f) for f in glob.glob(D+'leke.*')]; a=atlas(); b=Image.new('RGB',a.size,(120,118,112)); b.paste(a,(0,0),a); b.resize((1400,1400),Image.LANCZOS).save('/home/claude/t3/leke.jpg',quality=85); print(list(LK))
