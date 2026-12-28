"""Kişi üretici: kaynak insan modelini (Rocketbox FBX ya da GLB) ortak iskelete (Mesh2Motion adları/dinlenme pozu) oturtur, tek atlas dokuyla GLB yazar."""
import sys,os,json,numpy as np
sys.path.insert(0,'/home/claude/at')
import glt,deri,mopt,fbx
from PIL import Image
M2M='/home/claude/mesh2motion/mesh2motion-app/static/assets/human/'
_g=mopt.load(M2M+'skeleton.glb'); _W,_par=deri.dunya(_g); _n=_g.j['nodes']; _ix={x['name']:i for i,x in enumerate(_n)}
def _sira():
    o=[]
    def go(i):
        a=_n[i]['name']
        if 'leaf' not in a and a!='Armature': o.append(a)
        for c in _n[i].get('children',[]): go(c)
    go(_ix['root']); return o
KEMIK=_sira(); BABA={k:(_n[_par[_ix[k]]]['name'] if _n[_par[_ix[k]]]['name'] in KEMIK else None) for k in KEMIK}
RT={k:_W[_ix[k]][:3,:3]/np.linalg.norm(_W[_ix[k]][:3,:3],axis=0) for k in KEMIK}; TT={k:_W[_ix[k]][:3,3] for k in KEMIK}
LEAF={}
for i,x in enumerate(_n):
    if 'leaf' in x['name']: LEAF[_n[_par[i]]['name']]=_W[i][:3,3]
F='thumb index middle ring pinky'.split()
def biped(n):
    n=n.replace('Bip01 ','').replace('Bip01','root'); r={'root':'root','Pelvis':'pelvis','Spine':'spine_01','Spine1':'spine_02','Spine2':'spine_03','Neck':'neck_01','Head':'head'}
    if n in r: return r[n]
    if n[:2] in ('L ','R '):
        s='_'+n[0].lower(); q=n[2:]; t={'Clavicle':'clavicle','UpperArm':'upperarm','Forearm':'lowerarm','Hand':'hand','Thigh':'thigh','Calf':'calf','Foot':'foot','Toe0':'ball'}
        if q in t: return t[q]+s
        if q.startswith('Finger'): f=q[6:]; return f"{F[int(f[0])]}_0{int(f[1])+1 if len(f)>1 else 1}{s}"
    return None
class Kisi:
    """yuz: [dict(P,N,U,I,W{kemik adı sütunları},doku=dict(alb,nor,pur),ad)] metre, +Y yukarı, +Z ileri"""
    def __init__(s): s.yuz=[]; s.eklem={}
def _dunyaN(N,M): N=N@np.linalg.inv(M[:3,:3]); return N/(np.linalg.norm(N,axis=1,keepdims=True)+1e-12)
YUZ_AD=['ofke','kirp','konus']
def _yuz_sekil(P,ad,B,W):
    """yüz kemiklerinden üç ifade: öfke/bağırma, göz kırpma, konuşma. Dönüş: 3 x n x 3 yer değiştirme (metre)"""
    ix={a.replace('Bip01 ',''):j for j,a in enumerate(ad)}; o=np.zeros((3,len(P),3))
    if 'MJaw' not in ix: return o
    def ekle(i,kem,t=(0,0,0),rx=0.):
        if kem not in ix: return
        j=ix[kem]; c=B[j][:3,3]/100; w=W[:,j][:,None]; a=np.radians(rx); d=P-c; r=np.stack([d[:,0],d[:,1]*np.cos(a)-d[:,2]*np.sin(a),d[:,1]*np.sin(a)+d[:,2]*np.cos(a)],1)-d; o[i]+=w*(r+np.array(t)/1000.)
    for i,g in ((0,15.),(2,8.)):   # çene ve ona bağlı dudak, dil
        for k in ('MJaw','MBottomLip','RMouthBottom','LMouthBottom','MTongue'):
            if k in ix: j=ix[k]; c=B[ix['MJaw']][:3,3]/100; a=np.radians(g); d=P-c; r=np.stack([d[:,0],d[:,1]*np.cos(a)-d[:,2]*np.sin(a),d[:,1]*np.sin(a)+d[:,2]*np.cos(a)],1)-d; o[i]+=W[:,j][:,None]*r
        for s,x in (('R',-1),('L',1)): ekle(i,s+'MouthCorner',(x*(2.5 if i==0 else -1.),-3.5*g/15,-2.))
    for s,x in (('R',-1),('L',1)):
        ekle(0,s+'InnerEyebrow',(-x*3.,-7.5,2.)); ekle(0,s+'OuterEyebrow',(-x*1.5,-1.5,1.)); ekle(0,s+'Cheek',(x*1.5,4.,2.)); ekle(0,s+'EyeBlinkTop',(0,-3.,1.)); ekle(0,s+'EyeBlinkBottom',(0,4.,1.))
        ekle(1,s+'EyeBlinkTop',(0,-15.5,4.5)); ekle(1,s+'EyeBlinkBottom',(0,6.,2.)); ekle(1,s+'OuterEyebrow',(0,-1.5,0)); ekle(1,s+'InnerEyebrow',(0,-1.5,0))
    ekle(0,'MMiddleEyebrow',(0,-6.5,3.)); ekle(0,'MUpperLip',(0,4.5,1.)); ekle(0,'MNose',(0,2.5,0.)); return o
