import re,os,glob,numpy as np
from PIL import Image
FM={0:np.float32,1:np.float16,2:np.uint8,3:np.int8,4:np.uint16,5:np.int16}
def mesh(path):
    s=open(path).read(); ib=np.frombuffer(bytes.fromhex(re.search(r'm_IndexBuffer: ([0-9a-f]*)',s)[1]),np.uint32 if 'm_IndexFormat: 1' in s else np.uint16).astype(np.int64)
    vc=int(re.search(r'm_VertexCount: (\d+)',s)[1]); ch=[tuple(map(int,m)) for m in re.findall(r'- stream: (\d+)\s+offset: (\d+)\s+format: (\d+)\s+dimension: (\d+)',s)]
    d=np.frombuffer(bytes.fromhex(re.search(r'_typelessdata: ([0-9a-f]*)',s)[1]),np.uint8); st={}
    for a,o,f,n in ch:
        n&=15
        if n: st[a]=max(st.get(a,0),o+n*np.dtype(FM[f]).itemsize)
    base={};q=0
    for a in sorted(st): base[a]=q; q=(q+st[a]*vc+15)&~15
    def get(i):
        a,o,f,n=ch[i]; n&=15
        if not n: return None
        z=np.dtype(FM[f]).itemsize*n; ix=base[a]+np.arange(vc)[:,None]*st[a]+o+np.arange(z)[None]; return d[ix].copy().view(FM[f]).reshape(vc,n).astype(np.float64)
    P=get(0);N=get(1);U=get(4); subs=[(int(a)//ib.itemsize if False else int(a),int(b)) for a,b in re.findall(r'firstByte: (\d+)\s+indexCount: (\d+)',s)]
    P[:,0]*=-1;N[:,0]*=-1; I=ib.reshape(-1,3)[:,::-1].reshape(-1)
    if U is None: U=np.zeros((vc,2))
    U=U.copy(); U[:,1]=1-U[:,1]; return P,N,U,I
def texmap(root):
    g={}
    for m in glob.glob(root+'/**/*.meta',recursive=True):
        t=re.search(r'guid: (\w+)',open(m,errors='replace').read())
        if t: g[t[1]]=m[:-5]
    return g
def material(path,g,cache={}):
    s=open(path).read(); r=dict(name=os.path.basename(path)[:-4],col=[1,1,1,1],rough=.75,metal=0.,mode='OPAQUE')
    def t(k):
        m=re.search(k+r':\s+m_Texture: \{fileID: \d+, guid: (\w+)',s); p=g.get(m[1]) if m else None
        if p and p not in cache: cache[p]=Image.open(p); cache[p].load()
        return cache.get(p)
    r['alb']=t('_BaseMap') or t('_MainTex'); r['nor']=t('_BumpMap'); c=re.search(r'_BaseColor: \{r: ([\d.e-]+), g: ([\d.e-]+), b: ([\d.e-]+), a: ([\d.e-]+)',s)
    if c: r['col']=[float(x)**2.2 if i<3 else float(x) for i,x in enumerate(c.groups())]
    if '_ALPHATEST_ON' in s or re.search(r'_AlphaClip: 1',s) or 'TransparentCutout' in s: r['mode']='MASK'; r['cut']=.5
    r['two']=True; return r
def seti(root):
    """{nesne: [(P,N,U,I,malzeme)]} : dosya adındaki malzeme adına göre eşler"""
    g=texmap(root); ms={os.path.basename(p)[:-4]:p for p in glob.glob(root+'/materials/*.mat')}; out={}
    names=sorted({re.sub(r'_\d+$','',k) for k in ms},key=len,reverse=True)
    for p in sorted(glob.glob(root+'/meshes/*.asset')):
        b=os.path.basename(p)[:-6]; b0=re.sub(r'(_\d+){3}$','',b); cand=[n for n in names if b0.replace(' ','_').replace('#','').replace('__','_').endswith(n)] or [n for n in names if n in b0]
        n=cand[0] if cand else None; key=b0[:len(b0)-len(n)-1] if n and b0.endswith(n) else b0
        mp=next((ms[k] for k in ms if n and re.sub(r'_\d+$','',k)==n),None); out.setdefault(key,[]).append((*mesh(p),material(mp,g) if mp else dict(name='?',col=[.6,.6,.6,1],rough=.8,metal=0,two=True)))
    return out
