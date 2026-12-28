"""Arınma maskeleri: yüz yüzeyinden kalıp, kendi çizimimiz boya/kabartma. -> uret/maskeler/maske0..6.glb (baş eklemi merkezli, +Z ileri)"""
import sys,os;sys.path.insert(0,'/home/claude/at')
import kisi,kisi_uret as ku,glt,numpy as np
from PIL import Image,ImageDraw,ImageFilter
DIS=None; CIK='/home/claude/uret/maskeler/'; os.makedirs(CIK,exist_ok=True)
NA,NY=41,37; Q=512; TH=np.radians(np.linspace(-82,82,NA)); Y=np.linspace(-.045,.165,NY)   # baş eklemine göre
def kalip():
    R=np.zeros((NY,NA)); 
    for ad,a in (('Male_Adult_18','Adults'),('Male_Adult_20','Adults'),('Male_Adult_12','Adults')):
        k=kisi.rocket(ku.RB+f'{a}/{ad}/Export/{ad}.fbx'); h=k.eklem['head']; r=np.zeros((NY,NA))
        for y in k.yuz:
            if 'head' not in y['ad']: continue
            P=y['P']-h; T=y['I'].reshape(-1,3); A,B,C=P[T[:,0]],P[T[:,1]],P[T[:,2]]
            for i,yy in enumerate(Y):
                for j,t in enumerate(TH):
                    d=np.array([np.sin(t),0,np.cos(t)]); o=np.array([0,yy,.02]); e1,e2=B-A,C-A; p=np.cross(d,e2); det=(e1*p).sum(1); s=o-A; u=(s*p).sum(1)/np.where(abs(det)<1e-12,1,det); q=np.cross(s,e1); v=(q@d)/np.where(abs(det)<1e-12,1,det); tt=(e2*q).sum(1)/np.where(abs(det)<1e-12,1,det); g=(abs(det)>1e-12)&(u>=0)&(v>=0)&(u+v<=1)&(tt>0)&(tt<.2)
                    if g.any(): r[i,j]=max(r[i,j],tt[g].max())
        R=np.maximum(R,r)
    return R
def yumus(R,n):
    for _ in range(n):
        p=np.pad(R,1,mode='edge'); R=(p[:-2,1:-1]+p[2:,1:-1]+p[1:-1,:-2]+p[1:-1,2:]+4*R)/8
    return R
fn='/tmp/kalip.npy'
if not os.path.exists(fn): np.save(fn,kalip())
R0=np.load(fn)
m=R0>0
for _ in range(60): p=np.pad(R0,1,mode='edge'); f=(p[:-2,1:-1]+p[2:,1:-1]+p[1:-1,:-2]+p[1:-1,2:])/4; R0=np.where(m,R0,f)
R1=np.maximum(yumus(R0,14),yumus(R0,2))+.0055; R1=yumus(R1,2)+.003; RT_=np.maximum(yumus(R0,1),R0)+.0035
# --- boya uzayı: u 0..1 açı (soldan sağa -> +x), v 0..1 yukarıdan aşağı ; X,Yy metre
gx=(np.arange(Q)+.5)/Q; TT,VV=np.meshgrid(np.radians(-82+164*gx),.165-.21*gx); rr=np.asarray(Image.fromarray(R1[::-1].astype(np.float32)).resize((Q,Q),Image.BICUBIC)); X=np.sin(TT)*rr; YY=VV; AX=np.abs(X)
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def elips(cx,cy,rx,ry,egim=0,ay=True):
    x=(AX if ay else X)-cx; y=YY-cy; c,s=np.cos(egim),np.sin(egim); return np.sqrt(((x*c+y*s)/rx)**2+((-x*s+y*c)/ry)**2)-1
def cizgi(pts,ay=False):
    d=np.full(X.shape,9.); xx=AX if ay else X
    for (x0,y0),(x1,y1) in zip(pts,pts[1:]):
        dx,dy=x1-x0,y1-y0; t=np.clip(((xx-x0)*dx+(YY-y0)*dy)/(dx*dx+dy*dy),0,1); d=np.minimum(d,np.hypot(xx-x0-t*dx,YY-y0-t*dy))
    return d
