const std = @import("std");
const base = @import("base.zig");
const symmetric = @import("symmetric.zig");
const hash = @import("hash.zig");
const kdf = @import("kdf.zig");
const jsob = @import("jsobfuscation.zig");
const bf = @import("brainfuck.zig");
const openssl = @import("openssl_compat.zig");
const text_xf = @import("text.zig");
const emoji = @import("emoji.zig");
const sm3 = @import("sm3.zig");
const sm4 = @import("sm4.zig");
const gm_ecoji = @import("gm_ecoji.zig");
const extra = @import("extra_codecs.zig");
const ctf = @import("ctf_text.zig");
const pscore = @import("plaintext_score.zig");

// ═══════════════════════════════════════════════════════════════════
//  Pipeline Step Types
// ═══════════════════════════════════════════════════════════════════

pub const StepType = enum {
    // Base encodings (no key needed)
    base16,
    base32,
    base58,
    base64,
    base64url,
    base85,
    base45,
    base62,

    // Symmetric encryption (key required)
    aes_128_gcm,
    aes_256_gcm,
    chacha20_poly1305,
    xchacha20_poly1305,
    xsalsa20_poly1305,
    aes_256_cbc, // OpenSSL / CryptoJS legacy (Salted__ + EVP_BytesToKey-MD5)
    sm4_cbc, // GM/T 0002-2012 SM4-CBC
    zuc, // GM/T 0001 ZUC stream cipher
    sm2, // SM2 public-key encryption (key=hex pubkey/privkey)

    // Hash (one-way, cannot be reversed)
    hash_sha1,
    hash_sha256,
    hash_sha384,
    hash_sha512,
    hash_sha3_256,
    hash_sha3_512,
    hash_blake2b_256,
    hash_blake3,
    hash_md5,
    hash_sm3,

    // Lightweight text transforms
    rot13,
    rot47,
    rot5,
    xor,
    reverse,
    url_encode,
    emoji_text,
    ecoji,
    quoted_printable,
    uuencode,
    zlib_base64,
    morse,
    atbash,
    bacon,
    vigenere,
    keyboard_shift,
    rail_fence,
    zero_width,

    // JS Obfuscation / Encoding
    js_hex_escape,
    js_unicode_escape,
    js_binary_string,
    js_jjencode,
    js_aaencode,
    js_jsfuck,
    js_eval_wrap,
    js_constructor_wrap,
    js_base36_tostring,

    // Brainfuck (text and emoji-mapped variant)
    bf_text,
    bf_emoji,

    pub fn name(self: StepType) []const u8 {
        return switch (self) {
            .base16 => "Base16",
            .base32 => "Base32",
            .base58 => "Base58",
            .base64 => "Base64",
            .base64url => "Base64URL",
            .base85 => "Base85",
            .base45 => "Base45",
            .base62 => "Base62",
            .aes_128_gcm => "AES-128-GCM",
            .aes_256_gcm => "AES-256-GCM",
            .chacha20_poly1305 => "ChaCha20-Poly1305",
            .xchacha20_poly1305 => "XChaCha20-Poly1305",
            .xsalsa20_poly1305 => "XSalsa20-Poly1305",
            .aes_256_cbc => "AES-256-CBC (OpenSSL/CryptoJS)",
            .sm4_cbc => "SM4-CBC",
            .zuc => "ZUC",
            .sm2 => "SM2",
            .hash_sha1 => "SHA-1",
            .hash_sha256 => "SHA-256",
            .hash_sha384 => "SHA-384",
            .hash_sha512 => "SHA-512",
            .hash_sha3_256 => "SHA3-256",
            .hash_sha3_512 => "SHA3-512",
            .hash_blake2b_256 => "BLAKE2b-256",
            .hash_blake3 => "BLAKE3",
            .hash_md5 => "MD5",
            .hash_sm3 => "SM3",
            .rot13 => "ROT13",
            .rot47 => "ROT47",
            .rot5 => "ROT5",
            .xor => "XOR",
            .reverse => "Reverse",
            .url_encode => "URL Encode",
            .emoji_text => "Emoji Text",
            .ecoji => "Ecoji",
            .quoted_printable => "Quoted-Printable",
            .uuencode => "UUencode",
            .zlib_base64 => "zlib+Base64",
            .morse => "Morse",
            .atbash => "Atbash",
            .bacon => "Bacon",
            .vigenere => "Vigenere",
            .keyboard_shift => "Keyboard Shift",
            .rail_fence => "Rail Fence",
            .zero_width => "Zero-Width Stego",
            .js_hex_escape => "Hex Escape (\\xNN)",
            .js_unicode_escape => "Unicode Escape (\\uNNNN)",
            .js_binary_string => "Binary String",
            .js_jjencode => "JJEncode",
            .js_aaencode => "AAEncode",
            .js_jsfuck => "JSFuck",
            .js_eval_wrap => "Eval Wrap",
            .js_constructor_wrap => "Constructor Wrap",
            .js_base36_tostring => "Base36 ToString",
            .bf_text => "Brainfuck",
            .bf_emoji => "Brainfuck (Emoji)",
        };
    }

    pub fn isReversible(self: StepType) bool {
        return switch (self) {
            .hash_sha1, .hash_sha256, .hash_sha384, .hash_sha512, .hash_sha3_256, .hash_sha3_512, .hash_blake2b_256, .hash_blake3, .hash_md5, .hash_sm3 => false,
            else => true,
        };
    }

    pub fn needsKey(self: StepType) bool {
        return switch (self) {
            .aes_128_gcm, .aes_256_gcm, .chacha20_poly1305, .xchacha20_poly1305, .xsalsa20_poly1305, .aes_256_cbc, .sm4_cbc, .zuc, .sm2, .xor, .vigenere, .rail_fence => true,
            else => false,
        };
    }

    pub fn fromString(s: []const u8) ?StepType {
        const map = .{
            .{ "base16", StepType.base16 },
            .{ "base32", StepType.base32 },
            .{ "base58", StepType.base58 },
            .{ "base64", StepType.base64 },
            .{ "base64url", StepType.base64url },
            .{ "base64_url", StepType.base64url },
            .{ "base85", StepType.base85 },
            .{ "base45", StepType.base45 },
            .{ "base62", StepType.base62 },
            .{ "aes-128-gcm", StepType.aes_128_gcm },
            .{ "aes_128_gcm", StepType.aes_128_gcm },
            .{ "aes-256-gcm", StepType.aes_256_gcm },
            .{ "aes_256_gcm", StepType.aes_256_gcm },
            .{ "chacha20-poly1305", StepType.chacha20_poly1305 },
            .{ "chacha20_poly1305", StepType.chacha20_poly1305 },
            .{ "xchacha20-poly1305", StepType.xchacha20_poly1305 },
            .{ "xchacha20_poly1305", StepType.xchacha20_poly1305 },
            .{ "xsalsa20-poly1305", StepType.xsalsa20_poly1305 },
            .{ "xsalsa20_poly1305", StepType.xsalsa20_poly1305 },
            .{ "nacl_secretbox", StepType.xsalsa20_poly1305 },
            .{ "aes-256-cbc", StepType.aes_256_cbc },
            .{ "aes_256_cbc", StepType.aes_256_cbc },
            .{ "openssl", StepType.aes_256_cbc },
            .{ "cryptojs", StepType.aes_256_cbc },
            .{ "sha1", StepType.hash_sha1 },
            .{ "sha-1", StepType.hash_sha1 },
            .{ "sha256", StepType.hash_sha256 },
            .{ "sha-256", StepType.hash_sha256 },
            .{ "sha384", StepType.hash_sha384 },
            .{ "sha-384", StepType.hash_sha384 },
            .{ "sha512", StepType.hash_sha512 },
            .{ "sha-512", StepType.hash_sha512 },
            .{ "sha3", StepType.hash_sha3_256 },
            .{ "sha3_256", StepType.hash_sha3_256 },
            .{ "sha3-256", StepType.hash_sha3_256 },
            .{ "sha3_512", StepType.hash_sha3_512 },
            .{ "sha3-512", StepType.hash_sha3_512 },
            .{ "blake2b", StepType.hash_blake2b_256 },
            .{ "blake2b_256", StepType.hash_blake2b_256 },
            .{ "blake2b-256", StepType.hash_blake2b_256 },
            .{ "blake3", StepType.hash_blake3 },
            .{ "md5", StepType.hash_md5 },
            .{ "sm3", StepType.hash_sm3 },
            .{ "sm4", StepType.sm4_cbc },
            .{ "sm4_cbc", StepType.sm4_cbc },
            .{ "sm4-cbc", StepType.sm4_cbc },
            .{ "rot13", StepType.rot13 },
            .{ "rot47", StepType.rot47 },
            .{ "rot5", StepType.rot5 },
            .{ "xor", StepType.xor },
            .{ "reverse", StepType.reverse },
            .{ "rev", StepType.reverse },
            .{ "bytes_reverse", StepType.reverse },
            .{ "quoted_printable", StepType.quoted_printable },
            .{ "qp", StepType.quoted_printable },
            .{ "uuencode", StepType.uuencode },
            .{ "uu", StepType.uuencode },
            .{ "zlib_base64", StepType.zlib_base64 },
            .{ "zlib", StepType.zlib_base64 },
            .{ "morse", StepType.morse },
            .{ "atbash", StepType.atbash },
            .{ "bacon", StepType.bacon },
            .{ "vigenere", StepType.vigenere },
            .{ "keyboard_shift", StepType.keyboard_shift },
            .{ "qwerty_shift", StepType.keyboard_shift },
            .{ "rail_fence", StepType.rail_fence },
            .{ "railfence", StepType.rail_fence },
            .{ "zero_width", StepType.zero_width },
            .{ "zwsp", StepType.zero_width },
            .{ "url", StepType.url_encode },
            .{ "url_encode", StepType.url_encode },
            .{ "urlencode", StepType.url_encode },
            .{ "emoji", StepType.emoji_text },
            .{ "emoji_text", StepType.emoji_text },
            .{ "emoji-text", StepType.emoji_text },
            .{ "ecoji", StepType.ecoji },
            .{ "zuc", StepType.zuc },
            .{ "sm2", StepType.sm2 },
            .{ "js_hex_escape", StepType.js_hex_escape },
            .{ "js_unicode_escape", StepType.js_unicode_escape },
            .{ "js_binary_string", StepType.js_binary_string },
            .{ "js_jjencode", StepType.js_jjencode },
            .{ "js_aaencode", StepType.js_aaencode },
            .{ "js_jsfuck", StepType.js_jsfuck },
            .{ "js_eval_wrap", StepType.js_eval_wrap },
            .{ "js_constructor_wrap", StepType.js_constructor_wrap },
            .{ "js_base36_tostring", StepType.js_base36_tostring },
            .{ "bf", StepType.bf_text },
            .{ "bf_text", StepType.bf_text },
            .{ "brainfuck", StepType.bf_text },
            .{ "bf_emoji", StepType.bf_emoji },
            .{ "brainfuck_emoji", StepType.bf_emoji },
        };
        inline for (map) |entry| {
            if (std.mem.eql(u8, s, entry[0])) return entry[1];
        }
        return null;
    }
};

pub const PipelineStep = struct {
    step_type: StepType,
    key: []const u8 = "",

    pub fn fromJson(obj: std.json.ObjectMap) !PipelineStep {
        const type_str = if (obj.get("type")) |v| switch (v) {
            .string => |s| s,
            else => return error.InvalidStep,
        } else return error.InvalidStep;

        const step_type = StepType.fromString(type_str) orelse return error.UnknownStepType;

        const key_str = if (obj.get("key")) |v| switch (v) {
            .string => |s| s,
            else => "",
        } else "";

        return .{
            .step_type = step_type,
            .key = key_str,
        };
    }
};

// ═══════════════════════════════════════════════════════════════════
//  Pipeline Result
// ═══════════════════════════════════════════════════════════════════

pub const PipelineResult = struct {
    ciphertext: []u8,
    description: []const u8,
};

pub const AutoDecodeOptions = struct {
    key: []const u8 = "",
    max_depth: usize = 8,
};

pub const AutoDecodeResult = struct {
    plaintext: []u8,
    description: []u8,
    steps: []StepType,
    attempts: usize,
    still_encoded: bool,

    pub fn deinit(self: AutoDecodeResult, allocator: std.mem.Allocator) void {
        allocator.free(self.plaintext);
        allocator.free(self.description);
        allocator.free(self.steps);
    }
};

// ═══════════════════════════════════════════════════════════════════
//  Execute Pipeline (Encrypt)
// ═══════════════════════════════════════════════════════════════════

/// Execute encryption pipeline: apply steps in order.
pub fn executePipeline(allocator: std.mem.Allocator, plaintext: []const u8, steps: []const PipelineStep) !PipelineResult {
    var current = try allocator.dupe(u8, plaintext);
    var desc_buf: std.Io.Writer.Allocating = .init(allocator);
    const desc_writer = &desc_buf.writer;

    for (steps, 0..) |step, i| {
        if (i > 0) try desc_writer.writeAll(" -> ");
        try desc_writer.writeAll(step.step_type.name());

        const next = try applyStep(allocator, step, current);
        allocator.free(current);
        current = next;
    }

    const description = desc_buf.toOwnedSlice() catch "pipeline";

    return .{
        .ciphertext = current,
        .description = description,
    };
}

/// Execute reverse pipeline: apply steps in reverse order for decryption.
pub fn executeReversePipeline(allocator: std.mem.Allocator, ciphertext: []const u8, steps: []const PipelineStep) !PipelineResult {
    var current = try allocator.dupe(u8, ciphertext);
    var desc_buf: std.Io.Writer.Allocating = .init(allocator);
    const desc_writer = &desc_buf.writer;

    // Apply in reverse
    var i = steps.len;
    while (i > 0) {
        i -= 1;
        const step = steps[i];

        if (!step.step_type.isReversible()) {
            allocator.free(current);
            return error.IrreversibleStep;
        }

        if (i < steps.len - 1) try desc_writer.writeAll(" -> ");
        try desc_writer.writeAll("undo ");
        try desc_writer.writeAll(step.step_type.name());

        const next = try reverseStep(allocator, step, current);
        allocator.free(current);
        current = next;
    }

    const description = desc_buf.toOwnedSlice() catch "reverse pipeline";

    return .{
        .ciphertext = current,
        .description = description,
    };
}

