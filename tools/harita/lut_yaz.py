import sys;sys.path.insert(0,'/home/claude/at')
import numpy as np,renk,glt; from PIL import Image
N=48; v=(np.arange(N)+.5)/N; b,g,r=np.meshgrid(v,v,v,indexing='ij'); o=renk.uygula(np.stack([r,g,b],-1)); im=np.concatenate(list(o),1); p='/home/claude/reset-night/godot/assets/gercek/harita/renk_tablosu.png'; Image.fromarray((im*255).round().astype(np.uint8)).save(p); glt.godot_import(p,'isik',True,False,0); print(im.shape)
