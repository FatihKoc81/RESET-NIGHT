"""Silahlar -> uret/silahlar/*.glb : kabza merkezde, namlu -Z, üst +Y (metre)"""
import sys,os;sys.path.insert(0,'/home/claude/at')
import kisi,kisi_uret as ku,sahne,glt,numpy as np
from PIL import Image,ImageDraw,ImageFont,ImageFilter
CIK='/home/claude/uret/silahlar/'; os.makedirs(CIK,exist_ok=True); PH='/home/claude/zuujis-cc0/'
def pca(P):
    c=(P.min(0)+P.max(0))/2; q=P[::max(1,len(P)//4000)]-P.mean(0); return c,np.linalg.svd(q,full_matrices=False)[2]
def donustur(P,N,yan,nam,ust,o):
    """yan->+X, ust->+Y, nam->-Z"""
    R=np.stack([yan,ust,-nam]); 
    return (P-o)@R.T,N@R.T,np.linalg.det(R)
def yaz(ad,parc,dis=None,yol=None):
    """parc [(P,N,U,I,malz)]"""
    w=glt.W(); w.dis=dis; pr=[]
    for P,N,U,I,m in parc:
        mt=dict(name=m['name'],pbrMetallicRoughness=dict(baseColorFactor=[*m['col'][:3],m['col'][3] if len(m['col'])>3 else 1],roughnessFactor=float(m['rough']),metallicFactor=float(m['metal'])))
        if m.get('alb'): mt['pbrMetallicRoughness']['baseColorTexture']=dict(index=w.image(m['alb'],90,key=id(m['alb']),png=m.get('mode','OPAQUE')!='OPAQUE'))
        if m.get('mr'): mt['pbrMetallicRoughness']['metallicRoughnessTexture']=dict(index=w.image(m['mr'],85,key=id(m['mr']),tur='orm'))
        if m.get('nor'): mt['normalTexture']=dict(index=w.image(m['nor'],90,key=id(m['nor']),tur='nor'))
        if m.get('mode','OPAQUE')!='OPAQUE': mt['alphaMode']=m['mode']
        if m.get('two'): mt['doubleSided']=True
        if m.get('emn'): mt['emissiveFactor']=m['emn']
        w.j['materials'].append(mt); pr.append(w.prim(P,N,U,I,len(w.j['materials'])-1))
    w.j['meshes'].append(dict(name=ad,primitives=pr)); w.j['nodes'].append(dict(name=ad,mesh=0)); w.j['scenes'][0]['nodes']=[0]; w.save(yol or CIK+ad+'.glb')
def torna(prof,n=20,kap=True):
    """prof [(y,r)] -> eksen +Y; UV u çevre v boy"""
    prof=np.array(prof,float); a=np.linspace(0,2*np.pi,n+1); y=prof[:,0];r=prof[:,1]; P=np.stack([np.cos(a)[None]*r[:,None],np.repeat(y[:,None],n+1,1),np.sin(a)[None]*r[:,None]],-1); L=np.r_[0,np.cumsum(np.hypot(np.diff(y),np.diff(r)))]; U=np.stack([np.repeat((a/(2*np.pi))[None],len(y),0),np.repeat((L/L[-1])[:,None],n+1,1)],-1); T=[]
    for i in range(len(y)-1):
        for j in range(n): q=i*(n+1)+j; T+=[(q,q+n+1,q+1),(q+1,q+n+1,q+n+2)]
    dy=np.gradient(y);dr=np.gradient(r); l=np.hypot(dy,dr)+1e-9; N=np.stack([np.cos(a)[None]*(dy/l)[:,None],np.repeat((-dr/l)[:,None],n+1,1),np.sin(a)[None]*(dy/l)[:,None]],-1); return P.reshape(-1,3),N.reshape(-1,3),U.reshape(-1,2),np.array(T).reshape(-1)
def birles(L):
    b=0;o=[[],[],[],[]]
    for P,N,U,I in L: o[0].append(P);o[1].append(N);o[2].append(U);o[3].append(np.asarray(I)+b); b+=len(P)
    return [np.concatenate(x) for x in o]
def yon(P,N,y,o=(0,0,0)):
    """+Y eksenini y yönüne çevir"""
    y=np.array(y,float);y/=np.linalg.norm(y); R=kisi.minrot(np.array([0,1.,0]),y) if y[1]>-.999 else np.diag([1,-1,-1.]); return P@R.T+np.array(o),N@R.T
def orm(sp,metal,kaba=.95,parla=.8,sz=512):
    s=np.asarray(sp.convert('L').resize((sz,sz),Image.LANCZOS)).astype(float)/255; r=np.clip(kaba-s*parla,.2,1); return Image.fromarray((np.stack([np.ones_like(r),r,np.full_like(r,metal)],2)*255).astype(np.uint8))
def doku(repo,ad,k='1k'):
    d=f'{PH}{repo}/{ad}/{k}/textures/'; f=os.listdir(d); g=lambda *s: next((Image.open(d+x).convert('RGB') for x in f if any(q in x for q in s)),None); return g('_diff_','_diffuse'),g('_nor_gl'),g('_arm_','_rough_')
def tabancalar():
    k=kisi.rocket(ku.RB+'Professions/Police_Female_01/Export/Police_Female_01.fbx'); o={}
    for y in k.yuz:
        t=y['ad'].split('_')[-1]
        if t not in ('shotgun','pistol'): continue
        P,N=y['P'],y['N']; c,V=pca(P); yan=V[2]; a,b=V[0],V[1]
        if t=='shotgun':
            u=(P-c)@a; uc=[np.ptp(((P-c)@b)[u>np.quantile(u,.9)]),np.ptp(((P-c)@b)[u<np.quantile(u,.1)])]; nam=-a if uc[0]>uc[1] else a; al=((P-c)@b)[(P-c)@nam<np.quantile((P-c)@nam,.1)].mean(); ust=b if al<0 else -b
        else:
            nam,ust=PIST(a,b)
        yan=np.cross(ust,-nam); Q,M,d=donustur(P,N,yan,nam,ust,c); o[t]=(Q,M,y['U'],y['I'],y)
    return o
ACI=0
def PIST(a,b):
    r=np.radians(ACI); return np.cos(r)*a+np.sin(r)*b,-np.sin(r)*a+np.cos(r)*b
ACI=-17
_p=PIST
def PIST(a,b): n,u=_p(a,b); return -n,u
import cc0
def kes(im,x,y,w,h): return im.convert('RGB').crop((x,y,x+w,y+h))
def egri(P,o=0): return P
def uret():
    o=tabancalar(); S={}
    for t in ('shotgun','pistol'):
        P,N,U,I,y=o[t]; kb=dict(shotgun=(0,-.022,.292),pistol=(0,-.018,.072))[t]; sz=1024 if t=='shotgun' else 512; P=(P-kb)*(1.12 if t=='shotgun' else 1.05)
        a=Image.open(y['alb']).convert('RGB').resize((sz,sz),Image.LANCZOS); a=Image.eval(a,lambda v:min(255,int(v*1.35+6))); S[t]=[(P,N,U,I,dict(name=t,col=[1,1,1,1],rough=1.,metal=1.,alb=a,nor=Image.open(y['nor']).convert('RGB').resize((sz,sz),Image.LANCZOS),mr=orm(Image.open(y['pur']),.55,.72,.75,sz//2)))]
    # çivili sopa: tutma yeri 0, uç +Y
    w=cc0.dok('brown_planks_03'); wd=w['alb'].convert('RGB').resize((512,512)); wn=w['nor'].convert('RGB').resize((512,512)); wr=orm(Image.new('L',(8,8),40),0.,.75,.5,64)
    pr=[(-.115,0.),(-.115,.020),(-.112,.0265),(-.105,.0265),(-.098,.018),(-.08,.0150),(.10,.0155),(.25,.0195),(.38,.0270),(.50,.0325),(.62,.0345),(.70,.0330),(.725,.027),(.735,.015),(.737,0.)]
    B=torna(pr,18); U=B[2].copy(); U=np.stack([U[:,1]*1.6,U[:,0]*.35],1)
    T=torna([(-.095,.0195),(-.09,.0205),(.12,.0195),(.125,.0175)],16); civ=[]; r=np.random.default_rng(4)
    for i in range(16):
        y=.40+i*.0195; a=i*2.4; d=np.array([np.cos(a),r.uniform(-.2,.35),np.sin(a)]); d/=np.linalg.norm(d); rr=.030; L=r.uniform(.045,.062); V=torna([(0,.0022),(L*.85,.0020),(L,.0002)],6); P,N=yon(V[0],V[1],d,(np.cos(a)*rr*.6,y,np.sin(a)*rr*.6)); civ.append((P,N,V[2],V[3]))
        if i%3==0: V=torna([(0,.0055),(.002,.0055),(.0022,0)],8); d2=-d; P,N=yon(V[0],V[1],d2,(-np.cos(a)*rr*.98,y,-np.sin(a)*rr*.98)); civ.append((P,N,V[2],V[3]))
    # dikenli tel sargısı
    a=np.linspace(0,2*np.pi*4.5,110); y=.46+.20*a/a[-1]; R=.0375; m=np.stack([np.cos(a)*R,y,np.sin(a)*R],1); tg=np.gradient(m,axis=0); tg/=np.linalg.norm(tg,axis=1,keepdims=True); n1=np.stack([np.cos(a),0*a,np.sin(a)],1); n2=np.cross(tg,n1); q=np.arange(4)*np.pi/2; P=(m[:,None]+.0017*(np.cos(q)[None,:,None]*n1[:,None]+np.sin(q)[None,:,None]*n2[:,None])).reshape(-1,3); N=(np.cos(q)[None,:,None]*n1[:,None]+np.sin(q)[None,:,None]*n2[:,None]).reshape(-1,3); I=[]
    for i in range(len(a)-1):
        for j in range(4): x=i*4+j; z=i*4+(j+1)%4; I+=[x,z,x+4,z,z+4,x+4]
    civ.append((P,N,np.zeros((len(P),2)),np.array(I)))
    for i in range(6,108,9):
        for s in (1,-1): V=torna([(0,.0015),(.016,.0001)],5); P,N=yon(V[0],V[1],n1[i]*.8+s*np.array([0,.9,0])+tg[i]*.2,m[i]); civ.append((P,N,V[2],V[3]))
    C=birles(civ); rs=cc0.dok('rusty_metal_02')['alb'].convert('RGB').resize((128,128)); C[2]=C[0][:,[0,1]]*6
    S['sopa']=[(B[0],B[1],U,B[3],dict(name='ahsap',col=[.80,.70,.62,1],rough=1.,metal=1.,alb=wd,nor=wn,mr=wr)),(T[0],T[1],T[2],T[3],dict(name='bant',col=[.030,.030,.032,1],rough=.82,metal=0.)),(*C,dict(name='civi',col=[.85,.82,.80,1],rough=.45,metal=.75,alb=rs))]
    # molotof şişesi
    ss_=torna([(-.105,0.),(-.105,.030),(-.100,.0345),(-.02,.0350),(.025,.0335),(.052,.022),(.075,.0145),(.112,.0135),(.114,.0155),(.122,.0155),(.123,.0125)],20); sv=torna([(-.100,.0),(-.100,.0315),(-.03,.0318),(-.012,.0318),(-.012,0.)],16); bz=torna([(.10,.0118),(.122,.0135),(.130,.0165),(.142,.0145),(.158,.0165),(.176,.010),(.186,.002)],11); bz[0][:,0]+=.004*np.sin(bz[0][:,1]*140); f=cc0.dok('Fabric004'); 
    S['sise']=[(*sv,dict(name='benzin',col=[.55,.36,.08,1],rough=.15,metal=0.)),(*ss_,dict(name='cam',col=[.10,.20,.08,.62],rough=.06,metal=.1,mode='BLEND')),(*bz,dict(name='bez',col=[.62,.56,.46,1],rough=.95,metal=0.,alb=f['alb'].convert('RGB').resize((256,256)),nor=f['nor'].convert('RGB').resize((256,256)),emn=[.35,.10,.01]))]
    S['kalkan']=kalkan(); return S
def kalkan():
    """kavisli polikarbon kalkan: ortası 0, dışbükey -Z"""
    W_,H_,R=.56,1.02,.62; nx,ny=14,20; a=np.linspace(-W_/2/R,W_/2/R,nx+1); y=np.linspace(-H_/2,H_/2,ny+1); A,Y=np.meshgrid(a,y)
    def yuz(kal,ic): 
        rr=R+kal; P=np.stack([np.sin(A)*rr,Y,R-np.cos(A)*rr],-1).reshape(-1,3); N=np.stack([np.sin(A),0*A,-np.cos(A)],-1).reshape(-1,3)*(1 if not ic else -1); U=np.stack([(A/a[-1]+1)/2,1-(Y/H_+.5)],-1).reshape(-1,2); I=[]
        for i in range(ny):
            for j in range(nx): q=i*(nx+1)+j; I+=[q,q+nx+1,q+1,q+1,q+nx+1,q+nx+2] if not ic else [q,q+1,q+nx+1,q+1,q+nx+2,q+nx+1]
        return P,N,U,np.array(I)
    Q=(512,928); im=Image.new('RGBA',Q,(150,165,172,70)); d=ImageDraw.Draw(im); g=ku.gurultu(Q[1],Q[0],14,91); g2=ku.gurultu(Q[1],Q[0],70,92); ar=np.asarray(im).astype(float).copy(); k=np.clip((g-.45)*2,0,1)*np.clip(g2*1.4-.2,0,1); ar[...,:3]=ar[...,:3]*(1-k[...,None]*.6)+np.array([70,58,42])*k[...,None]*.6; ar[...,3]=70+95*k
    im=Image.fromarray(np.clip(ar,0,255).astype(np.uint8)); d=ImageDraw.Draw(im); r=np.random.default_rng(3)
    for _ in range(170): x,y0=r.uniform(20,490),r.uniform(20,900); L=r.exponential(38); t=r.normal(.9,.5); d.line((x,y0,x+np.cos(t)*L,y0+np.sin(t)*L),fill=(215,222,226,int(r.uniform(50,150))),width=1)
    # kenar çerçevesi, polis bandı, kızıl çarpı
    for e in range(20): d.rectangle((e,e,Q[0]-1-e,Q[1]-1-e),outline=(22,23,25,255))
    d.rectangle((60,560,452,690),fill=(18,28,56,235)); ft=ImageFont.truetype(ku.FONT,128); bb=d.textbbox((0,0),'POLİS',font=ft); d.text((256-(bb[0]+bb[2])/2,625-(bb[1]+bb[3])/2),'POLİS',font=ft,fill=(225,228,232,240))
    for p in ((95,120,420,500),(420,120,95,500)):
        x0,y0,x1,y1=p; n=60
        for i in range(n+1): t=i/n; x=x0+(x1-x0)*t+r.normal(0,2); y=y0+(y1-y0)*t; q=15+r.normal(0,2); d.ellipse((x-q,y-q,x+q,y+q),fill=(140,14,12,225))
        for _ in range(4): t=r.uniform(.2,.95); x=x0+(x1-x0)*t; y=y0+(y1-y0)*t; L=r.uniform(30,110); d.line((x,y,x+2,y+L),fill=(130,12,10,215),width=5)
    a_=np.asarray(im).copy(); a_[...,3]=np.asarray(im.split()[3].filter(ImageFilter.GaussianBlur(.6))); im=Image.fromarray(a_).transpose(Image.FLIP_LEFT_RIGHT)
    P,N,U,I=yuz(0,False); P2,N2,U2,I2=yuz(-.005,True); M=dict(name='kalkan',col=[1,1,1,1],rough=.18,metal=0.,alb=im,mode='BLEND')
    b=[]
    for y_ in (-.09,.09): V=torna([(0,.010),(.05,.010)],8); p,n=yon(V[0],V[1],(0,0,1),(0,y_,0.002)); b.append((p,n,V[2],V[3]))
    V=torna([(-.10,.012),(.10,.012)],8); b.append((V[0]+[0,0,.05],V[1],V[2],V[3])); return [(np.concatenate([P,P2]),np.concatenate([N,N2]),np.concatenate([U,U2]),np.concatenate([I,I2+len(P)]),M),(*birles(b),dict(name='kulp',col=[.03,.03,.032,1],rough=.7,metal=0.))]
# el içi yerleşim: sütunlar silah X,Y,Z -> hand_r yerel
def eloturt(ad):
    if ad in('shotgun','pistol'):
        nam=np.array([-.15,.95,.25]) if ad=='shotgun' else np.array([-.03,1.,.07]); nam/=np.linalg.norm(nam); u=np.array([0,0,1.]); u-=nam*(u@nam); u/=np.linalg.norm(u); R=np.stack([np.cross(u,-nam),u,-nam],1); o=np.array([-.036,.088,.012]) if ad=='shotgun' else np.array([-.034,.088,.022])
    else: y=np.array([-.05,.12,1.]); y/=np.linalg.norm(y); x=np.array([1.,0,0]); x-=y*(x@y); x/=np.linalg.norm(x); R=np.stack([x,y,np.cross(x,y)],1); o=np.array([-.036,.090,.0 if ad=='sopa' else .01])
    M=np.eye(4); M[:3,:3]=R; M[:3,3]=o; return M
if __name__=='__main__':
    S=uret()
    for a,p in S.items(): yaz(a,p); print(a,sum(len(x[3]) for x in p)//3,os.path.getsize(CIK+a+'.glb')//1024,'KB')
    for a in ('shotgun','pistol','sopa','sise'): print(a,np.round(eloturt(a),4).tolist())