def yay(x,a,b,c): return [(t,a+b*(t/x)**2+c*(t/x)**4) for t in np.linspace(-x,x,25)]
GOZ=.079; AGIZ=.012; BURUN=.045   # göz, ağız, burun yüksekliği
def nz(olc,t): return ku.gurultu(Q,Q,olc,t)
def catlak(t,n=5):
    r=np.random.default_rng(t); im=Image.new('L',(Q*2,Q*2),0); d=ImageDraw.Draw(im)
    for _ in range(n):
        x,y=r.uniform(.2,.8)*Q*2,r.uniform(.05,.9)*Q*2; a=r.uniform(0,6.28)
        for _ in range(r.integers(12,40)): nx,ny=x+np.cos(a)*14,y+np.sin(a)*14; d.line((x,y,nx,ny),fill=255,width=int(r.integers(2,5))); x,y=nx,ny; a+=r.normal(0,.45)
    return np.asarray(im.resize((Q,Q),Image.LANCZOS)).astype(float)/255
def damla(t,n=9,y0=.09,uz=.07):
    r=np.random.default_rng(t); o=np.zeros((Q,Q))
    for _ in range(n): x=r.uniform(-.075,.075); y=r.uniform(-.0,y0); w=r.uniform(.0011,.003); l=r.uniform(.02,uz); o=np.maximum(o,(1-ss(w*.6,w,np.abs(X-x+.0015*np.sin(YY*90+x*50))))*(YY<y)*(YY>y-l)); o=np.maximum(o,1-ss(.7,1,np.hypot(X-x,YY-(y-l))/(w*1.7)))
    return o
def temel():
    """ortak insan yüzü kabartması (metre)"""
    h=.004*np.exp(-((YY-GOZ-.022)/.010)**2)*ss(.085,.05,AX)               # kaş kemeri
    h-=.007*np.exp(-np.maximum(elips(.034,GOZ,.021,.014),0)**2*3)*ss(.075,.05,AX)   # göz çukuru
    b=np.exp(-(X/(.0085+.006*ss(.075,.04,YY)))**2)*ss(BURUN-.012,BURUN+.004,YY)*ss(GOZ+.03,GOZ-.02,YY); h+=.011*b*(.45+.55*ss(GOZ+.01,BURUN,YY)); h+=.004*np.exp(-(((AX-.011)/.006)**2+((YY-BURUN+.002)/.006)**2))
    h+=.0035*np.exp(-(((AX-.05)/.018)**2+((YY-.052)/.014)**2)); h+=.004*np.exp(-((X/.02)**2+((YY+.022)/.012)**2)); return h
