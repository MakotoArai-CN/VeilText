const std = @import("std");
const builtin = @import("builtin");
const base = @import("crypto/base.zig");
const hash = @import("crypto/hash.zig");
const jsob = @import("crypto/jsobfuscation.zig");
const bf = @import("crypto/brainfuck.zig");
const text_xf = @import("crypto/text.zig");
const emoji = @import("crypto/emoji.zig");
const sm3 = @import("crypto/sm3.zig");
const engine = @import("crypto/engine.zig");
const gm_ecoji = @import("crypto/gm_ecoji.zig");
const extra = @import("crypto/extra_codecs.zig");
const ctf = @import("crypto/ctf_text.zig");
const wasm_rng = @import("crypto/wasm_rng.zig");

const allocator = std.heap.page_allocator;

const Mode = enum(u32) {
    encode = 0,
    decode = 1,
};

const WasmError = error{
    InvalidInput,
    UnknownAlgorithm,
    InvalidMode,
    MissingKey,
};

var last_result: ?[]u8 = null;
var last_error: u32 = 0;
var last_meta: ?[]u8 = null;

const supported_algorithms =
    \\0 base16
    \\1 base32
    \\2 base58
    \\3 base64
    \\4 base85
    \\5 base64url
    \\6 base45
    \\7 base62
    \\10 sm4_cbc
    \\11 zuc
    \\12 aes_128_gcm
    \\13 aes_256_gcm
    \\14 chacha20_poly1305
    \\15 xchacha20_poly1305
    \\16 xsalsa20_poly1305
    \\17 aes_256_cbc
    \\19 sha1
    \\20 sha256
    \\21 sha512
    \\22 blake3
    \\23 md5
    \\24 sha384
    \\25 sha3_256
    \\26 sha3_512
    \\27 blake2b_256
    \\28 sm3
    \\30 rot13
    \\31 url_encode
    \\32 xor
    \\33 emoji_text
    \\34 ecoji
    \\35 rot47
    \\36 rot5
    \\37 quoted_printable
    \\38 uuencode
    \\39 zlib_base64
    \\50 morse
    \\51 atbash
    \\52 bacon
    \\53 vigenere
    \\54 keyboard_shift
    \\55 rail_fence
    \\56 zero_width
    \\57 reverse
    \\40 js_hex_escape
    \\41 js_unicode_escape
    \\42 js_binary_string
    \\43 js_jjencode
    \\44 js_aaencode
    \\45 js_jsfuck
    \\46 js_eval_wrap
    \\47 js_constructor_wrap
    \\48 js_base36_tostring
    \\60 bf_text
    \\61 bf_emoji
;

export fn veiltext_wasm_abi_version() u32 {
    return 3;
}

/// Fill host CSPRNG bytes into the wasm entropy pool (call before keyed AEAD).
export fn veiltext_seed_random(ptr: usize, len: usize) u32 {
    if (len == 0 or ptr == 0) return 0;
    const src = @as([*]const u8, @ptrFromInt(ptr))[0..len];
    wasm_rng.seed(src);
    return 1;
}

export fn veiltext_supported_algorithms_ptr() usize {
    return @intFromPtr(supported_algorithms.ptr);
}

export fn veiltext_supported_algorithms_len() usize {
    return supported_algorithms.len;
}

export fn veiltext_alloc(len: usize) usize {
    if (len == 0) return 0;
    const buf = allocator.alloc(u8, len) catch return 0;
    return @intFromPtr(buf.ptr);
}

export fn veiltext_free(ptr: usize, len: usize) void {
    if (ptr == 0 or len == 0) return;
    const buf = @as([*]u8, @ptrFromInt(ptr))[0..len];
    allocator.free(buf);
}

export fn veiltext_clear_result() void {
    clearResult();
    clearMeta();
    last_error = 0;
}

export fn veiltext_result_ptr() usize {
    // Empty Zig slices may have a dangling/non-wasm pointer; expose 0 for len==0.
    if (last_result) |result| {
        if (result.len == 0) return 0;
        return @intFromPtr(result.ptr);
    }
    return 0;
}

export fn veiltext_result_len() usize {
    if (last_result) |result| return result.len;
    return 0;
}

export fn veiltext_meta_ptr() usize {
    if (last_meta) |meta| {
        if (meta.len == 0) return 0;
        return @intFromPtr(meta.ptr);
    }
    return 0;
}

export fn veiltext_meta_len() usize {
    if (last_meta) |meta| return meta.len;
    return 0;
}

export fn veiltext_last_error() u32 {
    return last_error;
}

