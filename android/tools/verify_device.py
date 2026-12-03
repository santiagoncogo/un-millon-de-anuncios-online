"""Run the release acceptance tests on a named, dedicated Android test device."""
import argparse
import os
import pathlib
import subprocess
import time

ROOT = pathlib.Path(__file__).resolve().parents[1]
PKG = "com.unmillondeanuncios.app"
p = argparse.ArgumentParser()
p.add_argument("--adb", required=True)
p.add_argument("--serial", required=True)
p.add_argument("--report", required=True, type=pathlib.Path)
p.add_argument("--reboot", action="store_true")
args = p.parse_args()
args.report.mkdir(parents=True, exist_ok=True)

def adb(*commands, timeout=180, input_bytes=None):
    result = subprocess.run([args.adb, "-s", args.serial, *commands], input=input_bytes, capture_output=True, timeout=timeout)
    if result.returncode:
        raise RuntimeError("Falló ADB en " + commands[0])
    return result.stdout.decode("utf-8", "replace")

def plane(on):
    adb("shell","cmd","connectivity","airplane-mode","enable" if on else "disable")
    for service in ("data","wifi"):
        adb("shell","svc",service,"disable" if on else "enable")
    time.sleep(4)

def run(name, method, *flags):
    raw=adb("shell","am","instrument","-w",*flags,"-e","class",PKG+".OfflineAcceptanceTest#"+method,PKG+".test/"+PKG+".DeviceTestRunner",timeout=310)
    (args.report/(name+".txt")).write_text(raw,encoding="utf-8")
    success="OK (1 test)" in raw
    print(name, "PASS" if success else "FAIL",flush=True)
    return success

def ready():
    adb("wait-for-device")
    until=time.monotonic()+180
    while time.monotonic()<until:
        if adb("shell","getprop","sys.boot_completed").strip()=="1":
            adb("shell","input","keyevent","KEYCODE_WAKEUP")
            adb("shell","wm","dismiss-keyguard")
            return
        time.sleep(2)
    raise TimeoutError("Android no terminó de arrancar")

ready()
for artifact in ("apk/release/app-release.apk","apk/androidTest/release/app-release-androidTest.apk"):
    print(adb("install","-r",str(ROOT/"app/build/outputs"/artifact)).strip(),flush=True)
had_airplane=adb("shell","settings","get","global","airplane_mode_on").strip()=="1"
wifi=adb("shell","settings","get","global","wifi_on").strip()=="1"
mobile=adb("shell","settings","get","global","mobile_data").strip()!="0"
account_input="/data/local/tmp/uma-subscriber-input"
try:
    plane(False)
    timings=[]
    for i in range(3):
        text=adb("shell","am","start","-S","-W","-n",PKG+"/.MainActivity")
        timings.extend(line for line in text.splitlines() if line.startswith("TotalTime:"))
        time.sleep(2)
    (args.report/"arranque.txt").write_text("\n".join(timings),encoding="utf-8")
    run("cuenta","liveAccountStaysInOfficialWebView")
    signed=False
    password=os.environ.pop("UMA_QA_SUBSCRIBER_PASSWORD","")
    if password:
        adb("shell","-T","umask 077 && cat > "+account_input,input_bytes=(password+"\n").encode())
        try:signed=run("login","signInTestSubscriberInsideWordPress","-e","localSubscriber","yes")
        finally:adb("shell","rm",account_input)
    plane(True)
    adb("shell","am","force-stop",PKG)
    run("avion","allEightSectionsMenusAndArabicInAirplaneMode")
    if signed:run("perfil-borrador","signedInProfileAndDraftPersistInAirplaneMode")
    if args.reboot:
        adb("reboot");ready()
        run("reinicio","allEightSectionsMenusAndArabicInAirplaneMode")
        if signed:run("perfil-reinicio","restoredDraftAfterReboot")
finally:
    plane(had_airplane)
    adb("shell","svc","wifi","enable" if wifi else "disable")
    adb("shell","svc","data","enable" if mobile else "disable")