// ═══════════════════════════════════════════════════════════════════
//  Smart Decode — verified beam search
// ═══════════════════════════════════════════════════════════════════
//
// Smart decode used to be a greedy single-step chooser wrapped in a large set
// of shape-specific reject rules. That design failed open: any input whose
// shape no rule anticipated produced zero steps, so plain Base64 of a short
// or unusual string silently "decoded" to itself.
//
// The replacement is a beam search with three properties that generalize:
//
//   1. Enumerate, don't pre-filter. Every codec whose alphabet admits the
//      buffer is tried. Feature confidence only ranks candidates; it never
//      silently removes the one correct answer.
//   2. Verify by round-trip. A peel is only a real layer if re-encoding the
//      decoded bytes reproduces the input. This is objective evidence, not a
//      heuristic, and it eliminates nearly all false peels on its own.
//   3. Score the destination, not the step. Paths compete on how plausible
//      their final text is (`plaintext_score`), so the search can accept a
//      step that looks unpromising in isolation but leads somewhere good.
//
// The search keeps the best `beam_width` paths per depth and returns the
// highest-scoring terminal buffer, preferring shorter paths on ties so it
// does not over-decode.

/// How many partial paths survive at each depth. Small: the round-trip check
/// removes most bogus branches, so width buys little beyond this.
const beam_width: usize = 6;

/// Maximum decode attempts across a whole search. Bounds worst-case work on
/// adversarial input; wasm callers share this budget.
const max_total_attempts: usize = 4000;

/// Result buffers above this size are not searched further. Decode bombs
/// (zlib, Brainfuck) can otherwise expand without bound.
const max_buffer_bytes: usize = 1 << 20;

/// Plaintext score a verified peel must reach before its parent is declared an
/// encoding layer. Genuine layers decode to readable content well above this;
/// coincidental alphabet matches decode to byte soup well below it.
const min_layer_evidence: i32 = 200;

/// Smallest binary payload that can plausibly be an encrypted/compressed blob
/// hiding behind a transport layer. Anything shorter that "decodes" to bytes
/// is an alphabet coincidence — a nonce alone is 12 bytes, so a real sealed
/// payload is never a handful of bytes.
const min_sealed_payload_bytes: usize = 16;

const SearchNode = struct {
    data: []u8,
    steps: std.ArrayListUnmanaged(StepType),
    /// Plausibility of `data` as final output (see plaintext_score).
    score: i32,
    /// How strongly `data` still resembles an encoded layer (0..100). Text can
    /// be perfectly readable and still obviously be Base64, so this is tracked
    /// separately from `score` and penalized when choosing a final answer.
    residual: i32,
    /// True once a step was applied that cannot be round-trip verified
    /// (lossy codecs such as Morse, which normalizes case).
    unverified: bool,
    /// Set when this buffer was shown to decode cleanly under a round-trip
    /// verified codec — i.e. it is demonstrably an encoding layer rather than
    /// final content. Filled in when the node is expanded.
    is_layer: bool = false,
    /// Set when the last step was admitted speculatively (see `reverse`). Such
    /// a node exists only to be expanded further; it survives beam pruning on
    /// its own merits but can never be returned as the final answer.
    speculative: bool = false,
    /// How confidently the codec that produced this node was identified from
    /// its input (0..100). Distinct alphabets (Bacon's a/b, Morse's dots) are
    /// near-certain; radix codecs that accept any alphanumeric string are a
    /// guess. Two decodes can yield equally plausible text while one is far
    /// better evidenced, so this breaks that tie in favour of the evidence.
    identification: i32 = 0,

    fn deinit(self: *SearchNode, allocator: std.mem.Allocator) void {
        allocator.free(self.data);
        self.steps.deinit(allocator);
    }

    fn clone(self: SearchNode, allocator: std.mem.Allocator) !SearchNode {
        const data = try allocator.dupe(u8, self.data);
        errdefer allocator.free(data);
        var steps: std.ArrayListUnmanaged(StepType) = .empty;
        errdefer steps.deinit(allocator);
        try steps.appendSlice(allocator, self.steps.items);
        return .{
            .data = data,
            .steps = steps,
            .score = self.score,
            .residual = self.residual,
            .unverified = self.unverified,
            .is_layer = self.is_layer,
            .speculative = self.speculative,
            .identification = self.identification,
        };
    }
};

/// Codecs whose encode is not a strict inverse of decode, so a round-trip
/// check cannot confirm them. Morse/Bacon uppercase their output; zero-width
/// and the JS wrappers have several valid encodings of the same bytes. These
/// still participate, but must clear a higher plaintext bar to be accepted.
fn isLossyCodec(step: StepType) bool {
    return switch (step) {
        .morse, .bacon, .zero_width, .keyboard_shift => true,
        else => false,
    };
}

/// Authenticated ciphers whose decryption is self-verifying: a wrong key or
/// tampered ciphertext fails the tag check rather than returning bytes. They
/// cannot be round-trip verified (each encryption draws a fresh random nonce
/// or salt), but a successful decrypt is stronger evidence than a round-trip.
fn isAuthenticatedCipher(step: StepType) bool {
    return switch (step) {
        .aes_128_gcm, .aes_256_gcm, .chacha20_poly1305,
        .xchacha20_poly1305, .xsalsa20_poly1305 => true,
        else => false,
    };
}

/// Steps that need a user-supplied key and should never be tried without one.
fn requiresKey(step: StepType) bool {
    return switch (step) {
        .aes_128_gcm, .aes_256_gcm, .chacha20_poly1305, .xchacha20_poly1305,
        .xsalsa20_poly1305, .aes_256_cbc, .sm4_cbc, .zuc, .sm2,
        .xor, .vigenere, .rail_fence => true,
        else => false,
    };
}

/// Verify a peel by re-encoding: if `encode(decode(x)) == x`, the layer is
/// real rather than an alphabet coincidence. Returns false when the codec is
/// lossy or re-encoding fails, leaving the decision to the scorer.
fn roundTripVerifies(
    allocator: std.mem.Allocator,
    step: PipelineStep,
    original: []const u8,
    decoded: []const u8,
) bool {
    // Reaching plaintext through an AEAD tag check is already proof; the
    // random nonce means re-encrypting could never reproduce the input.
    if (isAuthenticatedCipher(step.step_type)) return true;
    if (isLossyCodec(step.step_type)) return false;
    // A self-inverse transform round-trips on *every* input, so the check
    // carries no information about whether the layer was really applied.
    // ROT13/ROT47/Atbash must be justified by the text getting better.
    if (isSelfInverse(step.step_type)) return false;
    const reencoded = applyStep(allocator, step, decoded) catch return false;
    defer allocator.free(reencoded);
    if (std.mem.eql(u8, reencoded, original)) return true;
    // Accept canonical-form differences that do not change meaning: Base64
    // padding and case in hex are both routinely dropped by real producers.
    const a = std.mem.trim(u8, reencoded, " \t\r\n=");
    const b = std.mem.trim(u8, original, " \t\r\n=");
    if (a.len != b.len) return false;
    if (std.mem.eql(u8, a, b)) return true;
    if (step.step_type == .base16) return std.ascii.eqlIgnoreCase(a, b);
    return false;
}

/// Expand one node: try every codec that could plausibly apply and return the
/// resulting child nodes. Candidates are admitted generously; ranking and the
/// round-trip check decide what actually survives.
fn expandNode(
    allocator: std.mem.Allocator,
    node: *SearchNode,
    key: []const u8,
    attempts: *usize,
    out: *std.ArrayListUnmanaged(SearchNode),
) !void {
    const trimmed = std.mem.trim(u8, node.data, " \t\r\n");
    if (trimmed.len == 0) return;

    for (auto_decode_order) |step_type| {
        if (attempts.* >= max_total_attempts) return;
        if (!step_type.isReversible()) continue;
        if (requiresKey(step_type) and key.len == 0) continue;
        // Rail fence keys are rail counts; a passphrase is not one.
        if (step_type == .rail_fence and !isNumericKey(key)) continue;

        // Confidence gates candidate generation only loosely. Anything with a
        // pulse is tried; the old code's high thresholds are what caused the
        // silent no-op decodes this search replaces.
        const confidence = featureConfidence(step_type, trimmed, key);
        if (confidence <= 0) continue;

        // Avoid trivial cycles: self-inverse steps applied twice in a row.
        if (node.steps.items.len > 0) {
            const last = node.steps.items[node.steps.items.len - 1];
            if (last == step_type and isSelfInverse(step_type)) continue;
        }
        // A keyed cipher is applied once with a given key. Re-applying it just
        // re-scrambles the plaintext, and since the same key always "works",
        // nothing downstream would stop the chain.
        if (requiresKey(step_type)) {
            var already = false;
            for (node.steps.items) |prev| {
                if (prev == step_type) already = true;
            }
            if (already) continue;
        }

        // A speculative reverse exists solely to expose a repeating-key XOR
        // payload (the xor -> reverse -> transport seal). Letting any other
        // keyed cipher follow it just launders the guard that would otherwise
        // have blocked that cipher on the un-reversed buffer.
        if (node.speculative and
            node.steps.items.len > 0 and
            node.steps.items[node.steps.items.len - 1] == .reverse and
            isKeyedClassical(step_type) and step_type != .xor) continue;

        attempts.* += 1;
        const step: PipelineStep = .{ .step_type = step_type, .key = key };
        const decoded = reverseStep(allocator, step, trimmed) catch continue;

        // Reverse is the one step whose payoff is invisible at the moment it
        // is applied: reversing a sealed blob is still a sealed blob, and only
        // the next peel (XOR with the key) reveals anything. Admit it
        // speculatively — including binary-looking output, which the gate
        // below would otherwise reject — but keep it tightly scoped, since it
        // otherwise doubles the branching factor for no benefit: a key must
        // exist to unlock it with, the buffer must not already be readable
        // text (finished prose needs no reversing), and it must sit at the
        // start of the path or directly behind a transport layer that was
        // itself only peeled to expose the payload underneath.
        const at_seal_boundary = node.steps.items.len == 0 or node.speculative;
        const speculative_reverse = step_type == .reverse and
            key.len > 0 and
            at_seal_boundary and
            !isReadableText(trimmed);

        if (decoded.len == 0 or decoded.len > max_buffer_bytes or
            std.mem.eql(u8, decoded, trimmed))
        {
            allocator.free(decoded);
            continue;
        }

        const verified = roundTripVerifies(allocator, step, trimmed, decoded);
        const decoded_score = pscore.score(decoded);

        // A transport codec can legitimately decode to binary: that is what a
        // sealed payload looks like from outside an outer Base64 wrapper, and
        // refusing to peel it would hide everything behind it. But this must be
        // narrow. Base62 and friends are pure arithmetic — they "decode" nearly
        // any alphanumeric string and re-encode it cleanly, so a round-trip
        // proves nothing and would drag byte-soup into the beam. Require an
        // exact round-trip, a codec whose input alphabet is a real structural
        // signature (padding, symbol set, block quantum), and a payload big
        // enough to be one: a handful of bytes is a coincidence, not a seal.
        // ("abcd" is valid hex and "decodes" to two bytes of noise.)
        const proven_layer_over_binary = verified and
            hasStructuralSignature(step_type) and
            confidence >= 70 and
            decoded.len >= min_sealed_payload_bytes;

        // Binary output is otherwise a dead end — nothing downstream reads it.
        if (pscore.looksBinary(decoded) and
            !speculative_reverse and !proven_layer_over_binary)
        {
            allocator.free(decoded);
            continue;
        }

        // Keyed classical ciphers (Vigenere, rail fence, XOR) "succeed" on any
        // input with any key — they are permutations, not validated decodes.
        // Nothing structural can confirm them, so require the text to get
        // clearly better; otherwise they happily scramble finished plaintext.
        if (isKeyedClassical(step_type)) {
            // A buffer that is recognizably a transport encoding (padded
            // Base64, hex, an escape syntax) must have that layer peeled
            // first. A letter cipher maps such a blob onto another blob of the
            // same shape and roughly the same score, so the test below cannot
            // tell the two apart, and the search follows a branch that never
            // terminates in plaintext.
            if (bestHardEncodedConfidence(trimmed, key) >= 80) {
                allocator.free(decoded);
                continue;
            }
            if (decoded_score < node.score + 40) {
                allocator.free(decoded);
                continue;
            }
        }

        // Unkeyed classical letter ciphers (ROT13/ROT47/Atbash/ROT5) apply to
        // any text and are self-inverse, so nothing structural constrains
        // them. Their only justification is that the output reads as language,
        // which means real words — not merely a better composite score.
        if (isUnkeyedClassical(step_type)) {
            if (!readsAsLanguage(decoded) or decoded_score <= node.score) {
                allocator.free(decoded);
                continue;
            }
        }

        // A decode that lands on byte-soup is a dead end. Later steps operate
        // on bytes, not on the alphabet that produced them, so nothing
        // downstream recovers meaning that is not already there — the only
        // exception is `reverse`, whose whole purpose is to set up the next
        // peel and which is admitted speculatively above. Without this, a
        // numeric codec like Base62 (which "decodes" almost any alphanumeric
        // string and re-encodes cleanly, so round-trip proves nothing) drags
        // garbage into the beam and a following Reverse can score it above the
        // real answer.
        if (decoded_score == 0 and !speculative_reverse and !proven_layer_over_binary) {
            allocator.free(decoded);
            continue;
        }

        // Anything else we cannot verify structurally has to earn its place by
        // making the text clearly more plausible than what we already had.
        // Codecs with an unmistakable signature (zero-width runs, the
        // Ecoji/emoji alphabets, JS wrapper syntax) are exempt: detection
        // already proved them, and short payloads like "Hi" could never score
        // high enough to clear the bar on their own.
        const proven_by_signature = confidence >= 88;
        if (!verified and !proven_by_signature and !speculative_reverse) {
            const improved = decoded_score >= node.score + 60 and decoded_score >= 300;
            if (!improved) {
                allocator.free(decoded);
                continue;
            }
        }

        var child: SearchNode = .{
            .data = decoded,
            .steps = .empty,
            .score = decoded_score,
            .residual = bestHardEncodedConfidence(decoded, key),
            .unverified = node.unverified or !verified,
            // A speculative step is a means, not an end: it is admitted so the
            // next peel can be tried, and must never be reported as an answer.
            // Peeling a proven transport layer off a sealed payload is the same
            // situation — the bytes underneath are not readable yet, and the
            // node only earns its place by what the next peel finds.
            .speculative = speculative_reverse or
                (proven_layer_over_binary and pscore.looksBinary(decoded)),
            // Weakest link along the path: a chain is only as well-evidenced as
            // its least certain hop.
            .identification = if (node.steps.items.len == 0)
                confidence
            else
                @min(node.identification, confidence),
        };
        errdefer child.deinit(allocator);
        try child.steps.appendSlice(allocator, node.steps.items);
        try child.steps.append(allocator, step_type);
        try out.append(allocator, child);
        // Treat this buffer as a proven encoding layer only when a verified
        // peel also lands on plausible content. Round-tripping alone is not
        // enough: ordinary words like "Password" and "NestedOK" are valid
        // Base64 too, but they decode to byte soup (score 0), whereas genuine
        // layers decode to real text (observed 330-460). The gap is wide, so
        // an absolute bar separates them without tuning per codec.
        // Two independent kinds of evidence that this buffer is a layer rather
        // than an answer. Either is sufficient.
        //   1. A verified peel lands on plausible content. Ordinary words like
        //      "Password" and "NestedOK" are valid Base64 too, but they decode
        //      to byte soup (score 0) where genuine layers decode to real text
        //      (observed 330-460) — a wide enough gap for an absolute bar.
        //   2. The peel is a proven structural layer over a sealed payload.
        //      The bytes underneath score badly precisely because they are
        //      still encrypted, so (1) can never fire for the outer wrapper of
        //      a sealed blob, and without this the raw ciphertext outranks the
        //      plaintext recovered from inside it.
        if (verified and (decoded_score >= min_layer_evidence or proven_layer_over_binary)) {
            node.is_layer = true;
        }
    }
}

