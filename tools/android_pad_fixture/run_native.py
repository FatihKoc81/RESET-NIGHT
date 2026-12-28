#!/usr/bin/env python3
"""Run only inside an ephemeral rooted Android emulator on a signed Test APK.
Real uinput HID -> Android InputReader -> Godot Java dispatcher -> InputMap.
The instrumentation then submits true Android key events with the same
registered device ID but a KEYBOARD source, reproducing hybrid controllers."""
import os
import pathlib
import re
import subprocess
import sys
import time
import unicodedata

PKG = "com.fatihkoc.resetnight.godot3d.internet"
EV = pathlib.Path(sys.argv[1])
EV.mkdir(parents=True, exist_ok=True)

def run(*args, timeout=60, check=True):
    return subprocess.run(args, check=check, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=timeout)
def adb(*args, timeout=60, check=True):
    return run("adb", *args, timeout=timeout, check=check)
def ocr(name):
    p = EV / (name + ".png")
    p.write_bytes(adb("exec-out", "screencap", "-p", timeout=30).stdout)
    raw = run("tesseract", str(p), "stdout", "--psm", "11", timeout=30).stdout.decode("utf-8", "replace")
    norm = "".join(c for c in unicodedata.normalize("NFD", raw.upper()) if unicodedata.category(c) != "Mn")
    (EV / (name + "-ocr.txt")).write_text(norm)
    return norm
def wait_screen(name, wanted, timeout=40, exclude=None):
    end = time.monotonic() + timeout
    while True:
        s = ocr(name)
        if re.search(wanted, s) and (not exclude or not re.search(exclude, s)):
            return True
        if time.monotonic() > end:
            return False
        time.sleep(3)
def log(name):
    pid = adb("shell", "pidof", PKG).stdout.decode().strip().split()[0]
    lines = adb("logcat", "-d", "--pid="+pid, timeout=30).stdout.decode("utf-8","replace")
    (EV / name).write_text(lines)
    return lines
def assert_actions(text, label, actions):
    lines = [x for x in text.splitlines() if "RN_NATIVE_PAD" in x and "scene=res://scenes/Main3D.tscn" in x]
    missing = []
    for action in actions:
        if not any(re.search(r"(?:actions=|,)" + re.escape(action) + r":1(?:,|$)", x) for x in lines):
            missing.append(action)
    assert not missing, f"{label}: missing actions {missing}; check fixture logs"
    print("PASS",label, "actual gameplay InputMap", ",".join(actions), flush=True)
    return lines

