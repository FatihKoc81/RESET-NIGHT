"""Otomatik tüfekler: TGF 'tp' paketinden (CC BY 4.0) -> assets/silahlar/{tufek,kalas,makineli,durbunlu}.glb ; kabza merkezde, namlu -Z"""
import sys,os,json;sys.path.insert(0,'/home/claude/at')
import numpy as np,glt,deri,silah,kisi,sahne
from PIL import Image,ImageFilter,ImageOps
T='/home/claude/sk/dmoney25632_tgf/public/assets/weapons/tp/'; CIK='/home/claude/uret/silahlar/'; os.makedirs(CIK,exist_ok=True)
G=deri.ac(T+'model.gltf'); J=json.load(open(T+'guns.json'))['guns']; PR={n:(P,N,U,I) for n,m,P,N,U,I,_,_ in deri.parcalar(G)}
TX={k:Image.open(T+f'tp_{k}.jpg').convert('RGB') for k in ('baseColor','metallicRoughness','normal')}
AD=dict(tufek=('hk416',1024),kalas=('akm',512),makineli=('mp5',512),durbunlu=('svd',512))
def al(ad):
    g,sz=AD[ad]; P,N,U,I=PR[g]; n0=len(I); Pm,Nm,Um,Im=PR[g+'_mag']; P,N,U,I=np.concatenate([P,Pm]),np.concatenate([N,Nm]),np.concatenate([U,Um]),np.concatenate([I,Im+len(P)]); o=np.array(J[g]['gripR']['m'][12:15]); S=np.array([-1,1,-1.])
    # el merkezi kabzanın biraz arkasında: tabanca kabzası avuç ortasına otursun
    P=(P-o)*S; N=N*S; L=(np.array(J[g]['gripL']['m'][12:15])-o)*S; M=(np.array(J[g]['muzzle'])-o)*S
    W,H=TX['baseColor'].size; a,b=U.min(0),U.max(0); x0,y0,x1,y1=int(a[0]*W)-2,int(a[1]*H)-2,int(np.ceil(b[0]*W))+2,int(np.ceil(b[1]*H))+2; x0,y0=max(0,x0),max(0,y0); x1,y1=min(W,x1),min(H,y1)
    U=(U*[W,H]-[x0,y0])/[x1-x0,y1-y0]; r=(x1-x0)/(y1-y0); s=(sz,max(64,int(2**np.round(np.log2(sz/r)))))
    c=lambda k,q=1: TX[k].crop((x0,y0,x1,y1)).resize((s[0]//q,s[1]//q),Image.LANCZOS)
    alb=c('baseColor'); al_=np.asarray(alb).astype(float)/255; al_=np.clip(al_**.86*1.12+.012,0,1); alb=Image.fromarray((al_*255).astype(np.uint8))
    return (P,N,U,I,dict(name=ad,col=[1,1,1,1],rough=1.,metal=1.,alb=alb,nor=c('normal'),mr=c('metallicRoughness',2))),L,M,(x1-x0,y1-y0),n0

def yaz(ad,dis=None,yol=None):
    """iki düğüm: gövde ve Sarjor (doldururken elde görünür)"""
    (P,N,U,I,m),L,M,k,n0=al(ad); w=glt.W(); w.dis=dis; mt=dict(name=ad,pbrMetallicRoughness=dict(roughnessFactor=1.,metallicFactor=1.,baseColorTexture=dict(index=w.image(m['alb'],90)),metallicRoughnessTexture=dict(index=w.image(m['mr'],85,tur='orm'))),normalTexture=dict(index=w.image(m['nor'],90,tur='nor'))); w.j['materials'].append(mt)
    for i,(a,b,nm) in enumerate(((0,n0,ad),(n0,len(I),'Sarjor'))):
        J_,p,n,u=glt.compact(I[a:b],P,N,U); w.j['meshes'].append(dict(name=nm,primitives=[w.prim(p,n,u,J_,0)])); w.j['nodes'].append(dict(name=nm,mesh=i))
    w.j['nodes'][0]['children']=[1]; w.j['scenes'][0]['nodes']=[0]; w.save(yol or CIK+ad+'.glb'); return dict(ad=ad,ucgen=len(I)//3,sol=L.round(4).tolist(),namlu=M.round(4).tolist())
if __name__=='__main__':
    D='/home/claude/reset-night/godot/assets/silahlar/' if 'oyun' in sys.argv else None
    for ad in AD: print(yaz(ad)); D and yaz(ad,(D,ad),D+ad+'.glb')
