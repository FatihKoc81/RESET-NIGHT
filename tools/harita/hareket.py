"""Ortak hareket kitaplığı -> uret/hareketler.glb  (Armature + kemikler + klipler). M2M dinlenme pozu, birimler M2M."""
import sys,os;sys.path.insert(0,'/home/claude/at')
import kisi,glt,numpy as np
from kisi import KEMIK,BABA,RT,TT,Rq,quat,ornek,klip
FPS=24
import functools
klip=functools.lru_cache(None)(klip)
class Sk: pass
def m2m():
    k=Sk(); k.q={b:TT[b].copy() for b in KEMIK}; k.q['root']=np.zeros(3); k.eklem=k.q; k.D={b:np.eye(3) for b in KEMIK}; return k
K=m2m()
ALT=['pelvis','thigh_l','calf_l','foot_l','ball_l','thigh_r','calf_r','foot_r','ball_r']
def yerel(ad,t):
    """{kemik: R yerel}, kalça konumu (kök uzayında, kök dönüşü uygulanmış)"""
    kl,T=ONB.setdefault(ad,klip(ad)); r=ornek(kl,t); L={b:(Rq(r[(b,'rotation')]) if (b,'rotation') in r else (RT[BABA[b]].T if BABA[b] else np.eye(3))@RT[b]) for b in KEMIK}; return L,r[('pelvis','translation')]
ONB={}
def dunyaR(L):
    W={}
    for b in KEMIK: W[b]=(W[BABA[b]] if BABA[b] else np.eye(3))@L[b]
    return W
def tek(ad,a=0.,b=None,hiz=1.):
    T=klip(ad)[1]; b=T if b is None else b; sure=(b-a)/hiz; n=max(2,int(round(sure*FPS))+1); return [yerel(ad,a+(b-a)*i/(n-1)) for i in range(n)],sure
def karma(ust,alt,ustT=None,egil=0.,oran=1.,don=0.):
    """alt gövde 'alt' klibinden, üst gövde 'ust' klibinden (dünya yönü korunur). ustT: sabit an"""
    T=klip(alt)[1]; n=int(round(T*FPS))+1; Tu=klip(ust)[1]; o=[]; c,s=np.cos(np.radians(don)),np.sin(np.radians(don)); Y=np.array([[c,0,s],[0,1,0],[-s,0,c]])
    for i in range(n):
        A,p=yerel(alt,T*i/(n-1)); U,_=yerel(ust,Tu*i/(n-1) if ustT is None else ustT); WA=dunyaR(A); WU=dunyaR(U); L=dict(U)
        for b in ALT+['root']: L[b]=A[b]
        h=Y@WU['spine_01']; 
        if egil: r=np.radians(egil); h=np.array([[1,0,0],[0,np.cos(r),-np.sin(r)],[0,np.sin(r),np.cos(r)]])@h
        L['spine_01']=WA['pelvis'].T@h; o.append((L,p))
    return o,T
def carpma(ad,uz=.6):
    """sopa ucunun en hızlı olduğu an"""
    T=klip(ad)[1]; ts=np.linspace(0,T,60); q=[]
    for t in ts: W=kisi.poz(K,klip(ad)[0],t); q.append(W['hand_r'][:3,3]+W['hand_r'][:3,:3]@np.array([-.03,.08,uz]))
    q=np.array(q); v=np.linalg.norm(np.diff(q,axis=0),axis=1); f=np.where((q[1:,2]>.35),v,0); i=int(np.argmax(f)); return ts[i],T,q[i]
def vur(ad,hedef=.57,son=1.05):
    """vuruş anı 'hedef' saniyeye gelecek biçimde kırp/ölçekle"""
    t,T,_=carpma(ad); a=max(0,t-hedef*1.25); h=(t-a)/hedef; b=min(T,t+(son-hedef)*1.5); L1,s1=tek(ad,a,t,h); L2,s2=tek(ad,t,b,(b-t)/(son-hedef)); return L1[:-1]+L2,hedef+son-hedef