/// Unkeyed classical letter ciphers: self-inverse, applicable to any text, and
/// unconstrained by structure. Only readable output justifies them.
fn isUnkeyedClassical(step: StepType) bool {
    return switch (step) {
        .rot13, .rot47, .atbash, .rot5, .keyboard_shift => true,
        else => false,
    };
}

/// Whether a buffer contains recognizable words rather than merely scoring
/// well. Composite scores can be gamed by punctuation-free noise; requiring
/// dictionary hits is the check that actually means "a person could read it".
fn readsAsLanguage(data: []const u8) bool {
    return pscore.hasDictionaryWords(data);
}

/// Whether a buffer is already text a person could read. Used to decide that
/// a speculative peel is pointless — finished prose does not need unsealing.
///
/// Dictionary hits alone are not enough: a binary blob can contain the bytes
/// "in" or "at" by chance, which would wrongly mark sealed ciphertext as
/// readable and block the peel that unseals it. Require the buffer to be
/// non-binary first.
fn isReadableText(data: []const u8) bool {
    if (pscore.looksBinary(data)) return false;
    return pscore.hasDictionaryWords(data);
}

/// Whether a codec's *input* carries a self-describing shape — padding, a
/// fixed block quantum, a magic prefix, an escape syntax — so that "it decoded
/// and re-encoded exactly" is real evidence of a layer rather than arithmetic.
///
/// This distinction matters for binary output. Base64/Base32/Base16 constrain
/// their input (length quanta, padding, hex pairs), so an exact round-trip
/// means the text really was that encoding, and binary output just means the
/// payload underneath is sealed — worth peeling. Base62/Base58/Base85 are pure
/// radix conversions: almost any alphanumeric string decodes and re-encodes
/// cleanly, so a round-trip proves nothing and binary output is just noise.
fn hasStructuralSignature(step: StepType) bool {
    return switch (step) {
        .base64, .base64url, .base32, .base16, .zlib_base64, .uuencode,
        .url_encode, .quoted_printable, .emoji_text, .ecoji, .zero_width,
        .morse, .bacon, .bf_text, .bf_emoji,
        .js_hex_escape, .js_unicode_escape, .js_binary_string, .js_jjencode,
        .js_aaencode, .js_jsfuck, .js_eval_wrap, .js_constructor_wrap,
        .js_base36_tostring => true,
        else => false,
    };
}

/// Test-only accessors for the internal scorers, so diagnostics can inspect
/// the same numbers the search uses.
pub fn debugFeatureConfidence(step: StepType, data: []const u8, key: []const u8) i32 {
    return featureConfidence(step, data, key);
}

pub fn debugBestHardEncodedConfidence(data: []const u8, key: []const u8) i32 {
    return bestHardEncodedConfidence(data, key);
}

/// Keyed transforms with no integrity check: they produce output for any key,
/// so only an improvement in the text can justify them.
fn isKeyedClassical(step: StepType) bool {
    return switch (step) {
        .vigenere, .rail_fence, .xor => true,
        else => false,
    };
}

/// Steps that are their own inverse, so applying one twice returns the input.
fn isSelfInverse(step: StepType) bool {
    return switch (step) {
        .rot13, .atbash, .reverse, .xor, .rot47 => true,
        else => false,
    };
}

/// Rank for beam pruning and final selection. Plaintext plausibility leads;
/// path length breaks ties toward the shallower (less over-decoded) answer.
fn nodeRank(node: SearchNode) i32 {
    var r = node.score;
    // Proof beats statistics: if this buffer decodes cleanly under a codec
    // whose re-encode reproduces it exactly, it is an encoding layer and the
    // user wants what is inside. This is the only reliable way to separate
    // "sk-QiOB…" (final) from "c2stUWlP…" (Base64 containing it) — as text
    // the two are indistinguishable.
    if (node.is_layer) r -= 300;
    // Statistical fallback for codecs no round-trip can confirm. Kept small:
    // real plaintext often looks like an encoding (an API key is valid Base62,
    // a hex digest is valid Base16), so a heavy penalty here would bury the
    // right answer. `is_layer` above is the evidence-based version and does
    // the real work; this only breaks ties.
    if (node.residual >= 70) r -= 60 else if (node.residual >= 50) r -= 25;
    const depth_penalty: i32 = @intCast(@min(node.steps.items.len, @as(usize, 8)));
    r -= depth_penalty * 12;
    if (node.unverified) r -= 40;
    // Prefer the better-evidenced decode when two paths produce comparably
    // plausible text. Bacon's a/b alphabet and Morse's dots identify their
    // codec almost certainly; Base58/Base62 accept nearly any alphanumeric
    // string, so a decode through them is a guess that happened to work.
    if (node.steps.items.len > 0) {
        r += @divTrunc(node.identification, 2) - 40;
    }
    return r;
}

/// Priority for surviving beam pruning. A speculative node scores badly by
/// construction — reversed ciphertext is noise — but it is the only route to
/// the answer behind it, so keep it alive long enough to be expanded.
fn beamPriority(node: SearchNode) i32 {
    if (node.speculative) return @max(nodeRank(node), 250);
    return nodeRank(node);
}

/// Order nodes by their chance of leading somewhere, for beam pruning.
fn sortNodesDesc(nodes: []SearchNode) void {
    std.mem.sort(SearchNode, nodes, {}, struct {
        fn lessThan(_: void, a: SearchNode, b: SearchNode) bool {
            return beamPriority(a) > beamPriority(b);
        }
    }.lessThan);
}

/// Automatically decode/decrypt layered text by searching decode paths.
/// If `initial_steps` is provided, that exact pipeline is reversed first and
/// used when it succeeds; otherwise the search runs from the raw input.
pub fn autoDecode(
    allocator: std.mem.Allocator,
    ciphertext: []const u8,
    initial_steps: []const PipelineStep,
    options: AutoDecodeOptions,
) !AutoDecodeResult {
    const max_depth = @max(@as(usize, 1), @min(options.max_depth, @as(usize, 12)));
    const key = options.key;

    var attempts: usize = 0;

    // Seed node: the trimmed input, decoded by `initial_steps` when supplied.
    var root: SearchNode = .{
        .data = try allocator.dupe(u8, std.mem.trim(u8, ciphertext, " \t\r\n")),
        .steps = .empty,
        .score = 0,
        .residual = 0,
        .unverified = false,
    };
    errdefer root.deinit(allocator);
    root.score = pscore.score(root.data);
    root.residual = bestHardEncodedConfidence(root.data, key);

    if (initial_steps.len > 0) {
        if (try applyKnownPipeline(allocator, root.data, initial_steps, &attempts)) |seeded| {
            root.deinit(allocator);
            root = seeded;
        }
    }

    // `best` tracks the highest-ranked node seen at any depth, including the
    // root — so an input that is already plaintext returns unchanged.
    var best = try root.clone(allocator);
    errdefer best.deinit(allocator);

    var frontier: std.ArrayListUnmanaged(SearchNode) = .empty;
    defer {
        for (frontier.items) |*n| n.deinit(allocator);
        frontier.deinit(allocator);
    }
    try frontier.append(allocator, root);

    var depth: usize = 0;
    while (depth < max_depth and frontier.items.len > 0 and attempts < max_total_attempts) : (depth += 1) {
        var next: std.ArrayListUnmanaged(SearchNode) = .empty;
        errdefer {
            for (next.items) |*n| n.deinit(allocator);
            next.deinit(allocator);
        }

        for (frontier.items) |*node| {
            try expandNode(allocator, node, key, &attempts, &next);
            // Expansion may have proven this node is an encoding layer. If the
            // current best *is* that node, its rank just dropped, so re-score
            // it rather than letting a stale rank win.
            if (node.is_layer and !best.is_layer and
                std.mem.eql(u8, best.data, node.data) and
                best.steps.items.len == node.steps.items.len)
            {
                best.is_layer = true;
            }
        }

        if (next.items.len == 0) {
            next.deinit(allocator);
            break;
        }

        sortNodesDesc(next.items);

        // Pick the best answer from every candidate at this depth, not just
        // the beam leader: the leader may be a speculative stepping stone,
        // which is ineligible as a final result.
        for (next.items) |candidate| {
            if (candidate.speculative) continue;
            if (nodeRank(candidate) > nodeRank(best)) {
                best.deinit(allocator);
                best = try candidate.clone(allocator);
            }
        }

        // Prune to the beam width, freeing what falls out.
        if (next.items.len > beam_width) {
            for (next.items[beam_width..]) |*n| n.deinit(allocator);
            next.shrinkRetainingCapacity(beam_width);
        }

        for (frontier.items) |*n| n.deinit(allocator);
        frontier.clearRetainingCapacity();
        try frontier.appendSlice(allocator, next.items);
        next.deinit(allocator);
    }

    const description = try buildAutoDecodeDescription(allocator, best.steps.items);
    errdefer allocator.free(description);
    const steps = try best.steps.toOwnedSlice(allocator);

    const final_trim = std.mem.trim(u8, best.data, " \t\r\n");
    // Report "still encoded" only when the result both looks unresolved and
    // still carries a strong encoding signature.
    const still = !isTerminalPrintablePlaintext(final_trim) and
        bestEncodedConfidence(best.data, key) >= 75;

    return .{
        .plaintext = best.data,
        .description = description,
        .steps = steps,
        .attempts = attempts,
        .still_encoded = still,
    };
}

/// Reverse a caller-supplied pipeline exactly. Returns a seeded node on full
/// success, or null so the search falls back to unguided discovery.
fn applyKnownPipeline(
    allocator: std.mem.Allocator,
    input: []const u8,
    initial_steps: []const PipelineStep,
    attempts: *usize,
) !?SearchNode {
    var current = try allocator.dupe(u8, input);
    errdefer allocator.free(current);
    var steps: std.ArrayListUnmanaged(StepType) = .empty;
    errdefer steps.deinit(allocator);

    var i = initial_steps.len;
    while (i > 0) {
        i -= 1;
        const step = initial_steps[i];
        if (!step.step_type.isReversible()) {
            allocator.free(current);
            steps.deinit(allocator);
            return null;
        }
        attempts.* += 1;
        const next = reverseStep(allocator, step, std.mem.trim(u8, current, " \t\r\n")) catch {
            allocator.free(current);
            steps.deinit(allocator);
            return null;
        };
        allocator.free(current);
        current = next;
        try steps.append(allocator, step.step_type);
    }

    return .{
        .data = current,
        .steps = steps,
        .score = pscore.score(current),
        .residual = bestHardEncodedConfidence(current, ""),
        .unverified = false,
    };
}

// ═══════════════════════════════════════════════════════════════════
//  Step Application
// ═══════════════════════════════════════════════════════════════════

