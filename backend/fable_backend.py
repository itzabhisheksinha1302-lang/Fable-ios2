#!/usr/bin/env python3
"""
FABLE Provider-Independent AI Backend Server.

Contract:
  GET  /health
  POST /v1/chat
    Request JSON:  { "message": "...", "history": [ { "role": "user"|"assistant", "content": "..." } ] }
    Response JSON: { "reply": "..." }
    Streaming:     When Accept includes 'text/event-stream', emits SSE `data: {"delta": "..."}` events
                   followed by `data: [DONE]`.

Inference Providers (selected via FABLE_PROVIDER env var):
  - "openai_compatible": Calls any self-hosted or hosted open-weight model exposing
                         an OpenAI-compatible /v1/chat/completions API (e.g. Ollama, vLLM, llama.cpp).
                         Requires FABLE_MODEL_BASE_URL and FABLE_MODEL_NAME (and optional FABLE_MODEL_API_KEY).
  - "mock" (default):    Clearly labeled local development mock provider for testing the HTTP contract.
                         NEVER masquerades as a real AI model.
"""

from __future__ import annotations

import json
import logging
import os
import time
import urllib.error
import urllib.request
from collections import defaultdict, deque
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from typing import Any, Deque, Dict, Iterator, List, Optional, Protocol

logging.basicConfig(
    level=os.environ.get("FABLE_LOG_LEVEL", "INFO"),
    format="%(asctime)s [%(levelname)s] %(message)s",
)
logger = logging.getLogger("fable.backend")


class InferenceProvider(Protocol):
    name: str
    is_mock: bool

    def generate(self, message: str, history: List[Dict[str, str]]) -> str: ...
    def stream(self, message: str, history: List[Dict[str, str]]) -> Iterator[str]: ...


class DevelopmentMockProvider:
    """Explicitly labeled local mock provider for development & contract testing."""

    name = "development-mock"
    is_mock = True

    def generate(self, message: str, history: List[Dict[str, str]]) -> str:
        return (
            f"[LOCAL MOCK SERVER — NOT A PRODUCTION AI MODEL] "
            f"Received message ({len(message)} chars) with {len(history)} history item(s)."
        )

    def stream(self, message: str, history: List[Dict[str, str]]) -> Iterator[str]:
        full = self.generate(message, history)
        words = full.split(" ")
        for idx, word in enumerate(words):
            yield word + ("" if idx == len(words) - 1 else " ")


class OpenAICompatibleProvider:
    """Calls any open-weight model server (Ollama, vLLM, llama.cpp, etc.) via /v1/chat/completions."""

    name = "openai-compatible"
    is_mock = False

    def __init__(self, base_url: str, model_name: str, api_key: Optional[str] = None, timeout: int = 90):
        self.endpoint = base_url.rstrip("/") + "/v1/chat/completions"
        self.model_name = model_name
        self.api_key = api_key
        self.timeout = timeout

    def _build_messages(self, message: str, history: List[Dict[str, str]]) -> List[Dict[str, str]]:
        messages: List[Dict[str, str]] = [
            {"role": "system", "content": "You are FABLE, a concise, helpful assistant."}
        ]
        for item in history:
            role = item.get("role", "user")
            if role in ("user", "assistant"):
                messages.append({"role": role, "content": item.get("content", "")})
        messages.append({"role": "user", "content": message})
        return messages

    def generate(self, message: str, history: List[Dict[str, str]]) -> str:
        payload = {
            "model": self.model_name,
            "messages": self._build_messages(message, history),
            "stream": False,
        }
        headers = {"Content-Type": "application/json", "Accept": "application/json"}
        if self.api_key:
            headers["Authorization"] = f"Bearer {self.api_key}"

        req = urllib.request.Request(
            self.endpoint,
            data=json.dumps(payload).encode("utf-8"),
            headers=headers,
            method="POST",
        )
        with urllib.request.urlopen(req, timeout=self.timeout) as resp:
            data = json.loads(resp.read().decode("utf-8"))
        choices = data.get("choices") or []
        if not choices:
            raise RuntimeError("Upstream model returned no choices.")
        content = (choices[0].get("message") or {}).get("content", "").strip()
        if not content:
            raise RuntimeError("Upstream model returned empty content.")
        return content

    def stream(self, message: str, history: List[Dict[str, str]]) -> Iterator[str]:
        reply = self.generate(message, history)
        chunk_size = 32
        for i in range(0, len(reply), chunk_size):
            yield reply[i : i + chunk_size]


class SlidingWindowRateLimiter:
    def __init__(self, max_requests: int = 30, window_seconds: int = 60):
        self.max_requests = max_requests
        self.window_seconds = window_seconds
        self._hits: Dict[str, Deque[float]] = defaultdict(deque)

    def allow(self, client_key: str) -> bool:
        now = time.monotonic()
        bucket = self._hits[client_key]
        while bucket and now - bucket[0] > self.window_seconds:
            bucket.popleft()
        if len(bucket) >= self.max_requests:
            return False
        bucket.append(now)
        return True


