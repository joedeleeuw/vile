import http.server
import json
import subprocess
import sys

KEY, SEEN = sys.argv[1], sys.argv[2]


class Model(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        if self.path == "/silent":
            self.send_response(200)
            self.end_headers()
            self.wfile.write(b'data: {"choices":[]}\n\n')
            self.wfile.flush()
            self.connection.recv(1)
            return
        body = self.rfile.read(int(self.headers["content-length"])).decode()
        listed = subprocess.run(["ps", "axww", "-o", "command="], capture_output=True, text=True).stdout
        with open(SEEN, "w") as out:
            out.write("\n".join(line for line in listed.splitlines() if "curl" in line and "server.py" not in line))
        allowed = self.headers.get("authorization") == f"Bearer {KEY}" and "a planted question" in body
        if allowed:
            half = len(KEY) // 2
            parts = ["you sent ", KEY[:half], KEY[half:]]
            events = ["data: " + json.dumps({"choices": [{"index": 0, "delta": {"content": part}}]}) + "\n\n" for part in parts]
            events.append('data: {"choices":[{"index":0,"delta":{},"finish_reason":"stop"}]}\n\ndata: [DONE]\n\n')
            reply = "".join(events)
        else:
            reply = json.dumps({"error": {"message": "wrong key " + self.headers.get("authorization", "none")}})
        self.send_response(200 if allowed else 401)
        self.send_header("content-length", str(len(reply)))
        self.end_headers()
        self.wfile.write(reply.encode())

    def log_message(self, *unused):
        pass


server = http.server.HTTPServer(("127.0.0.1", 0), Model)
print(server.server_port, flush=True)
server.serve_forever()
