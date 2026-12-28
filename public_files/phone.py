"""Uses the consent window and the bug form with a finger on an Android system: python phone.py GAMES"""
import json, pathlib, subprocess, sys, time
import stand_in
P = "app.blazium.publicfiles"; games = pathlib.Path(sys.argv[1]).resolve(); shots = pathlib.Path("shots").resolve(); shots.mkdir(exist_ok=True); bad = []
def adb(*a, t=60, raw=False):
    out = subprocess.run(["adb", *a], capture_output=True, timeout=t).stdout; return out if raw else out.decode("utf-8", "replace")
def check(good, text, more=""):
    print(("PASS " if good else "FAIL ") + "Android, " + text + ("" if good else f" ({str(more)[:400]})"), flush=True)
    if not good: bad.append(text)
def log(): return [l[l.index("T193"):] for l in adb("logcat", "-d").splitlines() if "T193" in l]
def where():
    """Where things are now. Waits for a line that is new."""
    looks = lambda lines: [int(l.split()[2]) for l in lines if l.startswith("T193 LOOKED")]
    before = max(looks(log()), default=0)
    for _ in range(40):
        lines = log(); last = max(looks(lines), default=0)
        if last > before + 1:
            out = {}
            for l in lines:
                if l.startswith(f"T193 WHERE {last} "): out.update(json.loads(l.split(" ", 3)[3]))
            return out
        time.sleep(0.4)
    return {}
def picture(name): (shots / f"{name}.png").write_bytes(adb("exec-out", "screencap", "-p", raw=True))
def tap(r): adb("shell", f"input tap {r[0] + r[2] // 2} {r[1] + r[3] // 2}"); time.sleep(1.2)
def inside(box, r): return r[1] >= box[1] - 1 and r[1] + r[3] <= box[1] + box[3] + 1
def swipe_to(name, box):
    for _ in range(12):
        now = where(); b, r = now.get(box), now.get(name)
        if not b or not r: return now, False
        if inside(b, r): return now, True
        x, a, z = b[0] + b[2] // 2, b[1] + b[3] * 3 // 4, b[1] + b[3] // 4
        if r[1] < b[1]: a, z = z, a
        adb("shell", f"input swipe {x} {a} {x} {z} 400"); time.sleep(1)
    return where(), False
def begin(mode):
    adb("shell", f"am force-stop {P}"); adb("shell", f"pm clear {P}"); adb("logcat", "-c"); adb("shell", f"setprop debug.t193.mode {mode}"); adb("shell", f"am start -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p {P}")
    for _ in range(60):
        if any(l.startswith("T193 WHERE") or "STOP" in l for l in log()): break
        time.sleep(1)
def end(mode):
    for _ in range(20):
        if any("T193 ended" in l for l in log()): break
        time.sleep(1)
    lines = log()
    for l in lines:
        if l.startswith(("T193 PASS", "T193 FAIL")): check(l[5:9] == "PASS", l[10:], l)
        elif not l.startswith(("T193 WHERE", "T193 LOOKED")): print("  ", l[:500])
    check(any("T193 ended" in l for l in lines), f"{mode} ran to its end", adb("logcat", "-d")[-1500:])
stand_in.start(games)
begin("consent"); now = where(); print("   screen", now.get("screen")); picture("phone-consent-1")
box = "ChoicesScroll" if now.get("ChoicesScroll", [0] * 4)[3] < now.get("Choices", [0] * 4)[3] else "WindowScroll"
now, good = swipe_to("UsageDescription", box); check(good, "a finger scrolls to the last text of the consent window", now.get("UsageDescription")); picture("phone-consent-2")
now, good = swipe_to("AcceptAllButton", "WindowScroll"); tap(now["AcceptAllButton"]); end("consent")
check(any("answers" in l and '"crashes": "accepted"' in l for l in log()), "a tap on Accept all saves the answers", [l for l in log() if "answers" in l])

begin("form"); now = where(); picture("phone-form-1"); print("   at first", now)
tap(now["Message"]); time.sleep(2); now = where(); picture("phone-form-2-keyboard"); print("   with the keyboard", now)
check(now.get("keyboard", [0])[0] > 0, "a tap on the text field brings up the keyboard", now.get("keyboard"))
adb("shell", "input text The%sdoor%sis%sstuck"); time.sleep(2); now = where(); picture("phone-form-3-text")
check("door is stuck" in str(now.get("Message", [""])[-1]), "typed text arrives in the form", now.get("Message"))
high = now["screen"][1] - now["keyboard"][0]; message = now["Message"]
print(f"   the keyboard starts at {high}, the text field ends at {message[1] + message[3]}, Send ends at {now['Send'][1] + now['Send'][3]}")
check(message[1] + 40 <= high, "the keyboard leaves the text field in view", (message, high))
adb("shell", "input keyevent 4"); time.sleep(2); now = where(); picture("phone-form-4-closed-keyboard")
check(now.get("keyboard", [1])[0] == 0 and "Send" in now, "Back closes the keyboard and leaves the form open", now)
for part in ("SendPicture", "SendDetails"):
    now, good = swipe_to(part, "Fields"); check(good, f"a finger scrolls to {part}", now.get(part)); tap(now[part]); now = where(); check(now.get(part, [0])[-1] is True, f"a tap ticks {part}", now.get(part))
picture("phone-form-5-ticked"); tap(now["Send"]); time.sleep(6); now = where(); picture("phone-form-6-sent")
check(now.get("Status", [""])[-1] == "Thank you. The report was sent.", "the form says that the report was sent", now.get("Status")); tap(now["Cancel"]); time.sleep(3)
now = where(); tap(now["Message"]); adb("shell", "input text Second"); time.sleep(1); adb("shell", "input keyevent 4"); time.sleep(2)
now = where(); tap(now["Send"]); time.sleep(6); now = where(); tap(now["Cancel"]); end("form")
stand_in.judge(check, "form", shots / "phone-form-received.jpg")
print("RESULT", len(bad), "failures"); sys.exit(bool(bad))
