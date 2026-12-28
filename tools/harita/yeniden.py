import sys;sys.path.insert(0,'/home/claude/at')
import pickle,numpy as np
from harita import *
import harita
ad=sys.argv[1]; h=pickle.load(open(f'/home/claude/uret/{ad}.pkl','rb'))
if 'eskipano' in sys.argv: h.pano={k:harita.kod((a/255.)**2*6) for k,a in h.pano.items()}
harita.yaz(h,'/home/claude/reset-night/godot/assets/gercek/harita/')
