"""CC0 kayıtları oyuna uygun küçük WAV'lara böler -> assets/audio/gercek/*.wav, müzik *.ogg"""
import subprocess,os,re,json,sys
S='/home/claude/ses/webdevcody_survive-the-night-fps/client/audio/samples/'; K='/home/claude/ses/favstats_trenchfall/audio/kenney/impact/'
D='/home/claude/reset-night/godot/assets/audio/gercek/'; os.makedirs(D,exist_ok=True)
js=open(S+'../samples.js').read()
def dil(ad):
    m=re.search(r'\b'+ad+r': \{[^}]*slices: \[([^\]]*)\]',js); v=[float(x) for x in m.group(1).replace(' ','').split(',')]; return list(zip(v[::2],v[1::2]))
IMP='''[remap]

importer="wav"
type="AudioStreamWAV"

[params]

force/8_bit=false
force/mono=true
force/max_rate=false
force/max_rate_hz=44100
edit/trim=false
edit/normalize=false
edit/loop_mode=0
edit/loop_begin=0
edit/loop_end=-1
compress/mode=2
'''
OGG='''[remap]

importer="oggvorbisstr"
type="AudioStreamOggVorbis"

[params]

loop=%s
loop_offset=0
bpm=0
beat_count=0
bar_beats=4
'''
# oyun adı: (kaynak, hangi dilimler, en uzun sn, dB, Hz)
L=dict(tufek=('gun_m4a1',[0,1,2,3],.75,0,44100),kalas=('gun_ak47',[0,1,2,3],.8,0,44100),makineli=('gun_mp5',[0,1,2],.6,0,44100),pompali=('gun_shotgun',[0,1,2],1.25,0,44100),tabanca=('gun_pistol',[0,1,2],.9,0,44100),durbunlu=('gun_rifle',[0,1],1.9,0,44100),uzak=('gun_far',[0,1,2,3],1.2,0,32000),
 sarjor_cik=('fol_mag_out',[0,1],1,0,44100),sarjor_tak=('fol_mag_in',[0,1,2],1,0,44100),fisek=('fol_shell',[0,1,2],1,0,44100),kurma=('fol_pump',[0,1,2],1,0,44100),mekanizma=('fol_bolt',[0],1,0,44100),bos=('fol_dry',[0,1],1,0,44100),cek=('fol_draw',[0,1],1,0,44100),dugme=('fol_click',[0,1],1,0,44100),canta=('fol_bag',[0,1,2],1,0,44100),sargi=('fol_rip',[0,1],1,0,44100),kumas=('cloth',[0,1,3],.7,0,32000),
 isabet=('hit_bullet',[0,1,2,3,4],1,0,44100),kafa=('hit_head',[0,1,2],1,0,44100),darbe=('hit_flesh',[0,2,4],1,0,44100),dusme=('imp_body',[0,1],1,0,32000),cam=('imp_glass',[0,1],1.6,0,32000),metal=('imp_metal',[0,1,2,3],1,0,44100),patlama=('exp_near',[0,1],2.6,0,32000),uzak_patlama=('exp_far',[1],4,0,22050),tutusma=('fire_ignite',[0,1],1.7,0,32000),
 inleme=('pv_hurt',[0,2,4,6,7,9,10,12],1,0,32000),olum=('pv_death',[0,1,3,4,5],1.3,0,32000),savurma=('swing',[0,1,2,3],1,0,32000),gok_yakin=('thunder_near',[0,2],7.5,0,22050),gok_uzak=('thunder_far',[0],8,0,22050))
KN=dict(adim=('footstep_concrete',5),beton=('impactMining',5),teneke=('impactMetal_medium',3))
MU=dict(muzik_sakin='mus_dread',muzik_dalga='mus_horde',muzik_lider='mus_boss',yagmur='amb_rain',ates='fire_loop',ruzgar='wind_mid',vurgu_lider='stg_boss',vurgu_kayip='stg_death',vurgu_safak='stg_victory')
def ff(*a): subprocess.run(['ffmpeg','-v','error','-y',*a],check=True)
if __name__=='__main__':
    N={}
    for ad,(k,ix,uz,db,hz) in L.items():
        d=dil(k); N[ad]=len(ix)
        for i,j in enumerate(ix):
            b,s=d[j]; s=min(s,uz); o=f'{D}{ad}{i+1}.wav'; ff('-ss',str(b),'-t',str(s),'-i',S+k+'.ogg','-af',f'afade=t=out:st={max(0,s-.08):.3f}:d=0.08,volume={db}dB','-ac','1','-ar',str(hz),'-c:a','pcm_s16le','-bitexact',o); open(o+'.import','w').write(IMP)
    for ad,(k,n) in KN.items():
        N[ad]=n
        for i in range(n): o=f'{D}{ad}{i+1}.wav'; ff('-i',f'{K}{k}_{i:03d}.ogg','-ac','1','-ar','44100','-c:a','pcm_s16le','-bitexact',o); open(o+'.import','w').write(IMP)
    for ad,k in MU.items():
        o=f'{D}{ad}.ogg'; tek=ad in('yagmur','ates','ruzgar'); vur=ad.startswith('vurgu')
        ff('-i',S+k+'.ogg','-ac','1' if tek else '2','-ar','32000','-c:a','libvorbis','-q:a','2' if tek else '3','-map_metadata','-1',o) if k!='mus_boss' else ff('-i',S+k+'.ogg','-ac','2','-ar','32000','-c:a','libvorbis','-q:a','2',o)
        open(o+'.import','w').write(OGG%('false' if vur else 'true'))
    print(json.dumps(N)); print(sum(os.path.getsize(D+f) for f in os.listdir(D))//1024,'KB')
