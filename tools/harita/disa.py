"""Üretilenleri Godot projesine yazar: python3 -I disa.py kisi|maske|silah|hareket"""
import sys,os,shutil;sys.path.insert(0,'/home/claude/at')
G='/home/claude/reset-night/godot/assets/'
def kisi_(ad):
    import kisi_uret as ku,kisi
    d=G+'kisiler/'; os.makedirs(d,exist_ok=True); k,yz,_=ku.kur(ad); kisi.yaz(k,yz,d+ad+'.glb',(d,ad)); return ad,round(k.q['pelvis'][1]/kisi.TT['pelvis'][1],4),[round(float(x),4) for x in k.q['head']]
if __name__=='__main__':
    import multiprocessing as mp
    w=sys.argv[1:]
    if 'kisi' in w:
        import kisi_uret as ku
        with mp.get_context('fork').Pool(4) as p: print(p.map(kisi_,list(ku.KISI),1))
    if 'maske' in w:
        import maske; d=G+'maskeler/'; os.makedirs(d,exist_ok=True); maske.DIS=d; maske.CIK=d; maske.uret()
    if 'silah' in w:
        import silah; d=G+'silahlar/'; os.makedirs(d,exist_ok=True)
        for a,p in silah.uret().items(): silah.yaz(a,p,(d,a),d+a+'.glb')
        for a in ('shotgun','pistol','sopa','sise'): print(a,silah.eloturt(a).round(4).tolist())
    if 'hareket' in w:
        import hareket; print(list(hareket.uret(G+'kisiler/hareketler.glb').items())[:3])
        open(G+'kisiler/hareketler.glb.import','w').write('[remap]\n\nimporter="scene"\nimporter_version=1\ntype="PackedScene"\n\n[params]\n\nanimation/import=true\nanimation/fps=30\nanimation/trimming=false\nanimation/remove_immutable_tracks=false\nmeshes/generate_lods=false\nmeshes/create_shadow_meshes=false\n')
