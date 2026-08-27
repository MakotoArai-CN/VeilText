# Language bindings

VeilText can be used from other languages in two ways:

1. **HTTP client** against the native server (`zig build run`)
2. **WASM core** (`zig build wasm`) for offline encode/hash transforms

| Language | Path | Mode |
| --- | --- | --- |
| JavaScript / TypeScript | `web/veiltext.js`, `web/veiltext.d.ts` | WASM |
| Python | `bindings/python/veiltext.py` | HTTP |
| PHP | `bindings/php/VeilText.php` | HTTP |
| Go | `bindings/go/veiltext.go` | HTTP |
| C | `bindings/c/veiltext_client.*` | HTTP (libcurl) |

## Examples

```bash
# start server
zig build run -- -port 7478

# Python
python bindings/python/veiltext.py

# PHP
php bindings/php/VeilText.php

# Node wasm
node web/node-example.mjs
```

### Emoji encrypt/decrypt

Use `emoji_text` for true text↔emoji reversible encoding (each byte maps to one fixed emoji).

`bf_emoji` is different: it maps Brainfuck instructions to fixed emojis
(`👉👈➕➖💬📥🔁🔚`), then executes on decode:

```python
vt.encrypt("Hi", [{"type": "bf_emoji"}])
vt.decrypt(cipher, [{"type": "bf_emoji"}])
```

```php
$vt->encryptEmoji('Hi');
$vt->decryptEmoji($cipher);
```

See also `docs/API.md` and `docs/WASM.md`.