def yaz(i,h,alb,kaba,em=None,metal=0.,emg=2.2):
    """h yükseklik (m), alb HxWx3 (sRGB 0-1), kaba HxW"""
    hs=np.asarray(Image.fromarray(h[::-1].astype(np.float32)).resize((NA,NY),Image.BOX)); 
    r=np.maximum(R1+hs,RT_); P=np.stack([np.sin(TH)[None]*r,np.repeat(Y[:,None],NA,1),.02+np.cos(TH)[None]*r],-1); U=np.stack([np.repeat(((TH-TH[0])/(TH[-1]-TH[0]))[None],NY,0),np.repeat((1-(Y-Y[0])/(Y[-1]-Y[0]))[:,None],NA,1)],-1)
    # oval kesim: köşeler
    a=np.repeat(TH[None],NY,0)/TH[-1]; b=(np.repeat(Y[:,None],NA,1)-.062)/.105; ic=(np.abs(a/.94)**2.5+np.where(b>0,np.abs(b)**2.3,np.abs(b)**3.))<1.0; T=[]
    for y in range(NY-1):
        for x in range(NA-1):
            q=(y*NA+x,y*NA+x+1,(y+1)*NA+x+1,(y+1)*NA+x); c=[ic.reshape(-1)[k] for k in q]
            if all(c): T+=[(q[0],q[1],q[2]),(q[0],q[2],q[3])]
            elif sum(c)==3: j=c.index(False); T.append(tuple(q[(j+1+k)%4] for k in range(3)))
    I=np.array(T).reshape(-1); P=P.reshape(-1,3); U=U.reshape(-1,2); N=glt.normals(P,I)
    # kenar kalınlığı: arka yüz (içe 4 mm) + şerit
    ed={}; 
    for t in I.reshape(-1,3):
        for a0,b0 in ((t[0],t[1]),(t[1],t[2]),(t[2],t[0])): ed[(a0,b0)]=ed.get((a0,b0),0)+1
    be=[e for e in ed if (e[1],e[0]) not in ed]; n=len(P); Pi=P-N*.004; P2=np.concatenate([P,P,Pi]); N2=np.concatenate([N,N,N]); U2=np.concatenate([U,U,U]); X_=[]
    for a0,b0 in be: X_+=[(b0+n,a0+n,a0+2*n),(b0+n,a0+2*n,b0+2*n)]
    X_=np.array(X_).reshape(-1); en=glt.normals(P2,X_); N2[n:]=en[n:]; I=np.concatenate([I,X_]); I,P2,N2,U2=glt.compact(I,P2,N2,U2)
    dt=h-np.asarray(Image.fromarray(hs[::-1].astype(np.float32)).resize((Q,Q),Image.BICUBIC)); sx=np.radians(164)*rr/Q; sy=.21/Q; gx_=np.gradient(dt,axis=1)/sx; gy_=-np.gradient(dt,axis=0)/sy; nn=np.stack([-gx_,-gy_,np.ones_like(dt)],-1); nn/=np.linalg.norm(nn,axis=-1,keepdims=True)
    im=lambda a: Image.fromarray((np.clip(a,0,1)*255).astype(np.uint8)); w=glt.W(); w.dis=DIS and (DIS,f'maske{i}'); mt=dict(name=f'maske{i}',pbrMetallicRoughness=dict(baseColorTexture=dict(index=w.image(im(alb),90)),metallicRoughnessTexture=dict(index=w.image(im(np.stack([np.ones_like(kaba),kaba,np.full_like(kaba,metal)],-1)).resize((256,256)),85,tur='orm')),roughnessFactor=1.,metallicFactor=1.),normalTexture=dict(index=w.image(im(nn*.5+.5),92,tur='nor')))
    M=dict(name='',col=[1,1,1,1],rough=1.,metal=1.,alb=im(alb),nor=im(nn*.5+.5),mr=im(np.stack([np.ones_like(kaba),kaba,np.full_like(kaba,metal)],-1)))
    if em is not None: e=im(em); mt['emissiveTexture']=dict(index=w.image(e,92,tur='isi')); mt['emissiveFactor']=[1,1,1]; mt['extensions']={'KHR_materials_emissive_strength':dict(emissiveStrength=emg)}; w.j['extensionsUsed']=['KHR_materials_emissive_strength']; M.update(emt=e,em=[emg]*3)
    w.j['materials'].append(mt); w.j['meshes'].append(dict(name='Maske',primitives=[w.prim(P2,N2,U2,I,0)])); w.j['nodes'].append(dict(name='Maske',mesh=0)); w.j['scenes'][0]['nodes']=[0]; w.save(CIK+f'maske{i}.glb'); return P2,N2,U2,I,M
def kar(a,b,m): return a*(1-m[...,None])+np.array(b)*m[...,None]
def duz(c): return np.ones((Q,Q,3))*np.array(c)
def eskit(a,t,g=.35,renk=(.23,.18,.12)):
    n=nz(6,t)*.6+nz(40,t+1)*.4; a=kar(a,renk,np.clip((n-.52)*2.4,0,1)*g); k=np.clip(1-ss(-.0,.02,np.minimum(YY+.045,.165-YY)),0,1); return kar(a,renk,k*g*.8)
