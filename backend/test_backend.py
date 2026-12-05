import json
import threading
import unittest
import urllib.error
import urllib.request

from fable_backend import DevelopmentMockProvider, create_server


class FableBackendContractTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.token = "test-secret-token"
        cls.server = create_server(
            host="127.0.0.1",
            port=0,
            provider=DevelopmentMockProvider(),
            app_token=cls.token,
            max_history_messages=5,
            rate_limit_per_min=20,
        )
        cls.port = cls.server.server_address[1]
        cls.base_url = f"http://127.0.0.1:{cls.port}"
        cls.thread = threading.Thread(target=cls.server.serve_forever, daemon=True)
        cls.thread.start()

    @classmethod
    def tearDownClass(cls) -> None:
        cls.server.shutdown()
        cls.server.server_close()

    def _post(self, body: bytes, headers=None):
        hdrs = {
            "Content-Type": "application/json",
            "Authorization": f"Bearer {self.token}",
        }
        if headers:
            hdrs.update(headers)
        req = urllib.request.Request(f"{self.base_url}/v1/chat", data=body, headers=hdrs, method="POST")
        return urllib.request.urlopen(req, timeout=5)

    def test_health_endpoint(self):
        with urllib.request.urlopen(f"{self.base_url}/health", timeout=5) as resp:
            self.assertEqual(resp.status, 200)
            data = json.loads(resp.read().decode("utf-8"))
            self.assertEqual(data["status"], "ok")
            self.assertTrue(data["is_mock"])

    def test_json_chat_contract_and_history_window(self):
        history = [{"role": "user", "content": f"msg {i}"} for i in range(12)]
        payload = json.dumps({"message": "Hello Fable", "history": history}).encode("utf-8")
        with self._post(payload) as resp:
            self.assertEqual(resp.status, 200)
            data = json.loads(resp.read().decode("utf-8"))
            self.assertIn("reply", data)
            self.assertIn("LOCAL MOCK SERVER", data["reply"])
            self.assertIn("5 history item(s)", data["reply"])

    def test_sse_streaming_contract(self):
        payload = json.dumps({"message": "Stream test", "history": []}).encode("utf-8")
        with self._post(payload, headers={"Accept": "text/event-stream"}) as resp:
            self.assertEqual(resp.status, 200)
            self.assertIn("text/event-stream", resp.headers.get("Content-Type", ""))
            raw = resp.read().decode("utf-8")
            self.assertIn("data: [DONE]", raw)
            chunks = [
                json.loads(line[5:].strip())["delta"]
                for line in raw.splitlines()
                if line.startswith("data:") and line[5:].strip() != "[DONE]"
            ]
            combined = "".join(chunks)
            self.assertIn("LOCAL MOCK SERVER", combined)

    def test_unauthorized_rejected(self):
        payload = json.dumps({"message": "Hi", "history": []}).encode("utf-8")
        with self.assertRaises(urllib.error.HTTPError) as ctx:
            self._post(payload, headers={"Authorization": "Bearer wrong-token"})
        self.assertEqual(ctx.exception.code, 401)

    def test_malformed_json_rejected(self):
        with self.assertRaises(urllib.error.HTTPError) as ctx:
            self._post(b"{not-json")
        self.assertEqual(ctx.exception.code, 400)

    def test_empty_message_rejected(self):
        payload = json.dumps({"message": "   ", "history": []}).encode("utf-8")
        with self.assertRaises(urllib.error.HTTPError) as ctx:
            self._post(payload)
        self.assertEqual(ctx.exception.code, 400)


if __name__ == "__main__":
    unittest.main()
