#!/usr/bin/env python3
"""python3 scripts/tus_server/test_server.py"""
import base64
import http.client
import tempfile
import threading
import unittest

from server import create_server

DATA = bytes(range(256)) * 40


class TusServerTest(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.server = create_server(0, self.folder.name)
        threading.Thread(target=self.server.serve_forever, daemon=True).start()

    def tearDown(self):
        self.server.shutdown()
        self.server.server_close()
        self.folder.cleanup()

    def call(self, method, path, headers=None, body=None):
        connection = http.client.HTTPConnection("127.0.0.1", self.server.server_port, timeout=5)
        try:
            connection.request(method, path, body=body, headers=headers or {})
            response = connection.getresponse()
            data = response.read()
            return response.status, dict(response.headers), data
        finally:
            connection.close()

    def create(self, upload_id="u1", kind="source"):
        encode = lambda text: base64.b64encode(text.encode()).decode()
        metadata = f"upload_id {encode(upload_id)},kind {encode(kind)},file_id {encode('F1')}"
        status, headers, _ = self.call(
            "POST", "/tus/files", {"Upload-Length": str(len(DATA)), "Upload-Metadata": metadata})
        self.assertEqual(status, 201)
        return headers["Location"]

    def patch(self, location, offset, data):
        return self.call("PATCH", location, {"Upload-Offset": str(offset)}, data)

    def offset(self, location):
        return int(self.call("HEAD", location)[1]["Upload-Offset"])

    def test_allows_only_local_web_origins(self):
        status, headers, _ = self.call("OPTIONS", "/tus/files", {"Origin": "http://localhost:8090"})
        self.assertEqual(status, 204)
        self.assertEqual(headers["Access-Control-Allow-Origin"], "http://localhost:8090")
        self.assertIn("Upload-Metadata", headers["Access-Control-Allow-Headers"])
        for origin in ("https://example.com", "http://localhost.example.com"):
            _, headers, _ = self.call("GET", "/health", {"Origin": origin})
            self.assertNotIn("Access-Control-Allow-Origin", headers)

    def test_uploads_in_chunks_and_downloads(self):
        location = self.create()
        self.assertEqual(self.patch(location, 0, DATA[:5000])[0], 204)
        self.assertEqual(self.patch(location, 5000, DATA[5000:])[0], 204)
        self.assertEqual(self.call("GET", "/download/F1")[2], DATA)

    def test_keeps_received_bytes_when_connection_drops(self):
        location = self.create()
        self.call("POST", "/control?mode=drop&count=1")
        with self.assertRaises((http.client.HTTPException, ConnectionError)):
            self.patch(location, 0, DATA)
        offset = self.offset(location)
        self.assertEqual(offset, len(DATA) // 2)
        self.assertEqual(self.patch(location, offset, DATA[offset:])[0], 204)
        self.assertEqual(self.call("GET", "/download/F1")[2], DATA)

    def test_lost_response_does_not_duplicate(self):
        location = self.create()
        self.call("POST", "/control?mode=lost&count=1")
        with self.assertRaises((http.client.HTTPException, ConnectionError)):
            self.patch(location, 0, DATA)
        self.assertEqual(self.patch(location, 0, DATA)[0], 409)
        self.assertEqual(self.offset(location), len(DATA))

    def test_same_upload_id_returns_same_location(self):
        self.assertEqual(self.create("same"), self.create("same"))
        self.assertNotEqual(self.create("same"), self.create("other"))

    def test_expired_and_rejected(self):
        location = self.create()
        self.call("POST", "/control?mode=expired&count=1")
        self.assertEqual(self.call("HEAD", location)[0], 410)
        self.call("POST", "/control?mode=reject&count=1")
        self.assertEqual(self.patch(location, 0, DATA)[0], 415)
        self.assertEqual(self.patch(location, 0, DATA)[0], 204)


if __name__ == "__main__":
    unittest.main()