/// Transform input with an algorithm id from veiltext_supported_algorithms.
/// mode: 0 = encode, 1 = decode. Hash algorithms ignore mode.
export fn veiltext_transform(algorithm: u32, mode_raw: u32, ptr: usize, len: usize) u32 {
    return veiltext_transform_keyed(algorithm, mode_raw, ptr, len, 0, 0);
}

/// Key-aware transform. For algorithms that do not need a key, key_ptr/key_len are ignored.
export fn veiltext_transform_keyed(algorithm: u32, mode_raw: u32, ptr: usize, len: usize, key_ptr: usize, key_len: usize) u32 {
    const input = inputSlice(ptr, len) catch |err| return fail(errorCode(err));
    const key = inputSlice(key_ptr, key_len) catch |err| return fail(errorCode(err));
    const mode: Mode = switch (mode_raw) {
        0 => .encode,
        1 => .decode,
        else => return fail(3),
    };
    const result = transform(algorithm, mode, input, key) catch |err| return fail(errorCode(err));
    clearResult();
    clearMeta();
    last_result = result;
    last_error = 0;
    return 1;
}

/// Smart multi-layer decode. Optional key for keyed layers (AES/SM4/ZUC/XOR...).
/// On success, result buffer is plaintext and meta is JSON:
/// {"description":"...","attempts":N,"still_encoded":bool,"steps":["Base64",...]}
export fn veiltext_smart_decode(ptr: usize, len: usize, key_ptr: usize, key_len: usize, max_depth: u32) u32 {
    if (len == 0) {
        clearResult();
        clearMeta();
        last_result = allocator.dupe(u8, "") catch return fail(5);
        last_meta = allocator.dupe(u8, "{\"description\":\"AI decode: empty input\",\"attempts\":0,\"still_encoded\":false,\"steps\":[]}") catch return fail(5);
        last_error = 0;
        return 1;
    }

    const input = inputSlice(ptr, len) catch |err| return fail(errorCode(err));
    const key = inputSlice(key_ptr, key_len) catch |err| return fail(errorCode(err));
    const depth: usize = if (max_depth == 0) 8 else @min(@as(usize, max_depth), 12);

    const decoded = engine.autoDecode(allocator, input, &.{}, .{
        .key = key,
        .max_depth = depth,
    }) catch |err| return fail(errorCode(err));

    // Build meta JSON before transferring ownership of plaintext.
    var meta_buf: std.Io.Writer.Allocating = .init(allocator);
    defer meta_buf.deinit();
    const w = &meta_buf.writer;
    w.print("{{\"description\":", .{}) catch {};
    writeJsonString(w, decoded.description) catch {};
    w.print(",\"attempts\":{d},\"still_encoded\":{}", .{ decoded.attempts, decoded.still_encoded }) catch {};
    w.writeAll(",\"steps\":[") catch {};
    for (decoded.steps, 0..) |step, i| {
        if (i > 0) w.writeAll(",") catch {};
        writeJsonString(w, step.name()) catch {};
    }
    w.writeAll("]}") catch {};

    const meta = meta_buf.toOwnedSlice() catch {
        decoded.deinit(allocator);
        return fail(5);
    };

    clearResult();
    clearMeta();
    last_result = decoded.plaintext;
    // description/steps freed separately — ownership transfer of plaintext only
    allocator.free(decoded.description);
    allocator.free(decoded.steps);
    last_meta = meta;
    last_error = 0;
    return 1;
}

