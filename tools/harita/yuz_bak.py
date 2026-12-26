import sys;sys.path.insert(0,'/home/claude/at')
import kisi_uret as ku,kisi,numpy as np
from PIL import Image
R=[]
for ad in sys.argv[1:]:
    k,yz,_=ku.kur(ad); kl,T=kisi.klip('idle-a'); b=k.q['head'][1]+.06; r=[]; say=0
    for i,(o,b_,c) in enumerate(((0,0,0),(1,0,0),(0,1,0),(0,0,1))):
        y2=[]
        for m,ml in yz: S=kisi.sekil_bul(k,m['P']); say=int((np.abs(S).max((0,2))>0).sum()); m2=dict(m); m2['P']=m['P']+o*S[0]+b_*S[1]+c*S[2]; y2.append((m2,ml))
        r.append(kisi.sahnele(k,y2,kl,.2,.25,(300,380),14,9,2.2,b-.02))
    print(ad,'kayan köşe',say); R.append(np.concatenate([np.asarray(x) for x in r],1))
Image.fromarray(np.concatenate(R)).save('/home/claude/t3/yuz.jpg',quality=90)
