"""Minimal health endpoint for local platform engineering experiments."""
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json, os

class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path not in ("/healthz","/readyz"):
            self.send_error(404)
            return
        ready = self.path == "/healthz" or os.environ.get("READY","1") == "1"
        body=json.dumps({"ok":ready}).encode()
        self.send_response(200 if ready else 503)
        self.send_header("Content-Type","application/json")
        self.send_header("Content-Length",str(len(body)))
        self.end_headers()
        self.wfile.write(body)

if __name__ == "__main__":
    ThreadingHTTPServer((os.environ.get("BIND_HOST","127.0.0.1"),8080),Handler).serve_forever()
