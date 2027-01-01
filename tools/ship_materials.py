"""Original texture generator for the fictional Mavi Ufuk liner. CC0.
Produces seamless tiling textures, no external images or brand references.
"""
from pathlib import Path
from PIL import Image
import numpy as np
p=Path(__file__).resolve().parents[1]/'godot/assets/ship'
p.mkdir(exist_ok=True)
N=512
rng=np.random.default_rng(181)
Y,X=np.mgrid[0:N,0:N]*2*np.pi/N

def cloud(scales):
    z=np.zeros((N,N),dtype=float)
    for size,weight in scales:
        a=rng.random((size,size))
        # Wrap border for a seamless cubic interpolation
        a=np.pad(a,1,mode='wrap')
        im=Image.fromarray(np.float32(a),'F').resize((int(N*(size+2)/size),)*2,Image.Resampling.BICUBIC)
        t=np.asarray(im)
        center=(len(t)-N)//2
        z+=weight*t[center:center+N,center:center+N]
    return z
clouds=cloud([(4,.46),(12,.25),(32,.17),(64,.12)])
fine=cloud([(8,.25),(32,.28),(96,.3),(192,.17)])
rand=rng.random((N,N))
# Cream marble: meandering occasional vein with secondary diffuse cloud structure.
field=np.sin(2*X+1.8*np.sin(Y)+.35*np.sin(3*Y-X)+.13*np.sin(13*X+5*Y)+clouds*.8)
vein=np.exp(-(field/.067)**2)
marble=np.clip(.83+.16*clouds-.24*vein-.07*np.exp(-(field/.21)**2)+.035*fine,.35,1)
# Straight real wood grain with irregular knots + natural dark lines.
grain=np.sin(48*X+1.7*np.sin(3*Y)+6.0*clouds+.25*np.sin(13*Y))
v=np.clip(.76+.13*(clouds-.5)+.03*np.sin(9*X+fine)+.036*grain-.09*(grain>.94)+.023*rand,.4,.94)
# Deck planks with narrow seams and slight plank-to-plank natural variation.
row=(np.arange(N)*12//N)
seam=np.mod(np.arange(N)*12,N)<11
plankcol=rng.uniform(-.055,.045,12)[row]
teak=np.clip(.78+plankcol[None,:]+.03*np.sin(70*X+2.1*clouds)+.06*(fine-.5)-.30*seam[None,:]+.022*rand,0,1)
# Woven carpet with subtle interlocking lozenge motif, ship's own pattern.
motif=(np.abs(np.sin(8*X))+np.abs(np.sin(8*Y)))
carpet=np.clip(.76+.07*fine+.08*(motif>1.65)+.035*np.sin(75*X)*np.sin(75*Y)+.03*rand,0,1)
# Warm wall fabric / lacquer noise for visible material breakup.
wall=np.clip(.88+.07*clouds+.035*fine+.015*rand,0,1)
for k,vv in [('marble',marble),('wood',v),('teak',teak),('carpet',carpet),('wall',wall)]:
    Image.fromarray(np.uint8(vv*255),'L').convert('RGB').save(p/f'{k}.png',optimize=True)
