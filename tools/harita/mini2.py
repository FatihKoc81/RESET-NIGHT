import numpy as np
from PIL import Image,ImageFilter,ImageDraw
class nd:
    im=staticmethod(lambda m: Image.fromarray((m*255).astype('u1')))
    @staticmethod
    def binary_erosion(m,iterations=1): return np.asarray(nd.im(m).filter(ImageFilter.MinFilter(2*iterations+1)))>127
    @staticmethod
    def binary_opening(m,iterations=1): return np.asarray(nd.im(m).filter(ImageFilter.MinFilter(2*iterations+1)).filter(ImageFilter.MaxFilter(2*iterations+1)))>127
    @staticmethod
    def gaussian_filter(a,s): lo,hi=a.min(),a.max()+1e-9; return np.asarray(Image.fromarray(((a-lo)/(hi-lo)*255).astype('u1')).filter(ImageFilter.GaussianBlur(s)),float)/255*(hi-lo)+lo
D='/home/claude/reset-night/godot/assets/arayuz/'
import os; os.makedirs(D,exist_ok=True)
def yap(ad):
    H=np.load(f'/tmp/h_{ad}.npy'); N=H.shape[0]; H2=np.where(H<-.5,-1.5,H)
    yol=(H2<.35); alcak=(H2>=.35)&(H2<1.7); yuksek=H2>=1.7; bos=H<-.9; Zz=(np.arange(N)+.5)/N*96-48; su=bos&(Zz[:,None]<-20)&(ad=='liman'); ic=bos&~su
    # ince sarkan şeyleri (tel, bayrak) temizle
    yuksek=nd.binary_opening(yuksek,iterations=1); alcak=nd.binary_opening(alcak|((H2>=1.7)&~yuksek),iterations=1)&~yuksek
    C=np.zeros((N,N,3)); C[:]=(43,49,56); C[su]=(20,38,54); C[ic]=(70,77,84)
    n=nd.gaussian_filter(np.random.default_rng(1).random((N,N)),6); n=(n-n.mean())/n.std(); C+=n[...,None]*1.6
    C[alcak]=(104,112,118)
    kat=np.clip((np.maximum(H2,1.7)-1.7)/9,0,1)[...,None]; C=np.where(yuksek[...,None],np.array([122,134,146])*(1-kat*.42),C)
    kenar=yuksek&~nd.binary_erosion(yuksek,iterations=2); C[kenar]=(196,206,214)
    k2=alcak&~nd.binary_erosion(alcak,iterations=1); C[k2]=(150,158,162)
    golge=nd.gaussian_filter(yuksek.astype(float),7)*~yuksek; C*=(1-.45*golge)[...,None]
    im=Image.fromarray(np.clip(C,0,255).astype('u1')).filter(ImageFilter.GaussianBlur(.6)); im.save(D+f'mini_{ad}.jpg',quality=88); return im
A=[yap('karakol'),yap('liman')]; S=Image.new('RGB',(1640,820)); [S.paste(a.resize((820,820)),(i*820,0)) for i,a in enumerate(A)]; S.save('/tmp/mini.jpg',quality=85)
