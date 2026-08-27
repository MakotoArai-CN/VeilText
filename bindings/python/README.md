# Python binding

HTTP client for a running VeilText server. No third-party dependencies.

```bash
# terminal 1
zig build run

# terminal 2
python bindings/python/veiltext.py
```

```python
from veiltext import VeilText
vt = VeilText("http://127.0.0.1:7478")
print(vt.encrypt("hello", [{"type": "base64"}]))
print(vt.encrypt("hello", [{"type": "aes_256_gcm", "key": "secret"}]))
print(vt.encrypt("hello", [{"type": "sha3_256"}]))
```

For pure offline transforms without the server, use the wasm module via
`wasmer`/`wasmtime` and the ABI in `docs/WASM.md`.
