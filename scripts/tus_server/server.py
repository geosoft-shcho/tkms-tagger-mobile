#!/usr/bin/env python3
"""로컬 검증용 TUS 1.0.0 서버 (core, creation, expiration).

실행: python3 scripts/tus_server/server.py [--port 1080] [--data 폴더]
장애 켜기: curl -X POST 'localhost:1080/control?mode=drop&count=2'

mode
  none     정상
  drop     PATCH 본문을 절반만 받고 연결을 끊는다. 받은 만큼은 저장한다
  slow     본문을 초당 --slow-rate 바이트로 받는다
  lost     저장은 마쳤지만 응답을 보내지 않고 연결을 끊는다
  expired  410을 돌려준다
  reject   415를 돌려준다
  down     모든 요청에 503을 돌려준다
count를 주면 그 횟수만큼만 적용하고 정상으로 돌아간다.
"""
import argparse
import base64
import json
import re
import tempfile
import threading
import time
import uuid
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse

TUS_VERSION = "1.0.0"
MODES = {"none", "drop", "slow", "lost", "expired", "reject", "down"}
READ_SIZE = 64 * 1024
# 웹 개발용 실행만 허용한다. 다른 사이트는 이 서버를 부를 수 없다.
LOCAL_ORIGIN = re.compile(r"https?://(localhost|127\.0\.0\.1)(:\d+)?")
RETENTION_SECONDS = 14 * 24 * 60 * 60