def rocket(yol,atla=()):
    s=fbx.Sahne(yol); k=Kisi(); td=os.path.join(os.path.dirname(os.path.dirname(yol)),'Textures')
    for m in s.aglar():
        G=m['G']; P=m['P']@G[:3,:3].T+G[:3,3]; N=_dunyaN(m['N'],G); ad=[s.ad(b) for b in m['kemik']]; pr=[s.baba(b) for b in m['kemik']]
        for a,b in zip(ad,m['B']):
            h=biped(a)
            if h: k.eklem[h]=b[:3,3]/100
        W=np.zeros((len(P),len(KEMIK)),np.float32)
        for j,b in enumerate(m['kemik']):
            q=b
            while q is not None and biped(s.ad(q)) is None: q=s.baba(q)
            h=biped(s.ad(q)) if q else 'pelvis'
            if h=='root': h='pelvis'
            W[:,KEMIK.index(h)]+=m['W'][:,j]
        SK=_yuz_sekil(P/100,ad,m['B'],m['W']); mk=np.abs(SK).max((0,2))>2e-5
        if mk.any(): k.sekil=getattr(k,'sekil',[]); k.sekil.append((P[mk]/100,SK[:,mk]))
        for t,(mn,mi) in enumerate(m['malz']):
            if any(x in mn for x in atla): continue
            T=m['I'].reshape(-1,3)[m['mat']==t]
            if not len(T): continue
            I,p,n,u,w=glt.compact(T,P/100,N,m['U'],W); dk=s.dokular(mi); f=lambda c: os.path.join(td,dk[c].split('\\')[-1]) if c in dk else None
            u=u.copy(); u[:,1]=1-u[:,1]; k.yuz.append(dict(ad=mn,P=p,N=n,U=u,I=I,W=w,alb=f('DiffuseColor'),nor=f('NormalMap'),pur=f('SpecularColor'),tip='parlak'))
    return k
def minrot(a,b):
    a=a/np.linalg.norm(a); b=b/np.linalg.norm(b); v=np.cross(a,b); c=a@b
    if c<-.9999: raise ValueError
    K=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]); return np.eye(3)+K+K@K/(1+c)
def cerceve(y,z): y=y/np.linalg.norm(y); x=np.cross(y,z); x/=np.linalg.norm(x); return np.stack([x,y,np.cross(x,y)],1)
def eksen(R,ax):
    """R'nin ax etrafındaki bükülmesi (radyan)"""
    ax=ax/np.linalg.norm(ax); t=np.cross(ax,[1,0,0] if abs(ax[0])<.8 else [0,1,0]); t/=np.linalg.norm(t); r=R@t; r-=ax*(r@ax); return np.arctan2(np.cross(t,r)@ax,t@r)