def uret():
    o=[]; H=temel(); goz=lambda rx=.0165,ry=.0085,e=.18: ss(.10,-.06,elips(.034,GOZ,rx,ry,e))
    # 0: gülen porselen
    g=goz(.017,.0095,.22); ag=yay(.046,AGIZ-.010,.024,.004); d=cizgi(ag); dud=ss(.0058,.0042,d); ic=ss(.0026,.0014,d); c=catlak(5,5); h=H+.0022*dud-.0035*ic-.006*g-.0012*c
    a=eskit(duz((.87,.84,.77)),11,.42); a=kar(a,(.62,.22,.18),.30*np.exp(-(((AX-.052)/.017)**2+((YY-.045)/.013)**2))); a=kar(a,(.33,.07,.06),dud*.85); a=kar(a,(.02,.02,.02),ic); ka=cizgi([(.018,.103),(.032,.112),(.052,.107)],True); a=kar(a,(.10,.07,.06),ss(.0024,.0014,ka)); a=kar(a,(.13,.10,.08),c*.9); a=kar(a,(.02,.018,.016),g); a=kar(a,(.25,.05,.04),damla(3,5,.07,.05)*.55); o.append(yaz(0,h,a,np.clip(.28+.35*nz(8,12)+.5*g+.2*c,0,1)))
    # 1: dişli kurukafa
    g=ss(.08,-.08,elips(.034,GOZ-.002,.0215,.0175,.1)); bu=ss(.1,-.1,elips(.006,BURUN+.004,.0065,.013,-.35)); an=np.exp(-((YY-AGIZ-.0)/.019)**2)*ss(.062,.045,AX); fr=np.abs((X/.0118)%1-.5)*2; dis=an>.35; ara=ss(.78,.97,fr)*an; cz=ss(.0022,.0008,np.abs(YY-AGIZ-.0006*np.sin(X*300))); h=H*.5+.005*np.exp(-(((AX-.055)/.02)**2+((YY-.052)/.012)**2))-.013*g-.009*bu+.0025*an*(1-ara)-.004*cz*(an>.3)-.004*np.exp(-(((AX-.05)/.013)**2+((YY-.02)/.02)**2)); c=catlak(9,7); h-=.001*c
    a=eskit(duz((.78,.72,.60)),21,.6,(.20,.14,.08)); a=kar(a,(.86,.80,.62),an*(1-ara)*.6); a=kar(a,(.10,.07,.05),np.clip(ara+cz*(an>.3),0,1)*.9); a=kar(a,(.02,.015,.012),np.clip(g+bu,0,1)); a=kar(a,(.16,.10,.06),c*.8); o.append(yaz(1,h,a,np.clip(.5+.3*nz(9,22),0,1)))
    # 2: domuz
    g=goz(.0125,.0085,.1); s=elips(0,BURUN-.004,.027,.021,0); bn=ss(.35,-.25,s); dl=ss(.12,-.15,elips(.0105,BURUN-.004,.0056,.0085,.15)); h=H*.6+.030*bn+.0022*np.exp(-(s*7)**2)-.008*dl-.007*g; kr=nz(26,31); h+=.0012*np.sin(YY*520+3*np.sin(X*60))*ss(.35,.8,s)*ss(.13,.09,YY)*ss(.02,.05,AX)*.8; m2=ss(.0024,.0012,cizgi(yay(.034,-.018,.010,0))); h-=.003*m2
    a=eskit(duz((.74,.50,.45)),32,.55,(.22,.12,.09)); a=kar(a,(.80,.52,.48),bn*.7); a=kar(a,(.06,.03,.03),np.clip(dl+g+m2*.8,0,1)); a=kar(a,(.42,.20,.18),np.exp(-((s-.25)*6)**2)*.6); a=a*(.82+.3*kr[...,None]); a=kar(a,(.20,.03,.03),damla(8,8,.04,.06)*.6); o.append(yaz(2,h,a,np.clip(.42+.3*kr,0,1)))
    # 3: palyaço
    g=goz(.016,.010,.0); bn=np.exp(-((X/.0165)**2+((YY-BURUN-.002)/.0165)**2)**2); ag=yay(.056,AGIZ-.014,.034,.004); d=cizgi(ag); bo=ss(.0125,.0085,d+.0018*(nz(30,41)-.5)); ic=ss(.0028,.0015,d); h=H*.9+.017*bn-.006*g+.0018*bo-.004*ic; c=catlak(17,6); h-=.0009*c
    a=eskit(duz((.86,.86,.84)),42,.35); mv=ss(.003,.001,np.abs(AX-.034)*.42+np.abs(YY-GOZ)*.23-.0058); a=kar(a,(.10,.22,.42),mv*.85); a=kar(a,(.58,.05,.06),bo*.92); a=kar(a,(.62,.05,.05),ss(.3,.5,bn)); a=kar(a,(.02,.02,.02),np.clip(g+ic,0,1)); a=kar(a,(.2,.17,.15),c*.7); a=kar(a,(.45,.04,.05),damla(14,9,.03,.05)*.7); o.append(yaz(3,h,a,np.clip(.33+.35*nz(10,43)-.12*bn,0,1)))
    # 4: siyah zırh maske, kızıl göz
    g=goz(.019,.0068,.30); hv=sum(ss(.0016,.0008,np.abs(YY-(.018-.0085*k))+np.maximum(AX-.026+.003*k,0)) for k in range(4)); pl=ss(.0016,.0006,cizgi([(.015,.036),(.05,.032),(.066,.055),(.072,.09)],True)); h=H*1.25+.004*np.exp(-(X/.006)**2)*ss(.08,.12,YY)-.005*g-.004*hv-.0018*pl
    a=duz((.085,.088,.095)); a=kar(a,(.30,.30,.31),ss(.62,.8,nz(20,51)*nz(70,52)*1.9)*.55); a=kar(a,(.02,.02,.02),np.clip(hv+pl*.7,0,1)); e=duz((0,0,0)); e=kar(e,(1.,.10,.05),g); e=np.maximum(e,duz((.35,.02,.01))*(np.exp(-np.maximum(elips(.034,GOZ,.019,.0068,.3),0)*5)[...,None])*.35); o.append(yaz(4,h,a,np.clip(.35+.3*nz(24,53),0,1),e,.25))
    # 5: pembe ışık şeritli  6: camgöbeği
    for i,rk,tb in ((5,(1.,.10,.42),(.055,.05,.058)),(6,(.08,.86,1.),(.05,.056,.062))):
        if i==5:
            sr=np.minimum(cizgi([(.020,GOZ+.014),(.049,GOZ-.015)],True),cizgi([(.049,GOZ+.014),(.020,GOZ-.015)],True)); ag=cizgi(yay(.050,AGIZ-.013,.030,.004)); sr=np.minimum(sr,ag)
            for q in np.linspace(-.043,.043,8): y=AGIZ-.013+.030*(q/.05)**2; sr=np.minimum(sr,cizgi([(q-.001,y+.0085),(q+.001,y-.0085)]))
        else:
            sr=cizgi([(.018,GOZ-.007),(.052,GOZ+.009)],True); sr=np.minimum(sr,cizgi([(0,.150),(0,.105)])); z=[(q,AGIZ-.012+.034*(q/.055)**2+(.0062 if k%2 else -.0062)) for k,q in enumerate(np.linspace(-.055,.055,15))]; sr=np.minimum(sr,cizgi(z)); sr=np.minimum(sr,cizgi([(.060,.055),(.069,.03),(.064,.008)],True))
        ser=ss(.0024,.0017,sr); cek=ss(.0009,.0004,sr); hal=np.exp(-np.maximum(sr-.0016,0)/.0038); h=H*1.05+.0026*ss(.0030,.0018,sr); a=duz(tb); a=a*(.75+.5*nz(30,60+i)[...,None]); a=kar(a,(.5,.5,.52),ser*.4); e=duz((0,0,0)); e=kar(e,rk,ser); e=kar(e,(1.,.9,.95) if i==5 else (.85,1.,1.),cek*.75); e=np.maximum(e,np.array(rk)*hal[...,None]*.16); o.append(yaz(i,h,a,np.clip(.3+.25*nz(22,70+i),0,1),e,.0,2.6))
    return o
if __name__=='__main__':
    import sahne
    M=uret(); ads=('raider_casual','raider_punk','raider_leather','raider_punk_f','raider_worker','raider_punk','raider_casual'); S=Image.new('RGB',(7*260,2*330))
    from concurrent.futures import ProcessPoolExecutor
    def cek(z):
        i,yaw=z; k,yz,_=ku.kur(ads[i]); P,N,U,I,mt=M[i]
        def ek(s,W): s.add(P+k.q['head'],N,U,I,s.mat(mt))
        return kisi.sahnele(k,yz,None,0,yaw,(260,330),24,13,2.2,k.q['head'][1]+.03,ek)
    globals()['cek']=cek
    import multiprocessing as mp
    with mp.get_context('fork').Pool(4) as p: r=p.map(cek,[(i,y) for y in (.0,.65) for i in range(7)])
    for j,im in enumerate(r): S.paste(im,(260*(j%7),330*(j//7)))
    S.save('/home/claude/maskeler.jpg',quality=92); print([os.path.getsize(CIK+f'maske{i}.glb')//1024 for i in range(7)],len(M[0][3])//3)
