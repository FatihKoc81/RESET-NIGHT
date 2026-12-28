"""İkili FBX okuyucu: ağ (çokgen->üçgen), deri kümeleri, iskelet, malzeme, eğriler."""
import struct,zlib,numpy as np
class D:
    __slots__=('n','p','c')
    def __init__(s,n,p,c): s.n=n;s.p=p;s.c=c
    def g(s,n): 
        for x in s.c:
            if x.n==n: return x
    def a(s,n): return [x for x in s.c if x.n==n]
def oku(path):
    d=open(path,'rb').read(); assert d[:18]==b'Kaydara FBX Binary',path; ver=struct.unpack('<I',d[23:27])[0]; big=ver>=7500; H='<QQQB' if big else '<IIIB'; hs=struct.calcsize(H); nul=25 if big else 13
    T={b'f':np.float32,b'd':np.float64,b'i':np.int32,b'l':np.int64,b'b':np.int8,b'c':np.int8}
    def rec(o):
        e,np_,pl,nl=struct.unpack(H,d[o:o+hs]); o+=hs
        if e==0: return None,o
        name=d[o:o+nl].decode('latin1'); o+=nl; pe=o+pl; P=[]
        for _ in range(np_):
            t=d[o:o+1]; o+=1
            if t in b'YCIFDL':
                f={b'Y':'<h',b'C':'<b',b'I':'<i',b'F':'<f',b'D':'<d',b'L':'<q'}[t]; k=struct.calcsize(f); P.append(struct.unpack(f,d[o:o+k])[0]); o+=k
            elif t in b'fdilbc':
                n,enc,cl=struct.unpack('<III',d[o:o+12]); o+=12; dt=np.dtype(T[t]); raw=d[o:o+cl] if enc else d[o:o+n*dt.itemsize]; o+=cl if enc else n*dt.itemsize
                P.append(np.frombuffer(zlib.decompress(raw) if enc else raw,dt))
            else:
                n=struct.unpack('<I',d[o:o+4])[0]; o+=4; P.append(d[o:o+n] if t==b'R' else d[o:o+n].decode('utf8','replace')); o+=n
        o=pe; C=[]
        while o<e:
            c,o=rec(o)
            if c is None: break
            C.append(c)
        return D(name,P,C),e
    o=27; R=[]
    while o<len(d)-nul:
        n,o=rec(o)
        if n is None: break
        R.append(n)
    return D('kok',[],R)
def eul(x,y,z,order=0):
    x,y,z=np.radians([x,y,z]); cx,sx,cy,sy,cz,sz=np.cos(x),np.sin(x),np.cos(y),np.sin(y),np.cos(z),np.sin(z)
    X=np.array([[1,0,0],[0,cx,-sx],[0,sx,cx]]);Y=np.array([[cy,0,sy],[0,1,0],[-sy,0,cy]]);Z=np.array([[cz,-sz,0],[sz,cz,0],[0,0,1]]); return Z@Y@X
