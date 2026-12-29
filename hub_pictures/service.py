"""Stand-in for the service: every private answer is refused until the file 'accepted' exists."""
import http.server, json, os

class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        path = self.path.split("?")[0]
        code, body = 404, {"success": False, "error": {"code": 4040, "message": "Not found"}}
        if path.startswith("/private/"):
            if not os.path.exists("accepted"):
                code, body = 403, {"success": False, "error": {"code": 4110, "message": "Review and accept the updated terms"}}
            elif path == "/private/games":
                code, body = 200, {"success": True, "data": {"games": [{"uid": "6f1c2a9e-1111-4c1b-a4f1-000000000001", "name": "Test Game"}]}}
            else:
                code, body = 200, {"success": True, "data": {}}
        print(code, path, flush=True)
        raw = json.dumps(body).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)
    do_POST = do_PUT = do_GET
    def log_message(self, *a):
        pass

http.server.ThreadingHTTPServer(("127.0.0.1", 8199), H).serve_forever()