def don(ax,a): ax=ax/np.linalg.norm(ax); K=np.array([[0,-ax[2],ax[1]],[ax[2],0,-ax[0]],[-ax[1],ax[0],0]]); return np.eye(3)+np.sin(a)*K+(1-np.cos(a))*K@K
def oturt(k):
    """eklemlerden D (kaynak poz->dinlenme) ve yeni konumlar"""
    p=k.eklem; D={};
    for b in KEMIK:
        if b not in p: p[b]=None
    p['root']=np.zeros(3)
    for b in KEMIK:
        a=BABA[b]; Da=D[a] if a else np.eye(3); s=b[-2:]; g=b[:-2]
        if p[b] is None:
            D[b]=Da; p[b]=p[a]+ (np.linalg.inv(Da)@(TT[b]-TT[a]))*.95; continue
        if g=='upperarm': D[b]=minrot(p['lowerarm'+s]-p[b],TT['lowerarm'+s]-TT[b])
        elif g=='lowerarm':
            v=TT['hand'+s]-TT[b]; X=minrot(Da@(p['hand'+s]-p[b]),v)@Da
            Hs=cerceve(p['middle_01'+s]-p['hand'+s],p['pinky_01'+s]-p['index_01'+s]); Ht=cerceve(TT['middle_01'+s]-TT['hand'+s],TT['pinky_01'+s]-TT['index_01'+s]); H=Ht@Hs.T; k.el=getattr(k,'el',{}); k.el[s]=H
            t=eksen(H@X.T,v); k.bukum=getattr(k,'bukum',{}); k.bukum[s]=np.degrees(t); D[b]=don(v,t*.55)@X
        elif g=='hand': D[b]=k.el[s]
        elif g=='thigh': D[b]=minrot(p['calf'+s]-p[b],TT['calf'+s]-TT[b])
        elif g=='calf': D[b]=minrot(Da@(p['foot'+s]-p[b]),TT['foot'+s]-TT[b])@Da
        elif g=='foot':
            a1=p['ball'+s]-p[b]; a2=TT['ball'+s]-TT[b]; D[b]=don(np.array([0,1.,0]),np.arctan2(a2[0],a2[2])-np.arctan2(a1[0],a1[2]))
        elif g=='ball': D[b]=Da
        elif g[:-3] in F:
            i=int(g[-1]); c=f'{g[:-1]}{i+1}{s}'
            if c in p and p.get(c) is not None: D[b]=minrot(Da@(p[c]-p[b]),TT[c]-TT[b])@Da
            else: D[b]=Da
        else: D[b]=np.eye(3)
    q={}
    for b in KEMIK: a=BABA[b]; q[b]=p[b].copy() if a is None else q[a]+D[a]@(p[b]-p[a])
    k.D=D;k.q=q; return k
