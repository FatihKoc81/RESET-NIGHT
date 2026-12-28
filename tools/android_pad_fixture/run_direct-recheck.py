#!/usr/bin/env python3
"""Exact APK, real registered uinput device, Android Activity.dispatchKeyEvent
KEYBOARD source. This is native component-level hybrid verification, not OS
InputDispatcher injection because Android intentionally rewrites injected IDs."""
import os, pathlib, re, subprocess, sys, time, unicodedata
os.environ["OMP_THREAD_LIMIT"]="1"
PKG="com.fatihkoc.resetnight.godot3d.internet"
MODE=sys.argv[2] if len(sys.argv)>2 else "hat"
EV=pathlib.Path(sys.argv[1]); EV.mkdir(parents=True,exist_ok=True)
def run(*args, timeout=60, check=True):
    return subprocess.run(args,check=check,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=timeout)
def adb(*args,timeout=60,check=True):
    return run("adb",*args,timeout=timeout,check=check)
def cat(name):
    return adb("shell","run-as",PKG,"cat","files/"+name,check=False).stdout.decode("utf-8","replace").strip()
def put(name,value):
    # Only fixed fixture names and numeric keys flow through this shell.
    assert re.fullmatch(r"(?:quit|\d+:[\d,]+)",value)
    adb("shell",f"run-as {PKG} sh -c 'printf %s {value} > files/{name}.tmp && mv files/{name}.tmp files/{name}'")
def ocr(name):
    shot=EV/(name+".png");shot.write_bytes(adb("exec-out","screencap","-p",timeout=60).stdout)
    raw=run("tesseract",str(shot),"stdout","--psm","11",timeout=75).stdout.decode("utf-8","replace")
    s="".join(c for c in unicodedata.normalize("NFD",raw.upper()) if unicodedata.category(c)!="Mn")
    (EV/(name+"-ocr.txt")).write_text(s);return s
def await_screen(name,pat,timeout=75,exclude=None):
    end=time.monotonic()+timeout
    while True:
        try:s=ocr(name)
        except (subprocess.TimeoutExpired,subprocess.CalledProcessError) as e:
            print(f"Infrastructure screenshot/OCR retry: {type(e).__name__}",flush=True)
            if time.monotonic()>end:return False
            time.sleep(5);continue
        if "PIXEL LAUNCHER ISN'T RESPONDING" in s:
            print("Closing only disposable emulator background Pixel Launcher ANR",flush=True)
            if time.monotonic()>end:return False
            adb("shell","am","force-stop","com.google.android.apps.nexuslauncher",check=False)
            adb("shell","input","keyevent","KEYCODE_BACK",check=False)
            time.sleep(5);continue
        if re.search(pat,s) and (not exclude or not re.search(exclude,s)): return True
        if time.monotonic()>end:return False
        time.sleep(3)
