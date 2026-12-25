"""Arabalar -> assets/gercek/araclar/*.glb : uzunluk +X (ön +X), tek yüzey + tek atlas (1024), yazılar ve tepe lambası dahil"""
import sys,os;sys.path.insert(0,'/home/claude/at')
import deri,glt,sahne,silah,cc0,kisi_uret as ku,numpy as np
from PIL import Image,ImageDraw,ImageFont,ImageFilter
KA='/home/claude/sk/ricorewioriginal-collab_easygames/pride-city/assets/cars/'; DIS='/home/claude/reset-night/godot/assets/gercek/araclar/'; Q=1024
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def rast(P,N,U,I,w,h):
    """UV uzayında konum/normal haritası: (h,w,7) son kanal kapsama"""
    o=np.zeros((h,w,7)); T=I.reshape(-1,3); uv=U*[w,h]
    for t in T:
        a,b,c=uv[t]; x0,y0=np.floor(np.min([a,b,c],0)-1).astype(int); x1,y1=np.ceil(np.max([a,b,c],0)+1).astype(int); x0,y0=max(x0,0),max(y0,0);x1,y1=min(x1,w),min(y1,h)
        if x1<=x0 or y1<=y0: continue
        X,Y=np.meshgrid(np.arange(x0,x1)+.5,np.arange(y0,y1)+.5); d=(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
        if abs(d)<1e-9: continue
        v=((X-a[0])*(c[1]-a[1])-(Y-a[1])*(c[0]-a[0]))/d; q=((b[0]-a[0])*(Y-a[1])-(b[1]-a[1])*(X-a[0]))/d; u=1-v-q; m=(u>-.06)&(v>-.06)&(q>-.06); z=u[...,None]*np.r_[P[t[0]],N[t[0]]]+v[...,None]*np.r_[P[t[1]],N[t[1]]]+q[...,None]*np.r_[P[t[2]],N[t[2]]]; s=o[y0:y1,x0:x1]; s[m,:6]=z[m]; s[m,6]=1
    return o
def yukle(ad):
    g=deri.ac(KA+ad+'.glb'); ms=g.mats(); r=[]
    for n,m,P,N,U,I,_,_ in deri.parcalar(g):
        R=np.array([[0,0,1.],[0,1,0],[-1,0,0]]); r.append([n,ms[m],P@R.T,N@R.T,U,I])
    return r
def boya(im,renk,esik=(.18,.34),guc=1.,oku=None):
    """doygun kaporta pikselini yeni renge çevirir"""
    a=np.asarray(im.convert('RGB')).astype(float)/255; mx,mn=a.max(2),a.min(2); s=(mx-mn)/np.maximum(mx,1e-3); w=ss(*esik,s)*ss(.06,.16,mx); 
    if oku is not None: w=oku(a,w)
    L=mx/np.percentile(mx[w>.5],88) if (w>.5).any() else mx; n=np.array(renk)[None,None]*L[...,None]**.9; return Image.fromarray((np.clip(a*(1-w[...,None])+n*w[...,None],0,1)*255).astype(np.uint8)),w
def yama(par,x0,x1,y0,y1,yan,nx=20,ny=6,ust=False,pay=.006):
    """gövde yüzeyine oturan yazı yaması. yan=+1 -> +Z tarafı (solda okunur), ust: kaput (x,z)"""
    P=np.concatenate([p[2] for p in par]); I=[];b=0
    for p in par: I.append(p[5]+b); b+=len(p[2])
    T=np.concatenate(I).reshape(-1,3); A,B,C=P[T[:,0]],P[T[:,1]],P[T[:,2]]; e1,e2=B-A,C-A; o=[]
    for j in range(ny+1):
        for i in range(nx+1):
            u,v=i/nx,j/ny
            if ust: O=np.array([x0+(x1-x0)*v,5.,y0+(y1-y0)*u]); d=np.array([0,-1.,0])
            else: O=np.array([x0+(x1-x0)*u,y1+(y0-y1)*v,5.*yan]); d=np.array([0,0,-1.*yan])
            h=np.cross(d,e2); de=(e1*h).sum(1); ok=abs(de)>1e-12; f=1/np.where(ok,de,1); s=O-A; uu=f*(s*h).sum(1); q=np.cross(s,e1); vv=f*(q@d); t=f*(e2*q).sum(1); g=ok&(uu>=-1e-6)&(vv>=-1e-6)&(uu+vv<=1+1e-6)&(t>0); tt=t[g].min() if g.any() else np.nan; o.append(O+d*(tt-pay))
    o=np.array(o); m=np.isnan(o).any(1); 
    if m.any(): k=1 if ust else 2; o[m]=np.where(np.isnan(o[m]),np.nanmedian(o,0),o[m])
    U=np.array([[i/nx,j/ny] for j in range(ny+1) for i in range(nx+1)]); F=[]
    for j in range(ny):
        for i in range(nx): q=j*(nx+1)+i; F+=[q,q+nx+1,q+1,q+1,q+nx+1,q+nx+2]
    F=np.array(F); N=glt.normals(o,F); yon=np.array([0,1.,0]) if ust else np.array([0,0,1.*yan])
    if (N@yon).mean()<0: F=F.reshape(-1,3)[:,::-1].reshape(-1); N=-N
    return o,N,U,F
def kutu(c,s,uv=(0,0,1,1)):
    c=np.array(c);s=np.array(s)/2; P=[];N=[];U=[];I=[]
    for ax in range(3):
        for sg in (1,-1):
            n=np.zeros(3);n[ax]=sg; a=np.zeros(3);a[(ax+1)%3]=1; b=np.cross(n,a); k=len(P); 
            for u,v in ((-1,-1),(1,-1),(1,1),(-1,1)): P.append(c+s*(n+a*u+b*v)); N.append(n); U.append([uv[0]+(uv[2]-uv[0])*(u+1)/2,uv[1]+(uv[3]-uv[1])*(1-(v+1)/2)])
            I+=[k,k+1,k+2,k,k+2,k+3]
    return np.array(P),np.array(N),np.array(U),np.array(I)
class Atlas:
    """1024 atlas: gövde sol üst 512, teker sağ üst 512, optik sol alt 512, sağ alt: yazılar + düz renkler"""
    def __init__(s): s.A=Image.new('RGB',(Q,Q),(20,20,22)); s.O=Image.new('RGB',(Q,Q),(255,200,0)); s.E=Image.new('RGB',(Q,Q),(0,0,0)); s.p=[]
    def koy(s,im,orm,x,y,w,h): s.A.paste(im.convert('RGB').resize((w,h),Image.LANCZOS),(x,y)); s.O.paste(orm.convert('RGB').resize((w,h),Image.LANCZOS) if orm is not None else Image.new('RGB',(w,h),(255,120,0)),(x,y))
    def ekle(s,P,N,U,I,x,y,w,h): s.p.append((P,N,np.clip(U,.002,.998)*[w/Q,h/Q]+[x/Q,y/Q],I))
    def renk(s,i,c,kaba,metal=0.,em=None):
        x,y=512+16*(i%32),1008-16*(i//32); s.A.paste(tuple(int(v*255) for v in c),(x,y,x+16,y+16)); s.O.paste((255,int(kaba*255),int(metal*255)),(x,y,x+16,y+16)); 
        if em: s.E.paste(tuple(int(v*255) for v in em),(x,y,x+16,y+16))
        return ((x+8)/Q,(y+8)/Q)
    def duz(s,P,N,I,uv): s.p.append((P,N,np.tile(uv,(len(P),1)),I))
def ormyap(m,sz=512):
    if m['mr'] is None: return Image.new('RGB',(8,8),(255,int(max(.12,m['rough'])*255),int(m['metal']*255)))
    a=np.asarray(m['mr'].convert('RGB')).astype(float); a[...,1]*=m['rough'];a[...,2]*=m['metal']; a[...,0]=255; return Image.fromarray(a.astype(np.uint8))
def yazi(t,w,h,ft=.9,zemin=(0,0,0),renk=(255,255,255),font=ku.FONT):
    im=Image.new('RGB',(w,h),zemin); d=ImageDraw.Draw(im); s=int(h*ft)
    while True:
        f=ImageFont.truetype(font,s); b=d.textbbox((0,0),t,font=f)
        if b[2]-b[0]<w*.94 or s<8: break
        s-=1
    d.text(((w-b[0]-b[2])/2,(h-b[1]-b[3])/2),t,font=f,fill=renk); return im
def yap(ad,kaynak,renk=None,kir=.35,polis=False,taksi=False,yanik=False,devriye=False,esik=(.18,.34),tohum=1,taban=None,camlar=(.018,.022,.026),plaka='34 RN 2025'):
    par=yukle(kaynak); at=Atlas(); govde=[p for p in par if 'Body' in p[1]['name'] or 'BOTTOM' in p[1]['name']]; bm=govde[0][1]; A0=bm['alb'].convert('RGB')
    if taban: A0=taban(A0)
    if renk is not None: A0,W0=boya(A0,renk,esik)
    P=np.concatenate([p[2] for p in govde if p[0]=='body']); U=np.concatenate([p[4] for p in govde if p[0]=='body']); N=np.concatenate([p[3] for p in govde if p[0]=='body']); I=[];b=0
    for p in govde:
        if p[0]=='body': I.append(p[5]+b); b+=len(p[2])
    I=np.concatenate(I); R=rast(P,N,U,I,512,512); a=np.asarray(A0.resize((512,512),Image.LANCZOS)).astype(float)/255; o=np.asarray(ormyap(bm).resize((512,512))).astype(float)/255; y=R[...,1]; x=R[...,0]; ny=R[...,4]; hy=P[:,1].max(); L=P[:,0].max()-P[:,0].min()
    g=ku.gurultu(512,512,10,tohum)[...,None]; g2=ku.gurultu(512,512,60,tohum+7)[...,None]; mavi=np.array([.035,.09,.30])
    lum=a.max(2,keepdims=True); kap=(W0[...,None] if renk is not None and W0.shape==(512,512) else np.asarray(Image.fromarray((W0*255).astype(np.uint8)).resize((512,512))).astype(float)[...,None]/255) if renk is not None else np.ones((512,512,1))
    if polis:
        yan=(np.abs(R[...,5])>.45); st=(ss(.60,.605,y)*ss(.80,.795,y))*yan; st2=(ss(.555,.56,y)*ss(.585,.58,y))*yan; m=np.clip(st+st2,0,1)[...,None]*kap; a=a*(1-m)+mavi*lum*m*1.1
    if devriye: pass
    # toz/çamur alttan, yağmur izi üstten
    ck=(ss(.62,.12,y)[...,None]*(.45+.75*g))*kir*1.5; a=a*(1-np.clip(ck,0,.9))+np.array([.21,.17,.125])*np.clip(ck,0,.9)*(.7+.5*g2); tz=np.clip(ny,0,1)[...,None]*np.clip(g*1.5-.45,0,1)*kir*.7; a=a*(1-tz)+np.array([.30,.27,.22])*tz; o[...,1:2]=np.clip(o[...,1:2]*(1-np.clip(ck+tz,0,1))+.92*np.clip(ck+tz,0,1),.10,1); o[...,2:3]*=(1-np.clip(ck+tz,0,1))
    if yanik:
        r=cc0.dok('rusty_metal_04')['alb'].convert('RGB').resize((512,512)); r=np.asarray(r).astype(float)/255; k=np.clip(g*1.7-.35,0,1); d=np.array([.045,.042,.04])*(.6+.9*g2); a=d*(1-k)+r*k*.62; kl=np.clip(g2*2.2-1.35,0,1)*np.clip(ny,0,1)[...,None]; a=a*(1-kl)+np.array([.42,.40,.38])*kl; o[...,1]=.95;o[...,2]=0
    at.koy(Image.fromarray((np.clip(a,0,1)*255).astype(np.uint8)),Image.fromarray((np.clip(o,0,1)*255).astype(np.uint8)),0,0,512,512)
    cam=at.renk(0,camlar if not yanik else (.012,.011,.011),.05 if not yanik else .95); tk=[p for p in par if p[0].startswith('wheel') and p[1] is not bm]; op=[p for p in par if p[1]['alb'] is not None and p[1] is not bm and not p[0].startswith('wheel') and p not in govde]
    tm=tk[0][1]; ta=np.asarray(tm['alb'].convert('RGB').resize((512,512))).astype(float)/255; to=np.asarray(ormyap(tm).resize((512,512))).astype(float)/255; tg=ku.gurultu(512,512,20,5)[...,None]; ta=ta*(1-kir*.6*tg)+np.array([.2,.165,.12])*kir*.6*tg
    if yanik: ta=ta*.22+np.array([.13,.075,.045])*tg*.7; to[...,1]=.95
    at.koy(Image.fromarray((np.clip(ta,0,1)*255).astype(np.uint8)),Image.fromarray((np.clip(to,0,1)*255).astype(np.uint8)),512,0,512,512); uz={}
    for k,p in enumerate(op):
        if id(p[1]) not in uz:
            z=len(uz); bx=(0,512,512,512) if z==0 else (512,512,256,256); uz[id(p[1])]=bx; im=p[1]['alb'].convert('RGB'); 
            if yanik: im=Image.eval(im,lambda v:int(v*.12))
            at.koy(im,Image.new('RGB',(8,8),(255,45 if not yanik else 240,0)),*bx)
    cok=.13 if yanik else 0.
    for p in par:
        n,m,P_,N_,U_,I_=p; P_=P_.copy()
        if yanik and n.startswith('wheel'): c=(P_.min(0)+P_.max(0))/2; P_[:,1]=np.maximum(P_[:,1],cok)
        if yanik and m['alb'] is None: continue   # camlar patlamış
        P_[:,1]-=cok
        if m['alb'] is None: at.duz(P_,N_,I_,cam)
        elif m is bm: at.ekle(P_,N_,U_,I_,0,0,512,512)
        elif n.startswith('wheel'): at.ekle(P_,N_,U_,I_,512,0,512,512)
        else: at.ekle(P_,N_,U_,I_,*uz[id(m)])
    if yanik:   # içi karanlık
        lo,hi=np.concatenate([p[2] for p in govde]).min(0),np.concatenate([p[2] for p in govde]).max(0); s=at.renk(1,(.01,.01,.01),1.); K=kutu(((lo[0]+hi[0])/2-.2,.62,0),((hi[0]-lo[0])*.62,.5,(hi[2]-lo[2])*.84)); at.duz(K[0],K[1],K[3],s)
    sac=[p for p in par if p[0]=='body']; ln=P[:,0]
    if not yanik:
        # plaka (ön/arka)
        pl=yazi(plaka,256,52,.92,(228,228,224),(18,18,20)); ImageDraw.Draw(pl).rectangle((0,0,20,52),fill=(20,50,140)); at.koy(pl,Image.new('RGB',(8,8),(255,110,0)),768,512,256,52)
        for s_ in (1,-1):
            xs=P[:,0].max() if s_>0 else P[:,0].min(); yy=.50 if hy<1.6 else .56; q=np.array([[xs+s_*.012,yy+.055,-.26*s_*-1],[xs+s_*.012,yy+.055,.26*s_*-1],[xs+s_*.012,yy-.055,.26*s_*-1],[xs+s_*.012,yy-.055,-.26*s_*-1]]); at.ekle(q,np.tile([s_,0,0.],(4,1)),np.array([[0,0],[1,0],[1,1],[0,1.]]),np.array([0,2,1,0,3,2]),768,512,256,52)
    if polis or devriye:
        t='POLİS' if polis else 'DEVRİYE'; zm=(214,218,222) if polis else (52,56,40); rk=(12,30,92) if polis else (208,204,178); at.koy(yazi(t,256,72,.95,zm,rk),Image.new('RGB',(8,8),(255,95 if polis else 190,0)),768,576,256,72); 
        yy=(.83,.99) if polis else (.66,.84)
        for s_ in (1,-1): at.ekle(*yama(sac,-.75*s_,.35*s_,*yy,s_,18,4),768,576,256,72)
        x_=P[:,0].max(); at.ekle(*yama(sac,x_-.95,x_-.62,-.52,.52,1,14,5,True),768,576,256,72)
        # tepe lambası
        cat=max(P[(np.abs(P[:,0]-(-.15))<.3)&(np.abs(P[:,2])<.3),1]); kr=at.renk(2,(.05,.05,.055),.4); mv=at.renk(3,(.02,.07,.5),.12,0,(.10,.30,1.)); kz=at.renk(4,(.5,.02,.02),.12,0,(1.,.10,.06)); by=at.renk(5,(.6,.6,.6),.15,0,(.5,.5,.46))
        for c,s_,k in (((-.15,cat+.035,0),(.24,.05,1.06),kr),((-.15,cat+.105,.33),(.20,.09,.38),mv),((-.15,cat+.105,-.33),(.20,.09,.38),kz if polis else mv),((-.15,cat+.10,0),(.20,.08,.24),by)): K=kutu(c,s_); at.duz(K[0],K[1],K[3],k)
    if taksi:
        cat=max(P[(np.abs(P[:,0])<.3)&(np.abs(P[:,2])<.3),1]); at.koy(yazi('TAKSİ',256,72,.95,(236,170,16),(16,14,10)),None,768,576,256,72); at.E.paste(yazi('TAKSİ',256,72,.95,(150,95,8),(0,0,0)),(768,576)); K=kutu((-.1,cat+.10,0),(.16,.15,.62)); at.ekle(*K,768,576,256,72)
    P=np.concatenate([p[0] for p in at.p]);N=np.concatenate([p[1] for p in at.p]);U=np.concatenate([p[2] for p in at.p]);b=0;I=[]
    for p in at.p: I.append(p[3]+b); b+=len(p[0])
    I=np.concatenate(I); em=np.asarray(at.E).max()>0; return P,N,U,I,at,em
ARAC={
 'polis':dict(kaynak='sedan',renk=(.80,.82,.84),polis=True,kir=.22,plaka='34 A 2025'),
 'polis_suv':dict(kaynak='suv',renk=(.80,.82,.84),polis=True,kir=.22,esik=(-1,-.5),plaka='34 A 2037'),
 'devriye':dict(kaynak='pickup',renk=(.20,.215,.14),devriye=True,kir=.45,plaka='81 RN 007'),
 'sedan':dict(kaynak='sedan',renk=(.46,.48,.50),kir=.3,plaka='81 K 1453'),
 'sedan_bordo':dict(kaynak='sedan',renk=(.30,.035,.04),kir=.3,plaka='34 ZR 720'),
 'hatchback':dict(kaynak='hatchback',renk=(.70,.70,.68),kir=.35,plaka='14 GC 20'),
 'station':dict(kaynak='stationwagon',renk=(.06,.10,.19),kir=.35,plaka='06 AN 607'),
 'minivan':dict(kaynak='delivery',renk=None,kir=.4,plaka='34 LMN 45'),
 'taksi':dict(kaynak='taxi',renk=(.86,.50,.02),taksi=True,kir=.2,plaka='34 TAK 26'),
 'yanik':dict(kaynak='sedan',renk=(.2,.2,.2),yanik=True),
 'yanik_minivan':dict(kaynak='delivery',yanik=True,tohum=9),
}
def yaz(ad):
    P,N,U,I,at,em=yap(ad,**ARAC[ad]); w=glt.W(); os.makedirs(DIS,exist_ok=True); w.dis=(DIS,ad); mt=dict(name=ad,pbrMetallicRoughness=dict(baseColorTexture=dict(index=w.image(at.A,91)),metallicRoughnessTexture=dict(index=w.image(at.O.resize((512,512),Image.LANCZOS),85,tur='orm')),roughnessFactor=1.,metallicFactor=1.))
    if em: mt['emissiveTexture']=dict(index=w.image(at.E.resize((512,512),Image.BOX),90,tur='isi')); mt['emissiveFactor']=[1,1,1]; mt['extensions']={'KHR_materials_emissive_strength':dict(emissiveStrength=2.5)}; w.j['extensionsUsed']=['KHR_materials_emissive_strength']
    w.j['materials'].append(mt); w.j['meshes'].append(dict(name=ad,primitives=[w.prim(P,N,U,I,0)])); w.j['nodes'].append(dict(name='Arac',mesh=0)); w.j['scenes'][0]['nodes']=[0]; w.save(DIS+ad+'.glb'); return ad,len(I)//3,P.min(0).round(2).tolist(),P.max(0).round(2).tolist()
def goster(ad):
    P,N,U,I,at,em=yap(ad,**ARAC[ad]); r=[]
    for e in ((4.4,1.7,4.6),(-4.8,1.8,-4.0)):
        s=sahne.Scene(); s.add(P,N,U,I,s.mat(dict(col=[1,1,1,1],rough=1.,metal=1.,alb=at.A,mr=at.O,emt=at.E,em=[2.5]*3))); sahne.ground(s,0,40,(.16,.16,.17),.5); s.sun((-.5,-1,-.45),(2.6,2.5,2.3)); s.sky=((.35,.45,.62),(.75,.75,.75),(.15,.15,.15)); im=s.render(e,(0,.55,0),33,(420,250),12,3); ImageDraw.Draw(im).text((4,4),f'{ad} {len(I)//3}',fill=(255,60,0)); r.append(im)
    return r
if __name__=='__main__':
    import multiprocessing as mp
    c=mp.get_context('fork')
    if 'yaz' in sys.argv:
        with c.Pool(4) as p:
            for x in p.map(yaz,list(ARAC),1): print(*x)
    else:
        ads=sys.argv[1:] or list(ARAC)
        with c.Pool(4) as p: r=p.map(goster,ads,1)
        S=Image.new('RGB',(420*4,250*((len(ads)+1)//2)))
        for i,(a,b) in enumerate(r): S.paste(a,(840*(i%2),250*(i//2))); S.paste(b,(840*(i%2)+420,250*(i//2)))
        S.save('/home/claude/araclar.jpg',quality=90)
