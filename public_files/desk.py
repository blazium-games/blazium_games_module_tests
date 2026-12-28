"""The consent window, the bug form and the library on Windows and Linux: python desk.py GAMES"""
import json, os, pathlib, re, shutil, subprocess, sys
import stand_in
WINDOWS = sys.platform == "win32"; SYSTEM = "Windows" if WINDOWS else "Linux"
games = pathlib.Path(sys.argv[1]).resolve(); game = games / ("game.exe" if WINDOWS else "game.x86_64"); game.chmod(0o755)
shots = pathlib.Path("shots").resolve(); shots.mkdir(); bad = []
def check(good, text, more=""):
    print(("PASS " if good else "FAIL ") + SYSTEM + ", " + text + ("" if good else f" ({str(more)[:400]})"), flush=True)
    if not good: bad.append(text)
def play(mode, size, program=game, **more):
    home = pathlib.Path("home").resolve(); shutil.rmtree(home, ignore_errors=True); home.mkdir()
    env = {**os.environ, "T_MODE": mode, "T_SHOTS": str(shots), "HOME": str(home), "APPDATA": str(home), "LOCALAPPDATA": str(home), "XDG_DATA_HOME": str(home), **more}
    screen = ["--rendering-method", "mobile", "--rendering-driver", "d3d12"] if WINDOWS else ["--rendering-driver", "opengl3"]
    print(f"== {mode} {size} {more}", flush=True)
    try:
        done = subprocess.run([str(program), *screen, "--audio-driver", "Dummy", "--resolution", size], env=env, capture_output=True, timeout=180); text, code = done.stdout + done.stderr, done.returncode
    except subprocess.TimeoutExpired as e: text, code = (e.stdout or b"") + (e.stderr or b""), "too late"
    text = text.decode("utf-8", "replace")
    for line in text.splitlines():
        if line.startswith("T193 PASS") or line.startswith("T193 FAIL"): check(line[5:9] == "PASS", line[10:].rsplit(" (", 1)[0] if line[5:9] == "FAIL" else line[10:], line)
        elif line.startswith("T193") or "ERROR" in line: print("  ", line[:600])
    check(code == 0 and "T193 ended" in text, f"{mode} at {size} ran to its end", (code, text[-1500:]))
    return text
stand_in.start(games)
for case in ("before", "layer", "view", "camera_before", "camera_layer", "camera_view", "answered_before", "answered_layer"):
    text = play("placed", "1152x648", T_CASE=case)
    if case.startswith("answered"): check(("window on the screen " + ("true" if case.endswith("before") else "false")) in text, case + ": as expected")
    else: check(((lambda n: abs(n[0]) + abs(n[1]) + abs(n[2] - 1152) + abs(n[3] - 648) < 0.1)([float(x) for x in re.findall(r"-?[0-9.]+", text.split(" covers ")[1].split(" of ")[0])])) == (not case.endswith("before")), case + ": as expected", text[-600:])
print("RESULT", len(bad), "failures"); sys.exit(bool(bad))