fn applyStep(allocator: std.mem.Allocator, step: PipelineStep, data: []const u8) ![]u8 {
    return switch (step.step_type) {
        // Base encodings
        .base16 => base.encode(allocator, .base16, data),
        .base32 => base.encode(allocator, .base32, data),
        .base58 => base.encode(allocator, .base58, data),
        .base64 => base.encode(allocator, .base64, data),
        .base64url => base.encode(allocator, .base64url, data),
        .base85 => base.encode(allocator, .base85, data),
        .base45 => extra.base45Encode(allocator, data),
        .base62 => extra.base62Encode(allocator, data),

        // Symmetric encryption — encrypted bytes are base64-encoded for text transport
        .aes_128_gcm => blk: {
            const encrypted = try symmetric.encrypt(allocator, .aes_128_gcm, data, step.key);
            defer allocator.free(encrypted);
            break :blk try base.base64Encode(allocator, encrypted);
        },
        .aes_256_gcm => blk: {
            const encrypted = try symmetric.encrypt(allocator, .aes_256_gcm, data, step.key);
            defer allocator.free(encrypted);
            break :blk try base.base64Encode(allocator, encrypted);
        },
        .chacha20_poly1305 => blk: {
            const encrypted = try symmetric.encrypt(allocator, .chacha20_poly1305, data, step.key);
            defer allocator.free(encrypted);
            break :blk try base.base64Encode(allocator, encrypted);
        },
        .xchacha20_poly1305 => blk: {
            const encrypted = try symmetric.encrypt(allocator, .xchacha20_poly1305, data, step.key);
            defer allocator.free(encrypted);
            break :blk try base.base64Encode(allocator, encrypted);
        },
        .xsalsa20_poly1305 => blk: {
            const encrypted = try symmetric.encrypt(allocator, .xsalsa20_poly1305, data, step.key);
            defer allocator.free(encrypted);
            break :blk try base.base64Encode(allocator, encrypted);
        },
        .aes_256_cbc => blk: {
            const blob = try openssl.encrypt(allocator, data, step.key);
            defer allocator.free(blob);
            break :blk try base.base64Encode(allocator, blob);
        },
        .sm4_cbc => blk: {
            const encrypted = try sm4.encryptCbc(allocator, data, step.key);
            defer allocator.free(encrypted);
            break :blk try base.base64Encode(allocator, encrypted);
        },
        .zuc => blk: {
            const encrypted = try gm_ecoji.zucEncrypt(allocator, data, step.key);
            defer allocator.free(encrypted);
            break :blk try base.base64Encode(allocator, encrypted);
        },
        .sm2 => blk: {
            const encrypted = try gm_ecoji.sm2Encrypt(allocator, data, step.key);
            defer allocator.free(encrypted);
            break :blk try base.base64Encode(allocator, encrypted);
        },

        // Hashes (one-way)
        .hash_sha1 => hash.hashHex(allocator, .sha1, data),
        .hash_sha256 => hash.hashHex(allocator, .sha256, data),
        .hash_sha384 => hash.hashHex(allocator, .sha384, data),
        .hash_sha512 => hash.hashHex(allocator, .sha512, data),
        .hash_sha3_256 => hash.hashHex(allocator, .sha3_256, data),
        .hash_sha3_512 => hash.hashHex(allocator, .sha3_512, data),
        .hash_blake2b_256 => hash.hashHex(allocator, .blake2b_256, data),
        .hash_blake3 => hash.hashHex(allocator, .blake3, data),
        .hash_md5 => hash.hashHex(allocator, .md5, data),
        .hash_sm3 => gm_ecoji.sm3Hex(allocator, data),

        // Lightweight text transforms
        .rot13 => text_xf.rot13(allocator, data),
        .rot47 => ctf.rot47(allocator, data),
        .rot5 => ctf.rot5(allocator, data),
        // Pure repeating-key XOR (no transport wrap). Compose with base64/reverse as needed:
        // e.g. xor → reverse → base64  ("triple seal").
        .xor => text_xf.xorBytes(allocator, data, step.key),
        .reverse => text_xf.reverseBytes(allocator, data),
        .url_encode => text_xf.urlEncode(allocator, data),
        .emoji_text => emoji.encode(allocator, data),
        .ecoji => gm_ecoji.ecojiEncode(allocator, data),
        .quoted_printable => extra.quotedPrintableEncode(allocator, data),
        .uuencode => extra.uuEncode(allocator, data),
        .zlib_base64 => extra.zlibBase64Encode(allocator, data),
        .morse => ctf.morseEncode(allocator, data),
        .atbash => ctf.atbash(allocator, data),
        .bacon => ctf.baconEncode(allocator, data),
        .vigenere => ctf.vigenereEncrypt(allocator, data, step.key),
        .keyboard_shift => ctf.keyboardShiftEncode(allocator, data),
        .rail_fence => ctf.railFenceEncode(allocator, data, step.key),
        .zero_width => ctf.zeroWidthEncode(allocator, data),

        // JS obfuscation encodings
        .js_hex_escape => jsob.encode(allocator, .hex_escape, data),
        .js_unicode_escape => jsob.encode(allocator, .unicode_escape, data),
        .js_binary_string => jsob.encode(allocator, .binary_string, data),
        .js_jjencode => jsob.encode(allocator, .jjencode, data),
        .js_aaencode => jsob.encode(allocator, .aaencode, data),
        .js_jsfuck => jsob.encode(allocator, .jsfuck, data),
        .js_eval_wrap => jsob.encode(allocator, .eval_wrap, data),
        .js_constructor_wrap => jsob.encode(allocator, .constructor_wrap, data),
        .js_base36_tostring => jsob.encode(allocator, .base36_tostring, data),

        // Brainfuck encodings
        .bf_text => bf.encodeText(allocator, data),
        .bf_emoji => bf.encodeEmoji(allocator, data),
    };
}

fn reverseStep(allocator: std.mem.Allocator, step: PipelineStep, data: []const u8) ![]u8 {
    return switch (step.step_type) {
        // Base decodings
        .base16 => base.decode(allocator, .base16, data),
        .base32 => base.decode(allocator, .base32, data),
        .base58 => base.decode(allocator, .base58, data),
        .base64 => base.decode(allocator, .base64, data),
        .base64url => base.decode(allocator, .base64url, data),
        .base85 => base.decode(allocator, .base85, data),
        .base45 => extra.base45Decode(allocator, data),
        .base62 => extra.base62Decode(allocator, data),

        // Symmetric decryption — first base64-decode, then decrypt
        .aes_128_gcm => blk: {
            const raw = try base.base64Decode(allocator, data);
            defer allocator.free(raw);
            break :blk try symmetric.decrypt(allocator, .aes_128_gcm, raw, step.key);
        },
        .aes_256_gcm => blk: {
            const raw = try base.base64Decode(allocator, data);
            defer allocator.free(raw);
            break :blk try symmetric.decrypt(allocator, .aes_256_gcm, raw, step.key);
        },
        .chacha20_poly1305 => blk: {
            const raw = try base.base64Decode(allocator, data);
            defer allocator.free(raw);
            break :blk try symmetric.decrypt(allocator, .chacha20_poly1305, raw, step.key);
        },
        .xchacha20_poly1305 => blk: {
            const raw = try base.base64Decode(allocator, data);
            defer allocator.free(raw);
            break :blk try symmetric.decrypt(allocator, .xchacha20_poly1305, raw, step.key);
        },
        .xsalsa20_poly1305 => blk: {
            const raw = try base.base64Decode(allocator, data);
            defer allocator.free(raw);
            break :blk try symmetric.decrypt(allocator, .xsalsa20_poly1305, raw, step.key);
        },
        .aes_256_cbc => blk: {
            const raw = try base.base64Decode(allocator, data);
            defer allocator.free(raw);
            break :blk try openssl.decrypt(allocator, raw, step.key);
        },
        .sm4_cbc => blk: {
            const raw = try base.base64Decode(allocator, data);
            defer allocator.free(raw);
            break :blk try sm4.decryptCbc(allocator, raw, step.key);
        },
        .zuc => blk: {
            const raw = try base.base64Decode(allocator, data);
            defer allocator.free(raw);
            break :blk try gm_ecoji.zucDecrypt(allocator, raw, step.key);
        },
        .sm2 => blk: {
            const raw = try base.base64Decode(allocator, data);
            defer allocator.free(raw);
            break :blk try gm_ecoji.sm2Decrypt(allocator, raw, step.key);
        },

        // Hashes are irreversible
        .hash_sha1, .hash_sha256, .hash_sha384, .hash_sha512, .hash_sha3_256, .hash_sha3_512, .hash_blake2b_256, .hash_blake3, .hash_md5, .hash_sm3 => error.IrreversibleStep,

        // Lightweight text transforms
        .rot13 => text_xf.rot13(allocator, data),
        .rot47 => ctf.rot47(allocator, data),
        .rot5 => ctf.rot5(allocator, data),
        .xor => text_xf.xorBytes(allocator, data, step.key),
        .reverse => text_xf.reverseBytes(allocator, data),
        .url_encode => text_xf.urlDecode(allocator, data),
        .emoji_text => emoji.decode(allocator, data),
        .ecoji => gm_ecoji.ecojiDecode(allocator, data),
        .quoted_printable => extra.quotedPrintableDecode(allocator, data),
        .uuencode => extra.uuDecode(allocator, data),
        .zlib_base64 => extra.zlibBase64Decode(allocator, data),
        .morse => ctf.morseDecode(allocator, data),
        .atbash => ctf.atbash(allocator, data),
        .bacon => ctf.baconDecode(allocator, data),
        .vigenere => ctf.vigenereDecrypt(allocator, data, step.key),
        .keyboard_shift => ctf.keyboardShiftDecode(allocator, data),
        .rail_fence => ctf.railFenceDecode(allocator, data, step.key),
        .zero_width => ctf.zeroWidthDecode(allocator, data),

        // JS obfuscation decodings
        .js_hex_escape => jsob.decode(allocator, .hex_escape, data),
        .js_unicode_escape => jsob.decode(allocator, .unicode_escape, data),
        .js_binary_string => jsob.decode(allocator, .binary_string, data),
        .js_jjencode => jsob.decode(allocator, .jjencode, data),
        .js_aaencode => jsob.decode(allocator, .aaencode, data),
        .js_jsfuck => jsob.decode(allocator, .jsfuck, data),
        .js_eval_wrap => jsob.decode(allocator, .eval_wrap, data),
        .js_constructor_wrap => jsob.decode(allocator, .constructor_wrap, data),
        .js_base36_tostring => jsob.decode(allocator, .base36_tostring, data),

        // Brainfuck decodings — execute the BF program, return its output
        .bf_text => bf.decodeText(allocator, data),
        .bf_emoji => bf.decodeEmoji(allocator, data),
    };
}

const AutoStepCandidate = struct {
    step_type: StepType,
    /// Optional second peel applied in the same candidate (e.g. reverse → xor).
    second_step: ?StepType = null,
    output: []u8,
};

const NestedHardLayer = struct {
    step: StepType,
    output: []u8,
};

const auto_decode_order = [_]StepType{
    .bf_emoji,
    .zero_width,
    .emoji_text,
    .ecoji,
    .bf_text,
    .aes_256_cbc,
    .sm4_cbc,
    .js_eval_wrap,
    .js_constructor_wrap,
    .js_jjencode,
    .js_aaencode,
    .js_unicode_escape,
    .js_hex_escape,
    .js_binary_string,
    .js_base36_tostring,
    .js_jsfuck,
    .uuencode,
    .quoted_printable,
    .morse,
    .bacon,
    .url_encode,
    .aes_128_gcm,
    .aes_256_gcm,
    .chacha20_poly1305,
    .xchacha20_poly1305,
    .xsalsa20_poly1305,
    // Reverse looks like no progress in isolation — its value only shows up
    // one peel later (the xor->reverse->base64 seal). The beam search does
    // that lookahead, so it belongs here as a normal candidate.
    .reverse,
    .xor,
    .zlib_base64,
    .base16,
    .base64url,
    .base64,
    .base45,
    .base62,
    .base32,
    .base58,
    .base85,
    .rot47,
    .atbash,
    .rot13,
    .rot5,
    .keyboard_shift,
    // Keyed classical — only attempted when a key is provided; guarded against
    // re-peeling already-readable AEAD plaintext.
    .vigenere,
    .rail_fence,
};

