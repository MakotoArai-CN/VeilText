"""VeilText Python client (HTTP API).

Requires a running VeilText server (default http://127.0.0.1:7478).

Example:
    from veiltext import VeilText
    vt = VeilText()
    print(vt.encrypt("hello", [{"type": "base64"}]))
    print(vt.encrypt("hello", [{"type": "aes_256_gcm", "key": "secret"}]))
"""

from __future__ import annotations

import json
import urllib.error
import urllib.request
from typing import Any, Dict, Optional, Sequence

Step = Dict[str, Any]
JsonDict = Dict[str, Any]


class VeilTextError(RuntimeError):
    def __init__(self, message: str, *, status: Optional[int] = None, payload: Optional[JsonDict] = None):
        super().__init__(message)
        self.status = status
        self.payload = payload or {}


class VeilText:
    def __init__(self, base_url: str = "http://127.0.0.1:7478", timeout: float = 30.0, admin_token: Optional[str] = None):
        self.base_url = base_url.rstrip("/")
        self.timeout = timeout
        self.admin_token = admin_token

    def encrypt(self, text: str, pipeline: Sequence[Step]) -> JsonDict:
        return self._post("/api/encrypt", {"text": text, "pipeline": list(pipeline)})

    def decrypt(self, text: str, pipeline: Sequence[Step], expected_hash: Optional[str] = None) -> JsonDict:
        body: JsonDict = {"text": text, "pipeline": list(pipeline)}
        if expected_hash is not None:
            body["expected_hash"] = expected_hash
        return self._post("/api/decrypt", body)

    def decode_smart(self, text: str, key: str = "", max_depth: int = 8, pipeline: Optional[Sequence[Step]] = None) -> JsonDict:
        return self._post(
            "/api/decode-smart",
            {
                "text": text,
                "key": key,
                "max_depth": max_depth,
                "pipeline": list(pipeline or []),
            },
        )

    def generate(self, template: str) -> JsonDict:
        return self._post("/api/generate", {"template": template})

    def puzzle_split(self, text: str, pieces: int = 3) -> JsonDict:
        return self._post("/api/puzzle/split", {"text": text, "pieces": pieces})

    def puzzle_merge(self, pieces: Sequence[str]) -> JsonDict:
        return self._post("/api/puzzle/merge", {"pieces": list(pieces)})

    def _post(self, path: str, body: JsonDict) -> JsonDict:
        data = json.dumps(body).encode("utf-8")
        req = urllib.request.Request(
            self.base_url + path,
            data=data,
            headers={"Content-Type": "application/json"},
            method="POST",
        )
        if self.admin_token:
            req.add_header("X-Admin-Token", self.admin_token)
        try:
            with urllib.request.urlopen(req, timeout=self.timeout) as resp:
                payload = json.loads(resp.read().decode("utf-8"))
        except urllib.error.HTTPError as e:
            raw = e.read().decode("utf-8", errors="replace")
            try:
                payload = json.loads(raw)
            except Exception:
                payload = {"ok": False, "error": raw}
            raise VeilTextError(payload.get("error") or f"HTTP {e.code}", status=e.code, payload=payload) from e
        except urllib.error.URLError as e:
            raise VeilTextError(f"connection failed: {e}") from e

        if not payload.get("ok", True) and "error" in payload:
            raise VeilTextError(str(payload["error"]), payload=payload)
        return payload


if __name__ == "__main__":
    client = VeilText()
    enc = client.encrypt("hello", [{"type": "base64"}])
    print(enc)
    dec = client.decrypt(enc["ciphertext"], [{"type": "base64"}])
    print(dec)
