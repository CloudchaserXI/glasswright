"""Stands in for GitHub while test-upgrade.ps1 runs. Usage: test-hub.py FOLDER    The folder's latest.txt names the newest version."""
import http.server, os, sys
at = sys.argv[1]; BASE = "http://127.0.0.1:47999/"


class Hub(http.server.BaseHTTPRequestHandler):
    def answer(self):
        with open(os.path.join(at, "asked.txt"), "a") as f:
            f.write(self.command + " " + self.path + "\n")
        if self.path == "/latest":
            self.send_response(302)
            self.send_header("Location", BASE + "tag/v" + open(os.path.join(at, "latest.txt")).read().strip())
            self.send_header("Content-Length", "0")
            return self.end_headers()
        file = os.path.join(at, os.path.basename(self.path))
        if self.path.endswith("checksums.txt"):
            file = os.path.join(at, "checksums-%s.txt" % self.path.split("/v")[1].split("/")[0])
        body = open(file, "rb").read() if os.path.exists(file) else b""
        self.send_response(200 if body else 404)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        if self.command == "GET":
            self.wfile.write(body)
    do_GET = do_HEAD = answer

    def log_message(self, *a):
        pass


http.server.ThreadingHTTPServer(("127.0.0.1", 47999), Hub).serve_forever()
