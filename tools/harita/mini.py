import sys;sys.path.insert(0,'/home/claude/at')
import glt,numpy as np
from PIL import Image,ImageFilter
D='/home/claude/reset-night/godot/assets/gercek/harita/'
def yuk(ad,R,N):
    g=glt.G(D+ad+'.glb'); H=np.full((N,N),-1.); par={}
    for i,n in enumerate(g.j['nodes']):
        for c in n.get('children',[]): par[c]=i
    def dunya(i):
        n=g.j['nodes'][i]; M=np.eye(4)
        if 'matrix' in n: M=np.array(n['matrix']).reshape(4,4).T
        else:
            if 'scale' in n: M=np.diag(list(n['scale'])+[1.])
            if 'rotation' in n:
                x,y,z,w=n['rotation']; R3=np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]]); Q=np.eye(4); Q[:3,:3]=R3; M=Q@M
            if 'translation' in n: T=np.eye(4); T[:3,3]=n['translation']; M=T@M
        return dunya(par[i])@M if i in par else M
    ad_l=[]; tp=0
    for i,n in enumerate(g.j['nodes']):
        if 'mesh' not in n: continue
        W=dunya(i)
        for p in g.j['meshes'][n['mesh']]['primitives']:
            P=g.acc(p['attributes']['POSITION']).astype(float); P=P@W[:3,:3].T+W[:3,3]; I=g.acc(p['indices']).reshape(-1,3); mt=g.j['materials'][p['material']]['name'] if 'material' in p else '-'; ad_l.append((n.get('name'),mt,len(I),P.min(0).round(1).tolist(),P.max(0).round(1).tolist())); tp+=len(I)
            T=P[I]; u=(T[:,:,0]+R)/(2*R)*N; v=(T[:,:,2]+R)/(2*R)*N; h=T[:,:,1]
            lo_u=np.floor(u.min(1)).astype(int); hi_u=np.ceil(u.max(1)).astype(int); lo_v=np.floor(v.min(1)).astype(int); hi_v=np.ceil(v.max(1)).astype(int)
            for k in np.nonzero((hi_u>0)&(lo_u<N)&(hi_v>0)&(lo_v<N))[0]:
                a0,a1,b0,b1=max(0,lo_u[k]),min(N,hi_u[k]+1),max(0,lo_v[k]),min(N,hi_v[k]+1)
                if a1<=a0 or b1<=b0: continue
                X,Y=np.meshgrid(np.arange(a0,a1)+.5,np.arange(b0,b1)+.5); (x0,x1,x2),(y0,y1,y2)=u[k],v[k]; d=(y1-y2)*(x0-x2)+(x2-x1)*(y0-y2)
                if abs(d)<1e-9:
                    continue
                w0=((y1-y2)*(X-x2)+(x2-x1)*(Y-y2))/d; w1=((y2-y0)*(X-x2)+(x0-x2)*(Y-y2))/d; w2=1-w0-w1; m=(w0>=-.02)&(w1>=-.02)&(w2>=-.02)
                if m.any(): z=w0*h[k][0]+w1*h[k][1]+w2*h[k][2]; S=H[b0:b1,a0:a1]; S[m]=np.maximum(S[m],z[m])
    return H,ad_l,tp
if __name__=='__main__':
    for ad,R in(('karakol',48.),('liman',48.)):
        H,L,tp=yuk(ad,R,1024); np.save(f'/tmp/h_{ad}.npy',H); print(ad,tp,len(L)); [print('  ',x) for x in L[:14]]
        Image.fromarray((np.clip((H+1)/8,0,1)*255).astype('u1')).save(f'/tmp/h_{ad}.png')
