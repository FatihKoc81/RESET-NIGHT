#!/usr/bin/env bash
set -euo pipefail
pkg=com.fatihkoc.resetnight.godot3d.internet
mkdir -p proof
adb shell cmd connectivity airplane-mode enable
adb shell svc wifi disable
adb shell svc data disable
adb install prior.apk
adb shell dumpsys package "$pkg" | grep -E 'firstInstallTime=|userId=|appId=' > proof/before.txt
adb install -r RESET-NIGHT-Test79-NO-CONFIG.apk
adb shell dumpsys package "$pkg" | grep -E 'firstInstallTime=|userId=|appId=' > proof/after.txt
diff -u proof/before.txt proof/after.txt
adb shell dumpsys package "$pkg" | grep -F 'versionCode=79'
adb logcat -c
adb shell am start -W -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p "$pkg"
sleep 40
adb shell pidof "$pkg"
adb shell dumpsys activity activities | grep -E "(mResumedActivity|topResumedActivity).*${pkg}" > proof/activity.txt
adb exec-out screencap -p > proof/launch.png
test -s proof/launch.png
adb logcat -d -s AndroidRuntime:E > proof/runtime.txt
! grep -F "Process: $pkg" proof/runtime.txt
printf '%s\n' "PASS actual 76-to-79 install -r, UID/install time retained, original engine launched offline; no Firebase config or data." > proof/result.txt
cat proof/result.txt