def create_server(
    host: str = "127.0.0.1",
    port: int = 8080,
    provider: Optional[InferenceProvider] = None,
    app_token: Optional[str] = None,
    max_history_messages: int = 24,
    rate_limit_per_min: int = 30,
) -> ThreadingHTTPServer:
    active_provider = provider or DevelopmentMockProvider()
    limiter = SlidingWindowRateLimiter(max_requests=rate_limit_per_min, window_seconds=60)

    class FableHandler(BaseHTTPRequestHandler):
        def log_message(self, format: str, *args: Any) -> None:
            # Operational logs only — never log private request bodies
            logger.info("%s - %s", self.client_address[0], format % args)

        def _send_json(self, status: int, body: Dict[str, Any]) -> None:
            raw = json.dumps(body).encode("utf-8")
            self.send_response(status)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)

        def _check_auth(self) -> bool:
            if not app_token:
                return True
            header = self.headers.get("Authorization", "")
            return header == f"Bearer {app_token}"

        def do_GET(self) -> None:
            if self.path == "/health":
                self._send_json(
                    200,
                    {
                        "status": "ok",
                        "provider": active_provider.name,
                        "is_mock": active_provider.is_mock,
                    },
                )
                return
            self._send_json(404, {"error": "Not found"})

        def do_POST(self) -> None:
            if self.path != "/v1/chat":
                self._send_json(404, {"error": "Not found"})
                return

            if not self._check_auth():
                self._send_json(401, {"error": "Unauthorized"})
                return

            client_ip = self.client_address[0]
            if not limiter.allow(client_ip):
                self._send_json(429, {"error": "Rate limit exceeded. Please wait before retrying."})
                return

            content_length = int(self.headers.get("Content-Length", "0"))
            if content_length <= 0 or content_length > 512_000:
                self._send_json(400, {"error": "Invalid or oversized request body."})
                return

            try:
                payload = json.loads(self.rfile.read(content_length).decode("utf-8"))
            except (ValueError, UnicodeDecodeError):
                self._send_json(400, {"error": "Malformed JSON payload."})
                return

            if not isinstance(payload, dict):
                self._send_json(400, {"error": "JSON body must be an object."})
                return

            message = payload.get("message")
            history = payload.get("history", [])
            if not isinstance(message, str) or not message.strip():
                self._send_json(400, {"error": "'message' must be a non-empty string."})
                return
            if not isinstance(history, list):
                self._send_json(400, {"error": "'history' must be a list."})
                return

            sanitized_history: List[Dict[str, str]] = []
            for entry in history[-max_history_messages:]:
                if isinstance(entry, dict) and isinstance(entry.get("role"), str) and isinstance(entry.get("content"), str):
                    sanitized_history.append({"role": entry["role"], "content": entry["content"][:8000]})

            accept = self.headers.get("Accept", "")
            wants_sse = "text/event-stream" in accept.lower()

            try:
                if wants_sse:
                    self.send_response(200)
                    self.send_header("Content-Type", "text/event-stream; charset=utf-8")
                    self.send_header("Cache-Control", "no-cache")
                    self.end_headers()
                    for chunk in active_provider.stream(message.strip(), sanitized_history):
                        event = f"data: {json.dumps({'delta': chunk})}\n\n".encode("utf-8")
                        self.wfile.write(event)
                        self.wfile.flush()
                    self.wfile.write(b"data: [DONE]\n\n")
                    self.wfile.flush()
                else:
                    reply = active_provider.generate(message.strip(), sanitized_history)
                    self._send_json(200, {"reply": reply})
            except Exception as exc:  # pragma: no cover - runtime safety
                logger.error("Inference error (%s): %s", type(exc).__name__, exc)
                self._send_json(502, {"error": "Inference backend unavailable."})

    return ThreadingHTTPServer((host, port), FableHandler)


def build_provider_from_env() -> InferenceProvider:
    mode = os.environ.get("FABLE_PROVIDER", "mock").strip().lower()
    if mode == "openai_compatible":
        base_url = os.environ.get("FABLE_MODEL_BASE_URL", "").strip()
        model_name = os.environ.get("FABLE_MODEL_NAME", "").strip()
        if not base_url or not model_name:
            raise RuntimeError("FABLE_MODEL_BASE_URL and FABLE_MODEL_NAME are required for openai_compatible mode.")
        return OpenAICompatibleProvider(
            base_url=base_url,
            model_name=model_name,
            api_key=os.environ.get("FABLE_MODEL_API_KEY"),
        )
    return DevelopmentMockProvider()


if __name__ == "__main__":
    host = os.environ.get("FABLE_HOST", "127.0.0.1")
    port = int(os.environ.get("FABLE_PORT", "8080"))
    token = os.environ.get("FABLE_APP_TOKEN")
    provider = build_provider_from_env()
    server = create_server(host=host, port=port, provider=provider, app_token=token)
    logger.info("FABLE backend listening on http://%s:%d (provider=%s, mock=%s)", host, port, provider.name, provider.is_mock)
    server.serve_forever()