def M4(R=np.eye(3),t=(0,0,0)): m=np.eye(4);m[:3,:3]=R;m[:3,3]=t;return m
class Sahne:
    def __init__(s,path):
        s.r=oku(path); s.ob={}; s.up={}; s.dn={}
        for o in s.r.g('Objects').c: s.ob[o.p[0]]=o
        for c in s.r.g('Connections').c: a,b=c.p[1],c.p[2]; s.dn.setdefault(b,[]).append((a,c.p[3] if len(c.p)>3 else None)); s.up.setdefault(a,[]).append((b,c.p[3] if len(c.p)>3 else None))
        g=s.r.g('GlobalSettings'); s.gs={x.p[0]:x.p[4:] for x in g.g('Properties70').c} if g else {}
    def ad(s,i): return s.ob[i].p[1].split('\0')[0]
    def pr(s,o): q=o.g('Properties70'); return {x.p[0]:x.p[4:] for x in q.c} if q else {}
    def cocuk(s,i,n,t=None): return [a for a,_ in s.dn.get(i,[]) if a in s.ob and s.ob[a].n==n and (t is None or s.ob[a].p[2]==t)]
    def baba(s,i): 
        for b,_ in s.up.get(i,[]):
            if b in s.ob and s.ob[b].n=='Model': return b
    def yerel(s,i,T=None,R=None,S=None):
        p=s.pr(s.ob[i]); g=lambda k,d: np.array(p.get(k,d),float)[:3]
        t=g('Lcl Translation',[0,0,0]) if T is None else T; r=g('Lcl Rotation',[0,0,0]) if R is None else R; c=g('Lcl Scaling',[1,1,1]) if S is None else S
        pre=eul(*g('PreRotation',[0,0,0])); post=eul(*g('PostRotation',[0,0,0])); rp=M4(t=g('RotationPivot',[0,0,0])); sp=M4(t=g('ScalingPivot',[0,0,0]))
        return M4(t=t)@M4(t=g('RotationOffset',[0,0,0]))@rp@M4(pre@eul(*r)@post.T)@np.linalg.inv(rp)@M4(t=g('ScalingOffset',[0,0,0]))@sp@np.diag([*c,1.])@np.linalg.inv(sp)
    def dunya(s,i):
        m=s.yerel(i); b=s.baba(i); return s.dunya(b)@m if b else m
    def geo(s,i):
        p=s.pr(s.ob[i]); g=lambda k,d: np.array(p.get(k,d),float)[:3]; return M4(eul(*g('GeometricRotation',[0,0,0])),g('GeometricTranslation',[0,0,0]))@np.diag([*g('GeometricScaling',[1,1,1]),1.])
    def aglar(s):
        """[dict(ad,P,N,U,I,mat(ucgen),malz[isim],J,Wt,kemik[(id)],B[ters bağ])] dünya uzayı (bağlama pozu)"""
        o=[]
        for i,m in s.ob.items():
            if m.n!='Model': continue
            for gi in s.cocuk(i,'Geometry','Mesh'):
                g=s.ob[gi]; V=g.g('Vertices').p[0].reshape(-1,3).astype(float); X=g.g('PolygonVertexIndex').p[0]; end=np.where(X<0)[0]; X=np.where(X<0,~X,X); st=np.r_[0,end[:-1]+1]; n=end-st+1
                tri=[];pt=[]
                for k in range(3,int(n.max())+1 if len(n) else 3):
                    q=np.where(n>=k)[0]; tri.append(np.stack([st[q],st[q]+k-2,st[q]+k-1],1)); pt.append(q)
                tri=np.concatenate(tri);pt=np.concatenate(pt); 
                def katman(n1,n2,ix,w):
                    l=g.g(n1)
                    if l is None: return None
                    d=l.g(n2).p[0].reshape(-1,w).astype(float); ref=l.g('ReferenceInformationType').p[0]; mp=l.g('MappingInformationType').p[0]
                    if ref!='Direct' and l.g(ix) is not None: d=d[np.maximum(l.g(ix).p[0],0)]
                    return d if mp=='ByPolygonVertex' else d[X]
                N=katman('LayerElementNormal','Normals','NormalsIndex',3); U=katman('LayerElementUV','UV','UVIndex',2)
                ml=g.g('LayerElementMaterial'); mt=np.zeros(len(tri),int)
                if ml is not None: q=ml.g('Materials').p[0]; mt=(q[pt] if ml.g('MappingInformationType').p[0]=='ByPolygon' else np.full(len(tri),q[0]))
                corner=tri.reshape(-1); key=np.c_[X[corner],np.round((N if N is not None else np.zeros((len(X),3)))[corner]*1000).astype(int),np.round((U if U is not None else np.zeros((len(X),2)))[corner]*100000).astype(int)]
                _,f,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); c=corner[f]; cp=X[c]; P=V[cp]; NN=N[c] if N is not None else None; UU=U[c] if U is not None else np.zeros((len(P),2))
                J=[];W=[];kb=[];B=[]
                dw=[]
                for sk in s.cocuk(gi,'Deformer','Skin'):
                    for cl in s.cocuk(sk,'Deformer','Cluster'):
                        c_=s.ob[cl]; bn=s.cocuk(cl,'Model')
                        if not bn or c_.g('Indexes') is None: continue
                        TL=c_.g('TransformLink').p[0].reshape(4,4).T; TM=c_.g('Transform').p[0].reshape(4,4).T; dw.append((len(kb),c_.g('Indexes').p[0],c_.g('Weights').p[0])); kb.append(bn[0]); B.append(TL)
                WM=np.zeros((len(V),max(1,len(kb))),np.float32)
                for k,ix,w in dw: WM[ix,k]+=w
                o.append(dict(ad=s.ad(i),id=i,P=P,N=NN,U=UU,I=inv.reshape(-1).astype(np.int64),mat=mt,malz=[(s.ad(a),a) for a in s.cocuk(i,'Material')],W=WM[cp],kemik=kb,B=B,G=s.dunya(i)@s.geo(i)))
        return o
    def dokular(s,mi):
        return {k:(s.ob[t].g('RelativeFilename') or s.ob[t].g('FileName')).p[0] for t,k in s.dn.get(mi,[]) if t in s.ob and s.ob[t].n=='Texture'}