fn transform(algorithm: u32, mode: Mode, input: []const u8, key: []const u8) ![]u8 {
    return switch (algorithm) {
        0 => transformBase(.base16, mode, input),
        1 => transformBase(.base32, mode, input),
        2 => transformBase(.base58, mode, input),
        3 => transformBase(.base64, mode, input),
        4 => transformBase(.base85, mode, input),
        5 => transformBase(.base64url, mode, input),
        6 => switch (mode) {
            .encode => extra.base45Encode(allocator, input),
            .decode => extra.base45Decode(allocator, input),
        },
        7 => switch (mode) {
            .encode => extra.base62Encode(allocator, input),
            .decode => extra.base62Decode(allocator, input),
        },
        10 => tryKeyed(mode, input, key, .sm4_cbc),
        11 => tryKeyed(mode, input, key, .zuc),
        12 => tryKeyed(mode, input, key, .aes_128_gcm),
        13 => tryKeyed(mode, input, key, .aes_256_gcm),
        14 => tryKeyed(mode, input, key, .chacha20_poly1305),
        15 => tryKeyed(mode, input, key, .xchacha20_poly1305),
        16 => tryKeyed(mode, input, key, .xsalsa20_poly1305),
        17 => tryKeyed(mode, input, key, .aes_256_cbc),
        19 => hash.hashHex(allocator, .sha1, input),
        20 => hash.hashHex(allocator, .sha256, input),
        21 => hash.hashHex(allocator, .sha512, input),
        22 => hash.hashHex(allocator, .blake3, input),
        23 => hash.hashHex(allocator, .md5, input),
        24 => hash.hashHex(allocator, .sha384, input),
        25 => hash.hashHex(allocator, .sha3_256, input),
        26 => hash.hashHex(allocator, .sha3_512, input),
        27 => hash.hashHex(allocator, .blake2b_256, input),
        28 => sm3.hashHex(allocator, input),
        30 => text_xf.rot13(allocator, input),
        31 => switch (mode) {
            .encode => text_xf.urlEncode(allocator, input),
            .decode => text_xf.urlDecode(allocator, input),
        },
        // Pure XOR (compose with base64/reverse for transport). Id 57 = reverse.
        32 => blk: {
            if (key.len == 0) return WasmError.MissingKey;
            break :blk try text_xf.xorBytes(allocator, input, key);
        },
        33 => switch (mode) {
            .encode => emoji.encode(allocator, input),
            .decode => emoji.decode(allocator, input),
        },
        34 => switch (mode) {
            .encode => gm_ecoji.ecojiEncode(allocator, input),
            .decode => gm_ecoji.ecojiDecode(allocator, input),
        },
        35 => ctf.rot47(allocator, input),
        36 => ctf.rot5(allocator, input),
        37 => switch (mode) {
            .encode => extra.quotedPrintableEncode(allocator, input),
            .decode => extra.quotedPrintableDecode(allocator, input),
        },
        38 => switch (mode) {
            .encode => extra.uuEncode(allocator, input),
            .decode => extra.uuDecode(allocator, input),
        },
        39 => switch (mode) {
            .encode => extra.zlibBase64Encode(allocator, input),
            .decode => extra.zlibBase64Decode(allocator, input),
        },
        50 => switch (mode) {
            .encode => ctf.morseEncode(allocator, input),
            .decode => ctf.morseDecode(allocator, input),
        },
        51 => ctf.atbash(allocator, input),
        52 => switch (mode) {
            .encode => ctf.baconEncode(allocator, input),
            .decode => ctf.baconDecode(allocator, input),
        },
        53 => blk: {
            if (key.len == 0) return WasmError.MissingKey;
            break :blk switch (mode) {
                .encode => ctf.vigenereEncrypt(allocator, input, key),
                .decode => ctf.vigenereDecrypt(allocator, input, key),
            };
        },
        54 => switch (mode) {
            .encode => ctf.keyboardShiftEncode(allocator, input),
            .decode => ctf.keyboardShiftDecode(allocator, input),
        },
        55 => blk: {
            // rail count in key; default 3 inside implementation when empty
            break :blk switch (mode) {
                .encode => ctf.railFenceEncode(allocator, input, key),
                .decode => ctf.railFenceDecode(allocator, input, key),
            };
        },
        56 => switch (mode) {
            .encode => ctf.zeroWidthEncode(allocator, input),
            .decode => ctf.zeroWidthDecode(allocator, input),
        },
        57 => text_xf.reverseBytes(allocator, input),
        40 => transformJs(.hex_escape, mode, input),
        41 => transformJs(.unicode_escape, mode, input),
        42 => transformJs(.binary_string, mode, input),
        43 => transformJs(.jjencode, mode, input),
        44 => transformJs(.aaencode, mode, input),
        45 => transformJs(.jsfuck, mode, input),
        46 => transformJs(.eval_wrap, mode, input),
        47 => transformJs(.constructor_wrap, mode, input),
        48 => transformJs(.base36_tostring, mode, input),
        60 => switch (mode) {
            .encode => bf.encodeText(allocator, input),
            .decode => bf.decodeText(allocator, input),
        },
        61 => switch (mode) {
            .encode => bf.encodeEmoji(allocator, input),
            .decode => bf.decodeEmoji(allocator, input),
        },
        else => WasmError.UnknownAlgorithm,
    };
}

// executePipeline returns PipelineResult — need unwrap via helper below
fn transformBase(encoding: base.BaseEncoding, mode: Mode, input: []const u8) ![]u8 {
    return switch (mode) {
        .encode => base.encode(allocator, encoding, input),
        .decode => base.decode(allocator, encoding, input),
    };
}

fn transformJs(algorithm: jsob.JsAlgorithm, mode: Mode, input: []const u8) ![]u8 {
    return switch (mode) {
        .encode => jsob.encode(allocator, algorithm, input),
        .decode => jsob.decode(allocator, algorithm, input),
    };
}

