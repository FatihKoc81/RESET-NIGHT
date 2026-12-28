"""Yıl kartları: 1320x840 çekimden 660x420."""
from PIL import Image
Y='/home/claude/ci/b7/cikti/'; H='/home/claude/reset-night/godot/assets/ui/years/'
G={3:.78,7:.95,9:.78,10:.82}
W=Image.new('RGB',(5*330,2*210))
for n in range(1,11):
    im=Image.open(f'{Y}yil-{n:02d}.jpg').convert('RGB'); assert im.size==(1320,840),(n,im.size)
    g=G.get(n,.90); im=im.resize((660,420),Image.LANCZOS).point([round(255*(i/255)**g) for i in range(256)]*3)
    im.save(f'{H}yil-{n:02d}.jpg',quality=90,optimize=True,progressive=False); W.paste(im.resize((330,210)),(((n-1)%5)*330,((n-1)//5)*210))
W.save('/home/claude/x2.jpg',quality=90)