adb("root",timeout=40,check=False);adb("wait-for-device",timeout=60)
assert "uid=0" in adb("shell","id").stdout.decode()
adb("install","output/RESET-NIGHT-Test.apk",timeout=180)
adb("shell","run-as",PKG,"mkdir","-p","files")
adb("shell","run-as",PKG,"touch","files/rn_native_input_audit.enabled")
adb("shell","wm","size","720x1600")
adb("shell","wm","density","320")
adb("shell","settings","put","secure","immersive_mode_confirmations","confirmed",check=False)
adb("shell","settings","put","secure","anr_show_background","0",check=False)
adb("shell","am","force-stop","com.google.android.apps.nexuslauncher",check=False)
time.sleep(8)
adb("push","output/rn-virtual-pad","/data/local/tmp/rn-virtual-pad")
adb("shell","chmod","755","/data/local/tmp/rn-virtual-pad")
adb("install","output/rn-pad-direct.apk",timeout=120)
stderr=open(EV/"virtual-pad-stderr.txt","w")
pad=subprocess.Popen(["adb","shell","-T","/data/local/tmp/rn-virtual-pad",MODE],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=stderr,text=True,bufsize=1)
inst=None; seq=0
try:
    assert pad.stdout.readline().strip().startswith("READY RN QA USB Controller")
    time.sleep(3)
    devices=adb("shell","dumpsys","input").stdout
    (EV/"android-input-devices.txt").write_bytes(devices)
    assert b"RN QA USB Controller" in devices
    adb("logcat","-c")
    out=open(EV/"direct-instrumentation.txt","w")
    inst=subprocess.Popen(["adb","shell","am","instrument","-w","-r","com.rn.padfixture.direct/.DirectPadInstrumentation"],stdout=out,stderr=subprocess.STDOUT,text=True)
    for i in range(60):
        ready=cat("rn_direct_ready.txt")
        if re.search(r"device=\d+ source=257",ready):break
        time.sleep(2)
    else: raise AssertionError("native target Activity instrumentation did not start")
    print("PASS direct native Activity fixture registered",ready,flush=True)
    def send(*keys):
        global seq
        seq+=1
        put("rn_direct_command.txt",str(seq)+":"+",".join(map(str,keys)))
        for _ in range(90):
            ack=cat("rn_direct_ack.txt")
            if ack.startswith(str(seq)+" "):
                assert "down=false" not in ack and "up=false" not in ack,ack
                print("DIRECT",ack,flush=True)
                return
            time.sleep(.5)
        raise AssertionError("native dispatch did not acknowledge "+str(keys))
    home_re=r"OYUNA|YUNA|H.KAYE"
    assert await_screen("hybrid-home",home_re,timeout=300), "actual target home unavailable"
    time.sleep(25)
    for _ in range(4):
        send(96)
        if await_screen("hybrid-briefing",r"HEDEFLER|G.REVE BA.LA|BR.F.NG",timeout=75):break
        # Only retry an explicit A while still on the actual home screen.
        assert await_screen("hybrid-still-home",home_re,timeout=15),"neither briefing nor visible Home after A"
    else:raise AssertionError("hybrid A did not open mission")
    send(96)
    assert await_screen("hybrid-gameplay",r"ENERJ|DALGA|SAN[DT]IK|CAN|CEPHANE|GECE",timeout=300,exclude=r"HEDEFLER|G.REVE BA.LA|OYUNA BASLA"),"hybrid A did not start real mission"
    pause=r"DURAKLAT|OYUNA DEVAM ET"
    for _ in range(10):
        send(108)
        if await_screen("hybrid-pause",pause,timeout=8):break
        time.sleep(8)
    else:raise AssertionError("hybrid Start did not open pause")
    send(97)
    assert await_screen("hybrid-resume",r"ENERJ|DALGA|SAN[DT]IK|CAN|CEPHANE|GECE|KARAKOL",timeout=60,exclude=pause),"hybrid B did not resume"
    send(100)
    assert await_screen("hybrid-inventory",r"[CG]ANTA|KAPAT|URET|MOLOTOF",timeout=60),"hybrid Y did not open inventory"
    send(97)
    assert await_screen("hybrid-inventory-closed",r"ENERJ|DALGA|SAN[DT]IK|CAN|CEPHANE|GECE|KARAKOL",timeout=60,exclude=r"[CG]ANTA|KAPAT|URET|"+pause),"hybrid B did not close inventory"
    pid=adb("shell","pidof",PKG).stdout.decode().strip().split()[0]
    def app_log():
        return adb("logcat","-d","--pid="+pid).stdout.decode("utf-8","replace")
    send(96,97,99,102,103,106,107,109,19,20,21,22)
    for key, action in [(104,"attack"),(105,"fire_shotgun")]:
        prior=app_log().splitlines()
        send(key)
        for _ in range(12):
            time.sleep(2)
            fresh=app_log().splitlines()[len(prior):]
            hit=any("RN_NATIVE_PAD" in x and re.search(r"(?:actions=|,)"+action+r":1(?:,|$)",x) for x in fresh)
            if hit:break
        print(f"DIRECT digital trigger {key} action {action}: {hit}",flush=True)
        assert hit, f"native direct digital trigger {key} action {action} missing"
    time.sleep(3)
    log=app_log()
    (EV/"native-direct-hybrid.log").write_text(log)
    assert "RN_NATIVE_ANDROID_FALLBACK device=" in log, "actual unknown Android controller mapping not applied"
    routes=[tuple(map(int,m.groups())) for m in re.finditer(r"RNPadRoute.*?device=(\d+) key=(\d+) canonical=(\d+) originalSource=(\d+) normalizedSource=(\d+) action=(\d+)",log)]
    expected_codes=[96,97,99,100,102,103,104,105,106,107,108,109,19,20,21,22]
    for key in expected_codes:
        assert any(k==key and s==257 and n==1025 and a==0 for d,k,c,s,n,a in routes),f"direct hybrid down missing {key}"
        assert any(k==key and s==257 and n==1025 and a==1 for d,k,c,s,n,a in routes),f"direct hybrid up missing {key}"
    assert len({d for d,k,c,s,n,a in routes if s==257})==1
    expected=["interact","reload","attack","toggle_inventory","toggle_flashlight","throw_molotov","sprint","focus_aim","pause_game","crouch","scan_area","use_first_aid","swap_weapon","fire_shotgun"]
    lines=[x for x in log.splitlines() if "RN_NATIVE_PAD" in x and "scene=res://scenes/Main3D.tscn" in x]
    missing=[a for a in expected if not any(re.search(r"(?:actions=|,)"+re.escape(a)+r":1(?:,|$)",x) for x in lines)]
    print(f"DIRECT actual registered {MODE} missing gameplay actions {missing}",flush=True)
    if MODE == "hat":
        # Same exact app and registered physical-like HID; real Android OS
        # dispatch for standard buttons and native motion. Test key-source
        # normalization separately above, not via Android injection.
        baseline=len(app_log().splitlines())
        def physical(command):
            pad.stdin.write(command+"\n");pad.stdin.flush();assert pad.stdout.readline().strip()=="OK"
            time.sleep(.8)
        for code in [304,305,307,310,311,317,318,314]:physical(f"tap {code}")
        for code,val in [(16,-1),(16,1),(17,-1),(17,1),(2,255),(5,255),(4,-24000),(4,24000)]:
            physical(f"axis {code} {val}");physical(f"axis {code} 0")
        time.sleep(10)
        physical_log=app_log().splitlines()[baseline:]
        (EV/"native-physical-hat.log").write_text("\n".join(physical_log))
        expected_physical=["interact","reload","attack","toggle_flashlight","throw_molotov","sprint","focus_aim","crouch","scan_area","use_first_aid","swap_weapon","fire_shotgun"]
        missing_physical=[a for a in expected_physical if not any("RN_NATIVE_PAD" in x and re.search(r"(?:actions=|,)"+a+r":1(?:,|$)",x) for x in physical_log)]
        assert not missing_physical,f"real physical HAT/analog buttons missing {missing_physical}"
        assert any("axis=3" in x and "value=-" in x for x in physical_log)
        assert any("axis=3" in x and "value=0.7" in x for x in physical_log)
        print("PASS physical native HAT and analog triggers/axes; twelve standard mapped game actions",flush=True)
    if MODE == "digital":
        # Generic.kl Linux cursor keys 103/108/105/106 and BTN_TL2/TR2 312/313.
        physical_missing=[]
        for code,action in [(103,"toggle_flashlight"),(108,"use_first_aid"),(105,"swap_weapon"),(106,"scan_area"),(312,"attack"),(313,"fire_shotgun")]:
            baseline=len(app_log().splitlines())
            pad.stdin.write(f"tap {code}\n");pad.stdin.flush();assert pad.stdout.readline().strip()=="OK"
            for _ in range(12):
                time.sleep(2)
                fresh=app_log().splitlines()[baseline:]
                hit=any("RN_NATIVE_PAD" in x and re.search(r"(?:actions=|,)"+action+r":1(?:,|$)",x) for x in fresh)
                if hit:break
            print(f"PHYSICAL digital key {code}: {action}={hit}",flush=True)
            if not hit:physical_missing.append(action)
        assert not physical_missing, f"physical digital native actions missing {physical_missing}"
    assert not missing, f"direct hybrid actions missing {missing}"
    print("PASS native Activity hybrid KEYBOARD source actual registered device, all 14 gameplay InputMap actions and A/B/Y/Start real UI",flush=True)
    put("rn_direct_command.txt","quit")
    inst.wait(timeout=15);out.close()
finally:
    (EV/"native-direct-final.log").write_bytes(adb("logcat","-d",check=False).stdout)
    if inst and inst.poll() is None:
        inst.terminate()
    try:
        pad.stdin.write("quit\n");pad.stdin.flush();pad.wait(timeout=5)
    except Exception:pad.terminate()
    stderr.close()
