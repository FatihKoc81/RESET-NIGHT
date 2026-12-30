#!/usr/bin/env bash
set -euo pipefail
pkg=com.fatihkoc.resetnight.godot3d.internet
mkdir -p proof
trap 'adb logcat -d -s godot Godot AndroidRuntime libc DEBUG > proof/final-app.log || true' EXIT
adb shell cmd connectivity airplane-mode enable
adb shell svc wifi disable
adb shell svc data disable
adb shell settings put secure immersive_mode_confirmations confirmed
adb install prior.apk
adb shell am start -W -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p "$pkg"
sleep 45
adb exec-out screencap -p > proof/prior.png
adb shell am force-stop "$pkg"
adb shell dumpsys package "$pkg" | grep -E 'firstInstallTime=|userId=|appId=' > proof/before.txt
adb install -r 'RESET-NIGHT-Test79-NO-CONFIG.apk'
adb shell dumpsys package "$pkg" | grep -E 'firstInstallTime=|userId=|appId=' > proof/after.txt
diff -u proof/before.txt proof/after.txt
adb logcat -c
adb shell am start -W -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p "$pkg"
sleep 30
adb shell uiautomator dump /sdcard/ui.xml >/dev/null || true
adb exec-out cat /sdcard/ui.xml > proof/ui.xml || true
python3 - <<'PY'
import xml.etree.ElementTree as ET,re,subprocess
try:
 root=ET.parse('proof/ui.xml').getroot()
 for n in root.iter('node'):
  if n.get('text')=='Got it' and 'systemui' in n.get('package',''):
   a,b,c,d=map(int,re.findall(r'\d+',n.get('bounds')));subprocess.check_call(['adb','shell','input','tap',str((a+c)//2),str((b+d)//2)])
except (ET.ParseError,FileNotFoundError):pass
PY
sleep 30
adb shell pidof "$pkg"
adb shell dumpsys activity activities | grep -E "(mResumedActivity|topResumedActivity).*$pkg" > proof/activity.txt
adb exec-out screencap -p > proof/launch.png
python3 - <<'PY'
from PIL import Image
im=Image.open('proof/launch.png').convert('RGB'); colors=im.getcolors(im.width*im.height); print('Native screenshot',im.size,len(colors),'distinct colors')
prior=Image.open('proof/prior.png').convert('RGB'); old=prior.getcolors(prior.width*prior.height); print('Prior known released APK screenshot',prior.size,len(old),'distinct colors'); assert len(old)>1000,'Baseline renderer also unavailable; no regression conclusion'; assert len(colors)>1000,'New game visual not demonstrated'
PY
adb logcat -d -s AndroidRuntime:E > proof/runtime.txt
! grep -F "Process: $pkg" proof/runtime.txt
echo "PASS same already-built no-config APK installed as upgrade and game surface rendered offline." > proof/result.txt
cat proof/result.txt