fn tryBestAutoDecodeStep(
    allocator: std.mem.Allocator,
    data: []const u8,
    key: []const u8,
    attempts: *usize,
) !?AutoStepCandidate {
    const trimmed = std.mem.trim(u8, data, " \t\r\n");

    // Fast path FIRST: reverse + xor(key) via shared helper.
    if (key.len > 0 and trimmed.len >= 8 and !isNumericKey(key)) {
        attempts.* += 1;
        if (try tryReverseXorUnlock(allocator, trimmed, key)) |plain| {
            return .{
                .step_type = .reverse,
                .second_step = .xor,
                .output = plain,
            };
        }
    }

    const before_text = textQuality(trimmed);
    const before_nat = textNaturalness(trimmed);
    // Exclude ROT13 from "still looks encoded" stop checks — it matches most Latin text.
    const hard_enc = bestHardEncodedConfidence(trimmed, key);

    const eng_now = englishLetterScore(trimmed);
    // Average English weight per byte (~4+ is real English; cipher alphabet ~1-3).
    const eng_avg: i32 = if (trimmed.len == 0) 0 else @divTrunc(eng_now, @as(i32, @intCast(trimmed.len)));
    const keyed_classical = key.len > 0 and (
        featureConfidence(.vigenere, trimmed, key) >= 45 or
        (isNumericKey(key) and featureConfidence(.rail_fence, trimmed, key) >= 45) or
        featureConfidence(.xor, trimmed, key) >= 45 or
        featureConfidence(.reverse, trimmed, key) >= 45
    );
    // Classical letter ciphers can look "readable" (spaces, letters) while English is poor.
    const classical_hint = rot13Confidence(trimmed) >= 45 or ctf.atbashConfidence(trimmed) >= 48 or
        ctf.rot47Confidence(trimmed) >= 45 or keyed_classical;

    // Spaced natural language: stop only when it already looks English AND no classical hint.
    // "Uryyb Fzneg Qrpbqr" has spaces but rot13Confidence is high — keep peeling.
    if (hasWordBoundary(trimmed) and hard_enc < 70 and before_nat >= 78 and eng_avg >= 4 and !classical_hint) {
        return null;
    }
    // Compact high-naturalness English tokens only — cipher alphabets keep peeling.
    if (before_nat >= 88 and hard_enc < 55 and eng_avg >= 4 and !classical_hint) {
        return null;
    }
    if (before_nat >= 88 and !hasWordBoundary(trimmed) and hard_enc < 50 and eng_avg >= 4 and !classical_hint) {
        return null;
    }

    // Bacon has an intentionally tiny alphabet, so other codecs can score the
    // same input as well. Prefer it when the full bitstream is valid and yields
    // readable text instead of letting a later base codec win by score.
    if (featureConfidence(.bacon, trimmed, key) >= 88) {
        if (reverseStep(allocator, .{ .step_type = .bacon, .key = key }, trimmed)) |decoded| {
            if (textQuality(decoded) >= 75 and textNaturalness(decoded) >= 55) {
                return .{ .step_type = .bacon, .second_step = null, .output = decoded };
            }
            allocator.free(decoded);
        } else |_| {}
    }

    var best: ?AutoStepCandidate = null;
    var best_score: i32 = std.math.minInt(i32);

    for (auto_decode_order) |step_type| {
        const confidence = featureConfidence(step_type, trimmed, key);
        if (confidence < 45) continue;
        // reverse handled by fast path above when key present.
        if (step_type == .reverse and key.len > 0) continue;
        // Lone XOR is self-inverse and thrash-prone once plaintext is unlocked.
        // CTF reverse+xor is handled by tryReverseXorUnlock only.
        if (step_type == .xor and key.len > 0) continue;

        attempts.* += 1;
        const next = reverseStep(allocator, .{ .step_type = step_type, .key = key }, trimmed) catch continue;
        errdefer allocator.free(next);

        if (next.len == 0 or std.mem.eql(u8, trimmed, next)) {
            allocator.free(next);
            continue;
        }

        const second_step: ?StepType = null;

        const after_text = textQuality(next);
        const after_nat = textNaturalness(next);
        const after_encoded = bestHardEncodedConfidence(next, key);

        // Compact, padded, no-space Base64/Base16 of possibly-binary payload.
        // Do NOT treat spaced English ("Hello Smart Decode") as base64 just because
        // base64Confidence skips whitespace.
        const compact_no_space = !hasWordBoundary(trimmed);
        const strong_b64 =
            compact_no_space and
            ((step_type == .base64 and base64Confidence(trimmed) >= 72) or
                (step_type == .base64url and base64UrlConfidence(trimmed) >= 72));
        const strong_b16 = compact_no_space and step_type == .base16 and base16Confidence(trimmed) >= 92;
        const strong_base = strong_b64 or strong_b16;
        // reverse/xor intermediate layers are often binary-looking; allow with key.
        const keyed_layer = key.len > 0 and (step_type == .reverse or step_type == .xor or second_step != null);
        const symmetric_layer = step_type == .aes_128_gcm or step_type == .aes_256_gcm or
            step_type == .chacha20_poly1305 or step_type == .xchacha20_poly1305 or
            step_type == .xsalsa20_poly1305 or step_type == .aes_256_cbc or
            step_type == .sm4_cbc;

        // Symmetric ciphertext is Base64 transport; try the keyed decryptor
        // before generic text heuristics can choose a classical transform.
        if (key.len > 0 and symmetric_layer and confidence >= 80) {
            if (isMostlyPrintableAscii(next) or std.unicode.utf8ValidateSlice(next)) {
                if (best) |old| allocator.free(old.output);
                return .{ .step_type = step_type, .second_step = null, .output = next };
            }
            continue;
        }
        // Never accept binary/control garbage unless a strong encoding layer remains
        // (e.g. base64 → Morse dots/dashes scores low textQuality but high morse conf).
        if (!strong_base and !keyed_layer and !symmetric_layer and after_text < 50 and after_encoded < 80) {
            allocator.free(next);
            continue;
        }
        // Symbol soup without a remaining encoding layer is not progress.
        if (!strong_base and !keyed_layer and !symmetric_layer and after_nat < 40 and after_encoded < 75) {
            allocator.free(next);
            continue;
        }
        // Low-quality result needs a clear remaining encoding layer.
        if (!strong_base and !keyed_layer and !symmetric_layer and after_text < 70 and after_encoded < 75 and after_nat < 50) {
            allocator.free(next);
            continue;
        }
        // Force-accept high-signal peels before generic collapse guards.
        const eng_gain = englishLetterScore(next) - englishLetterScore(trimmed);
        const force_base62 = step_type == .base62 and extra.base62Confidence(trimmed) >= 68 and after_text >= 85;
        // Vigenère: english gain is reliable.
        const force_vig = step_type == .vigenere and key.len > 0 and eng_gain >= 6 and after_text >= 85;
        // Rail fence preserves letter multiset (eng_gain≈0). Accept only when:
        // 1) re-encoding candidate reproduces ciphertext (true inverse), and
        // 2) English bigram score strictly improves (stops endless re-peels).
        var force_rail = false;
        if (step_type == .rail_fence and isNumericKey(key) and after_text >= 85) {
            if (ctf.railFenceEncode(allocator, next, key)) |reenc| {
                defer allocator.free(reenc);
                if (std.mem.eql(u8, reenc, trimmed)) {
                    const bb = englishBigramScore(trimmed);
                    const ba = englishBigramScore(next);
                    force_rail = ba > bb + 2;
                }
            } else |_| {}
        }
        // Base peel is allowed when the RESULT is still good/useful — never when it
        // collapses printable compact text into binary/control garbage (the classic
        // over-decode bug: base64("sk-…") → binary, base64("password1") → noise).
        const peel_improves =
            after_text >= before_text + 5 or
            after_nat >= before_nat + 8 or
            after_encoded >= 75 or
            (after_text >= 85 and after_nat >= 50);
        const peel_collapses =
            after_text + 15 < before_text or
            (isMostlyPrintableAscii(trimmed) and !isMostlyPrintableAscii(next) and after_encoded < 70);
        // Force base peel only if compact & encoded-looking AND result does not collapse.
        const force_base_peel = strong_base and before_nat < 85 and peel_improves and !peel_collapses;
        // reverse+xor combo already validated via ok_probe above.
        const force_reverse = step_type == .reverse and second_step == .xor;
        const force_accept = force_base62 or force_vig or force_rail or force_base_peel or force_reverse;

        // Hard reject: base* peel of already-printable compact text into binary.
        // This is the root cause of double-base64 over-decode on any alnum string.
        if ((step_type == .base64 or step_type == .base64url or step_type == .base32 or
            step_type == .base58 or step_type == .base62 or step_type == .base45 or
            step_type == .base85 or step_type == .base16) and peel_collapses)
        {
            allocator.free(next);
            continue;
        }

        // Do not collapse already-good natural plaintext into worse output.
        if (!force_accept and before_nat >= 70 and after_nat + 8 < before_nat and after_encoded < 80) {
            allocator.free(next);
            continue;
        }
        if (!force_accept and before_text >= 90 and after_text < 85 and after_encoded < 80 and after_nat <= before_nat) {
            allocator.free(next);
            continue;
        }
        // Printable compact identifiers (tokens, keys, codes) that get worse → stop peeling.
        if (!force_accept and isMostlyPrintableAscii(trimmed) and after_text + 10 < before_text and after_encoded < 70) {
            allocator.free(next);
            continue;
        }
        // Pure hex words (abcdef) must not be base16-peeled into binary.
        if (step_type == .base16 and before_nat >= 75 and after_text < 70 and after_encoded < 60) {
            allocator.free(next);
            continue;
        }
        // Never base64-peel spaced natural language.
        if ((step_type == .base64 or step_type == .base64url) and hasWordBoundary(trimmed) and before_nat >= 70) {
            allocator.free(next);
            continue;
        }
        // Classical transforms must not run on low-quality / binary blobs.
        // After peeling base64(xor(...)) the payload may still be "printable-ish"
        // but letter ratio / English is poor — do not invent ROT layers.
        if (step_type == .rot13 or step_type == .rot47 or step_type == .atbash or
            step_type == .rot5 or step_type == .keyboard_shift)
        {
            var letters: usize = 0;
            for (trimmed) |c| {
                if ((c >= 'A' and c <= 'Z') or (c >= 'a' and c <= 'z')) letters += 1;
            }
            const letter_pct: i32 = if (trimmed.len == 0) 0 else @intCast(letters * 100 / trimmed.len);
            if (before_text < 80 or letter_pct < 55) {
                allocator.free(next);
                continue;
            }
            if (eng_gain < 6 and after_nat <= before_nat) {
                allocator.free(next);
                continue;
            }
        }
        // Base64 alphabet overlaps base32; don't force a base32 peel of good base64.
        if (step_type == .base32 and base64Confidence(trimmed) >= 64 and after_nat < 85) {
            allocator.free(next);
            continue;
        }
        // Weak unpadded base64 on already-good compact text: only peel if the
        // result is clearly better natural language (e.g. SGVsbG8 -> Hello).
        // Also peel when input is not natural but base64 confidence is solid
        // and output is morse/other remaining encodings (after_encoded high).
        if ((step_type == .base64 or step_type == .base64url) and
            base64Confidence(trimmed) < 72 and
            before_nat >= 70 and
            !hasWordBoundary(trimmed))
        {
            const improved = after_nat >= before_nat + 8 or
                (hasWordBoundary(next) and after_nat >= 70) or
                (after_nat >= 70 and englishLetterScore(next) > englishLetterScore(trimmed) + 6) or
                (after_encoded >= 75);
            if (!improved) {
                allocator.free(next);
                continue;
            }
        }
        // Strong compact base64: allow binary payload peels via force_accept above.
        if (!force_accept and (step_type == .base64 or step_type == .base64url) and base64Confidence(trimmed) >= 72) {
            if (after_nat + 5 < before_nat and after_encoded < 60) {
                allocator.free(next);
                continue;
            }
        }
        // ROT13 only when naturalness/english improve. Compact base64 wins over ROT13.
        if (step_type == .rot13) {
            if (!hasWordBoundary(trimmed) and
                (base64Confidence(trimmed) >= 64 or base64UrlConfidence(trimmed) >= 64))
            {
                allocator.free(next);
                continue;
            }
            // Require clear english gain; "Uryyb Fzneg Qrpbqr" -> Hello... qualifies.
            if (englishLetterScore(next) <= englishLetterScore(trimmed) + 6) {
                allocator.free(next);
                continue;
            }
            if (after_nat < 70 and after_nat < before_nat + 5) {
                allocator.free(next);
                continue;
            }
        }
        // Classical letter maps: require english improvement; don't block solely on before_nat
        // (SVOOL/Lxfop… can score high letter% after the naturalness heuristic).
        if (step_type == .rot47 or step_type == .atbash or step_type == .rot5 or step_type == .keyboard_shift) {
            const before_avg: i32 = if (trimmed.len == 0) 0 else @divTrunc(englishLetterScore(trimmed), @as(i32, @intCast(trimmed.len)));
            if (before_avg >= 4 and before_nat >= 85 and hasWordBoundary(trimmed)) {
                allocator.free(next);
                continue;
            }
            if (eng_gain <= 4) {
                allocator.free(next);
                continue;
            }
        }
        // Keyed classical ciphers: only with key; rail_fence key must be numeric rails.
        if (step_type == .vigenere or step_type == .rail_fence) {
            if (key.len == 0) {
                allocator.free(next);
                continue;
            }
            if (step_type == .rail_fence and !isNumericKey(key)) {
                allocator.free(next);
                continue;
            }
            const before_avg: i32 = if (trimmed.len == 0) 0 else @divTrunc(englishLetterScore(trimmed), @as(i32, @intCast(trimmed.len)));
            const after_avg: i32 = if (next.len == 0) 0 else @divTrunc(englishLetterScore(next), @as(i32, @intCast(next.len)));
            // Real English plaintext — do not re-peel AEAD output with shared key.
            // Rail fence keeps letter multiset so eng_gain≈0; force_accept still peels.
            if (!force_accept and before_avg >= 4 and before_nat >= 85 and eng_gain <= 0) {
                allocator.free(next);
                continue;
            }
            // Free peel path when not force-accepted.
            if (!force_accept) {
                if (step_type == .vigenere and eng_gain < 8 and after_avg <= before_avg) {
                    allocator.free(next);
                    continue;
                }
                if (step_type == .rail_fence and after_text < 90) {
                    allocator.free(next);
                    continue;
                }
            }
        }
        // Prefer base64 over base62/base45 when both decode but base64 is strong.
        if ((step_type == .base62 or step_type == .base45) and base64Confidence(trimmed) >= 72 and after_nat < 90 and !force_base62) {
            allocator.free(next);
            continue;
        }
        // Never let classical letter maps steal clear base16/base64/base32 input.
        // Skip this guard when the buffer has spaces — base64Confidence ignores
        // whitespace and would false-positive on "Uryyb Fzneg Qrpbqr".
        // Also skip for force-accepted keyed classical peels.
        if (!force_accept and !hasWordBoundary(trimmed) and
            (step_type == .keyboard_shift or step_type == .atbash or step_type == .rot13 or
                step_type == .rot47 or step_type == .rot5 or step_type == .vigenere or step_type == .rail_fence) and
            (base16Confidence(trimmed) >= 80 or base64Confidence(trimmed) >= 64 or base32Confidence(trimmed) >= 60))
        {
            allocator.free(next);
            continue;
        }
        // URL-encode must not steal Base45 (both use '%'); require real %HH density
        // and improvement — raw Base45 often contains a lone '%'.
        if (step_type == .url_encode) {
            const pct = countPattern(trimmed, "%");
            if (pct == 0 or (pct == 1 and extra.base45Confidence(trimmed) >= 50 and after_nat < 85)) {
                allocator.free(next);
                continue;
            }
            if (after_nat < before_nat + 5 and after_text <= before_text) {
                allocator.free(next);
                continue;
            }
        }
        // Atbash: modest english gain is enough (SVOOL→HELLO is +9).
        if (step_type == .atbash and !force_accept) {
            if (englishLetterScore(next) <= englishLetterScore(trimmed) + 4) {
                allocator.free(next);
                continue;
            }
        }
        // Base62 free peel: mixed alnum; accept printable decode that is not worse.
        if (step_type == .base62 and !force_base62) {
            if (extra.base62Confidence(trimmed) < 55) {
                allocator.free(next);
                continue;
            }
            const improved = after_nat + 2 >= before_nat or eng_gain >= 0 or after_encoded >= 60 or after_text >= 90;
            if (!improved) {
                allocator.free(next);
                continue;
            }
        }

        var score: i32 = confidence * 4 + after_text + after_nat * 3 - after_encoded;
        if (next.len < trimmed.len) score += 20;
        if (next.len > trimmed.len * 4) score -= 50;
        if (after_encoded >= 60) score += 25;
        if (after_nat >= 80 and after_encoded < 60) score += 90;
        if (after_nat >= 70 and after_encoded < 40) score += 40;
        if (after_nat < 40) score -= 80;
        if (step_type == .base64 and base64Confidence(trimmed) >= 72) score += 40;
        if (step_type == .reverse and key.len > 0) score += 60;
        if (step_type == .xor and key.len > 0) {
            // Reject low-quality XOR peels (wrong orientation without reverse).
            if (after_text < 80 and after_nat < 75 and
                !(std.mem.startsWith(u8, next, "sk-pub-") or std.mem.startsWith(u8, next, "sk-")))
            {
                allocator.free(next);
                continue;
            }
            score += 55;
            if (after_nat >= 80) score += 40;
            if (std.mem.startsWith(u8, next, "sk-pub-") or std.mem.startsWith(u8, next, "sk-")) score += 80;
        }
        if (step_type == .base64 and base64Confidence(trimmed) >= 64) score += 35;
        if (step_type == .base32) score -= 15;
        if (after_nat > before_nat) score += @as(i32, @intCast(after_nat - before_nat)) * 2;
        if (after_nat < before_nat) score -= @as(i32, @intCast(before_nat - after_nat)) * 3;
        if (after_nat >= 70 and hasWordBoundary(next) and !hasWordBoundary(trimmed)) score += 50;
        if (step_type == .rot13 and after_nat >= 80) score += 60;
        if (step_type == .rot13 and englishLetterScore(next) > englishLetterScore(trimmed) + 20) score += 50;
        if (step_type == .atbash and englishLetterScore(next) > englishLetterScore(trimmed) + 8) score += 40;
        if (force_base62) score += 120;
        if (force_vig) score += 150;
        if (force_rail) score += 150;
        if (step_type == .base62 and after_text >= 85) score += 50;
        if (step_type == .vigenere and key.len > 0 and after_text >= 85) score += 80;
        if (step_type == .rail_fence and key.len > 0 and after_text >= 85) score += 80;

        // Combined reverse+xor is a decisive unlock — huge score.
        if (second_step == .xor and step_type == .reverse) score += 200;

        if (score > best_score) {
            if (best) |old| allocator.free(old.output);
            best = .{ .step_type = step_type, .second_step = second_step, .output = next };
            best_score = score;
        } else {
            allocator.free(next);
        }
    }

    return best;
}

