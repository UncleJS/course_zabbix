# SPDX-License-Identifier: AGPL-3.0-or-later
# Copyright (C) 2026 UncleJS
"""Tiny webhook sink for the Zabbix course lab (Python standard library only).

* Any POST/PUT/PATCH/DELETE is accepted, answered with {"status": "ok"} and
  logged to stdout as one JSON line (see: podman logs zbx-webhook-sink).
* GET / returns the last 50 requests as JSON (newest first).
* GET /healthz returns "ok".
"""

import collections
import datetime
import json
import os
import sys
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

PORT = int(os.environ.get("SINK_PORT", "8090"))
MAX_BODY = 1024 * 1024  # 1 MiB is plenty for Zabbix webhooks
KEEP = 50
TIMEOUT = 10  # seconds a client may take to send its request
SHOWN_HEADERS = ("content-type", "content-length", "user-agent", "authorization", "x-zabbix-event")
SECRET_MARKERS = ("token", "secret")  # also mask any header whose name contains these

_requests = collections.deque(maxlen=KEEP)
_lock = threading.Lock()


def utc_now() -> str:
    return datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


class Handler(BaseHTTPRequestHandler):
    server_version = "zbx-webhook-sink/1.0"
    timeout = TIMEOUT

    def _record(self) -> None:
        try:
            length = int(self.headers.get("Content-Length") or 0)
        except ValueError:
            length = -1
        if length < 0:
            self._send(400, {"status": "error", "error": "bad Content-Length"})
            return
        if length > MAX_BODY:
            self.close_connection = True
            self._send(413, {"status": "error", "error": f"body larger than {MAX_BODY} bytes"})
            return
        raw = self.rfile.read(length) if length else b""
        text = raw.decode("utf-8", errors="replace")
        try:
            body = json.loads(text) if text else None
        except ValueError:
            body = text
        headers = {}
        for key, value in self.headers.items():
            low = key.lower()
            if low in ("authorization", "proxy-authorization"):
                headers[key] = value.split(" ")[0] + " ***" if " " in value else "***"
            elif any(marker in low for marker in SECRET_MARKERS):
                headers[key] = "***"
            elif low in SHOWN_HEADERS:
                headers[key] = value
        entry = {
            "time_utc": utc_now(),
            "client": self.client_address[0],
            "method": self.command,
            "path": self.path,
            "headers": headers,
            "body": body,
        }
        with _lock:
            _requests.appendleft(entry)
        sys.stdout.write(json.dumps(entry, ensure_ascii=False) + "\n")
        sys.stdout.flush()
        self._send(200, {"status": "ok", "received_utc": entry["time_utc"]})

    def _send(self, code: int, payload) -> None:
        data = (json.dumps(payload, indent=2, ensure_ascii=False) + "\n").encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    do_POST = do_PUT = do_PATCH = do_DELETE = _record

    def do_GET(self) -> None:  # noqa: N802 (stdlib naming)
        if self.path == "/healthz":
            data = b"ok\n"
            self.send_response(200)
            self.send_header("Content-Type", "text/plain")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)
            return
        with _lock:
            items = list(_requests)
        self._send(200, {"count": len(items), "requests": items})

    def log_message(self, fmt, *args) -> None:  # keep stdout for the JSON lines
        return


def main() -> None:
    httpd = ThreadingHTTPServer(("0.0.0.0", PORT), Handler)
    sys.stdout.write(json.dumps({"time_utc": utc_now(), "event": "listening", "port": PORT}) + "\n")
    sys.stdout.flush()
    httpd.serve_forever()


if __name__ == "__main__":
    main()
