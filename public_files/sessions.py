"""Performance data and events with capture_context off: python sessions.py GAMES"""
import gzip, http.server, json, os, pathlib, re, shutil, subprocess, sys, threading
WINDOWS = sys.platform == "win32"; SYSTEM = "Windows" if WINDOWS else "Linux"
game = pathlib.Path(sys.argv[1]).resolve() / ("game.exe" if WINDOWS else "game.x86_64"); game.chmod(0o755); got, bad = [], []
class S(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        raw = self.rfile.read(int(self.headers["Content-Length"])); raw = gzip.decompress(raw) if raw[:2] == b"\x1f\x8b" else raw
        body = json.loads(raw); got.append((self.path, body)); n = len(body.get("events", body.get("windows", [])))
        out = json.dumps({"ok": True, "count": n, "inserted": n, "rejected": []}).encode()
        self.send_response(202); self.send_header("Content-Type", "application/json"); self.send_header("Content-Length", str(len(out))); self.end_headers(); self.wfile.write(out)
    def do_GET(self): self.send_error(404)
    def log_message(self, *a): pass
threading.Thread(target=http.server.ThreadingHTTPServer(("127.0.0.1", 8099), S).serve_forever, daemon=True).start()
def check(good, text, more=""):
    print(("PASS " if good else "FAIL ") + SYSTEM + ", " + text + ("" if good else f" ({str(more)[:400]})"), flush=True)
    if not good: bad.append(text)
home = pathlib.Path("home").resolve()
def play(case, seconds):
    env = {**os.environ, "T_MODE": "sessions", "T_CASE": case, "T_SEC": str(seconds), "HOME": str(home), "APPDATA": str(home), "LOCALAPPDATA": str(home), "XDG_DATA_HOME": str(home)}
    screen = ["--rendering-method", "mobile", "--rendering-driver", "d3d12"] if WINDOWS else ["--rendering-driver", "opengl3"]
    done = subprocess.run([str(game), *screen, "--audio-driver", "Dummy", "--resolution", "1000x640"], env=env, capture_output=True, timeout=seconds + 90)
    text = (done.stdout + done.stderr).decode("utf-8", "replace"); print("\n".join("   " + l[:300] for l in text.splitlines() if l.startswith("T193") or "ERROR" in l), flush=True)
    check(done.returncode == 0 and "T193 ended" in text, f"{case}: the game ended as planned", text[-800:])
    return re.findall(r"T193 SESSION (\S+)", text)
def events(): return [e for p, b in got if p.endswith("/events") for e in b.get("events", [])]
def played(): return {e["session_id"] for e in events() if e.get("session_id")}
def measured(): return set(re.findall(r'"session_id": "([^"]+)"', json.dumps([b for p, b in got if p.endswith("/metrics")])))
for case in ("both", "no_usage", "no_performance", "code"):
    print("==", case, flush=True); shutil.rmtree(home, ignore_errors=True); home.mkdir(); got.clear()
    own = set(play(case, 140)); own |= set(play("quiet", 40))
    print("   events:", len(events()), "sessions of events:", sorted(played()), "of performance data:", sorted(measured()), "of the game:", sorted(own), flush=True)
    if case == "both":
        check(bool(played()), "a yes to both: events arrived"); check(bool(measured()), "a yes to both: performance data arrived")
        check(bool(measured()) and measured() <= played(), "a yes to both: performance data has the number of the play session of the events", (measured(), played()))
    if case == "no_usage":
        check(bool(measured()) and not events(), "a yes only to performance data: it arrived, and no event did", (measured(), len(events())))
        check(bool(measured()) and not measured() & own, "a yes only to performance data: its number is not the one of the play session", (measured(), own))
    if case == "no_performance":
        check(bool(played()) and not any(p.endswith("/metrics") for p, _ in got), "a yes only to usage: events arrived, and no performance data", [p for p, _ in got])
    if case == "code":
        check(bool(measured()) and not measured() & played(), "an answer from the game's own window, which does not say so: performance data has a number of its own", (measured(), played()))
print("RESULT", len(bad), "failures"); sys.exit(bool(bad))
