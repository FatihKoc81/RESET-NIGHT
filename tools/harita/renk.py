"""Renk çıkışı: Godot'un ton eğrisinden sonra uygulanan 3B renk tablosu (LUT). uygula(srgb) -> srgb"""
import numpy as np
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def uygula(c,kontrast=1.14,doy=1.26,golge=(.012,.020,.034),serin=(-.010,.002,.022),sicak=(.022,.006,-.020)):
    c=np.clip(c,0,1); l=(c@[.2126,.7152,.0722])[...,None]
    # AgX parlak alevi pembeye çeker: kırmızıya yakın parlak tonlar turuncuya döner
    r,g,b=c[...,0:1],c[...,1:2],c[...,2:3]; pembe=ss(.12,.45,r-g)*ss(.45,.85,r); g=g+pembe*np.clip(g*0+.16*(1-ss(.0,.35,g-b)),0,1)*.8; b=b*(1-pembe*.55); c=np.concatenate([r,g,b],-1)
    # yumuşak S (orta .34 çevresinde)
    m=.34; c=np.where(c<m,m*(np.maximum(c,1e-6)/m)**kontrast,1-(1-m)*(np.maximum(1-c,1e-6)/(1-m))**kontrast)
    c=l+(c-l)*1. ; l2=(c@[.2126,.7152,.0722])[...,None]; c=l2+(c-l2)*doy
    w=ss(.0,.5,l); c=c+(1-w)*np.array(serin)+ss(.35,.9,l)*(1-ss(.92,1,l))*np.array(sicak)
    c=np.array(golge)*(1-l2)**6+c*(1-np.array(golge)*(1-l2)**6)
    return np.clip(c,0,1)
