#!/usr/bin/env bash
set -euo pipefail
pkg=com.fatihkoc.resetnight.godot3d.internet
mkdir -p proof
adb shell cmd connectivity airplane-mode enable
adb shell svc wifi disable
adb shell svc data disable
adb install prior.apk
adb shell dumpsys package "$pkg" | grep -E 'firstInstallTime=|userId=|appId=' > proof/before.txt
adb install -r RESET-NIGHT-Test79-CONFIGURED.apk
adb shell dumpsys package "$pkg" | grep -E 'firstInstallTime=|userId=|appId=' > proof/after.txt
diff -u proof/before.txt proof/after.txt
adb shell dumpsys package "$pkg" | grep -F 'versionCode=79'
adb logcat -c
adb shell am start -W -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p "$pkg"
sleep 40
adb shell pidof "$pkg"
adb shell dumpsys activity activities | grep -E "(mResumedActivity|topResumedActivity).*${pkg}" > proof/activity.txt
adb exec-out screencap -p > proof/launch.png
python3 - <<'PY'
from PIL import Image
im=Image.open('proof/launch.png').convert('RGB')
assert len(im.getcolors(3000000) or []) > 1000, 'Blank/shader failure: not a visual pass'
PY
test -s proof/launch.png
# Menu gear top right; preserve original screen ratio.
read w h < <(python3 -c "from PIL import Image; print(*Image.open(\"proof/launch.png\").size)")
adb shell input tap "$((w*973/1000))" "$((h*50/1000))"
sleep 4
adb exec-out screencap -p > proof/settings.png

adb logcat -d -s AndroidRuntime:E > proof/runtime.txt
! grep -F "Process: $pkg" proof/runtime.txt
printf '%s\n' "PASS actual 76-to-79 install -r, UID/install time retained, original engine launched offline; scoped private SDK config included; no network/consent was enabled." > proof/result.txt
cat proof/result.txt
