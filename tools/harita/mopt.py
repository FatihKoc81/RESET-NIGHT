"""EXT_meshopt_compression çözücü (öznitelik kipi, v0) + süzgeçler; glt.G'ye takılır."""
import numpy as np, glt
def attrs(d,count,vs):
    d=np.frombuffer(d,np.uint8); assert d[0]==0xa0,hex(d[0]); p=1; last=d[len(d)-vs:].astype(np.int64).copy(); bs=min(256,(8192//vs)&~15); out=np.zeros((count,vs),np.uint8); o=0
    while o<count:
        n=min(bs,count-o); na=(n+15)&~15
        for k in range(vs):
            hs=(na//16+3)//4; hd=d[p:p+hs]; p+=hs; buf=np.zeros(na,np.int64)
            for g in range(na//16):
                b=(int(hd[g//4])>>((g%4)*2))&3
                if b==0: continue
                if b==3: buf[g*16:g*16+16]=d[p:p+16]; p+=16; continue
                bits=1<<b; nb=2*bits; en=np.unpackbits(d[p:p+nb]).reshape(16,bits)@(1<<np.arange(bits)[::-1]); q=p+nb; s=(1<<bits)-1
                for i in range(16):
                    if en[i]==s: buf[g*16+i]=d[q]; q+=1
                    else: buf[g*16+i]=en[i]
                p=q
            z=(buf>>1)^-(buf&1); c=(np.cumsum(z)+last[k])&255; out[o:o+n,k]=c[:n]; last[k]=c[n-1]
        o+=n
    return out
def tris(d,count,st):
    d=bytes(d); assert d[0]>>4==0xe,hex(d[0]); ver=d[0]&15; fm=13 if ver>=1 else 15; nt=count//3; cp=1; p=1+nt; aux=d[len(d)-16:]
    ef=[(0,0)]*16; vf=[0]*16; eo=vo=0; nx=last=0; o=[]
    def dec():
        nonlocal p,last
        v=0;s=0
        while 1:
            b=d[p];p+=1;v|=(b&127)<<s;s+=7
            if b<128: break
        last=(last+((v>>1)^-(v&1)))&0xffffffff; return last
    for i in range(nt):
        t=d[cp+i]
        if t<0xf0:
            a,b=ef[(eo-1-(t>>4))&15]; fe=t&15
            if fe<fm:
                if fe==0: c=nx;nx+=1;vf[vo]=c;vo=(vo+1)&15
                else: c=vf[(vo-1-fe)&15]
            else:
                if fe!=15: last=(last+(fe-(fe^3)))&0xffffffff;c=last
                else: c=dec()
                vf[vo]=c;vo=(vo+1)&15
            o+=(a,b,c); ef[eo]=(c,b);eo=(eo+1)&15;ef[eo]=(a,c);eo=(eo+1)&15
        else:
            if t<0xfe: x=aux[t&15];fa=0
            else:
                x=d[p];p+=1;fa=0 if t==0xfe else 15
                if x==0: nx=0
            fb=x>>4;fc=x&15
            a=0
            if fa==0: a=nx;nx+=1
            if fb==0: b=nx;nx+=1
            else: b=vf[(vo-fb)&15]
            if fc==0: c=nx;nx+=1
            else: c=vf[(vo-fc)&15]
            if t>=0xfe:
                if fa==15: a=dec()
                if fb==15: b=dec()
                if fc==15: c=dec()
            o+=(a,b,c); vf[vo]=a;vo=(vo+1)&15
            if fb==0 or (t>=0xfe and fb==15): vf[vo]=b;vo=(vo+1)&15
            if fc==0 or (t>=0xfe and fc==15): vf[vo]=c;vo=(vo+1)&15
            for e in ((b,a),(c,b),(a,c)): ef[eo]=e;eo=(eo+1)&15
    return np.array(o,np.uint16 if st==2 else np.uint32).view(np.uint8)
def filt(a,f):
    if f=='OCTAHEDRAL':
        st=a.shape[1]; q=a.copy().view(np.int8 if st==4 else np.int16).reshape(-1,4).astype(np.float64); one=q[:,2]; x=q[:,0]/one;y=q[:,1]/one; z=1-np.abs(x)-np.abs(y); t=np.minimum(z,0); x=x+np.where(x>=0,t,-t); y=y+np.where(y>=0,t,-t); l=np.sqrt(x*x+y*y+z*z); m=127 if st==4 else 32767
        r=np.stack([np.round(x/l*m),np.round(y/l*m),np.round(z/l*m),q[:,3]],1); return r.astype(np.int8 if st==4 else np.int16).view(np.uint8).reshape(len(a),-1)
    if f=='QUATERNION':
        q=a.copy().view(np.int16).reshape(-1,4).astype(np.float64); sf=(q[:,3].astype(np.int64)|3); ss=(1/np.sqrt(2))/sf; x=q[:,:3]*ss[:,None]; w=np.sqrt(np.maximum(0,1-(x*x).sum(1))); qc=q[:,3].astype(np.int64)&3; r=np.zeros((len(q),4)); i=np.arange(len(q))
        for k in range(3): r[i,(qc+1+k)&3]=x[:,k]
        r[i,qc]=w; return np.round(r*32767).astype(np.int16).view(np.uint8).reshape(len(a),-1)
    if f=='EXPONENTIAL':
        v=a.copy().view(np.int32); e=v>>24; m=(v<<8)>>8; return (m*np.exp2(e.astype(np.float64))).astype(np.float32).view(np.uint8).reshape(len(a),-1)
    return a
def load(path):
    g=glt.G(path); j=g.j; ext=[bytearray() for _ in j['bufferViews']]
    bufs=[]; 
    for i,v in enumerate(j['bufferViews']):
        x=v.get('extensions',{}).get('EXT_meshopt_compression') or v.get('extensions',{}).get('KHR_meshopt_compression')
        if x:
            src=g.bufs[x['buffer']][x.get('byteOffset',0):x.get('byteOffset',0)+x['byteLength']]
            if x['mode']=='TRIANGLES': bufs.append(tris(src,x['count'],x['byteStride']).tobytes()); v['buffer']=i; v['byteOffset']=0; continue
            if x['mode']!='ATTRIBUTES': raise Exception(x['mode'])
            a=filt(attrs(src,x['count'],x['byteStride']),x.get('filter','NONE')).tobytes()
        else: a=g.bufs[v['buffer']][v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']]
        bufs.append(a); v['buffer']=i; v['byteOffset']=0
    g.bufs=bufs; return g
