"""Answers like the bug service on this computer only, as https://api.blazium.online."""
import http.server, json, ssl, threading
got = []
class Handler(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        got.append((self.path, dict(self.headers), self.rfile.read(int(self.headers.get("Content-Length") or 0))))
        out = json.dumps({"ok": True, "bug_uid": f"stand-in-{len(got)}"}).encode()
        self.send_response(201); self.send_header("Content-Type", "application/json"); self.send_header("Content-Length", str(len(out))); self.end_headers(); self.wfile.write(out)
    def do_GET(self): self.send_error(404)
    def log_message(self, *a): pass
def start(folder):
    server = http.server.ThreadingHTTPServer(("127.0.0.1", 443), Handler)
    tls = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); tls.load_cert_chain(f"{folder}/c.pem", f"{folder}/k.pem")
    server.socket = tls.wrap_socket(server.socket, server_side=True, do_handshake_on_connect=False)
    threading.Thread(target=server.serve_forever, daemon=True).start()
def bugs(): return [g for g in got if g[0].endswith("/bugs")]
def parts(body):
    """The parts of a form by their name."""
    out, edge = {}, body.split(b"\r\n", 1)[0]
    for part in body.split(edge)[1:-1]:
        head, _, value = part.partition(b"\r\n\r\n")
        name = head.split(b'name="', 1)[1].split(b'"', 1)[0].decode()
        out[name] = value[:-2]
    return out
def judge(check, where, picture_file):
    """The first report has everything that was ticked, the second has nothing of it."""
    check(len(bugs()) == 2, f"{where}: two reports arrived, each once", [b[0] for b in bugs()])
    if len(bugs()) != 2: return
    first, second = parts(bugs()[0][2]), parts(bugs()[1][2])
    print("  fields:", sorted(first), "and", sorted(second)); log = first.get("log", b"").decode("utf-8", "replace")
    check(b"door" in first.get("message", b"").lower(), f"{where}: the first report has the text of the player", first.get("message"))
    picture = first.get("screenshot", b""); check(picture[:2] == b"\xff\xd8" and len(picture) > 1000, f"{where}: the first report has the picture", len(picture)); open(picture_file, "wb").write(picture)
    missing = [w for w in ("scene: ", "time: ", "engine: Blazium ", "system: ", "window: ", "language: ", "Level 3", "T193 started") if w not in log]
    check(not missing, f"{where}: its log has each detail that the form names, and the note", missing)
    check(not second.get("screenshot") and not second.get("log"), f"{where}: the second report, without a tick, has no picture and no log", {k: len(v) for k, v in second.items()})