fn hasNoDisallowedControls(data: []const u8) bool {
    for (data) |c| {
        if (c < 32 and c != '\n' and c != '\r' and c != '\t') return false;
        if (c == 127) return false;
    }
    return true;
}

fn tryXorUnlock(allocator: std.mem.Allocator, data: []const u8, key: []const u8) !?[]u8 {
    const next = text_xf.xorBytes(allocator, data, key) catch return null;
    const ok = hasNoDisallowedControls(next) and isMostlyPrintableAscii(next) and
        (textQuality(next) >= 80 or isCompactTokenBody(next));
    if (ok) return next;
    allocator.free(next);
    return null;
}

fn xorUnlockScore(data: []const u8) i32 {
    var score: i32 = textQuality(data) + textNaturalness(data) * 2;
    if (std.mem.startsWith(u8, data, "sk-pub-") or std.mem.startsWith(u8, data, "sk-")) score += 120;
    if (hasWordBoundary(data)) score += 20;
    if (isCompactTokenBody(data)) score += 25;
    return score;
}

/// Decode one outer hard layer only when the decoded result strongly signals
/// another supported layer. This prevents readable plaintext from being
/// repeatedly interpreted as Base64/Base32/Base16.
fn tryDecodeNestedHardLayer(allocator: std.mem.Allocator, data: []const u8) !?NestedHardLayer {
    const candidates = [_]StepType{ .base16, .base64, .base64url, .base32, .url_encode, .zlib_base64 };
    for (candidates) |step| {
        const confidence = featureConfidence(step, data, "");
        const minimum: i32 = switch (step) {
            .base58, .base62, .base85 => 55,
            else => 70,
        };
        if (confidence < minimum) continue;
        const next = reverseStep(allocator, .{ .step_type = step }, data) catch continue;
        const remaining = bestHardEncodedConfidence(next, "");
        const classical = rot13Confidence(next);
        const padded_transport = std.mem.indexOfScalar(u8, data, '=') != null or
            step == .url_encode;
        const readable_nested = isMostlyPrintableAscii(next) and
            ((padded_transport and next.len >= 8) or
                (textNaturalness(next) >= 45 and (step == .base32 or step == .base16 or
                    step == .base58 or step == .base62 or step == .base85)));
        const nested = remaining >= 70 or urlEncodeConfidence(next) >= 70 or
            (classical >= 55 and hasWordBoundary(next)) or readable_nested;
        if (nested) return .{ .step = step, .output = next };
        allocator.free(next);
    }
    return null;
}

fn hasWordBoundary(data: []const u8) bool {
    for (data) |c| {
        if (c == ' ' or c == '\t' or c == '\n' or c == '\r') return true;
    }
    return false;
}

fn isNumericKey(key: []const u8) bool {
    if (key.len == 0) return false;
    for (key) |c| {
        if (c < '0' or c > '9') return false;
    }
    return true;
}

/// Crude English bigram score for rail-fence orientation checks.
fn englishBigramScore(data: []const u8) i32 {
    const pairs = [_][]const u8{ "TH", "HE", "IN", "ER", "AN", "RE", "ED", "ON", "ES", "ST", "EN", "AT", "TO", "NT", "HA", "ND", "OU", "EA", "NG", "AS", "OR", "TI", "IS", "ET", "IT", "AR", "TE", "SE", "HI", "OF", "VE", "CO", "DE", "RA", "IO", "LE", "DI", "SC", "OV" };
    var score: i32 = 0;
    if (data.len < 2) return 0;
    var i: usize = 0;
    while (i + 1 < data.len) : (i += 1) {
        var buf: [2]u8 = .{ data[i], data[i + 1] };
        // uppercase for compare
        if (buf[0] >= 'a' and buf[0] <= 'z') buf[0] -= 32;
        if (buf[1] >= 'a' and buf[1] <= 'z') buf[1] -= 32;
        for (pairs) |p| {
            if (buf[0] == p[0] and buf[1] == p[1]) {
                score += 3;
                break;
            }
        }
    }
    return score;
}

/// Encoding confidence excluding ROT13 (which fires on most Latin text).
fn bestHardEncodedConfidence(data: []const u8, key: []const u8) i32 {
    var best: i32 = 0;
    for (auto_decode_order) |step_type| {
        // Classical letter transforms fire on almost any Latin text — exclude from stop checks.
        if (step_type == .rot13 or step_type == .rot47 or step_type == .rot5 or
            step_type == .atbash or step_type == .keyboard_shift or
            step_type == .vigenere or step_type == .rail_fence) continue;
        best = @max(best, featureConfidence(step_type, data, key));
    }
    return best;
}

/// How much the buffer looks like readable natural text (not just printable).
fn textNaturalness(data: []const u8) i32 {
    if (data.len == 0) return 0;
    var letters: usize = 0;
    var spaces: usize = 0;
    var digits: usize = 0;
    var punct: usize = 0;
    var controls: usize = 0;
    for (data) |c| {
        if ((c >= 'A' and c <= 'Z') or (c >= 'a' and c <= 'z')) {
            letters += 1;
        } else if (c == ' ' or c == '\t' or c == '\n' or c == '\r') {
            spaces += 1;
        } else if (c >= '0' and c <= '9') {
            digits += 1;
        } else if (c >= 32 and c <= 126) {
            punct += 1;
        } else {
            controls += 1;
        }
    }
    if (controls * 100 / data.len > 5) return 15;
    const letter_pct: i32 = @intCast(letters * 100 / data.len);
    const punct_pct: i32 = @intCast(punct * 100 / data.len);
    const space_pct: i32 = @intCast(spaces * 100 / data.len);
    var score: i32 = letter_pct;
    if (space_pct > 0 and space_pct <= 30) score += 12;
    if (punct_pct > 25) score -= punct_pct;
    if (punct_pct > 40) score -= 30;

    // English-ish letter frequency / vowel presence. Random cipher alphabets
    // (SVOOL, LxfopvEfRnhr) score much lower than Password/Hello/NestedOK.
    const eng = englishLetterScore(data);
    const eng_avg: i32 = if (data.len == 0) 0 else @divTrunc(eng, @as(i32, @intCast(data.len)));
    var vowels: usize = 0;
    for (data) |c| {
        const lc: u8 = if (c >= 'A' and c <= 'Z') c + 32 else c;
        if (lc == 'a' or lc == 'e' or lc == 'i' or lc == 'o' or lc == 'u') vowels += 1;
    }
    const vowel_pct: i32 = if (letters == 0) 0 else @intCast(vowels * 100 / letters);
    if (letters >= 4) {
        if (eng_avg >= 4 and vowel_pct >= 20 and vowel_pct <= 55) {
            score += 12;
        } else if (eng_avg <= 2 or vowel_pct < 12 or vowel_pct > 70) {
            score -= 28;
        } else {
            score -= 10;
        }
    }

    // Compact all-letter tokens only get a bonus when english-like.
    if (letters == data.len and data.len >= 4 and data.len <= 24 and eng_avg >= 3 and vowel_pct >= 15) {
        score += 10;
    }
    // Mixed-case / digit alnum blobs without spaces look encoded.
    if (spaces == 0 and letters + digits == data.len and data.len >= 6) {
        var upper: usize = 0;
        var lower: usize = 0;
        for (data) |c| {
            if (c >= 'A' and c <= 'Z') upper += 1;
            if (c >= 'a' and c <= 'z') lower += 1;
        }
        if (digits > 0) score -= 12;
        if (upper > 0 and lower > 0) score -= 10;
    }
    if (score < 0) return 0;
    if (score > 100) return 100;
    return score;
}

fn buildAutoDecodeDescription(allocator: std.mem.Allocator, steps: []const StepType) ![]u8 {
    var buf: std.Io.Writer.Allocating = .init(allocator);
    const w = &buf.writer;
    if (steps.len == 0) {
        try w.writeAll("AI decode: no additional decoding");
        return buf.toOwnedSlice();
    }

    try w.writeAll("AI decode: ");
    for (steps, 0..) |step_type, i| {
        if (i > 0) try w.writeAll(" -> ");
        try w.writeAll("undo ");
        try w.writeAll(step_type.name());
    }
    return buf.toOwnedSlice();
}

fn bestEncodedConfidence(data: []const u8, key: []const u8) i32 {
    var best: i32 = 0;
    for (auto_decode_order) |step_type| {
        best = @max(best, featureConfidence(step_type, data, key));
    }
    return best;
}

fn featureConfidence(step_type: StepType, data_raw: []const u8, key: []const u8) i32 {
    const data = std.mem.trim(u8, data_raw, " \t\r\n");
    if (data.len == 0) return 0;

    return switch (step_type) {
        .base16 => base16Confidence(data),
        .base32 => base32Confidence(data),
        .base58 => base58Confidence(data),
        .base64 => base64Confidence(data),
        .base64url => base64UrlConfidence(data),
        .base85 => base85Confidence(data),
        .base45 => extra.base45Confidence(data),
        .base62 => extra.base62Confidence(data),
        .aes_128_gcm => symmetricConfidence(data, key, 12 + 16 + 1),
        .aes_256_gcm => symmetricConfidence(data, key, 12 + 16 + 1),
        .chacha20_poly1305 => symmetricConfidence(data, key, 12 + 16 + 1),
        .xchacha20_poly1305 => symmetricConfidence(data, key, 24 + 16 + 1),
        .xsalsa20_poly1305 => symmetricConfidence(data, key, 24 + 16 + 1),
        .aes_256_cbc => opensslCbcConfidence(data),
        .sm4_cbc => symmetricConfidence(data, key, 16 + 16),
        .rot13 => rot13Confidence(data),
        .rot47 => ctf.rot47Confidence(data),
        .rot5 => rot5Confidence(data),
        // XOR on non-reversed payload is usually garbage; still allow when key present,
        // but scoring requires high-quality plaintext (see below).
        .xor => if (key.len > 0) 72 else 0,
        // Reverse looks like no progress on its own — its value only appears
        // one step later (the classic xor->reverse->base64 seal). The beam
        // search explores that lookahead, so keep it a live candidate with a
        // low prior instead of excluding it outright.
        .reverse => 40,
        .url_encode => urlEncodeConfidence(data),
        .emoji_text => if (emoji.looksLike(data)) 94 else 0,
        .ecoji => if (gm_ecoji.looksLikeEcoji(data)) 96 else 0,
        .quoted_printable => extra.quotedPrintableConfidence(data),
        .uuencode => extra.uuConfidence(data),
        .zlib_base64 => extra.zlibBase64Confidence(data),
        .morse => ctf.morseConfidence(data),
        .atbash => ctf.atbashConfidence(data),
        .bacon => ctf.baconConfidence(data),
        .vigenere => if (key.len > 0) 80 else 0,
        .keyboard_shift => keyboardShiftConfidence(data),
        .rail_fence => if (key.len > 0) 78 else 0,
        .zero_width => ctf.zeroWidthConfidence(data),
        .zuc => symmetricConfidence(data, key, 16 + 1),
        .sm2 => if (key.len >= 64 and base64Confidence(data) > 0) 70 else 0,
        .js_hex_escape => if (countPattern(data, "\\x") > 0) 96 else 0,
        .js_unicode_escape => if (countPattern(data, "\\u") > 0) 98 else 0,
        .js_binary_string => binaryStringConfidence(data),
        .js_jjencode => if (std.mem.indexOf(u8, data, "$=~[];") != null and
            std.mem.indexOf(u8, data, "String.fromCharCode") != null) 98 else 0,
        .js_aaencode => if (std.mem.indexOf(u8, data, "aaencode:") != null) 98 else 0,
        .js_jsfuck => jsfuckConfidence(data),
        .js_eval_wrap => if (std.mem.startsWith(u8, data, "eval(\"") and std.mem.endsWith(u8, data, "\")")) 98 else 0,
        .js_constructor_wrap => if (std.mem.startsWith(u8, data, "[].constructor.constructor(\"return '") and std.mem.endsWith(u8, data, "'\")()")) 98 else 0,
        .js_base36_tostring => if (std.mem.indexOf(u8, data, ".toString(36)") != null) 98 else 0,
        .bf_text => if (bf.looksLikeBfText(data)) 96 else 0,
        .bf_emoji => if (bf.looksLikeBfEmoji(data)) 98 else 0,
        .hash_sha1, .hash_sha256, .hash_sha384, .hash_sha512, .hash_sha3_256, .hash_sha3_512, .hash_blake2b_256, .hash_blake3, .hash_md5, .hash_sm3 => 0,
    };
}

fn base64UrlConfidence(data: []const u8) i32 {
    if (data.len < 2) return 0;
    var has_url = false;
    for (data) |c| {
        if (c == '-' or c == '_') has_url = true;
        if (!((c >= 'A' and c <= 'Z') or (c >= 'a' and c <= 'z') or (c >= '0' and c <= '9') or c == '-' or c == '_' or c == '=')) return 0;
    }
    if (!has_url) return 0;
    return if (data.len >= 16) 80 else 70;
}

fn urlEncodeConfidence(data: []const u8) i32 {
    if (std.mem.indexOfScalar(u8, data, '%') == null) return 0;
    var i: usize = 0;
    var pct: usize = 0;
    while (i < data.len) {
        if (data[i] == '%') {
            if (i + 2 >= data.len) return 0;
            if (!isHex(data[i + 1]) or !isHex(data[i + 2])) return 0;
            pct += 1;
            i += 3;
        } else i += 1;
    }
    if (pct == 0) return 0;
    // A single %HH is weak (collides with Base45 punctuation); need density.
    if (pct == 1 and data.len > 6) return 55;
    return if (pct >= 2) 88 else 70;
}


