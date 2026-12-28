"""glTF/GLB okuyucu ve yazıcı (numpy + Pillow). Sahne: dünya uzayında üçgen parçaları."""
import json, struct, os, io, base64, urllib.parse
import numpy as np
from PIL import Image
CT={5120:np.int8,5121:np.uint8,5122:np.int16,5123:np.uint16,5125:np.uint32,5126:np.float32}
NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
def trs(n):
    if 'matrix' in n: return np.array(n['matrix'],float).reshape(4,4).T
    m=np.eye(4)
    x,y,z,w=n.get('rotation',[0,0,0,1])
    r=np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
    m[:3,:3]=r*np.array(n.get('scale',[1,1,1]),float); m[:3,3]=n.get('translation',[0,0,0]); return m
class G:
    def __init__(s,path):
        s.path=path; s.dir=os.path.dirname(path); d=open(path,'rb').read()
        if d[:4]==b'glTF':
            n=struct.unpack('<I',d[12:16])[0]; s.j=json.loads(d[20:20+n]); o=20+n
            s.bin=d[o+8:o+8+struct.unpack('<I',d[o:o+4])[0]] if len(d)>o else b''
        else: s.j=json.loads(d); s.bin=b''
        s.bufs=[]
        for b in s.j.get('buffers',[]):
            u=b.get('uri')
            if u is None: s.bufs.append(s.bin)
            elif u.startswith('data:'): s.bufs.append(base64.b64decode(u.split(',',1)[1]))
            else: s.bufs.append(open(os.path.join(s.dir,urllib.parse.unquote(u)),'rb').read())
        s._im={}
    def acc(s,i):
        a=s.j['accessors'][i]; dt=np.dtype(CT[a['componentType']]); nc=NC[a['type']]; n=a['count']
        if 'bufferView' not in a: return np.zeros((n,nc),np.float32)
        v=s.j['bufferViews'][a['bufferView']]; st=v.get('byteStride') or dt.itemsize*nc; off=v.get('byteOffset',0)+a.get('byteOffset',0)
        raw=np.frombuffer(s.bufs[v['buffer']],np.uint8,count=st*(n-1)+dt.itemsize*nc,offset=off)
        if st==dt.itemsize*nc: r=raw.view(dt).reshape(n,nc)
        else:
            idx=(np.arange(n)[:,None]*st+np.arange(dt.itemsize*nc)[None]); r=raw[idx].copy().view(dt).reshape(n,nc)
        if a.get('normalized'): r=r.astype(np.float32)/np.iinfo(dt).max
        return r.copy()
    def img(s,i):
        """görüntü indeksi -> PIL"""
        if i in s._im: return s._im[i]
        m=s.j['images'][i]
        if 'uri' in m and not m['uri'].startswith('data:'): im=Image.open(os.path.join(s.dir,urllib.parse.unquote(m['uri'])))
        elif 'uri' in m: im=Image.open(io.BytesIO(base64.b64decode(m['uri'].split(',',1)[1])))
        else:
            v=s.j['bufferViews'][m['bufferView']]; o=v.get('byteOffset',0); im=Image.open(io.BytesIO(s.bufs[v['buffer']][o:o+v['byteLength']]))
        im.load(); s._im[i]=im; return im
    def tex(s,t): return None if t is None else s.img(s.j['textures'][t['index']].get('source',s.j['textures'][t['index']].get('extensions',{}).get('EXT_texture_webp',{}).get('source')))
    def mats(s):
        out=[]
        for m in s.j.get('materials',[]):
            p=m.get('pbrMetallicRoughness',{}); sg=m.get('extensions',{}).get('KHR_materials_pbrSpecularGlossiness')
            if sg: r=dict(name=m.get('name',''),col=sg.get('diffuseFactor',[1,1,1,1]),rough=1-sg.get('glossinessFactor',1)*.7,metal=0.,alb=s.tex(sg.get('diffuseTexture')),mr=None)
            else: r=dict(name=m.get('name',''),col=p.get('baseColorFactor',[1,1,1,1]),rough=p.get('roughnessFactor',1.),metal=p.get('metallicFactor',1.),alb=s.tex(p.get('baseColorTexture')),mr=s.tex(p.get('metallicRoughnessTexture')))
            r.update(nor=s.tex(m.get('normalTexture')),ao=s.tex(m.get('occlusionTexture')),emt=s.tex(m.get('emissiveTexture')),em=np.array(m.get('emissiveFactor',[0,0,0]),float)*m.get('extensions',{}).get('KHR_materials_emissive_strength',{}).get('emissiveStrength',1),mode=m.get('alphaMode','OPAQUE'),cut=m.get('alphaCutoff',.5),two=m.get('doubleSided',False))
            out.append(r)
        return out or [dict(name='bos',col=[.7,.7,.7,1],rough=.7,metal=0.,alb=None,mr=None,nor=None,ao=None,emt=None,em=np.zeros(3),mode='OPAQUE',cut=.5,two=True)]
    def parts(s,world=True):
        """[(düğüm adı, malzeme indeksi, pos, nor, uv, idx, düğüm indeksi, matris)]"""
        out=[]; nodes=s.j['nodes']
        def go(i,M):
            n=nodes[i]; W=M@trs(n)
            if 'mesh' in n:
                for p in s.j['meshes'][n['mesh']]['primitives']:
                    if p.get('mode',4)!=4: continue
                    a=p['attributes']; P=s.acc(a['POSITION']).astype(np.float64); I=s.acc(p['indices']).reshape(-1).astype(np.int64) if 'indices' in p else np.arange(len(P))
                    N=s.acc(a['NORMAL']).astype(np.float64) if 'NORMAL' in a else None; U=s.acc(a['TEXCOORD_0']).astype(np.float64) if 'TEXCOORD_0' in a else np.zeros((len(P),2))
                    if world and 'skin' not in n:
                        P=P@W[:3,:3].T+W[:3,3]
                        if N is not None: N=N@np.linalg.inv(W[:3,:3]); N/=np.linalg.norm(N,axis=1,keepdims=True)+1e-12
                        if np.linalg.det(W[:3,:3])<0: I=I.reshape(-1,3)[:,::-1].reshape(-1)
                    if N is None: N=normals(P,I)
                    out.append((n.get('name',''),p.get('material',0),P,N,U,I,i,W))
            for c in n.get('children',[]): go(c,W)
        for r in s.j['scenes'][s.j.get('scene',0)]['nodes']: go(r,np.eye(4))
        return out