fn ensureEntropy() void {
    wasm_rng.ensureReady();
}

fn inputSlice(ptr: usize, len: usize) ![]const u8 {
    if (len == 0) return "";
    if (ptr == 0) return WasmError.InvalidInput;
    return @as([*]const u8, @ptrFromInt(ptr))[0..len];
}

fn clearResult() void {
    if (last_result) |result| {
        allocator.free(result);
        last_result = null;
    }
}

fn clearMeta() void {
    if (last_meta) |meta| {
        allocator.free(meta);
        last_meta = null;
    }
}

fn fail(code: u32) u32 {
    clearResult();
    clearMeta();
    last_error = code;
    return 0;
}

fn errorCode(err: anyerror) u32 {
    return switch (err) {
        WasmError.InvalidInput => 1,
        WasmError.UnknownAlgorithm => 2,
        WasmError.InvalidMode => 3,
        WasmError.MissingKey => 6,
        error.OutOfMemory => 5,
        else => 4,
    };
}

fn writeJsonString(w: anytype, s: []const u8) !void {
    try w.writeByte('"');
    for (s) |c| {
        switch (c) {
            '"' => try w.writeAll("\\\""),
            '\\' => try w.writeAll("\\\\"),
            '\n' => try w.writeAll("\\n"),
            '\r' => try w.writeAll("\\r"),
            '\t' => try w.writeAll("\\t"),
            else => {
                if (c < 0x20) {
                    try w.print("\\u{x:0>4}", .{c});
                } else {
                    try w.writeByte(c);
                }
            },
        }
    }
    try w.writeByte('"');
}

fn tryKeyed(mode: Mode, input: []const u8, key: []const u8, step_type: engine.StepType) ![]u8 {
    if (key.len == 0) return WasmError.MissingKey;
    ensureEntropy();
    const step = engine.PipelineStep{ .step_type = step_type, .key = key };
    const result = switch (mode) {
        .encode => try engine.executePipeline(allocator, input, &.{step}),
        .decode => try engine.executeReversePipeline(allocator, input, &.{step}),
    };
    allocator.free(result.description);
    return result.ciphertext;
}

test "wasm transform base64" {
    const encoded = try transform(3, .encode, "Hello", "");
    defer allocator.free(encoded);
    try std.testing.expectEqualStrings("SGVsbG8=", encoded);

    const decoded = try transform(3, .decode, "SGVsbG8", "");
    defer allocator.free(decoded);
    try std.testing.expectEqualStrings("Hello", decoded);
}

test "wasm transform hash" {
    const hex = try transform(20, .encode, "hello", "");
    defer allocator.free(hex);
    try std.testing.expectEqualStrings("2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824", hex);
}

test "wasm transform base64url" {
    const encoded = try transform(5, .encode, "Hello?", "");
    defer allocator.free(encoded);
    try std.testing.expectEqualStrings("SGVsbG8_", encoded);
}

test "wasm transform xor keyed" {
    const encoded = try transform(32, .encode, "secret", "key");
    defer allocator.free(encoded);
    const decoded = try transform(32, .decode, encoded, "key");
    defer allocator.free(decoded);
    try std.testing.expectEqualStrings("secret", decoded);
}

test "wasm transform rot13" {
    const out = try transform(30, .encode, "Hello", "");
    defer allocator.free(out);
    try std.testing.expectEqualStrings("Uryyb", out);
}

test "wasm transform emoji_text" {
    const encoded = try transform(33, .encode, "Hi", "");
    defer allocator.free(encoded);
    const decoded = try transform(33, .decode, encoded, "");
    defer allocator.free(decoded);
    try std.testing.expectEqualStrings("Hi", decoded);
}

test "wasm transform ecoji" {
    const encoded = try transform(34, .encode, "hello", "");
    defer allocator.free(encoded);
    try std.testing.expect(encoded.len > 0);
    const decoded = try transform(34, .decode, encoded, "");
    defer allocator.free(decoded);
    try std.testing.expectEqualStrings("hello", decoded);
}

test "wasm smart decode base64" {
    const ok = veiltext_smart_decode(
        @intFromPtr("SGVsbG8=".ptr),
        "SGVsbG8=".len,
        0,
        0,
        8,
    );
    try std.testing.expect(ok == 1);
    const ptr = veiltext_result_ptr();
    const len = veiltext_result_len();
    const out = @as([*]const u8, @ptrFromInt(ptr))[0..len];
    try std.testing.expectEqualStrings("Hello", out);
    veiltext_clear_result();
}

// silence unused on non-wasm
comptime {
    _ = builtin;
}