def cok(kaynak,dus=.2,egil=10.,hiz=1.):
    """kalçayı alçaltır, ayaklar yerinde kalır (iki kemik çözümü), gövde öne eğilir"""
    kr,T=LISTE[kaynak](); o=[]
    from kisi import minrot
    for L,p in kr:
        W=dunyaR(L); poz={}
        def yer(L,p):
            W=dunyaR(L); X={}
            for b in KEMIK:
                a=BABA[b]
                if not a: X[b]=np.zeros(3); continue
                X[b]=X[a]+(RT['root']@p if b=='pelvis' else W[a]@RT[a].T@(TT[b]-TT[a]))
            return W,X
        W,X=yer(L,p); q=np.array(p,float).copy(); q[2]-=dus; Y=dict(L); D=q-p; dw=RT['root']@D
        r=np.radians(egil); Rx=np.array([[1,0,0],[0,np.cos(r),-np.sin(r)],[0,np.sin(r),np.cos(r)]])
        Y['spine_01']=W['pelvis'].T@Rx@W['spine_01']
        for s in('_l','_r'):
            A=X['thigh'+s]+dw; K=X['calf'+s]+dw; H=X['foot'+s]; a=np.linalg.norm(K-A); b=np.linalg.norm(X['foot'+s]-X['calf'+s]); d=H-A; n=np.linalg.norm(d); m=np.clip(n,.05,(a+b)*.998); u=d/n
            pole=(K-A)+np.array([.0,0,.25]); pole=pole-u*(pole@u); pole/=np.linalg.norm(pole); ca=np.clip((a*a+m*m-b*b)/(2*a*m),-1,1); E=A+a*(u*ca+pole*np.sqrt(1-ca*ca))
            Wt=minrot(K-A,E-A)@W['thigh'+s]; Wc0=minrot(K-A,E-A)@W['calf'+s]; yon=minrot(K-A,E-A)@(X['foot'+s]-X['calf'+s]); Wc=minrot(yon,H-E)@Wc0
            Y['thigh'+s]=W['pelvis'].T@Wt; Y['calf'+s]=Wt.T@Wc; Y['foot'+s]=Wc.T@W['foot'+s]
        o.append((Y,q))
    return o,T/hiz
