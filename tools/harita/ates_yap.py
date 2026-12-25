import sys;sys.path.insert(0,'/home/claude/at')
import numpy as np,subprocess,glt; from PIL import Image
D='/home/claude/reset-night/godot/assets/gercek/efekt/'
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def alev(ad,gen,kald,sog,tohum,n=36,kose=6,sz=170):
    ek=10; import os; os.path.exists('/tmp/'+ad) or subprocess.run(['/home/claude/at/ates','/tmp/'+ad,str(n+ek),'3',str(gen),str(kald),str(sog),str(tohum)],check=True); a=np.fromfile('/tmp/'+ad,np.float32).reshape(n+ek,2,256,192)[:,0,::-1]; f=a[:n].copy()
    for i in range(ek): k=(i+.5)/ek; f[i]=a[i]*k+a[n+i]*(1-k)
    S=Image.new('RGB',(kose*sz,kose*sz))
    for i in range(n):
        t=np.clip(f[i],0,1); e=ss(.03,.55,t); r=np.clip(e*1.25,0,1); g=np.clip(ss(.16,.95,t)*.86,0,1); b=np.clip(ss(.50,1.25,t)*.62,0,1); im=(np.stack([r**1.1,g**1.15,b**1.3],-1)); im=im[256-172:,20:172]; yk=np.linspace(1,0,172)[:,None,None]; im=im*ss(0,.07,yk)*ss(1,.84,yk); x=np.linspace(-1,1,152)[None,:,None]; im=im*ss(1,.86,abs(x)); S.paste(Image.fromarray((im*255).astype(np.uint8)).resize((sz,sz),Image.LANCZOS),(i%kose*sz,i//kose*sz))
    S.resize((1024,1024),Image.LANCZOS).save(D+ad+'.jpg',quality=92); glt.godot_import(D+ad+'.jpg','alb'); return S
def duman():
    """4x4 duman topağı: r=ışık alan yoğunluk, alfa"""
    from gok import fbm; n=4; sz=256; S=np.zeros((n*sz,n*sz,4)); y,x=np.mgrid[-1:1:sz*1j,-1:1:sz*1j]; r=np.sqrt(x*x+y*y)
    for k in range(n*n): q=fbm(x*1.5+k*7.1+20,y*1.5-k*3.3+20,4,k+1); q2=fbm(x*3+k*3+40,y*3+k+40,3,k+31); a=ss(.98,.15,r+(q-.5)*1.15)*(.55+.9*(q2-.2)); g=np.gradient(q+q2*.4,axis=0); l=np.clip(.60-g*15+(-y)*.18,0,1); i,j=k%n*sz,k//n*sz; S[j:j+sz,i:i+sz]=np.dstack([l,l,l,np.clip(a,0,1)*ss(1,.9,r)])
    Image.fromarray((S*255).astype(np.uint8)).save(D+'duman.png'); glt.godot_import(D+'duman.png','alb')
if __name__=='__main__':
    import os; os.makedirs(D,exist_ok=True); a=alev('alev',.42,.055,.0105,3); b=alev('alev_genis',.78,.050,.0100,8); duman(); O=Image.new('RGB',(1530,510),(30,30,34)); O.paste(a.resize((510,510)),(0,0)); O.paste(b.resize((510,510)),(510,0)); d=Image.open(D+'duman.png').resize((510,510)); O.paste(d,(1020,0),d); O.save('/home/claude/ates.jpg')