def normals(P,I):
    T=I.reshape(-1,3); f=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]); N=np.zeros_like(P)
    for k in range(3): np.add.at(N,T[:,k],f)
    return N/(np.linalg.norm(N,axis=1,keepdims=True)+1e-12)
class W:
    """basit GLB yazıcı"""
    def __init__(s): s.j=dict(asset=dict(version='2.0',generator='RESET NIGHT gercekci'),scene=0,scenes=[dict(nodes=[])],nodes=[],meshes=[],accessors=[],bufferViews=[],buffers=[{}],materials=[],textures=[],images=[],samplers=[dict(magFilter=9729,minFilter=9987,wrapS=10497,wrapT=10497)]); s.b=bytearray(); s._t={}; s.dis=None
    def view(s,data,target=None):
        s.b+=b'\0'*(-len(s.b)%4); v=dict(buffer=0,byteOffset=len(s.b),byteLength=len(data)); s.b+=data
        if target: v['target']=target
        s.j['bufferViews'].append(v); return len(s.j['bufferViews'])-1
    def acc(s,a,typ,target=None,minmax=False):
        ct={np.dtype(v):k for k,v in CT.items()}[a.dtype]; v=s.view(a.tobytes(),target); d=dict(bufferView=v,componentType=ct,count=len(a),type=typ)
        if minmax: b=a.reshape(len(a),-1); d['min']=b.min(0).tolist(); d['max']=b.max(0).tolist()
        s.j['accessors'].append(d); return len(s.j['accessors'])-1
    def image(s,im,q=88,key=None,png=False,tur='alb'):
        """dis=(klasör, önek): doku ayrı dosya + Godot .import (VRAM sıkıştırmalı) olarak yazılır"""
        if key is not None and key in s._t: return s._t[key]
        if s.dis:
            kl,on=s.dis; n=sum(1 for x in s.j['images'] if x['uri'].startswith(f'{on}_{tur}')); ad=f"{on}_{tur}{n or ''}."+('png' if png else 'jpg'); (im.save(kl+ad) if png else im.convert('RGB').save(kl+ad,quality=q,subsampling=0 if tur=='nor' else 2)); godot_import(kl+ad,tur)
            s.j['images'].append(dict(uri=ad,name=ad.split('.')[0])); s.j['textures'].append(dict(sampler=0,source=len(s.j['images'])-1)); t=len(s.j['textures'])-1
            if key is not None: s._t[key]=t
            return t
        f=io.BytesIO(); (im.save(f,'PNG') if png else im.convert('RGB').save(f,'JPEG',quality=q,subsampling=0)); v=s.view(f.getvalue())
        s.j['images'].append(dict(bufferView=v,mimeType='image/png' if png else 'image/jpeg',name=str(key or len(s.j['images'])))); s.j['textures'].append(dict(sampler=0,source=len(s.j['images'])-1)); t=len(s.j['textures'])-1
        if key is not None: s._t[key]=t
        return t
    def prim(s,P,N,U,I,mat,U2=None,C=None,J=None,Wt=None):
        a=dict(POSITION=s.acc(P.astype(np.float32),'VEC3',34962,True),NORMAL=s.acc(N.astype(np.float32),'VEC3',34962),TEXCOORD_0=s.acc(U.astype(np.float32),'VEC2',34962))
        if U2 is not None: a['TEXCOORD_1']=s.acc(U2.astype(np.float32),'VEC2',34962)
        if C is not None: a['COLOR_0']=s.acc(C.astype(np.float32),'VEC4',34962)
        if J is not None: a['JOINTS_0']=s.acc(J.astype(np.uint8 if J.max()<256 else np.uint16),'VEC4',34962); a['WEIGHTS_0']=s.acc(Wt.astype(np.float32),'VEC4',34962)
        i=I.astype(np.uint16) if len(P)<65535 else I.astype(np.uint32)
        return dict(attributes=a,indices=s.acc(i.reshape(-1),'SCALAR',34963),material=mat)
    def save(s,path):
        for k in ('textures','images','materials','meshes'):
            if not s.j[k]: del s.j[k]
        s.b+=b'\0'*(-len(s.b)%4); s.j['buffers']=[dict(byteLength=len(s.b))]; js=json.dumps(s.j,separators=(',',':')).encode(); js+=b' '*(-len(js)%4)
        open(path,'wb').write(b'glTF'+struct.pack('<III',2,28+len(js)+len(s.b),len(js))+b'JSON'+js+struct.pack('<I',len(s.b))+b'BIN\0'+bytes(s.b))
