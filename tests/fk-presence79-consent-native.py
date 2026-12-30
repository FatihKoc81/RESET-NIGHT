#!/usr/bin/python3
import csv,io,pathlib,re,subprocess,time,xml.etree.ElementTree as ET
from PIL import Image
P='com.fatihkoc.resetnight.godot3d.internet'
proof=pathlib.Path('proof');proof.mkdir(exist_ok=True)
def adb(*a):return subprocess.check_output(['adb',*a],text=True,stderr=subprocess.STDOUT,timeout=30)
def snap(n):
 f=proof/(n+'.png');f.write_bytes(subprocess.check_output(['adb','exec-out','screencap','-p'],timeout=30));return f
def pkg_info():
 return '\n'.join(l.strip() for l in adb('shell','dumpsys','package',P).splitlines() if any(x in l for x in ('firstInstallTime=','userId=','appId=')))
def visible(f):
 im=Image.open(f).convert('RGB');assert len(im.getcolors(3000000) or [])>1000,'Actual renderer failed';return im.size
def node_xml():
 adb('shell','uiautomator','dump','/sdcard/reset-qa-dialog.xml')
 return ET.fromstring(adb('shell','cat','/sdcard/reset-qa-dialog.xml'))
def check_default_off():
 adb('shell','test','-f','/data/user/0/'+P+'/no_backup/fk_presence_install_v1')
 doc=ET.fromstring(adb('shell','cat','/data/user/0/'+P+'/shared_prefs/fk_presence_v1.xml'))
 for n in doc:
  assert n.get('name')!='boundUid','Identity created before user allows'
  if n.get('name') in ('consent','hadData','deletePending'):assert n.get('value')=='false'
 print('PASS actual native config read, nonbackup install marker, consent OFF, no bound identity',flush=True)
def click_consent_button(settings):
 result=subprocess.check_output(['tesseract',str(settings),'stdout','-l','tur+eng','--psm','11','tsv'],text=True,stderr=subprocess.DEVNULL,timeout=20)
 lines={}
 for r in csv.DictReader(io.StringIO(result),delimiter='\t'):
  if not r.get('text','').strip():continue
  k=(r['block_num'],r['par_num'],r['line_num']);lines.setdefault(k,[]).append(r)
 for words in lines.values():
  label=' '.join(r['text'] for r in words).upper().replace('Ö','O').replace('Ü','U').replace('Ç','C').replace('Ğ','G').replace('İ','I')
  if 'TEST' not in label or 'OLCUM' not in label:continue
  x=min(int(r['left']) for r in words); y=min(int(r['top']) for r in words)
  x2=max(int(r['left'])+int(r['width']) for r in words); y2=max(int(r['top'])+int(r['height']) for r in words)
  adb('shell','input','tap',str((x+x2)//2),str((y+y2)//2));return
 raise AssertionError('Actual Test consent settings label not found in OCR; inspect real screenshot')
adb('root');adb('wait-for-device');assert 'uid=0' in adb('shell','id')
adb('shell','cmd','connectivity','airplane-mode','enable');adb('shell','svc','wifi','disable');adb('shell','svc','data','disable')
adb('shell','settings','put','secure','immersive_mode_confirmations','confirmed')
assert 'Success' in adb('install','prior.apk');before=pkg_info();(proof/'before.txt').write_text(before)
assert 'Success' in adb('install','-r','RESET-NIGHT-Test79-CONFIGURED.apk');after=pkg_info();(proof/'after.txt').write_text(after)
assert before==after and 'versionCode=79' in adb('shell','dumpsys','package',P)
adb('logcat','-c');adb('shell','am','start','-a','android.intent.action.MAIN','-c','android.intent.category.LAUNCHER','-p',P);time.sleep(40)
assert adb('shell','pidof',P).strip()
act=adb('shell','dumpsys','activity','activities');assert any(P in l and ('ResumedActivity' in l or 'topResumedActivity' in l) for l in act.splitlines())
f=snap('01-actual-launch');w,h=visible(f);check_default_off()
adb('shell','input','tap',str(w*973//1000),str(h*50//1000));time.sleep(5)
settings=snap('02-settings');visible(settings);click_consent_button(settings);time.sleep(3)
snap('03-consent-dialog');doc=node_xml();assert any('Test ölçümüne izin ver' in n.get('text','') for n in doc.iter('node'))
for n in doc.iter('node'):
 if n.get('text','')=='İzin verme':
  xy=list(map(int,re.findall(r'\d+',n.get('bounds',''))));assert len(xy)==4
  adb('shell','input','tap',str((xy[0]+xy[2])//2),str((xy[1]+xy[3])//2));break
else:raise AssertionError('Actual native refusal action missing')
time.sleep(3);check_default_off();snap('04-refused')
rt=adb('logcat','-d','-s','AndroidRuntime:E');assert ('Process: '+P) not in rt
(proof/'result.txt').write_text('PASS exact Test76-to-79 same-signature update, actual rendered menu/settings, native optional consent dialog explicitly refused, no bound identity/no real data.\n')
print((proof/'result.txt').read_text())