fn rot13Confidence(data: []const u8) i32 {
    // Only attempt ROT13 on mostly-alphabetic printable text where ROT13
    // increases common English letter frequency.
    if (data.len < 5) return 0;
    var letters: usize = 0;
    var printable: usize = 0;
    var spaces: usize = 0;
    for (data) |c| {
        if (c >= 32 and c <= 126) printable += 1;
        if ((c >= 'A' and c <= 'Z') or (c >= 'a' and c <= 'z')) letters += 1;
        if (c == ' ' or c == '\t') spaces += 1;
    }
    if (printable * 100 / data.len < 90) return 0;
    const letter_pct = letters * 100 / data.len;
    if (letter_pct < 50 and !(spaces > 0 and letter_pct >= 35)) return 0;
    // Compact base64-looking blobs without spaces: prefer base decode first.
    if (spaces == 0 and (base64Confidence(data) >= 64 or base64UrlConfidence(data) >= 64)) return 0;

    const before = englishLetterScore(data);
    var tmp: [512]u8 = undefined;
    if (data.len > tmp.len) return 0;
    for (data, 0..) |c, i| {
        tmp[i] = switch (c) {
            'A'...'M', 'a'...'m' => c + 13,
            'N'...'Z', 'n'...'z' => c - 13,
            else => c,
        };
    }
    const after = englishLetterScore(tmp[0..data.len]);
    const decoded_nat = textNaturalness(tmp[0..data.len]);
    // Spaced ciphertext with digits/punctuation can have a small raw letter-score
    // gain even when the decoded sentence is clearly natural language.
    var digits_or_punct: usize = 0;
    for (data) |c| {
        if ((c >= '0' and c <= '9') or (c >= 32 and c <= 47) or
            (c >= 58 and c <= 64) or (c >= 91 and c <= 96) or (c >= 123 and c <= 126))
        {
            digits_or_punct += 1;
        }
    }
    // Spaced ciphertext: modest gain is enough (Uryyb… -> Hello…).
    // Compact tokens need a clearer gain to avoid ABCDEFGH-style flips.
    if (spaces > 0) {
        if (after > before + 2 and decoded_nat >= 65) return 78;
        if (digits_or_punct > 0 and after > before and decoded_nat >= 75 and hasWordBoundary(tmp[0..data.len])) return 72;
        if (after <= before + 2) return 0;
        return 78;
    }
    if (after <= before + 8) return 0;
    return 55;
}

fn englishLetterScore(data: []const u8) i32 {
    // crude ETAOIN SHRDLU style score
    var score: i32 = 0;
    for (data) |c| {
        const lc: u8 = if (c >= 'A' and c <= 'Z') c + 32 else c;
        score += switch (lc) {
            'e' => 12,
            't' => 9,
            'a' => 8,
            'o' => 7,
            'i', 'n' => 6,
            's', 'h', 'r' => 5,
            'd', 'l' => 4,
            'u', 'c', 'm' => 3,
            ' ' => 2,
            else => 0,
        };
    }
    return score;
}

fn reverseConfidence(data: []const u8) i32 {
    // Only used when a key is present (see featureConfidence). CTF triple-seal
    // intermediate after base64 may contain spaces/punct — do not reject on that.
    if (data.len < 8) return 0;
    // High naturalness English plaintext → do not reverse.
    if (textNaturalness(data) >= 85 and hasWordBoundary(data) and
        englishLetterScore(data) >= @as(i32, @intCast(data.len)) * 4)
    {
        return 0;
    }
    return 70;
}

/// reverse(data) then xor(key). Returns owned plaintext when unlock clearly improves quality.
fn tryReverseXorUnlock(allocator: std.mem.Allocator, data: []const u8, key: []const u8) !?[]u8 {
    if (key.len == 0 or data.len < 8) return null;

    // Always try reverse+xor when a key is present. Do NOT skip merely because the
    // intermediate is printable/spaced — CTF base64 peel of xor+reverse often is.
    // Only skip if input is already a compact token (already unlocked).
    if (isCompactTokenBody(data) and isMostlyPrintableAscii(data) and !hasWordBoundary(data) and
        textQuality(data) >= 80 and bestHardEncodedConfidence(data, key) < 60)
    {
        return null;
    }

    const before_text = textQuality(data);
    const before_nat = textNaturalness(data);

    const rev = try text_xf.reverseBytes(allocator, data);
    defer allocator.free(rev);
    const plain = text_xf.xorBytes(allocator, rev, key) catch return null;
    errdefer allocator.free(plain);

    if (std.mem.eql(u8, plain, data)) {
        allocator.free(plain);
        return null;
    }

    const after_text = textQuality(plain);
    const after_nat = textNaturalness(plain);
    const after_enc = bestHardEncodedConfidence(plain, key);

    // Compact alnum/hyphen body (API keys, hex ids) — success even with mid naturalness.
    const compact_token_ok = isMostlyPrintableAscii(plain) and after_text >= 70 and
        !hasWordBoundary(plain) and isCompactTokenBody(plain);

    const unlock_ok =
        compact_token_ok or
        (isMostlyPrintableAscii(plain) and after_text >= 85 and after_nat >= before_nat + 5) or
        (isTerminalPrintablePlaintext(plain) and after_text >= 80 and after_nat > before_nat) or
        (after_text >= 90 and after_nat >= 70) or
        (after_text >= before_text + 15 and after_nat >= before_nat + 10 and after_enc < 70);

    if (unlock_ok) return plain;

    allocator.free(plain);
    return null;
}

/// Compact token body: letters/digits/_/-/. dominate (API keys, hex digests).
fn isCompactTokenBody(data: []const u8) bool {
    const t = std.mem.trim(u8, data, " \t\r\n");
    if (t.len < 12) return false;
    var good: usize = 0;
    for (t) |c| {
        const ok =
            (c >= 'A' and c <= 'Z') or
            (c >= 'a' and c <= 'z') or
            (c >= '0' and c <= '9') or
            c == '_' or c == '-' or c == '.';
        if (ok) good += 1;
    }
    return good * 100 / t.len >= 90;
}

fn rot5Confidence(data: []const u8) i32 {
    if (data.len < 4) return 0;
    var digits: usize = 0;
    for (data) |c| {
        if (c >= '0' and c <= '9') digits += 1;
    }
    if (digits * 100 / data.len < 50) return 0;
    return 48;
}

fn keyboardShiftConfidence(data: []const u8) i32 {
    // Extremely weak signal — never free-auto; only selected-step / forced.
    // (Keyboard shift of hex digests produces plausible alnum and steals base16.)
    _ = data;
    return 0;
}

fn base16Confidence(data: []const u8) i32 {
    if (data.len < 4 or data.len % 2 != 0) return 0;
    for (data) |c| {
        if (!isHex(c)) return 0;
    }
    return if (data.len >= 16) 92 else 82;
}

fn base32Confidence(data: []const u8) i32 {
    if (data.len < 8 or data.len % 8 != 0) return 0;
    var padding_seen = false;
    var has_base32_digit = false;
    var has_0189 = false;
    var has_lower = false;
    var has_upper = false;
    for (data) |c| {
        if (c == '=') {
            padding_seen = true;
            continue;
        }
        if (padding_seen) return 0;
        if (c >= '2' and c <= '7') has_base32_digit = true;
        if (c == '0' or c == '1' or c == '8' or c == '9') has_0189 = true;
        if (c >= 'a' and c <= 'z') has_lower = true;
        if (c >= 'A' and c <= 'Z') has_upper = true;
        if (!((c >= 'A' and c <= 'Z') or (c >= 'a' and c <= 'z') or (c >= '2' and c <= '7'))) return 0;
    }
    // Digits 0/1/8/9 are valid base64 but not RFC4648 base32.
    if (has_0189) return 0;
    // Mixed-case alphabetic text (Password) is almost never intentional Base32.
    if (has_lower and has_upper and !has_base32_digit) return 0;
    // Pure alphabetic without 2-7 or padding is weak — prefer base64 path.
    if (!has_base32_digit and std.mem.indexOfScalar(u8, data, '=') == null) {
        if (base64Confidence(data) >= 64) return 30;
        return 45;
    }
    if (!has_base32_digit and base64Confidence(data) >= 70) return 40;
    return if (has_base32_digit or std.mem.indexOfScalar(u8, data, '=') != null) 82 else 55;
}

fn base58Confidence(data: []const u8) i32 {
    // Short inputs are admitted deliberately: "8wr" is Base58 for "hi". The old
    // length floors existed because the previous greedy selector could not undo
    // a false positive, so it refused to guess. The search verifies candidates
    // by re-encoding, so a wrong short guess is discarded rather than returned.
    if (data.len < 2) return 0;
    for (data) |c| {
        if (!isBase58(c)) return 0;
    }
    if (base16Confidence(data) >= 80) return 40;
    // Like Base62, Base58 is an unconstrained radix codec — no padding, no
    // block quantum. Keep it below the structured codecs so it cannot outbid
    // them on inputs they identify exactly; it still wins when its decode is
    // the only one that yields sensible text.
    if (data.len >= 16) return 60;
    return if (data.len >= 8) 54 else 48;
}

fn base64Confidence(data: []const u8) i32 {
    var clean_len: usize = 0;
    var padding_seen = false;
    var has_padding = false;
    var has_symbol = false;
    var padding_count: usize = 0;
    for (data) |c| {
        if (c == ' ' or c == '\t' or c == '\r' or c == '\n') continue;
        clean_len += 1;
        if (c == '=') {
            padding_seen = true;
            has_padding = true;
            padding_count += 1;
            continue;
        }
        if (padding_seen) return 0;
        if (c == '+' or c == '/' or c == '-' or c == '_') has_symbol = true;
        if (!((c >= 'A' and c <= 'Z') or (c >= 'a' and c <= 'z') or (c >= '0' and c <= '9') or c == '+' or c == '/' or c == '-' or c == '_')) return 0;
    }
    if (clean_len < 2 or clean_len % 4 == 1) return 0;
    if (has_padding and (clean_len % 4 != 0 or padding_count > 2)) return 0;
    if (has_padding) return 84;
    if (has_symbol) return 78;
    return if (clean_len >= 16) 72 else 64;
}

/// ≥95% bytes are printable ASCII (32–126) or common whitespace. Used as a
/// generic "this is already text, not a binary layer" signal — not product-specific.
fn isMostlyPrintableAscii(data: []const u8) bool {
    if (data.len == 0) return false;
    var ok: usize = 0;
    for (data) |c| {
        if ((c >= 32 and c <= 126) or c == '\n' or c == '\r' or c == '\t') ok += 1;
    }
    return ok * 100 / data.len >= 95;
}

/// Compact printable string with no remaining transport-encoding markers.
/// Stops over-decode of identifiers/tokens/IDs by structure, not product name.
fn isTerminalPrintablePlaintext(data: []const u8) bool {
    const t = std.mem.trim(u8, data, " \t\r\n");
    if (t.len < 4) return false;
    if (!isMostlyPrintableAscii(t)) return false;
    // Transport base64 markers still present → keep peeling.
    if (std.mem.indexOfScalar(u8, t, '=') != null) return false;
    if (std.mem.indexOfScalar(u8, t, '+') != null) return false;
    if (std.mem.indexOfScalar(u8, t, '/') != null) return false;
    // Compact high-alnum identifiers (keys, tokens, session ids). textQuality
    // underrates digit-heavy printable strings (returns 70), so use token body.
    if (!hasWordBoundary(t) and isCompactTokenBody(t)) return true;
    // Natural / high-quality printable text.
    return textQuality(t) >= 80;
}

fn base85Confidence(data: []const u8) i32 {
    // See base58Confidence: short candidates are allowed because the search
    // verifies by re-encoding rather than committing to a first guess.
    if (data.len < 3) return 0;
    var has_punct = false;
    for (data) |c| {
        if (!isBase85(c)) return 0;
        if (!((c >= 'A' and c <= 'Z') or (c >= 'a' and c <= 'z') or (c >= '0' and c <= '9'))) {
            has_punct = true;
        }
    }
    return if (has_punct) 66 else 46;
}

fn symmetricConfidence(data: []const u8, key: []const u8, min_raw_len: usize) i32 {
    if (key.len == 0 or base64Confidence(data) == 0) return 0;
    const approx = decodedBase64Len(data) orelse return 0;
    return if (approx >= min_raw_len) 88 else 0;
}

/// "Salted__" + 8 random salt bytes = 16 bytes whose base64 always starts
/// with "U2FsdGVkX1" — a deterministic 10-char prefix. Detection is reliable
/// even without a key, so we don't gate on key presence.
fn opensslCbcConfidence(data: []const u8) i32 {
    if (base64Confidence(data) == 0) return 0;
    if (std.mem.startsWith(u8, data, "U2FsdGVkX1")) return 99;
    return 0;
}

fn binaryStringConfidence(data: []const u8) i32 {
    var bit_count: usize = 0;
    var chunk_len: usize = 0;
    for (data) |c| {
        if (c == '0' or c == '1') {
            bit_count += 1;
            chunk_len += 1;
            if (chunk_len > 8) return 0;
        } else if (c == ' ' or c == '\n' or c == '\r' or c == '\t') {
            if (chunk_len != 0 and chunk_len != 8) return 0;
            chunk_len = 0;
        } else return 0;
    }
    if (chunk_len != 0 and chunk_len != 8) return 0;
    return if (bit_count >= 16 and bit_count % 8 == 0) 90 else 0;
}

fn jsfuckConfidence(data: []const u8) i32 {
    if (data.len < 8) return 0;
    var has_bracket = false;
    for (data) |c| {
        switch (c) {
            '[', ']', '(', ')', '!', '+', ' ' => {
                if (c == '[' or c == ']') has_bracket = true;
            },
            else => return 0,
        }
    }
    return if (has_bracket) 86 else 0;
}

fn textQuality(data: []const u8) i32 {
    if (data.len == 0) return 0;
    var printable: usize = 0;
    var controls: usize = 0;
    var high: usize = 0;
    var letters: usize = 0;
    var spaces: usize = 0;
    var punct: usize = 0;
    for (data) |c| {
        if ((c >= 32 and c <= 126) or c == '\n' or c == '\r' or c == '\t') {
            printable += 1;
            if ((c >= 'A' and c <= 'Z') or (c >= 'a' and c <= 'z')) letters += 1;
            if (c == ' ' or c == '\t' or c == '\n' or c == '\r') spaces += 1;
            if (!(c == ' ' or c == '\t' or c == '\n' or c == '\r' or
                (c >= 'A' and c <= 'Z') or (c >= 'a' and c <= 'z') or
                (c >= '0' and c <= '9'))) punct += 1;
        } else if (c < 32 or c == 127) {
            controls += 1;
        } else {
            high += 1;
        }
    }
    if (controls * 100 / data.len > 8) return 20;
    // Heavy punctuation is usually low quality — unless it is Morse-like.
    if (printable == data.len and punct * 100 / data.len > 30) {
        if (ctf.morseConfidence(data) >= 70) return 70;
        return 45;
    }
    if (printable == data.len and letters * 100 / data.len >= 50) {
        if (spaces > 0) return 96;
        return 92;
    }
    if (printable == data.len) return 70;
    if (std.unicode.utf8ValidateSlice(data)) {
        if (printable * 100 / data.len >= 70 and letters * 100 / data.len >= 40) return 90;
        if (high * 100 / data.len <= 40) return 78;
        return 55;
    }
    if (printable * 100 / data.len >= 80) return 72;
    return 25;
}