def simplify(P,I,target,maxe=1e9,imp=None):
    """(P,I) -> yeni dizinler (köşeler aynı)"""
    import subprocess,tempfile; I=np.asarray(I).reshape(-1)
    if len(I)//3<=target: return I
    a=tempfile.mktemp(); w=np.ones(len(P),np.float32) if imp is None else np.asarray(imp,np.float32); s=float(np.abs(P).max()) or 1
    open(a,'wb').write(struct.pack('<ii',len(P),len(I))+np.asarray(P,np.float32).tobytes()+w.tobytes()+I.astype(np.int32).tobytes())
    subprocess.run([os.path.dirname(os.path.abspath(__file__))+'/sade',a,a+'o',str(target),str(maxe)],check=True,stderr=subprocess.DEVNULL); d=open(a+'o','rb').read(); os.remove(a); os.remove(a+'o'); return np.frombuffer(d,np.int32,offset=4).astype(np.int64)
def compact(I,*arr):
    """kullanılmayan köşeleri at"""
    u,inv=np.unique(np.asarray(I).reshape(-1),return_inverse=True); return (inv.astype(np.int64),)+tuple(None if a is None else a[u] for a in arr)

def godot_import(yol,tur='alb',hq=False,mip=True,mod=2):
    open(yol+'.import','w').write(f"""[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode={mod}
compress/high_quality={'true' if hq else 'false'}
compress/lossy_quality=0.8
compress/hdr_compression=1
compress/normal_map={1 if tur=='nor' else 2}
compress/channel_pack=0
mipmaps/generate={'true' if mip else 'false'}
mipmaps/limit=-1
roughness/mode=1
roughness/src_normal=""
process/fix_alpha_border={'false' if tur=='isik' else 'true'}
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=0
""")
