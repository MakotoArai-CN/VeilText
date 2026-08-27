# PHP binding

HTTP client for a running VeilText server. Requires PHP 8+ with `curl`.

```bash
# terminal 1
zig build run

# terminal 2
php bindings/php/VeilText.php
# or:
VEILTEXT_URL=http://127.0.0.1:7478 php bindings/php/VeilText.php
```

```php
<?php
require __DIR__ . '/VeilText.php';

$vt = new VeilText('http://127.0.0.1:7478');

// Base64
$enc = $vt->encrypt('hello', [['type' => 'base64']]);
$dec = $vt->decrypt($enc['ciphertext'], [['type' => 'base64']]);

// True emoji text codec (text <-> emoji)
$emoji = $vt->encryptEmojiText('秘密消息'); // pipeline type: emoji_text
$plain = $vt->decryptEmojiText($emoji['ciphertext']);

// Brainfuck-instruction emoji variant (bf_emoji)
$bf = $vt->encryptEmoji('Hi');

// AES
$aes = $vt->encrypt('hello', [['type' => 'aes_256_gcm', 'key' => 'secret']]);
```

Supported pipeline IDs include `emoji_text`, `bf_emoji`, `bf_text`, `base64url`, `aes_128_gcm`,
`xsalsa20_poly1305`, `sha3_256`, `rot13`, `xor`, etc. See `docs/API.md`.
