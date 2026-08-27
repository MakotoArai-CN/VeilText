<?php
declare(strict_types=1);

/**
 * VeilText PHP HTTP client.
 *
 * Requires a running VeilText server (default http://127.0.0.1:7478)
 * and PHP curl extension.
 *
 * Example:
 *   $vt = new VeilText();
 *   $enc = $vt->encrypt('hello', [['type' => 'base64']]);
 *   $emoji = $vt->encrypt('Hi', [['type' => 'bf_emoji']]);
 *   $dec = $vt->decrypt($emoji['ciphertext'], [['type' => 'bf_emoji']]);
 */
final class VeilTextError extends RuntimeException
{
    public function __construct(
        string $message,
        public readonly ?int $status = null,
        public readonly array $payload = [],
    ) {
        parent::__construct($message);
    }
}

final class VeilText
{
    public function __construct(
        private string $baseUrl = 'http://127.0.0.1:7478',
        private float $timeout = 30.0,
        private ?string $adminToken = null,
    ) {
        $this->baseUrl = rtrim($baseUrl, '/');
        if (!function_exists('curl_init')) {
            throw new RuntimeException('PHP curl extension is required');
        }
    }

    /**
     * @param list<array{type:string,key?:string}> $pipeline
     * @return array<string,mixed>
     */
    public function encrypt(string $text, array $pipeline): array
    {
        return $this->post('/api/encrypt', [
            'text' => $text,
            'pipeline' => array_values($pipeline),
        ]);
    }

    /**
     * @param list<array{type:string,key?:string}> $pipeline
     * @return array<string,mixed>
     */
    public function decrypt(string $text, array $pipeline, ?string $expectedHash = null): array
    {
        $body = [
            'text' => $text,
            'pipeline' => array_values($pipeline),
        ];
        if ($expectedHash !== null) {
            $body['expected_hash'] = $expectedHash;
        }
        return $this->post('/api/decrypt', $body);
    }

    /**
     * @param list<array{type:string,key?:string}>|null $pipeline
     * @return array<string,mixed>
     */
    public function decodeSmart(
        string $text,
        string $key = '',
        int $maxDepth = 8,
        ?array $pipeline = null,
    ): array {
        return $this->post('/api/decode-smart', [
            'text' => $text,
            'key' => $key,
            'max_depth' => $maxDepth,
            'pipeline' => array_values($pipeline ?? []),
        ]);
    }

    /** @return array<string,mixed> */
    public function generate(string $template): array
    {
        return $this->post('/api/generate', ['template' => $template]);
    }

    /** @return array<string,mixed> */
    public function puzzleSplit(string $text, int $pieces = 3): array
    {
        return $this->post('/api/puzzle/split', [
            'text' => $text,
            'pieces' => $pieces,
        ]);
    }

    /**
     * @param list<string> $pieces
     * @return array<string,mixed>
     */
    public function puzzleMerge(array $pieces): array
    {
        return $this->post('/api/puzzle/merge', [
            'pieces' => array_values($pieces),
        ]);
    }

    /**
     * Convenience helper for emoji-Brainfuck encode.
     * @return array<string,mixed>
     */
    public function encryptEmoji(string $text): array
    {
        // Brainfuck-instruction emoji codec (legacy/special).
        return $this->encrypt($text, [['type' => 'bf_emoji']]);
    }

    /**
     * Convenience helper for emoji-Brainfuck decode.
     * @return array<string,mixed>
     */
    public function decryptEmoji(string $ciphertext): array
    {
        return $this->decrypt($ciphertext, [['type' => 'bf_emoji']]);
    }

    /** True text↔emoji reversible encoding. */
    public function encryptEmojiText(string $text): array
    {
        return $this->encrypt($text, [['type' => 'emoji_text']]);
    }

    public function decryptEmojiText(string $ciphertext): array
    {
        return $this->decrypt($ciphertext, [['type' => 'emoji_text']]);
    }

    /**
     * @param array<string,mixed> $body
     * @return array<string,mixed>
     */
    private function post(string $path, array $body): array
    {
        $json = json_encode($body, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
        if ($json === false) {
            throw new VeilTextError('failed to encode JSON body');
        }

        $ch = curl_init($this->baseUrl . $path);
        if ($ch === false) {
            throw new VeilTextError('curl_init failed');
        }

        $headers = [
            'Content-Type: application/json',
            'Accept: application/json',
        ];
        if ($this->adminToken !== null && $this->adminToken !== '') {
            $headers[] = 'X-Admin-Token: ' . $this->adminToken;
        }

        curl_setopt_array($ch, [
            CURLOPT_POST => true,
            CURLOPT_HTTPHEADER => $headers,
            CURLOPT_POSTFIELDS => $json,
            CURLOPT_RETURNTRANSFER => true,
            CURLOPT_TIMEOUT => (int)ceil($this->timeout),
            CURLOPT_CONNECTTIMEOUT => (int)min(10, ceil($this->timeout)),
        ]);

        $raw = curl_exec($ch);
        $status = (int)curl_getinfo($ch, CURLINFO_HTTP_CODE);
        $err = curl_error($ch);
        curl_close($ch);

        if ($raw === false) {
            throw new VeilTextError('connection failed: ' . $err);
        }

        /** @var array<string,mixed>|null $payload */
        $payload = json_decode($raw, true);
        if (!is_array($payload)) {
            throw new VeilTextError('invalid JSON response', $status, ['raw' => $raw]);
        }

        if (($payload['ok'] ?? true) === false && isset($payload['error'])) {
            throw new VeilTextError((string)$payload['error'], $status, $payload);
        }
        if ($status >= 400) {
            throw new VeilTextError(
                isset($payload['error']) ? (string)$payload['error'] : ('HTTP ' . $status),
                $status,
                $payload,
            );
        }

        return $payload;
    }
}

if (PHP_SAPI === 'cli' && realpath((string)($_SERVER['SCRIPT_FILENAME'] ?? '')) === __FILE__) {
    $base = getenv('VEILTEXT_URL') ?: 'http://127.0.0.1:7478';
    $vt = new VeilText($base);

    $enc = $vt->encrypt('hello', [['type' => 'base64']]);
    fwrite(STDOUT, "base64: {$enc['ciphertext']}\n");

    $emoji = $vt->encryptEmojiText('Hi');
    fwrite(STDOUT, "emoji_text: {$emoji['ciphertext']}\n");
    $dec = $vt->decryptEmojiText($emoji['ciphertext']);
    fwrite(STDOUT, "decoded: {$dec['plaintext']}\n");
}
