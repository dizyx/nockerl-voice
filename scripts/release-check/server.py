"""A transcription server that gives everybody the same answer. Only first-run.sh uses it.

usage: server.py <port> <answer> <file for the last request>
"""
import json
import socketserver
import sys
from http.server import BaseHTTPRequestHandler
from pathlib import Path

port, answer, last_request = int(sys.argv[1]), sys.argv[2], Path(sys.argv[3])


class Handler(BaseHTTPRequestHandler):
    def reply(self, body):
        data = json.dumps(body).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):  # /health
        self.reply({"status": "ok"})

    def do_POST(self):  # /v1/audio/transcriptions
        last_request.write_bytes(self.rfile.read(int(self.headers["Content-Length"])))
        self.reply({"text": answer})


# Not HTTPServer: that one looks up the name of the machine, and for that macOS asks whether Python
# may look for devices on the local network. The question would lie on top of ours.
socketserver.TCPServer.allow_reuse_address = True
socketserver.TCPServer(("127.0.0.1", port), Handler).serve_forever()
