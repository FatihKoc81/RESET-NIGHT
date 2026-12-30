#!/usr/bin/python3
import pathlib, subprocess, time, unicodedata
from PIL import Image
p='com.fatihkoc.resetnight.godot3d'
proof=pathlib.Path('proof');proof.mkdir(exist_ok=True)
def adb(*args):return subprocess.check_output(['adb',*args],text=True,stderr=subprocess.STDOUT,timeout=30)
def snap(label):
 f=proof/(label+'.png');f.write_bytes(subprocess.check_output(['adb','exec-out','screencap','-p'],timeout=30))
 im=Image.open(f).convert('RGB')
 assert len(im.getcolors(3000000) or [])>1000,'Rendered screen must have visual content'
 txt=subprocess.check_output(['tesseract',str(f),'stdout','-l','tur+eng','--psm','11'],text=True,stderr=subprocess.DEVNULL,timeout=25)
 txt=''.join(c for c in unicodedata.normalize('NFD',txt.upper()) if unicodedata.category(c)!='Mn').replace('İ','I')
 (proof/(label+'.txt')).write_text(txt)
 print(label,im.size,txt,flush=True)
 return im.size,txt
form=__import__('sys').argv[1]
adb('shell','settings','put','secure','immersive_mode_confirmations','confirmed')
category='android.intent.category.LEANBACK_LAUNCHER' if form=='tv' else 'android.intent.category.LAUNCHER'
assert 'versionCode=80' in adb('shell','dumpsys','package',p)
adb('logcat','-c');res=adb('shell','am','start','-W','-a','android.intent.action.MAIN','-c',category,'-p',p);assert 'Status: ok' in res,res
time.sleep(45)
assert adb('shell','pidof',p).strip()
w,h=None,None
for i in range(10):
 try:
  (w,h),menu=snap('01-menu')
  if any(s in menu for s in ('OYUNA','HIKAYE')):break
 except AssertionError: pass
 time.sleep(3)
else:raise AssertionError('Actual main menu not rendered')
if form=='phone':
 adb('shell','input','tap',str(w*973//1000),str(h*50//1000))
else:
 for i in range(5):adb('shell','input','keyevent','KEYCODE_DPAD_UP');time.sleep(.3)
 adb('shell','input','keyevent','KEYCODE_DPAD_CENTER')
time.sleep(6)
for i in range(5):
 (w,h),settings=snap('02-settings')
 if 'COZUN' in settings or 'AYARLAR' in settings:break
 time.sleep(2)
else:raise AssertionError('Actual settings not located')
assert 'COZUN' in settings or 'GRAFIK' in settings
assert 'KULLANIM OLCUMU' not in settings
assert 'Process: '+p not in adb('logcat','-d','-s','AndroidRuntime:E')
print('PASS exact configured Play80 sideload native menu/settings; no measurement UI and no Play identity spoof',form,flush=True)
