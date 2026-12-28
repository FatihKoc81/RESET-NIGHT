import struct, subprocess, numpy as np, os, tempfile
from PIL import Image
import glt
HERE=os.path.dirname(os.path.abspath(__file__))
class Scene:
    def __init__(s): s.tex=[]; s.tid={}; s.mats=[]; s.tris=[]; s.lights=[]; s.sky=((.35,.4,.5),(.5,.5,.5),(.2,.2,.2)); s.env=None
    def texture(s,im,mx=1024):
        if im is None: return -1
        k=id(im)
        if k in s.tid: return s.tid[k][0]
        o=im
        if max(im.size)>mx: im=im.resize((max(1,im.size[0]*mx//max(im.size)),max(1,im.size[1]*mx//max(im.size))),Image.LANCZOS)
        s.tex.append(np.asarray(im.convert('RGBA'),np.uint8)); s.tid[k]=(len(s.tex)-1,o); return len(s.tex)-1
    def mat(s,m,mx=1024):
        md={'OPAQUE':0,'MASK':1,'BLEND':2}[m.get('mode','OPAQUE')]; c=list(m['col'])+[1]*(4-len(m['col']))
        s.mats.append(struct.pack('<4f2f3ff6i',*map(float,c[:4]),float(m['rough']),float(m['metal']),*[float(x) for x in m.get('em',[0,0,0])],float(m.get('cut',.5)),s.texture(m.get('alb'),mx),s.texture(m.get('nor'),mx),s.texture(m.get('mr'),mx),s.texture(m.get('emt'),mx),md,int(bool(m.get('two')) or md>0))); return len(s.mats)-1
    def add(s,P,N,U,I,mat,M=None):
        P=np.asarray(P,float);N=np.asarray(N,float)
        if M is not None: P=P@M[:3,:3].T+M[:3,3]; N=N@np.linalg.inv(M[:3,:3]); N/=np.linalg.norm(N,axis=1,keepdims=True)+1e-12
        T=np.asarray(I).reshape(-1,3); a=np.zeros((len(T),25),np.float32); a[:,0:9]=P[T].reshape(-1,9); a[:,9:18]=N[T].reshape(-1,9); a[:,18:24]=np.asarray(U)[T].reshape(-1,6)
        a[:,24]=np.full(len(T),mat,np.int32).view(np.float32); s.tris.append(a)
    def glb(s,path,M=None,mx=1024,skip=()):
        g=glt.G(path) if isinstance(path,str) else path; ids=[s.mat(m,mx) for m in g.mats()]
        for n,m,P,N,U,I,_,_ in g.parts():
            if any(k in n for k in skip): continue
            s.add(P,N,U,I,ids[m],M)
        return g
    def box(s):
        t=np.concatenate(s.tris); p=t[:,:9].reshape(-1,3); return p.min(0),p.max(0)
    def sun(s,d,c,soft=.05): s.lights.append(struct.pack('<i12f',0,0,0,0,*d,*c,1e9,0,soft))
    def omni(s,p,c,r,soft=.1): s.lights.append(struct.pack('<i12f',1,*p,0,0,0,*c,r,0,soft))
    def spot(s,p,d,c,r,ang,soft=.1):
        d=np.array(d,float); d/=np.linalg.norm(d); s.lights.append(struct.pack('<i12f',2,*p,*d,*c,r,np.radians(ang),soft))
    def _write(s,f):
        e=-1 if s.env is None else s.texture(s.env[0],2048)
        f.write(struct.pack('<i',len(s.tex)))
        for t in s.tex: f.write(struct.pack('<ii',t.shape[1],t.shape[0])); f.write(t.tobytes())
        f.write(struct.pack('<i',len(s.mats))+b''.join(s.mats)); T=np.concatenate(s.tris); f.write(struct.pack('<i',len(T))+T.tobytes()); f.write(struct.pack('<i',len(s.lights))+b''.join(s.lights))
        for c in s.sky: f.write(struct.pack('<3f',*c))
        f.write(struct.pack('<iff',e,0 if s.env is None else s.env[1],0 if s.env is None else s.env[2]))
    def render(s,eye,at,fov=40,size=(800,450),spp=48,bounces=5,exposure=1.,up=(0,1,0),raw=False):
        eye=np.array(eye,float);z=np.array(at,float)-eye;z/=np.linalg.norm(z);x=np.cross(z,up);x/=np.linalg.norm(x);y=np.cross(x,z)
        fd,a=tempfile.mkstemp();b=a+'o'
        with os.fdopen(fd,'wb') as f: s._write(f); f.write(struct.pack('<ii12ff',*size,*eye,*x,*y,*z,np.tan(np.radians(fov)/2)))
        subprocess.run([HERE+'/iz',a,'cam',b,str(spp),str(bounces)],check=True); o=np.fromfile(b,np.float32).reshape(size[1],size[0],10); os.remove(a);os.remove(b)
        c=denoise(o[...,:9]); s.derinlik=o[...,9]
        return c if raw else tone(c*exposure)
    def bake(s,pts,nrm,spp=128,bounces=4,mode='lm',amax=1.5):
        fd,a=tempfile.mkstemp();b=a+'o'
        with os.fdopen(fd,'wb') as f: s._write(f); f.write(struct.pack('<i',len(pts))+np.concatenate([pts,nrm],1).astype(np.float32).tobytes())
        subprocess.run([HERE+'/iz',a,mode,b,str(spp),str(bounces),str(amax)],check=True); o=np.fromfile(b,np.float32).reshape(-1,7); os.remove(a);os.remove(b); return o
def denoise(o,it=4):
    c=o[...,:3]; a=o[...,3:6]+.02; n=o[...,6:9]; l=c/a; K=[1/16,1/4,3/8,1/4,1/16]
    for k in range(it):
        st=1<<k; S=np.zeros_like(l); Wt=np.zeros(l.shape[:2]+(1,)); lum=np.log1p(l.mean(-1,keepdims=True)); sig=.6/(1.6**k)
        for dy in range(-2,3):
            for dx in range(-2,3):
                q=lambda t: np.roll(np.roll(t,dy*st,0),dx*st,1)
                w=K[dy+2]*K[dx+2]*np.exp(-((q(n)-n)**2).sum(-1,keepdims=True)*12-((q(a)-a)**2).sum(-1,keepdims=True)*20-np.abs(q(lum)-lum)/sig)
                S+=q(l)*w; Wt+=w
        l=S/Wt
    return l*a
def tone(c):
    c=c*.6; c=(c*(2.51*c+.03))/(c*(2.43*c+.59)+.14); return Image.fromarray((np.clip(c,0,1)**(1/2.2)*255).astype(np.uint8))
def ground(s,y=0,size=40,col=(.3,.3,.3),rough=.8):
    m=s.mat(dict(col=[*col,1],rough=rough,metal=0)); P=np.array([[-size,y,-size],[size,y,-size],[size,y,size],[-size,y,size]]); s.add(P,np.tile([0,1,0],(4,1)),np.zeros((4,2)),[0,2,1,0,3,2],m)