class Store:
    def __init__(self, root, slow_rate):
        self.root = Path(root)
        self.root.mkdir(parents=True, exist_ok=True)
        self.slow_rate = slow_rate
        self.uploads = {}
        self.lock = threading.Lock()
        self.mode = "none"
        self.remaining = 0
        for path in self.root.glob("*.json"):
            info = json.loads(path.read_text())
            self.uploads[info["token"]] = info

    def set_mode(self, mode, count):
        with self.lock:
            self.mode, self.remaining = mode, count

    def take_fault(self, *modes):
        """지금 켜진 장애가 modes에 있으면 한 번 쓰고 돌려준다."""
        with self.lock:
            if self.mode not in modes:
                return None
            mode = self.mode
            if self.remaining > 0:
                self.remaining -= 1
                if self.remaining == 0:
                    self.mode = "none"
            return mode

    def path(self, info):
        return self.root / f"{info['token']}.bin"

    def offset(self, info):
        return self.path(info).stat().st_size

    def save(self, info):
        (self.root / f"{info['token']}.json").write_text(json.dumps(info, ensure_ascii=False))

    def create(self, length, metadata):
        """같은 upload_id면 새로 만들지 않고 기존 업로드를 돌려준다."""
        with self.lock:
            upload_id = metadata.get("upload_id", "")
            for info in self.uploads.values():
                if upload_id and info["metadata"].get("upload_id") == upload_id:
                    return info
            info = {"token": uuid.uuid4().hex, "length": length, "metadata": metadata}
            self.path(info).touch()
            self.uploads[info["token"]] = info
            self.save(info)
            return info

    def find_source(self, file_id):
        matches = [
            i for i in self.uploads.values()
            if i["metadata"].get("kind") == "source" and i["metadata"].get("file_id") == file_id
            and self.offset(i) == i["length"]
        ]
        return matches[-1] if matches else None


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    store = None
    patch_locks = {}

    def reply(self, status, headers=None, body=b""):
        self.send_response(status)
        self.send_header("Tus-Resumable", TUS_VERSION)
        self.send_cors_headers()
        for name, value in (headers or {}).items():
            self.send_header(name, str(value))
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)

    def send_cors_headers(self):
        origin = self.headers.get("Origin", "")
        if not LOCAL_ORIGIN.fullmatch(origin):
            return
        self.send_header("Access-Control-Allow-Origin", origin)
        self.send_header("Vary", "Origin")
        self.send_header("Access-Control-Expose-Headers", "Location, Upload-Offset, Upload-Length, Upload-Expires")
        if self.command == "OPTIONS":
            self.send_header("Access-Control-Allow-Methods", "GET, POST, HEAD, PATCH")
            self.send_header("Access-Control-Allow-Headers", "Authorization, Content-Type, Tus-Resumable, "
                                                             "Upload-Length, Upload-Metadata, Upload-Offset")

    def do_OPTIONS(self):
        self.reply(204)

    def reply_json(self, value, status=200):
        body = json.dumps(value, ensure_ascii=False, indent=2).encode()
        self.reply(status, {"Content-Type": "application/json; charset=utf-8"}, body)

    def cut(self):
        self.close_connection = True
        self.connection.shutdown(2)

    def discard_body(self):
        remaining = int(self.headers.get("Content-Length") or 0)
        while remaining > 0:
            data = self.rfile.read(min(READ_SIZE, remaining))
            if not data:
                break
            remaining -= len(data)

    def refuse(self, *modes):
        fault = self.store.take_fault(*modes)
        if not fault:
            return False
        self.discard_body()
        self.reply({"expired": 410, "reject": 415, "down": 503}[fault])
        return True

    def find(self):
        token = urlparse(self.path).path.rsplit("/", 1)[-1]
        return self.store.uploads.get(token)

    def do_GET(self):
        path = urlparse(self.path).path
        if path == "/health":
            if not self.refuse("down"):
                self.reply_json({"server_time": time.time()})
        elif path == "/uploads":
            self.reply_json([
                {**i["metadata"], "length": i["length"], "offset": self.store.offset(i)}
                for i in self.store.uploads.values()
            ])
        elif path.startswith("/download/"):
            info = self.store.find_source(path.rsplit("/", 1)[-1])
            if info is None:
                self.reply(404)
            else:
                self.reply(200, {"ETag": info["token"]}, self.store.path(info).read_bytes())
        else:
            self.reply(404)

    def do_POST(self):
        url = urlparse(self.path)
        if url.path == "/control":
            query = parse_qs(url.query)
            mode = query.get("mode", ["none"])[0]
            if mode not in MODES:
                return self.reply_json({"error": f"mode는 {sorted(MODES)} 중 하나"}, 400)
            self.store.set_mode(mode, int(query.get("count", ["0"])[0]))
            return self.reply_json({"mode": mode})
        self.discard_body()
        if url.path != "/tus/files":
            return self.reply(404)
        if self.refuse("down", "reject"):
            return None
        metadata = {}
        for pair in filter(None, self.headers.get("Upload-Metadata", "").split(",")):
            name, _, value = pair.strip().partition(" ")
            metadata[name] = base64.b64decode(value).decode()
        info = self.store.create(int(self.headers["Upload-Length"]), metadata)
        return self.reply(201, {
            "Location": f"/tus/files/{info['token']}",
            "Upload-Expires": self.date_time_string(time.time() + RETENTION_SECONDS),
        })

    def do_HEAD(self):
        if self.refuse("down", "expired"):
            return
        info = self.find()
        if info is None:
            return self.reply(404)
        return self.reply(200, {
            "Upload-Offset": self.store.offset(info),
            "Upload-Length": info["length"],
            "Cache-Control": "no-store",
        })

    def do_PATCH(self):
        if self.refuse("down", "expired", "reject"):
            return
        info = self.find()
        if info is None:
            self.discard_body()
            return self.reply(404)
        lock = self.patch_locks.setdefault(info["token"], threading.Lock())
        if not lock.acquire(timeout=30):
            self.discard_body()
            return self.reply(423)
        try:
            self.receive(info)
        finally:
            lock.release()

    def receive(self, info):
        offset = self.store.offset(info)
        if int(self.headers.get("Upload-Offset", -1)) != offset:
            self.discard_body()
            return self.reply(409, {"Upload-Offset": offset})
        fault = self.store.take_fault("drop", "slow", "lost")
        remaining = int(self.headers.get("Content-Length") or 0)
        limit = remaining // 2 if fault == "drop" else remaining
        with self.store.path(info).open("ab", buffering=0) as target:
            while limit > 0:
                size = min(READ_SIZE, limit)
                if fault == "slow":
                    size = min(size, max(1, self.store.slow_rate // 4))
                    time.sleep(size / self.store.slow_rate)
                data = self.rfile.read(size)
                if not data:
                    break
                target.write(data)
                limit -= len(data)
        if fault in ("drop", "lost"):
            return self.cut()
        return self.reply(204, {"Upload-Offset": self.store.offset(info)})

    def log_message(self, format, *args):
        line = re.sub(r"[0-9a-f]{24}(?=[0-9a-f]{8})", "…", format % args)
        print(f"{time.strftime('%H:%M:%S')} {line} offset={self.headers.get('Upload-Offset', '-')}", flush=True)


def create_server(port, data, slow_rate=50 * 1024):
    store = Store(data, slow_rate)
    handler = type("BoundHandler", (Handler,), {"store": store, "patch_locks": {}})
    return ThreadingHTTPServer(("0.0.0.0", port), handler)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="로컬 검증용 TUS 서버")
    parser.add_argument("--port", type=int, default=1080)
    parser.add_argument("--data", default=str(Path(tempfile.gettempdir()) / "tkms_tus"))
    parser.add_argument("--slow-rate", type=int, default=50 * 1024)
    options = parser.parse_args()
    print(f"TUS 서버 http://localhost:{options.port}  보관 폴더 {options.data}", flush=True)
    create_server(options.port, options.data, options.slow_rate).serve_forever()
