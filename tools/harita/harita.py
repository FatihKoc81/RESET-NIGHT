"""Harita kurucu çekirdeği: parçalar -> ışık haritası pişirme -> GLB + dokular"""
import sys,os,struct,subprocess,tempfile,re;sys.path.insert(0,'/home/claude/at')
import numpy as np,glt,geo,kap,esya,sahne
from geo import *
from PIL import Image
G0=-.05; UN='/home/claude/sk/PapyrusLikeMelon_ccdev/Assets/Import/'; ONB='/home/claude/uret/bina/'
class Harita:
    def __init__(s,ad): s.ad=ad; s.p=[]; s.isik=[]; s.rng=np.random.default_rng(7)
    def ekle(s,g,mat,mod='vc',yog=8.,parca=None,ty=None,yaw=None,t=(0,0,0),olc=1.,rot=None,uvk=None,golge=True):
        """mod: lm (ışık haritası) / vc (köşe ışığı). uvk: atlas dikdörtgeni içine sığdır (yazi)"""
        P,N,U,I=g; U=np.array(U,float)
        if rot is None and yaw is not None: rot=R(yaw)
        if uvk is not None: lo,hi=U.min(0),U.max(0); U=(U-lo)/np.maximum(hi-lo,1e-9); U=np.array(uvk[:2])+U*(np.array(uvk[2:])-uvk[:2])
        elif 'ol' in kap.K.get(mat,{}): U=U/kap.K[mat]['ol']
        P,N,U,I=don((P,N,U,np.asarray(I)),t,rot,olc); s.p.append(dict(P=P,N=N,U=U,I=I,mat=mat,mod=mod,yog=yog,parca=parca,golge=golge))
    def esya(s,ad,x,z,yaw=0,y=G0,olc=1.,rot=None): s.ekle(esya.al(ad),'esya',t=(x,y,z),olc=olc,rot=R(yaw) if rot is None else R(yaw)@rot)
    def levha(s,ad,c,w,h,yaw=0,kal=.05,yog=10,kenar=True,arka='gri'):
        """yazılı levha: ön yüz +Z"""
        r=R(yaw); s.ekle(dort((-w/2,h/2,kal/2),(w/2,h/2,kal/2),(w/2,-h/2,kal/2),(-w/2,-h/2,kal/2),max(1,int(w/1.5)),1),'yazi',t=c,rot=r,uvk=kap.yz(ad))
        if kenar: s.ekle(kutu((0,0,0),(w,h,kal),'xXyYz'),'yazi',t=c,rot=r,uvk=_ic(kap.yz(arka)))
    def renkli(s,ad,g,**k): s.ekle(g,'yazi',uvk=_ic(kap.yz(ad)),**k)
    # ışıklar: grup A sürekli, B elektrik. c = godot enerjisi * renk (pi ile çarpılır)
    def nokta(s,p,c,e,r,g='B',yum=.12): s.isik.append((g,'omni',p,None,np.array(c)*e*np.pi,r,0,yum))
    def spot(s,p,d,c,e,r,a,g='B',yum=.2): s.isik.append((g,'spot',p,d,np.array(c)*e*np.pi,r,a,yum))
    def kac(s): return sum(len(p['I'])//3 for p in s.p)
def _ic(r): a,b,c,d=r; x,y=(c-a)*.3,(d-b)*.3; return (a+x,b+y,c-x,d-y)
def euler(rx,ry): """godot (x,y) derece -> -Z yönü"""; a,b=np.radians([rx,ry]); return np.array([-np.sin(b)*np.cos(a),np.sin(a),-np.cos(b)*np.cos(a)])
def ornek_sahne(h,gruplar='AB',gok=None,isik_ek=()):
    sc=sahne.Scene(); ids={}
    for p in h.p:
        if p['mat'] not in ids:
            a,n,o=kap.al(p['mat']); tur=kap.K[p['mat']]['tur']; em=None
            if tur=='yazi' and 'B' in gruplar: e=np.asarray(o.convert('RGB').resize(a.size))[...,2:3]/255.; em=Image.fromarray((np.asarray(a)*e**.45).astype(np.uint8))
            ids[p['mat']]=sc.mat(dict(col=[1,1,1,1],rough=1.,metal=0.,alb=a,nor=n if n.size[0]>16 else None,mr=o,emt=em,em=[1.6]*3 if em else [0]*3,mode='MASK' if tur=='tel' else 'BLEND' if tur=='leke' else 'OPAQUE',cut=.4,two=tur=='tel'),1024 if tur not in('yazi','leke') and p['mat']!='bitki' else 2048)
        sc.add(p['P'],p['N'],p['U'],p['I'],ids[p['mat']])
    if gruplar!='' or getattr(h,'gizli_hep',True):
        for yol,M in getattr(h,'gizli',[]): sc.glb(yol,M,256)
    for g,t,c,d,col,r,a,y in h.isik:
        if g in gruplar: sc.omni(c,col,r,y) if t=='omni' else sc.spot(c,d,col,r,a,y)
    sc.sky=gok if gok else ((0,0,0),)*3
    return sc
GECE=((.034,.045,.070),(.088,.072,.066),(.022,.020,.020))
def bak(h,e,a,fov=70,sz=(960,540),spp=24,poz=5.,ay=True):
    sc=ornek_sahne(h,'AB',GECE)
    if ay: sc.sun((-.45,-.8,-.4),(.10,.13,.20),.02)
    return sc.render(e,a,fov,sz,spp,4,poz)
# ------------------------------------------------ UV2 açılımı ve pişirme
def ac_uv2(p):
    """bağlı ve aynı yöne bakan üçgen adaları -> düzlem izdüşümü (metre)"""
    P,I=p['P'],p['I'].reshape(-1,3); n=np.cross(P[I[:,1]]-P[I[:,0]],P[I[:,2]]-P[I[:,0]]); ar=np.linalg.norm(n,axis=1); ok=ar>1e-9; I=I[ok]; n=n[ok]/ar[ok][:,None]; ar=ar[ok]
    _,w=np.unique(np.round(P*500).astype(np.int64),axis=0,return_inverse=True); w=w.reshape(-1); T=w[I]; ed={}
    for i,t in enumerate(T.tolist()):
        for a,b in ((0,1),(1,2),(2,0)): ed.setdefault((min(t[a],t[b]),max(t[a],t[b])),[]).append(i)
    kom=[[] for _ in T]
    for v in ed.values():
        for i in v:
            for j in v:
                if i!=j: kom[i].append(j)
    isl=np.full(len(T),-1); out=[]
    for i in np.argsort(-ar):
        if isl[i]>=0: continue
        k=len(out); st=[i]; isl[i]=k; m=[]; s=n[i]
        while st:
            q=st.pop(); m.append(q)
            for j in kom[q]:
                if isl[j]<0 and n[j]@s>.94: isl[j]=k; st.append(j)
        out.append((np.array(m),s))
    r=[]
    for m,s in out:
        t=I[m]; u,inv=np.unique(t,return_inverse=True); X=P[u]; a=np.array([1.,0,0]) if abs(s[1])>.6 else np.cross([0,1,0],s); a-=s*(a@s); a/=np.linalg.norm(a); b=np.cross(s,a); q=np.stack([X@a,-X@b],1); r.append((u,inv.reshape(-1),q-q.min(0),np.ptp(q,axis=0)))
    return r
def pisir(h,W=2048,spp=48,bounces=3,gokA=GECE,ay=None,olcek=1.,cam=None):
    ad=[];tri=[];cid=0
    for k,p in enumerate(h.p):
        if p['mod']!='lm': continue
        for u,inv,q,sz in ac_uv2(p): ad.append([k,u,inv,q*p['yog']*olcek,sz*p['yog']*olcek,cid]); cid+=1
    ad.sort(key=lambda a:-a[4][1]); x=y=hh=1; H=W
    for a in ad:
        w,b=int(np.ceil(a[4][0]))+3,int(np.ceil(a[4][1]))+3
        if w>W-2: raise SystemExit(f'ada çok geniş {w} {h.p[a[0]]["mat"]}')
        if x+w>W-1: x=1;y+=hh;hh=1
        a.append((x+1.5,y+1.5)); x+=w; hh=max(hh,b)
    H=y+hh+1; print('ada',len(ad),'yükseklik',H,flush=True); H2=128*int(np.ceil(H/128))
    # köşeleri adalara göre böl
    for k,p in enumerate(h.p):
        if p['mod']=='lm': p['_']=[]
    for k,u,inv,q,sz,c,o in ad: h.p[k]['_'].append((u,inv,q+o,c))
    for p in h.p:
        if p['mod']!='lm': continue
        b=0;Ps=[];Ns=[];Us=[];U2=[];Is=[]
        for u,inv,q,c in p.pop('_'): Ps.append(p['P'][u]);Ns.append(p['N'][u]);Us.append(p['U'][u]);U2.append(q);Is.append(inv+b); t=np.zeros((len(inv)//3,25),np.float32); i3=inv.reshape(-1,3); t[:,:9]=p['P'][u][i3].reshape(-1,9);t[:,9:18]=p['N'][u][i3].reshape(-1,9);t[:,18:24]=q[i3].reshape(-1,6);t[:,24]=np.full(len(i3),c,np.int32).view(np.float32); tri.append(t); b+=len(u)
        p['P'],p['N'],p['U'],p['U2'],p['I']=map(np.concatenate,(Ps,Ns,Us,U2,Is)); p['U2']=p['U2']/[W,H2]
    tri=np.concatenate(tri); f=tempfile.mktemp(); open(f,'wb').write(struct.pack('<iii',W,H2,len(tri))+tri.tobytes()); subprocess.run(['/home/claude/at/lm','ras',f,f+'o'],check=True); d=np.fromfile(f+'o',np.float32); n=W*H2; pn=d[:6*n].reshape(-1,6).copy(); idd=d[6*n:].view(np.int32).copy(); m=idd>=0; print('dolu teksel',int(m.sum()),flush=True)
    vc=[p for p in h.p if p['mod']=='vc']; vP=np.concatenate([p['P'] for p in vc]) if vc else np.zeros((0,3)); vN=np.concatenate([p['N'] for p in vc]) if vc else np.zeros((0,3)); qP=np.concatenate([pn[m,:3],vP+vN*.012]); qN=np.concatenate([pn[m,3:],vN]); qN=qN/(np.linalg.norm(qN,axis=1,keepdims=True)+1e-9); r={}
    for g in 'AB':
        sc=ornek_sahne(h,g,gokA if g=='A' else None)
        if g=='A' and ay: sc.sun(*ay)
        o=sc.bake(qP,qN,spp,bounces); L=np.zeros((n,7),np.float32); L[m]=o[:m.sum()]; open(f,'wb').write(struct.pack('<ii',W,H2)+pn.astype(np.float32).tobytes()+idd.tobytes()+L.tobytes()); subprocess.run(['/home/claude/at/lm','suz',f,f+'o','4'],check=True); r[g]=(np.fromfile(f+'o',np.float32).reshape(H2,W,7),o[m.sum():])
        print(g,'pişti ort',r[g][0][...,:3][idd.reshape(H2,W)>=0].mean(0).round(4),'p99',np.percentile(r[g][0][...,:3],99).round(3),flush=True)
    os.remove(f); os.remove(f+'o'); b=0
    for p in vc:
        k=len(p['P']); a_,b_=r['A'][1][b:b+k],r['B'][1][b:b+k]; b+=k; p['cA']=_doldur(p,a_); p['cB']=_doldur(p,b_)
    h.lmA,h.lmB=r['A'][0],r['B'][0]; h.kaplama=idd.reshape(H2,W); h.pn=pn.reshape(H2,W,6); return h
def _doldur(p,o):
    """gömülü köşeleri komşudan doldur + hafif yumuşat"""
    c=o[:,:3].copy(); ok=o[:,3]>.8; I=p['I'].reshape(-1,3); E=np.concatenate([I[:,[0,1]],I[:,[1,2]],I[:,[2,0]]]); E=np.concatenate([E,E[:,::-1]])
    _,w=np.unique(np.round(np.concatenate([p['P'],p['N']*.2],1)*300).astype(np.int64),axis=0,return_inverse=True); w=w.reshape(-1); k=w.max()+1; S=np.zeros((k,3));W=np.zeros(k); np.add.at(S,w[ok],c[ok]); np.add.at(W,w[ok],1); E=w[E]
    for _ in range(6):
        bos=W<=0
        if not bos.any(): break
        s2=np.zeros((k,3));w2=np.zeros(k); mm=W[E[:,1]]>0; e=E[mm]; np.add.at(s2,e[:,0],S[e[:,1]]/W[e[:,1]][:,None]); np.add.at(w2,e[:,0],1); g=bos&(w2>0); S[g]=s2[g]; W[g]=w2[g]
    return (S/np.maximum(W,1e-6)[:,None])[w]
ARALIK=6.; ARALIK_A=2.   # küp kökü kodlama: karanlıkta yeterli basamak kalsın
def kis(c,a): return c*np.minimum(1.,a/np.maximum(c.max(-1,keepdims=True),1e-9))   # rengi bozmadan kırp
def kod(c,a=ARALIK): return (np.cbrt(np.clip(kis(c,a)/a,0,1))*255+np.random.default_rng(0).uniform(-.5,.5,c.shape)).round().clip(0,255).astype(np.uint8)
def yon_haritasi(h):
    d=h.lmA[...,4:7]+h.lmB[...,4:7]; l=(h.lmA[...,:3]+h.lmB[...,:3]).mean(-1,keepdims=True); d=d/np.maximum(l,1e-5); n=np.linalg.norm(d,axis=-1,keepdims=True); d=d*np.minimum(1,.98/np.maximum(n,1e-6)); return ((d*.5+.5)*255).round().clip(0,255).astype(np.uint8)
TINT=np.array([1.,.80,.56])
def yaz(h,kl,hucre=16.):
    """kl/ad.glb + ad_lmA.png, ad_lmB.png, ad_yon.png ; malzeme adları kaplama adıdır (+ '_vc')"""
    os.makedirs(kl,exist_ok=True)
    A=kod(h.lmA[...,:3],ARALIK_A); ay=getattr(h,'ay',None); A=np.dstack([A,(ay*255).astype(np.uint8)]) if ay is not None else A
    for e,a in (('lmA',A),('lmB',kod(h.lmB[...,:3]))): Image.fromarray(a).save(f'{kl}{h.ad}_{e}.png'); glt.godot_import(f'{kl}{h.ad}_{e}.png','isik',True,False)
    y=Image.fromarray(yon_haritasi(h)); y=y.resize((y.size[0]//2,y.size[1]//2),Image.BOX); y.save(f'{kl}{h.ad}_yon.png'); glt.godot_import(f'{kl}{h.ad}_yon.png','isik',True,False)
    for k,a in getattr(h,'pano',{}).items(): Image.fromarray(a).save(f'{kl}{h.ad}_pano_{k}.png'); glt.godot_import(f'{kl}{h.ad}_pano_{k}.png','isik',True)
    import json; json.dump([dict(t=t,p=[round(float(x),3) for x in c],d=None if d is None else [round(float(x),4) for x in d],c=[round(float(x/max(col)),4) for x in col],e=round(float(max(col)/np.pi),3),r=r,a=a,g=g) for g,t,c,d,col,r,a,y in h.isik],open(f'{kl}{h.ad}_isik.json','w'))
    w=glt.W(); mi={}; gr={}
    for p in h.p:
        c=(p['P'].min(0)+p['P'].max(0))/2; key=p['parca'] or 'h_%d_%d'%(round(c[0]/hucre),round(c[2]/hucre)); gr.setdefault(key,{}).setdefault(p['mat']+('' if p['mod']=='lm' else '_vc'),[]).append(p)
    say=0
    for key in sorted(gr):
        pr=[]
        for mt in sorted(gr[key]):
            if mt not in mi: mi[mt]=len(w.j['materials']); w.j['materials'].append(dict(name=mt,pbrMetallicRoughness=dict(metallicFactor=0,roughnessFactor=.8)))
            ps=gr[key][mt]; b=0;I=[]
            for p in ps: I.append(p['I']+b); b+=len(p['P'])
            P,N,U=[np.concatenate([p[k] for p in ps]) for k in 'PNU']; k={}
            if mt.endswith('_vc'): A=np.concatenate([p['cA'] for p in ps]); B=np.concatenate([p['cB'] for p in ps]); k['C']=np.concatenate([np.cbrt(np.clip(kis(A,ARALIK_A)/ARALIK_A,0,1)),np.cbrt(np.clip((B@[.3,.59,.11])[:,None]/ARALIK/(TINT@[.3,.59,.11]),0,1))],1)
            else: k['U2']=np.concatenate([p['U2'] for p in ps])
            pr.append(w.prim(P,N,U,np.concatenate(I),mi[mt],**k)); say+=sum(map(len,I))//3
        w.j['meshes'].append(dict(name=key,primitives=pr)); w.j['nodes'].append(dict(name=key,mesh=len(w.j['meshes'])-1)); w.j['scenes'][0]['nodes'].append(len(w.j['nodes'])-1)
    w.save(f'{kl}{h.ad}.glb'); print(h.ad,'üçgen',say,'parça',len(gr),'yüzey',sum(len(m['primitives']) for m in w.j['meshes']),'malzeme',list(mi),os.path.getsize(f'{kl}{h.ad}.glb')//1024,'KB'); return list(mi)
def dokular(kl,adlar):
    os.makedirs(kl,exist_ok=True)
    for a in sorted({x.replace('_vc','') for x in adlar}):
        A,N,O=kap.al(a)
        if kap.K[a]['tur'] in('tel','leke'): A.save(f'{kl}{a}_alb.png'); glt.godot_import(f'{kl}{a}_alb.png','alb')
        else: A.convert('RGB').save(f'{kl}{a}_alb.jpg',quality=92); glt.godot_import(f'{kl}{a}_alb.jpg','alb')
        if N.size[0]>16: N.convert('RGB').save(f'{kl}{a}_nor.jpg',quality=93,subsampling=0); glt.godot_import(f'{kl}{a}_nor.jpg','nor')
        if O.size[0]>16: O.convert('RGB').save(f'{kl}{a}_orm.jpg',quality=88,subsampling=0); glt.godot_import(f'{kl}{a}_orm.jpg','orm')