def cv(p): return Image.open(p) if isinstance(p,str) else p
def atlas(k,W,H,yer,q=92):
    """yer: {malzeme adı: (x,y,w,h)} piksel. UV'leri taşır, tek yüzey verir; alb/nor/orm döndürür"""
    A=Image.new('RGB',(W,H),(60,60,60)); Nn=Image.new('RGB',(W,H),(128,128,255)); O=Image.new('RGB',(W//2,H//2),(255,200,0)); out=[]
    for y in k.yuz:
        x0,y0,w,h=yer[y['ad']]; pd=4; bx=(w,h)
        if y['ad'] not in getattr(k,'_c',{}):
            a=cv(y['alb']).convert('RGB').resize(bx,Image.LANCZOS)
            if y.get('renk'): a=y['renk'](a)
            A.paste(a,(x0,y0))
            if y.get('nor') is not None: Nn.paste(cv(y['nor']).convert('RGB').resize(bx,Image.LANCZOS),(x0,y0))
            if y['tip']=='parlak':
                sp=np.asarray(cv(y['pur']).convert('L').resize((w//2,h//2),Image.LANCZOS)).astype(float)/255 if y.get('pur') is not None else np.zeros((h//2,w//2)); r=np.clip(y.get('kaba',.93)-sp*y.get('parla',.9),.18,1); o=np.stack([np.ones_like(r),r,np.zeros_like(r)+y.get('metal',0)],2)
            else: o=np.asarray(cv(y['pur']).convert('RGB').resize((w//2,h//2),Image.LANCZOS)).astype(float)/255 if y.get('pur') is not None else np.stack([np.ones((h//2,w//2)),np.full((h//2,w//2),y.get('kaba',.8)),np.zeros((h//2,w//2))],2)
            O.paste(Image.fromarray((o*255).astype(np.uint8)),(x0//2,y0//2)); k._c=getattr(k,'_c',{}); k._c[y['ad']]=1
        T=y['I'].reshape(-1,3); U=y['U']; fl=np.floor(U[T].mean(1)+1e-6); u=U[T]-fl[:,None]; k.tas=getattr(k,'tas',0)+int(((u<-.02)|(u>1.02)).any((1,2)).sum())
        u=np.clip(u,.5/w,1-.5/w).reshape(-1,2); idx=T.reshape(-1); u=u*[w/W,h/H]+[x0/W,y0/H]
        key=np.c_[idx,np.round(u*65536).astype(int)]; _,f,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); out.append((y['P'][idx[f]],y['N'][idx[f]],u[f],inv.reshape(-1),y['W'][idx[f]]))
    b=0;I=[]
    for o in out: I.append(o[3]+b); b+=len(o[0])
    return dict(P=np.concatenate([o[0] for o in out]),N=np.concatenate([o[1] for o in out]),U=np.concatenate([o[2] for o in out]),W=np.concatenate([o[4] for o in out]),I=np.concatenate(I)),A,Nn,O
def iskelet(w,k):
    """GLB'ye Armature+kemikler ekler; kemik düğüm sırası döndürür"""
    nd=w.j['nodes']; nd.append(dict(name='Armature',children=[])); at=len(nd)-1; ix={}
    for b in KEMIK:
        a=BABA[b]; Ra=RT[a] if a else np.eye(3); qa=k.q[a] if a else np.zeros(3); R=Ra.T@RT[b]; nd.append(dict(name=b,translation=(Ra.T@(k.q[b]-qa)).tolist(),rotation=quat(R).tolist())); ix[b]=len(nd)-1; p=nd[ix[a]] if a else nd[at]; p.setdefault('children',[]).append(ix[b])
    return at,ix
def quat(R):
    t=np.trace(R)
    if t>0: s=np.sqrt(t+1)*2; q=[(R[2,1]-R[1,2])/s,(R[0,2]-R[2,0])/s,(R[1,0]-R[0,1])/s,s/4]
    else:
        i=int(np.argmax(np.diag(R))); j=(i+1)%3; l=(i+2)%3; s=np.sqrt(max(1e-12,1+R[i,i]-R[j,j]-R[l,l]))*2; q=[0,0,0,0]; q[i]=s/4; q[j]=(R[j,i]+R[i,j])/s; q[l]=(R[l,i]+R[i,l])/s; q[3]=(R[l,j]-R[j,l])/s
    q=np.array(q); return q/np.linalg.norm(q)
def dort(W):
    J=np.argsort(-W,1)[:,:4]; V=np.take_along_axis(W,J,1); V=V/np.maximum(V.sum(1,keepdims=True),1e-9); return J,V
def sekil_bul(k,P):
    """son köşelerin yüz ifadesi kaymaları: kaynak köşeyle birebir eşleşir"""
    o=np.zeros((3,len(P),3))
    for Q,S in getattr(k,'sekil',[]):
        t={tuple(q):i for i,q in enumerate(np.round(Q*20000).astype(int).tolist())}
        for j,p in enumerate(np.round(P*20000).astype(int).tolist()):
            i=t.get(tuple(p))
            if i is not None: o[:,j]=S[:,i]
    return o
def kapanma(yz,isin=384,uzak=.42):
    """köşe başına kapanma: ağız içi, yaka, koltuk altı, bacak arası, katlar koyulaşır (kapalı ağızda diş siyaha yakın olur)"""
    import subprocess,tempfile,os
    P=np.concatenate([m['P'] for m,_ in yz]).astype(np.float32); N=np.concatenate([m['N'] for m,_ in yz]).astype(np.float32); I=[];b=0
    for m,_ in yz: I.append(m['I'].reshape(-1,3)+b); b+=len(m['P'])
    I=np.concatenate(I).astype(np.int32); d=tempfile.mkdtemp(); open(d+'/g','wb').write(np.array([len(P),len(I)],np.int32).tobytes()+P.tobytes()+N.tobytes()+I.tobytes())
    subprocess.run(['/home/claude/at/ao',d+'/g',d+'/c',str(isin),str(uzak)],check=True); a=np.fromfile(d+'/c',np.float32).astype(float)
    # aynı yerdeki köşeler (doku dikişi) aynı değeri alsın, sonra komşularla yumuşat
    _,k=np.unique(P.round(4),axis=0,return_inverse=True); k=k.reshape(-1); n=np.bincount(k); o=lambda x:(np.bincount(k,x)/n)[k]
    a=o(a); e=np.concatenate([I[:,[0,1]],I[:,[1,2]],I[:,[2,0]]]); e=np.r_[e,e[:,::-1]]
    a=a*.6+.4*np.bincount(e[:,0],a[e[:,1]],len(a))/np.maximum(np.bincount(e[:,0],minlength=len(a)),1); a=o(a)
    a=np.clip((a-.06)/.80,.03,1)**1.15; r=[];b=0
    for m,_ in yz: r.append(a[b:b+len(m['P'])]**(1/2.2)); b+=len(m['P'])
    return r
def yaz(k,yuzeyler,yol,dis=None):
    """yuzeyler: [(mesh dict, malzeme dict)]"""
    w=glt.W(); w.dis=dis; at,ix=iskelet(w,k); B=np.array([np.linalg.inv(np.block([[k.D[b].T@RT[b],k.eklem[b][:,None]],[np.zeros((1,3)),np.ones((1,1))]])).T for b in KEMIK],np.float32)
    w.j['skins']=[dict(joints=[ix[b] for b in KEMIK],inverseBindMatrices=w.acc(B.reshape(-1,16),'MAT4'),skeleton=ix['root'])]; pr=[]; hd=[]
    golge=kapanma(yuzeyler)
    for (m,ml),gl in zip(yuzeyler,golge):
        J,V=dort(m['W']); mt=dict(name=ml['ad'],pbrMetallicRoughness=dict(roughnessFactor=1.0,metallicFactor=1.0)); 
        if 'alb' in ml: mt['pbrMetallicRoughness']['baseColorTexture']=dict(index=w.image(ml['alb'],ml.get('q',90),png=bool(ml.get('kesik'))))
        if 'renk' in ml: mt['pbrMetallicRoughness']['baseColorFactor']=ml['renk']
        if 'orm' in ml: mt['pbrMetallicRoughness']['metallicRoughnessTexture']=dict(index=w.image(ml['orm'],85,tur='orm'))
        else: mt['pbrMetallicRoughness'].update(roughnessFactor=ml.get('kaba',.2),metallicFactor=ml.get('metal',0))
        if 'nor' in ml: mt['normalTexture']=dict(index=w.image(ml['nor'],90,tur='nor'))
        if ml.get('saydam'): mt['alphaMode']='BLEND'
        if ml.get('kesik'): mt['alphaMode']='MASK'; mt['alphaCutoff']=.4
        if ml.get('cift'): mt['doubleSided']=True
        w.j['materials'].append(mt); pr.append(w.prim(m['P'],m['N'],m['U'],m['I'],len(w.j['materials'])-1,C=np.c_[gl,gl,gl,np.ones(len(gl))],J=J,Wt=V)); hd.append(sekil_bul(k,m['P']))
    ms=dict(name='Govde',primitives=pr)
    if getattr(k,'sekil',None):
        for p,h in zip(pr,hd): p['targets']=[dict(POSITION=w.acc(h[i].astype(np.float32),'VEC3',34962,True)) for i in range(3)]
        ms['extras']=dict(targetNames=YUZ_AD); ms['weights']=[0.,0.,0.]
    w.j['meshes'].append(ms); w.j['nodes'].append(dict(name='Govde',mesh=0,skin=0)); w.j['nodes'][at]['children'].append(len(w.j['nodes'])-1); w.j['scenes'][0]['nodes']=[at]; w.save(yol)
# ---- canlandırma
def klip(ad):
    g=mopt.load(M2M+f'animations/{ad}.glb'); a=g.j['animations'][0]; o={}; T=0
    for c in a['channels']:
        n=g.j['nodes'][c['target']['node']]['name']; p=c['target']['path']; s=a['samplers'][c['sampler']]; t=g.acc(s['input']).reshape(-1).astype(float); v=g.acc(s['output']).astype(float); T=max(T,t[-1])
        if n in KEMIK and (p=='rotation' or (p=='translation' and n in('pelvis','root'))): o[(n,p)]=(t,v)
    return o,T
def ornek(kl,t):
    r={}
    for (n,p),(tt,v) in kl.items():
        i=np.clip(np.searchsorted(tt,t)-1,0,max(0,len(tt)-2)); j=min(i+1,len(tt)-1); f=0 if j==i else np.clip((t-tt[i])/(tt[j]-tt[i]+1e-9),0,1); a,b=v[i],v[j]
        if p=='rotation' and a@b<0: b=-b
        x=a*(1-f)+b*f; r[(n,p)]=x/np.linalg.norm(x) if p=='rotation' else x
    return r
def Rq(q): return glt.trs(dict(rotation=q.tolist()))[:3,:3]
def poz(k,kl,t):
    """kemik dünya matrisleri (kişi iskeletinde)"""
    r=ornek(kl,t) if kl else {}; W={}; sc=k.q['pelvis'][1]/TT['pelvis'][1]
    for b in KEMIK:
        a=BABA[b]; Ra=RT[a] if a else np.eye(3); qa=k.q[a] if a else np.zeros(3); L=np.eye(4); L[:3,:3]=Rq(r[(b,'rotation')]) if (b,'rotation') in r else Ra.T@RT[b]; L[:3,3]=Ra.T@(k.q[b]-qa)
        if b=='pelvis' and (b,'translation') in r: L[:3,3]=r[(b,'translation')]*sc
        W[b]=(W[a] if a else np.eye(4))@L
    return W
def bukul(k,m,W):
    M=np.array([W[b]@np.linalg.inv(np.block([[k.D[b].T@RT[b],k.eklem[b][:,None]],[np.zeros((1,3)),np.ones((1,1))]])) for b in KEMIK]); J,V=dort(m['W']); T=(M[J]*V[...,None,None]).sum(1); P=np.einsum('nij,nj->ni',T[:,:3,:3],m['P'])+T[:,:3,3]; N=np.einsum('nij,nj->ni',T[:,:3,:3],m['N']); return P,N/np.linalg.norm(N,axis=1,keepdims=True)
def mixamo(n):
    n=n.split(':')[-1]; n=n.rsplit('_',1)[0] if n.rsplit('_',1)[-1].isdigit() else n
    r={'Hips':'pelvis','Spine':'spine_01','Spine1':'spine_02','Spine2':'spine_03','Chest':'spine_02','Neck':'neck_01','Head':'head','HeadTop_End':None}
    if n in r: return r[n]
    for p,s in (('Left','_l'),('Right','_r')):
        if n.startswith(p):
            q=n[len(p):]; t={'Shoulder':'clavicle','Arm':'upperarm','UpperArm':'upperarm','ForeArm':'lowerarm','LowerArm':'lowerarm','Hand':'hand','UpLeg':'thigh','UpperLeg':'thigh','Leg':'calf','LowerLeg':'calf','Foot':'foot','ToeBase':'ball','Toes':'ball'}
            if q in t: return t[q]+s
            for f in ('Thumb','Index','Middle','Ring','Pinky'):
                if q.startswith('Hand'+f) and q[-1] in '123': return f'{f.lower()}_0{q[-1]}{s}'
                if q==f+'Proximal': return f'{f.lower()}_01{s}'
                if q==f+'Intermediate': return f'{f.lower()}_02{s}'
    return None
def glbden(yol,olcek=1.,atla=(),kaydir={},ham=True):
    """ham: köşeleri bağlama uzayında (IBM) alır"""
    g=deri.ac(yol); k=Kisi(); Wd,par=deri.dunya(g); nd=g.j['nodes']; ms=g.mats(); sf=0
    for i,n in enumerate(nd):
        if 'mesh' not in n or 'skin' not in n: continue
        if any(x in n.get('name','') for x in atla if isinstance(x,str)): continue
        s=g.j['skins'][n['skin']]; B=g.acc(s['inverseBindMatrices']).astype(float).reshape(-1,4,4).transpose(0,2,1)
        ad=[nd[j]['name'] for j in s['joints']]
        for j,b in zip(s['joints'],B):
            h=mixamo(nd[j]['name']); 
            if h and h not in k.eklem:
                c=np.linalg.inv(b)[:3,3]*olcek
                if np.abs(c).max()>1e-6: k.eklem[h]=c
        kol=[]
        for j in s['joints']:
            q=j
            while q!=-1 and mixamo(nd[q]['name']) is None: q=par[q]
            kol.append(KEMIK.index(mixamo(nd[q]['name'])) if q!=-1 else KEMIK.index('pelvis'))
        kol=np.array(kol)
        for pr in g.j['meshes'][n['mesh']]['primitives']:
            a=pr['attributes']; P=g.acc(a['POSITION']).astype(float)*olcek; N=g.acc(a['NORMAL']).astype(float); U=g.acc(a['TEXCOORD_0']).astype(float); I=g.acc(pr['indices']).reshape(-1).astype(np.int64); J,V=deri.jw(g,pr); W=np.zeros((len(P),len(KEMIK)),np.float32)
            for c in range(J.shape[1]): np.add.at(W,(np.arange(len(P)),kol[J[:,c]]),V[:,c])
            m=ms[pr.get('material',0)]; 
            if m['name'] in atla: continue
            for kk,d in kaydir.items():
                if kk==m['name']: P=P+np.array(d)
            k.yuz.append(dict(ad=m['name'],P=P,N=N/np.linalg.norm(N,axis=1,keepdims=True),U=U,I=I,W=W,alb=m['alb'],nor=m['nor'],pur=m['mr'],tip='orm',kaba=m['rough'],metal=m['metal']))
    e=k.eklem
    if 'spine_03' not in e:
        e['spine_03']=e['spine_02']*.45+e['neck_01']*.55; a,b=KEMIK.index('spine_02'),KEMIK.index('spine_03'); y0,y1=e['spine_02'][1]+.03,e['neck_01'][1]-.03
        for y in k.yuz: t=np.clip((y['P'][:,1]-y0)/(y1-y0),0,1); t=t*t*(3-2*t); y['W'][:,b]=y['W'][:,a]*t; y['W'][:,a]*=1-t
    for s in ('_l','_r'):
        if 'pinky_01'+s not in e:
            d=e['middle_01'+s]-e['index_01'+s]
            for q,f in (('ring',.55),('pinky',1.1)):
                for i in (1,2): e[f'{q}_0{i}{s}']=e[f'middle_0{i}{s}']+d*f
            c1,c2=KEMIK.index('middle_01'+s),KEMIK.index('middle_02'+s)
        for f in F:
            if f'{f}_03{s}' not in e and f'{f}_02{s}' in e: e[f'{f}_03{s}']=e[f'{f}_02{s}']*1.75-e[f'{f}_01{s}']*.75
        for f in F:
            if f!='thumb' and f'{f}_03{s}' in e: pass
    return k
def sade(m,hedef,onem=None):
    I=glt.simplify(m['P'],m['I'],hedef,imp=onem); I,P,N,U,W=glt.compact(I,m['P'],m['N'],m['U'],m['W']); return dict(P=P,N=N,U=U,W=W,I=I)
def sahnele(k,yuz,kl=None,t=0,yaw=.5,sz=(300,420),spp=12,fov=32,mes=4.,yuks=.95,ek=None,gun=True):
    import sahne
    s=sahne.Scene(); W=poz(k,kl,t)
    for m,ml in yuz:
        mt=s.mat(dict(col=ml.get('renk',[1,1,1,1]),rough=1 if 'orm' in ml else ml.get('kaba',.2),metal=1 if 'orm' in ml else 0,alb=ml.get('alb'),nor=ml.get('nor'),mr=ml.get('orm'),mode='BLEND' if ml.get('saydam') else ('MASK' if ml.get('kesik') else 'OPAQUE')),4096); P,N=bukul(k,m,W); s.add(P,N,m['U'],m['I'],mt)
    if ek: ek(s,W)
    sahne.ground(s,0,12,(.35,.35,.36)); s.sun((-.4,-.8,-.55),(3,2.9,2.7)); s.sky=((.5,.55,.65),(.45,.45,.48),(.2,.2,.2)); c=np.array([0,yuks,0]); e=c+mes*np.array([np.sin(yaw),.12,np.cos(yaw)]); return s.render(e,c,fov,sz,spp,3)