fn decodedBase64Len(data: []const u8) ?usize {
    var clean_len: usize = 0;
    var padding: usize = 0;
    var padding_seen = false;
    for (data) |c| {
        if (c == ' ' or c == '\t' or c == '\r' or c == '\n') continue;
        clean_len += 1;
        if (c == '=') {
            padding_seen = true;
            padding += 1;
        } else if (padding_seen) return null;
    }
    if (clean_len % 4 == 1) return null;
    if (padding > 0 and (clean_len % 4 != 0 or padding > 2)) return null;
    return clean_len / 4 * 3 + (clean_len % 4) * 3 / 4 - padding;
}

fn countPattern(data: []const u8, pattern: []const u8) usize {
    if (pattern.len == 0) return 0;
    var count: usize = 0;
    var rest = data;
    while (std.mem.indexOf(u8, rest, pattern)) |idx| {
        count += 1;
        rest = rest[idx + pattern.len ..];
    }
    return count;
}

fn isHex(c: u8) bool {
    return (c >= '0' and c <= '9') or (c >= 'a' and c <= 'f') or (c >= 'A' and c <= 'F');
}

fn isBase58(c: u8) bool {
    return std.mem.indexOfScalar(u8, "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz", c) != null;
}

fn isBase85(c: u8) bool {
    return std.mem.indexOfScalar(u8, "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz!#$%&()*+-;<=>?@^_`{|}~", c) != null;
}

// ═══════════════════════════════════════════════════════════════════
//  Tests
// ═══════════════════════════════════════════════════════════════════

test "single base64 pipeline" {
    const allocator = std.testing.allocator;
    const steps = [_]PipelineStep{.{ .step_type = .base64 }};

    const result = try executePipeline(allocator, "Hello, World!", &steps);
    defer allocator.free(result.ciphertext);
    defer allocator.free(result.description);

    try std.testing.expectEqualStrings("SGVsbG8sIFdvcmxkIQ==", result.ciphertext);

    // Reverse
    const reversed = try executeReversePipeline(allocator, result.ciphertext, &steps);
    defer allocator.free(reversed.ciphertext);
    defer allocator.free(reversed.description);

    try std.testing.expectEqualStrings("Hello, World!", reversed.ciphertext);
}

test "nested base encoding pipeline (base64 -> base16)" {
    const allocator = std.testing.allocator;
    const steps = [_]PipelineStep{
        .{ .step_type = .base64 },
        .{ .step_type = .base16 },
    };

    const result = try executePipeline(allocator, "Hi", &steps);
    defer allocator.free(result.ciphertext);
    defer allocator.free(result.description);

    // Reverse should recover original
    const reversed = try executeReversePipeline(allocator, result.ciphertext, &steps);
    defer allocator.free(reversed.ciphertext);
    defer allocator.free(reversed.description);

    try std.testing.expectEqualStrings("Hi", reversed.ciphertext);
}

test "AES pipeline with base64 wrapping" {
    const allocator = std.testing.allocator;
    const steps = [_]PipelineStep{
        .{ .step_type = .aes_256_gcm, .key = "my-test-key" },
    };

    const result = try executePipeline(allocator, "Secret message", &steps);
    defer allocator.free(result.ciphertext);
    defer allocator.free(result.description);

    const reversed = try executeReversePipeline(allocator, result.ciphertext, &steps);
    defer allocator.free(reversed.ciphertext);
    defer allocator.free(reversed.description);

    try std.testing.expectEqualStrings("Secret message", reversed.ciphertext);
}

test "nested pipeline: base64 -> AES -> base58" {
    const allocator = std.testing.allocator;
    const steps = [_]PipelineStep{
        .{ .step_type = .base64 },
        .{ .step_type = .aes_256_gcm, .key = "test-key-123" },
        .{ .step_type = .base58 },
    };

    const result = try executePipeline(allocator, "Multi-layer encryption!", &steps);
    defer allocator.free(result.ciphertext);
    defer allocator.free(result.description);

    const reversed = try executeReversePipeline(allocator, result.ciphertext, &steps);
    defer allocator.free(reversed.ciphertext);
    defer allocator.free(reversed.description);

    try std.testing.expectEqualStrings("Multi-layer encryption!", reversed.ciphertext);
}

test "hash step is not reversible" {
    const allocator = std.testing.allocator;
    const steps = [_]PipelineStep{
        .{ .step_type = .hash_sha256 },
    };

    const result = try executePipeline(allocator, "hello", &steps);
    defer allocator.free(result.ciphertext);
    defer allocator.free(result.description);

    // Should fail to reverse
    const err = executeReversePipeline(allocator, result.ciphertext, &steps);
    try std.testing.expectError(error.IrreversibleStep, err);
}

test "pipeline description" {
    const allocator = std.testing.allocator;
    const steps = [_]PipelineStep{
        .{ .step_type = .base64 },
        .{ .step_type = .aes_256_gcm, .key = "key" },
        .{ .step_type = .base16 },
    };

    const result = try executePipeline(allocator, "test", &steps);
    defer allocator.free(result.ciphertext);
    defer allocator.free(result.description);

    try std.testing.expectEqualStrings("Base64 -> AES-256-GCM -> Base16", result.description);
}

test "auto decode nested base encodings" {
    const allocator = std.testing.allocator;
    const steps = [_]PipelineStep{
        .{ .step_type = .base64 },
        .{ .step_type = .base16 },
    };

    const encoded = try executePipeline(allocator, "layered text", &steps);
    defer allocator.free(encoded.ciphertext);
    defer allocator.free(encoded.description);

    const decoded = try autoDecode(allocator, encoded.ciphertext, &[_]PipelineStep{}, .{});
    defer decoded.deinit(allocator);

    try std.testing.expectEqualStrings("layered text", decoded.plaintext);
    try std.testing.expectEqual(@as(usize, 2), decoded.steps.len);
}

test "auto decode honors initial selected step" {
    const allocator = std.testing.allocator;
    const steps = [_]PipelineStep{.{ .step_type = .base64 }};

    const encoded = try executePipeline(allocator, "selected step", &steps);
    defer allocator.free(encoded.ciphertext);
    defer allocator.free(encoded.description);

    const decoded = try autoDecode(allocator, encoded.ciphertext, &steps, .{});
    defer decoded.deinit(allocator);

    try std.testing.expectEqualStrings("selected step", decoded.plaintext);
    try std.testing.expectEqual(@as(usize, 1), decoded.steps.len);
}

test "auto decode leaves plain text unchanged" {
    const allocator = std.testing.allocator;
    const decoded = try autoDecode(allocator, "plain text", &[_]PipelineStep{}, .{});
    defer decoded.deinit(allocator);

    try std.testing.expectEqualStrings("plain text", decoded.plaintext);
    try std.testing.expectEqual(@as(usize, 0), decoded.steps.len);
    try std.testing.expect(!decoded.still_encoded);
}

test "auto decode accepts unpadded base64" {
    const allocator = std.testing.allocator;
    const decoded = try autoDecode(allocator, "SGVsbG8", &[_]PipelineStep{}, .{});
    defer decoded.deinit(allocator);

    try std.testing.expectEqualStrings("Hello", decoded.plaintext);
    try std.testing.expectEqual(@as(usize, 1), decoded.steps.len);
}

test "auto decode base64 of printable compact text stops after one peel" {
    const allocator = std.testing.allocator;
    // Base64 of a printable identifier that itself looks base64-ish by charset.
    // Must peel exactly once; second peel would yield binary garbage.
    const cipher = "c2stUWlPQk1UZ1V3a1NKb1plTjdpcTYwWmdOUU9VWUJveEs4Z096S2s2M2pCbDVxWmtz";
    const want = "sk-QiOBMTgUwkSJoZeN7iq60ZgNQOUYBoxK8gOzKk63jBl5qZks";

    const decoded = try autoDecode(allocator, cipher, &[_]PipelineStep{}, .{ .max_depth = 8 });
    defer decoded.deinit(allocator);

    try std.testing.expectEqualStrings(want, decoded.plaintext);
    try std.testing.expectEqual(@as(usize, 1), decoded.steps.len);
    try std.testing.expectEqual(StepType.base64, decoded.steps[0]);
    try std.testing.expect(!decoded.still_encoded);
}

test "auto decode does not re-peel already-printable compact text" {
    const allocator = std.testing.allocator;
    // Any compact printable string (not just keys) must not be double-base64-peeled.
    const samples = [_][]const u8{
        "sk-QiOBMTgUwkSJoZeN7iq60ZgNQOUYBoxK8gOzKk63jBl5qZks",
        "password1234567890abcdef",
        "MyApp-Config-Token-XYZ-2024",
        "user_session_a1b2c3d4e5f6",
    };
    for (samples) |s| {
        const decoded = try autoDecode(allocator, s, &[_]PipelineStep{}, .{ .max_depth = 8 });
        defer decoded.deinit(allocator);
        try std.testing.expectEqualStrings(s, decoded.plaintext);
        try std.testing.expectEqual(@as(usize, 0), decoded.steps.len);
        try std.testing.expect(!decoded.still_encoded);
    }
}

test "auto decode base64 of plain word still works" {
    const allocator = std.testing.allocator;
    // SGVsbG8= → Hello (single peel, stops)
    const decoded = try autoDecode(allocator, "SGVsbG8=", &[_]PipelineStep{}, .{ .max_depth = 8 });
    defer decoded.deinit(allocator);
    try std.testing.expectEqualStrings("Hello", decoded.plaintext);
    try std.testing.expectEqual(@as(usize, 1), decoded.steps.len);
}

fn expectSingleStepRoundTrip(allocator: std.mem.Allocator, step: PipelineStep, plaintext: []const u8) !void {
    const steps = [_]PipelineStep{step};
    const encoded = try executePipeline(allocator, plaintext, &steps);
    defer allocator.free(encoded.ciphertext);
    defer allocator.free(encoded.description);

    const decoded = try executeReversePipeline(allocator, encoded.ciphertext, &steps);
    defer allocator.free(decoded.ciphertext);
    defer allocator.free(decoded.description);

    try std.testing.expectEqualStrings(plaintext, decoded.ciphertext);
}

fn expectSmartDecodeWithSelectedStep(allocator: std.mem.Allocator, step: PipelineStep, plaintext: []const u8) !void {
    const steps = [_]PipelineStep{step};
    const encoded = try executePipeline(allocator, plaintext, &steps);
    defer allocator.free(encoded.ciphertext);
    defer allocator.free(encoded.description);

    const decoded = try autoDecode(allocator, encoded.ciphertext, &steps, .{
        .key = step.key,
        .max_depth = 4,
    });
    defer decoded.deinit(allocator);

    try std.testing.expectEqualStrings(plaintext, decoded.plaintext);
    try std.testing.expectEqual(@as(usize, 1), decoded.steps.len);
    try std.testing.expectEqual(step.step_type, decoded.steps[0]);
}

fn expectSmartAutoDecodeSingleStep(allocator: std.mem.Allocator, step: PipelineStep, plaintext: []const u8) !void {
    const steps = [_]PipelineStep{step};
    const encoded = try executePipeline(allocator, plaintext, &steps);
    defer allocator.free(encoded.ciphertext);
    defer allocator.free(encoded.description);

    const decoded = try autoDecode(allocator, encoded.ciphertext, &[_]PipelineStep{}, .{
        .key = step.key,
        .max_depth = 4,
    });
    defer decoded.deinit(allocator);

    try std.testing.expectEqualStrings(plaintext, decoded.plaintext);
    try std.testing.expect(decoded.steps.len >= 1);
    try std.testing.expectEqual(step.step_type, decoded.steps[0]);
}

test "all reversible single-step algorithms round-trip" {
    const allocator = std.testing.allocator;

    const no_key_steps = [_]StepType{
        .base16,
        .base32,
        .base58,
        .base64,
        .base85,
        .js_hex_escape,
        .js_unicode_escape,
        .js_binary_string,
        .js_jjencode,
        .js_aaencode,
        .js_jsfuck,
        .js_eval_wrap,
        .js_constructor_wrap,
        .js_base36_tostring,
        .bf_text,
        .bf_emoji,
    };
    const ascii_samples = [_][]const u8{ "A", "Hi", "Hello!" };

    for (no_key_steps) |step_type| {
        for (ascii_samples) |sample| {
            try expectSingleStepRoundTrip(allocator, .{ .step_type = step_type }, sample);
        }
    }

    const key_steps = [_]StepType{
        .aes_256_gcm,
        .chacha20_poly1305,
        .xchacha20_poly1305,
        .aes_256_cbc,
    .sm4_cbc,
    };
    const utf8_samples = [_][]const u8{ "A", "Hello, VeilText!", "你好，VeilText" };

    for (key_steps) |step_type| {
        for (utf8_samples) |sample| {
            try expectSingleStepRoundTrip(allocator, .{
                .step_type = step_type,
                .key = "test-key-123",
            }, sample);
        }
    }
}

test "AI decode with selected step handles all reversible single-step algorithms" {
    const allocator = std.testing.allocator;

    const no_key_steps = [_]StepType{
        .base16,
        .base32,
        .base58,
        .base64,
        .base85,
        .js_hex_escape,
        .js_unicode_escape,
        .js_binary_string,
        .js_jjencode,
        .js_aaencode,
        .js_jsfuck,
        .js_eval_wrap,
        .js_constructor_wrap,
        .js_base36_tostring,
        .bf_text,
        .bf_emoji,
    };

    for (no_key_steps) |step_type| {
        try expectSmartDecodeWithSelectedStep(allocator, .{ .step_type = step_type }, "AI decode selected step");
    }

    const key_steps = [_]StepType{
        .aes_256_gcm,
        .chacha20_poly1305,
        .xchacha20_poly1305,
        .aes_256_cbc,
    .sm4_cbc,
    };

    for (key_steps) |step_type| {
        try expectSmartDecodeWithSelectedStep(allocator, .{
            .step_type = step_type,
            .key = "test-key-123",
        }, "AI decode selected step");
    }
}

test "AI auto decode detects all symmetric encryption algorithms" {
    const allocator = std.testing.allocator;
    const key_steps = [_]StepType{
        .aes_256_gcm,
        .chacha20_poly1305,
        .xchacha20_poly1305,
        .aes_256_cbc,
    .sm4_cbc,
    };

    for (key_steps) |step_type| {
        try expectSmartAutoDecodeSingleStep(allocator, .{
            .step_type = step_type,
            .key = "test-key-123",
        }, "AI auto decrypts symmetric algorithms");
    }
}

