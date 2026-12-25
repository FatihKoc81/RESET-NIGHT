import sys;sys.path.insert(0,'/home/claude/at')
import numpy as np,glt; from PIL import Image; from gok import fbm
D='/home/claude/reset-night/godot/assets/gercek/efekt/'
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
S=256; y,x=np.mgrid[-1:1:S*1j,-1:1:S*1j]; r=np.sqrt(x*x+y*y)+1e-6; a=np.arctan2(y,x)
A=np.zeros((2*S,2*S,3)); rng=np.random.default_rng(3)
for k in range(4):
    v=np.exp(-(r/.16)**2)*1.6
    for i in range(rng.integers(5,8)): b=rng.uniform(0,6.283); w=rng.uniform(.05,.13); L=rng.uniform(.45,.95); d=np.angle(np.exp(1j*(a-b))); v+=np.exp(-(d/w)**2)*ss(L,.02,r)*rng.uniform(.5,1.1)
    n=fbm(x*3+k*9+20,y*3+20,4,k+3); v=v*(.45+1.1*n)*ss(1,.7,r); c=np.stack([np.clip(v*1.5,0,1),np.clip(v*1.02,0,1)**1.35,np.clip(v*.72,0,1)**2.1],-1); A[(k//2)*S:(k//2+1)*S,(k%2)*S:(k%2+1)*S]=c
Image.fromarray((A*255).astype(np.uint8)).save(D+'namlu.jpg',quality=93); glt.godot_import(D+'namlu.jpg','alb')
B=np.zeros((2*S,2*S,4))
for k in range(4):
    q=fbm(x*2.4+k*5+30,y*2.4+30-k*3,5,k+11); m=ss(.95,.1,r+(q-.5)*1.5)*(.35+.9*q); v=np.zeros((S,S))
    for i in range(46): t=rng.uniform(0,6.283); R=rng.beta(1.6,1.6)*.92; s=rng.uniform(.008,.045)*(1.15-R*.8); px,py=np.cos(t)*R,np.sin(t)*R; ca,sa=np.cos(t),np.sin(t); u=(x-px)*ca+(y-py)*sa; w=-(x-px)*sa+(y-py)*ca; v=np.maximum(v,ss(1,.6,np.sqrt((u/(s*rng.uniform(1,3)))**2+(w/s)**2)))
    al=np.clip(m*.62+v,0,1)*ss(1,.9,r); L=.55+.45*q; B[(k//2)*S:(k//2+1)*S,(k%2)*S:(k%2+1)*S]=np.dstack([.34*L,.018*L,.016*L,al])
Image.fromarray((np.clip(B,0,1)*255).astype(np.uint8)).save(D+'kan.png'); glt.godot_import(D+'kan.png','alb')
O=Image.new('RGB',(1024,512),(70,72,76)); O.paste(Image.open(D+'namlu.jpg'),(0,0)); q=Image.open(D+'kan.png'); O.paste(q,(512,0),q); O.save('/home/claude/ef.jpg')