LISTE={
 'Idle':lambda:tek('idle-a'),'Idle_Neutral':lambda:tek('idle-subtle'),'Idle_Gun':lambda:tek('rifle-idle'),'Idle_Pistol':lambda:tek('pistol-idle-aim'),'Idle_Sword':lambda:tek('one-hand-weapon-idle'),'Idle_Fight':lambda:tek('fighting-idle'),'Idle_Shield':lambda:tek('idle-shield'),
 'Walk':lambda:tek('walk'),'Walk_2':lambda:tek('walk-cautious'),'Walk_3':lambda:tek('walk-large'),'Trot':lambda:tek('run-female'),'Run_2':lambda:tek('jog'),'Run':lambda:tek('sprint'),'Trot_Shield':lambda:karma('idle-shield','run-female',egil=5),
 'Walk_Gun':lambda:tek('rifle-walk'),'Trot_Gun':lambda:tek('rifle-run'),'Run_Gun':lambda:karma('rifle-run','jog'),'Sprint_Gun':lambda:karma('rifle-run','sprint',egil=6),
 'Walk_Shoot':lambda:karma('rifle-fire','rifle-walk',0.),'Trot_Shoot':lambda:karma('rifle-fire','rifle-run',0.,4),'Run_Shoot':lambda:karma('rifle-fire','jog',0.,5),
 'Walk_Pistol':lambda:tek('pistol-walk'),'Trot_Pistol':lambda:karma('pistol-idle-aim','rifle-run',egil=4),'Run_Pistol':lambda:karma('pistol-idle-aim','jog',egil=6),
 'Gun_Shoot':lambda:tek('rifle-fire'),'Idle_Gun_Shoot':lambda:tek('pistol-shoot'),'Reload_Gun':lambda:tek('rifle-reload'),'Reload_Pistol':lambda:tek('pistol-reload'),
 'Sword_Slash':lambda:vur('two-handed-horizontal-swing'),'Sword_Slash_2':lambda:vur('two-handed-overhead-slam'),'Punch_Right':lambda:vur('punch-cross',.5,.95),'Throw':lambda:tek('overhandthrow'),'Kick':lambda:tek('kick-breach'),
 'HitRecieve':lambda:tek('hit-chest'),'HitRecieve_2':lambda:tek('hit-head'),
 'Interact':lambda:tek('interact',.2,1.9),'Wave':lambda:tek('greeting',.3,3.2),'Death':lambda:tek('death-a',0,3.4,1.25),'Death_2':lambda:tek('death-b'),'Death_3':lambda:tek('death-c'),'Death_4':lambda:tek('death-d'),
 'Crouch_Idle':lambda:karma('rifle-idle','crouch-idle',0.,egil=16),'Crouch_Aim':lambda:karma('rifle-fire','crouch-idle',0.,egil=-3),'Crouch_Walk':lambda:karma('rifle-fire','crouch-walk',0.,egil=-1),'Crouch_Run':lambda:cok('Trot_Gun',.17,9.),'Crouch_Shoot':lambda:karma('rifle-fire','crouch-idle',egil=-3),
 'Roll':lambda:tek('roll',.12,1.6,1.9),'Knockback':lambda:tek('hit-knockback'),'Get_Up':lambda:tek('laytoidle',0,None,1.15),'Throw_2':lambda:tek('grenade-throw',.25,1.75,1.4),'Draw':lambda:tek('weapon-draw',.1,1.2,1.5),'Kick_2':lambda:tek('kick-front'),'Punch_Left':lambda:tek('punch-jab',.1,.95,1.1),
 'Hurt':lambda:tek('idle-hurt'),'Kneel':lambda:tek('tired-kneeling'),'Sit':lambda:tek('sit-ground-idle'),'Salute':lambda:tek('salute'),'Talk':lambda:tek('idle-talking'),'Listen':lambda:tek('idle-listening'),'Fold':lambda:tek('idle-foldarms'),'Fix':lambda:tek('fixing-kneeling'),'Cheer':lambda:tek('cheer-two-arms'),
}
def uret(yol):
    w=glt.W(); at,ix=kisi.iskelet(w,K); B=np.array([np.linalg.inv(np.block([[RT[b],K.q[b][:,None]],[np.zeros((1,3)),np.ones((1,1))]])).T for b in KEMIK],np.float32); w.j['skins']=[dict(joints=[ix[b] for b in KEMIK],inverseBindMatrices=w.acc(B.reshape(-1,16),'MAT4'),skeleton=ix['root'])]
    w.j['materials'].append(dict(name='bos')); P=np.array([[0,0,0],[.001,0,0],[0,.001,0]]); w.j['meshes'].append(dict(name='Govde',primitives=[w.prim(P,np.tile([0,0,1.],(3,1)),np.zeros((3,2)),np.arange(3),0,J=np.tile([1,0,0,0],(3,1)),Wt=np.tile([1.,0,0,0],(3,1)))])); w.j['nodes'].append(dict(name='Govde',mesh=0,skin=0)); w.j['nodes'][at]['children'].append(len(w.j['nodes'])-1); w.j['scenes'][0]['nodes']=[at]; w.j['animations']=[]
    top=0; bilgi={}
    for ad,f in LISTE.items():
        kr,T=f(); n=len(kr); ti=w.acc(np.linspace(0,T,n).astype(np.float32),'SCALAR',minmax=True); sm=[];ch=[]
        for b in KEMIK:
            if b=='root': continue
            Q=np.array([quat(L[b]) for L,_ in kr])
            for i in range(1,n):
                if Q[i]@Q[i-1]<0: Q[i]=-Q[i]
            if n>2 and np.abs(Q-Q[0]).max()<2e-3: Q=Q[[0,-1]]; tj=w.acc(np.array([0,T],np.float32),'SCALAR',minmax=True)
            else: tj=ti
            sm.append(dict(input=tj,output=w.acc(Q.astype(np.float32),'VEC4'),interpolation='LINEAR')); ch.append(dict(sampler=len(sm)-1,target=dict(node=ix[b],path='rotation')))
        # kök dönüşü sabit: kalça konumu kök yerelinde
        sm.append(dict(input=ti,output=w.acc(np.array([p for _,p in kr]).astype(np.float32),'VEC3'),interpolation='LINEAR')); ch.append(dict(sampler=len(sm)-1,target=dict(node=ix['pelvis'],path='translation')))
        w.j['animations'].append(dict(name=ad,samplers=sm,channels=ch)); bilgi[ad]=(round(T,2),n)
    w.save(yol); return bilgi
def ku_goster(k,yz,ad,fr,yaw=.6,sz=(230,330),ek=None,spp=10):
    kr,T=LISTE[ad](); L,p=kr[min(len(kr)-1,int(round(fr*(len(kr)-1))))]; kl={(b,'rotation'):(np.array([0.]),quat(L[b])[None]) for b in KEMIK}; kl[('pelvis','translation')]=(np.array([0.]),p[None]); return kisi.sahnele(k,yz,kl,0,yaw,sz,spp,32,4.2,.9,ek)
if __name__=='__main__':
    for a in ('two-handed-horizontal-swing','two-handed-overhead-slam','punch-cross','overhandthrow'): print(a,*[np.round(x,2) for x in carpma(a,.6 if 'two' in a else 0)])
    b=uret('/home/claude/uret/hareketler.glb'); print(b,os.path.getsize('/home/claude/uret/hareketler.glb')//1024,'KB')
