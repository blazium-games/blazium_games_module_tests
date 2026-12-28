"""The consent window, the bug form and the library on Windows and Linux: python desk.py GAMES"""
import json, os, pathlib, shutil, subprocess, sys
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
for size in ["390x700"] + ([] if WINDOWS else ["1360x768"]):
    play("consent", size)
    stand_in.got.clear(); play("form", size); stand_in.judge(check, f"form at {size}", shots / f"form-{size}-received.jpg")
play("look", "390x700")
name = "blazium_api64.dll" if WINDOWS else "libblazium_api.so"
for kind, flags, more in (("new", [], {}), ("refusing", [], {"STUB_REFUSE": "1"}), ("older", ["-DOLD"], {})):
    folder = pathlib.Path("lib-" + kind).resolve(); folder.mkdir(); shutil.copy(game, folder); program = folder / game.name
    subprocess.run(["gcc", "-shared", "-fPIC", *flags, "-o", str(folder / name), str(pathlib.Path(__file__).with_name("stub.c"))], check=True)
    log = folder / "calls.txt"; text = play("library", "640x480", program, STUB_LOG=str(log), **more)
    calls = [l.split("|", 1) for l in log.read_text(encoding="utf-8", errors="replace").splitlines()] if log.exists() else []; print("  calls:", calls)
    said = next((json.loads(l[13:]) for l in text.splitlines() if l.startswith("T193 LIBRARY ")), None)
    if not said: check(False, f"library, {kind}: the game told its result", text[-800:]); continue
    names = [c[0] for c in calls]; norm = lambda p: os.path.normcase(os.path.normpath(p)); picture = next((c[1] for c in calls if c[0] == "ReportInGameBug"), "")
    check("T193 init OK" in text and names.count("ReportInGameBug") == 1, f"library, {kind}: it starts and gets the report", names)
    check(picture and norm(picture) == norm(said["folder"] + "/shot.png"), f"library, {kind}: the report names the picture in the folder of the game", picture)
    if kind != "older":
        check(names[:2] == ["InitFlat", "SetUserDir"] and norm(calls[1][1]) == norm(said["folder"]), f"library, {kind}: the engine names the folder of the game right after the start", calls)
    want = "the picture is outside the folders of the game" if kind == "refusing" else ""
    check(said["answer"].get("ok") and said["answer"].get("screenshot_missing") == want and len(said["signal"]) == 1 and said["signal"][0].get("screenshot_missing") == want,
          f"library, {kind}: screenshot_missing is " + (f'"{want}"' if want else "empty") + " in the answer and in the signal", said)
print("RESULT", len(bad), "failures"); sys.exit(bool(bad))
