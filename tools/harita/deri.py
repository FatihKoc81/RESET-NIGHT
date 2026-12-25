"""İskeletli GLB'yi durağan pozda (düğüm dönüşümleri × ters bağlama) dünyaya açar."""
import numpy as np, glt, mopt, json, sys, os
def ac(path):
    g=glt.G(path); u=g.j.get('extensionsRequired',[])+g.j.get('extensionsUsed',[])
    if 'EXT_meshopt_compression' in u or 'KHR_meshopt_compression' in u: g=mopt.load(path)
    return g
def dunya(g):
    n=g.j['nodes']; W=[None]*len(n); par=[-1]*len(n)
    def go(i,M,p):
        W[i]=M@glt.trs(n[i]); par[i]=p
        for c in n[i].get('children',[]): go(c,W[i],i)
    for r in g.j['scenes'][g.j.get('scene',0)]['nodes']: go(r,np.eye(4),-1)
    return W,par
def jw(g,p):
    """her köşe için eklem ve ağırlık (N,4k)"""
    a=p['attributes']; J=[];Wt=[]
    for k in range(4):
        if f'JOINTS_{k}' in a: J.append(g.acc(a[f'JOINTS_{k}']).astype(np.int64)); Wt.append(g.acc(a[f'WEIGHTS_{k}']).astype(np.float64))
    J=np.concatenate(J,1);Wt=np.concatenate(Wt,1); s=Wt.sum(1,keepdims=True); return J,Wt/np.where(s>0,s,1)
def parcalar(g,poz=None):
    """[(ad, malzeme, P,N,U,I, düğüm, prim)] ; deri uygulanmış"""
    W,_=dunya(g) if poz is None else (poz,None); o=[]
    for i,n in enumerate(g.j['nodes']):
        if 'mesh' not in n or W[i] is None: continue
        for p in g.j['meshes'][n['mesh']]['primitives']:
            if p.get('mode',4)!=4: continue
            a=p['attributes']; P=g.acc(a['POSITION']).astype(np.float64); I=g.acc(p['indices']).reshape(-1).astype(np.int64) if 'indices' in p else np.arange(len(P))
            N=g.acc(a['NORMAL']).astype(np.float64) if 'NORMAL' in a else glt.normals(P,I); U=g.acc(a['TEXCOORD_0']).astype(np.float64) if 'TEXCOORD_0' in a else np.zeros((len(P),2))
            if 'skin' in n and 'JOINTS_0' in a:
                s=g.j['skins'][n['skin']]; B=g.acc(s['inverseBindMatrices']).astype(np.float64).reshape(-1,4,4).transpose(0,2,1) if 'inverseBindMatrices' in s else np.tile(np.eye(4),(len(s['joints']),1,1))
                M=np.array([W[j] for j in s['joints']])@B; J,Wt=jw(g,p); T=(M[J]*Wt[...,None,None]).sum(1); P=np.einsum('nij,nj->ni',T[:,:3,:3],P)+T[:,:3,3]; N=np.einsum('nij,nj->ni',T[:,:3,:3],N)
            else: M=W[i]; P=P@M[:3,:3].T+M[:3,3]; N=N@np.linalg.inv(M[:3,:3])
            N/=np.linalg.norm(N,axis=1,keepdims=True)+1e-12; o.append((n.get('name',''),p.get('material',0),P,N,U,I,i,p))
    return o