# Root only the disposable test emulator; never a user's device.
adb("root", timeout=40, check=False)
adb("wait-for-device", timeout=60)
assert "uid=0" in adb("shell", "id").stdout.decode(), "native HID fixture requires userdebug emulator root"
adb("push", "output/rn-virtual-pad", "/data/local/tmp/rn-virtual-pad")
adb("shell", "chmod", "755", "/data/local/tmp/rn-virtual-pad")
adb("install", "-r", "output/rn-pad-fixture.apk", timeout=120)
stderr = open(EV / "virtual-pad-stderr.txt", "w")
pad = subprocess.Popen(["adb","shell","-T","/data/local/tmp/rn-virtual-pad"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=stderr, text=True, bufsize=1)
try:
    hello = pad.stdout.readline().strip()
    assert hello.startswith("READY RN QA USB Controller"), f"uinput not ready: {hello}; check stderr"
    time.sleep(4)
    devices = adb("shell", "dumpsys", "input").stdout.decode("utf-8","replace")
    (EV/"android-input-devices.txt").write_text(devices)
    assert "RN QA USB Controller" in devices, "Android InputReader did not register real virtual controller"
    print("PASS real native Android InputReader controller registration", flush=True)
    def command(line, delay=0.8):
        pad.stdin.write(line+"\n"); pad.stdin.flush()
        assert pad.stdout.readline().strip()=="OK", "uinput command failed "+line
        time.sleep(delay)
    def tap(code, delay=.9): command("tap "+str(code), delay)
    def axis(code, val, delay=.6): command("axis "+str(code)+" "+str(val), delay)
    # Ensure actual gameplay, not cinematic: physical Start opens Pause and
    # physical B resumes. Retry Start only until the normal intro has finished.
    adb("logcat","-c")
    pause_re=r"DURAKLAT|OYUNA DEVAM ET"
    for attempt in range(12):
        tap(315,1.5) # BTN_START
        if wait_screen("native-pad-pause",pause_re,timeout=8):
            break
        time.sleep(8)
    else: raise AssertionError("physical Start did not open actual gameplay pause")
    print("PASS real physical-style Start opens pause",flush=True)
    tap(305,1.5) # BTN_EAST / B
    assert wait_screen("native-pad-resume",r"ENERJ|DALGA|SAN[DT]IK|CAN|CEPHANE|GECE|KARAKOL",timeout=30,exclude=pause_re),"physical B did not resume"
    print("PASS real physical-style B resumes",flush=True)
    tap(308,1.5) # BTN_WEST / Y
    assert wait_screen("native-pad-inventory",r"CANTA|KAPAT",timeout=20),"physical Y did not open inventory"
    tap(305,1.5)
    assert wait_screen("native-pad-inventory-closed",r"ENERJ|DALGA|SAN[DT]IK|CAN|CEPHANE|GECE|KARAKOL",timeout=30,exclude=r"KAPAT|"+pause_re),"physical B did not close inventory"
    print("PASS real physical-style Y opens inventory; B closes",flush=True)
    # All standard canonical button actions on the actual game screen.
    for code in [304,305,307,310,311,317,318,314,312,313]:
        tap(code)
    # Physical Android hats are the ordinary Xbox D-pad.
    for code,val in [(16,-1),(16,1),(17,-1),(17,1)]:
        axis(code,val); axis(code,0)
    # Genuine left and right trigger motion, and both signed right-stick axes.
    for code in [2,5]:
        axis(code,255); axis(code,0)
    axis(4,-24000); axis(4,0); axis(4,24000); axis(4,0)
    time.sleep(2)
    native=log("native-physical-pad.log")
    expected=["interact","reload","attack","toggle_inventory","toggle_flashlight","throw_molotov","sprint","focus_aim","pause_game","crouch","scan_area","use_first_aid","swap_weapon","fire_shotgun"]
    assert_actions(native,"physical HID buttons / triggers / D-pad",expected)
    # Now exercise the exact mixed source failure case using Android
    # UiAutomation and the existing registered native joystick ID.
    adb("logcat","-c")
    result=adb("shell","am","instrument","-w","-r","-e","source","keyboard","-e","keys","96,97,99,102,103,104,105,106,107,109,19,20,21,22,100,97,108,97","com.rn.padfixture/.RnPadInstrumentation",timeout=120)
    (EV/"hybrid-injection.txt").write_bytes(result.stdout)
    print(result.stdout.decode("utf-8","replace"),flush=True)
    time.sleep(3)
    hybrid=log("native-hybrid-pad.log")
    # Raw mode prints the final result code. All key pairs must also have
    # been accepted; do not mistake formatted stream output for a failure.
    assert b"INSTRUMENTATION_CODE: -1" in result.stdout and b"down=false" not in result.stdout and b"up=false" not in result.stdout, "hybrid injection instrumentation failed"
    routes=[tuple(map(int,m.groups())) for m in re.finditer(r"RNPadRoute.*?device=(\d+) key=(\d+) canonical=(\d+) originalSource=(\d+) normalizedSource=(\d+) action=(\d+)",hybrid)]
    expected_codes=[96,97,99,100,102,103,104,105,106,107,108,109,19,20,21,22]
    keyboard=257; gamepad=1025
    for key in expected_codes:
        assert any(k==key and source==keyboard and norm==gamepad and a==0 for d,k,c,source,norm,a in routes),f"hybrid key down missing {key}"
        assert any(k==key and source==keyboard and norm==gamepad and a==1 for d,k,c,source,norm,a in routes),f"hybrid key up missing {key}"
    assert len({d for d,k,c,s,n,a in routes if s==keyboard})==1, "hybrid routing changed physical device identity"
    assert_actions(hybrid,"hybrid keyboard-stamped Android gamepad",expected)
    print("PASS real Android physical-like and hybrid-source controller buttons",flush=True)
finally:
    try:
        pad.stdin.write("quit\n"); pad.stdin.flush()
        pad.wait(timeout=5)
    except Exception:
        pad.terminate()
    stderr.close()
