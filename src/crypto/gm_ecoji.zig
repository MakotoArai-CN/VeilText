const std = @import("std");
const builtin = @import("builtin");
const ecoji = @import("ecoji");
const gmlib = @import("gmlib");
const compat = @import("../compat.zig");

// ═══════════════════════════════════════════════════════════════════
//  Ecoji (https://codeberg.org/keith-turner/ecoji-zig)
//  Base-1024 emoji encoding, v2 by default.
// ═══════════════════════════════════════════════════════════════════

pub fn ecojiEncode(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    var reader = std.Io.Reader.fixed(data);
    var out: std.Io.Writer.Allocating = .init(allocator);
    errdefer out.deinit();
    // version=2, wrap=0 (no line wrapping)
    try ecoji.encode(&reader, &out.writer, 2, 0);
    return try out.toOwnedSlice();
}

pub fn ecojiDecode(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    var reader = std.Io.Reader.fixed(data);
    var out: std.Io.Writer.Allocating = .init(allocator);
    errdefer out.deinit();
    try ecoji.decode(&reader, &out.writer);
    return try out.toOwnedSlice();
}

pub fn looksLikeEcoji(data: []const u8) bool {
    // Ecoji output is mostly non-ASCII emoji codepoints; require enough UTF-8
    // multi-byte sequences and length multiple of emoji groups roughly.
    if (data.len < 4) return false;
    var i: usize = 0;
    var emoji_like: usize = 0;
    var total: usize = 0;
    while (i < data.len) {
        const len = std.unicode.utf8ByteSequenceLength(data[i]) catch return false;
        if (i + len > data.len) return false;
        total += 1;
        if (len >= 3) emoji_like += 1;
        i += len;
    }
    return total >= 4 and emoji_like * 100 / total >= 75;
}

// ═══════════════════════════════════════════════════════════════════
//  SM3 via gmlib (GM/T 0004)
// ═══════════════════════════════════════════════════════════════════

pub fn sm3Hex(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    const dig = gmlib.sm3.hash(data);
    const out = try allocator.alloc(u8, dig.len * 2);
    const hex = "0123456789abcdef";
    for (dig, 0..) |b, i| {
        out[i * 2] = hex[b >> 4];
        out[i * 2 + 1] = hex[b & 0x0f];
    }
    return out;
}

// ═══════════════════════════════════════════════════════════════════
//  SM4-CBC via gmlib (password key -> SM3-derived 16B key)
//  Pack: [iv 16][ciphertext]
// ═══════════════════════════════════════════════════════════════════

fn deriveSm4Key(key_raw: []const u8) [16]u8 {
    if (key_raw.len == 16) return key_raw[0..16].*;
    const dig = gmlib.sm3.hash(key_raw);
    return dig[0..16].*;
}

fn pkcs7Pad(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    const pad: u8 = @intCast(16 - (data.len % 16));
    const out = try allocator.alloc(u8, data.len + pad);
    @memcpy(out[0..data.len], data);
    @memset(out[data.len..], pad);
    return out;
}

fn pkcs7Unpad(data: []const u8) ![]const u8 {
    if (data.len == 0 or data.len % 16 != 0) return error.InvalidPadding;
    const pad = data[data.len - 1];
    if (pad == 0 or pad > 16) return error.InvalidPadding;
    const start = data.len - pad;
    for (data[start..]) |b| if (b != pad) return error.InvalidPadding;
    return data[0..start];
}

pub fn sm4CbcEncrypt(allocator: std.mem.Allocator, plaintext: []const u8, key_raw: []const u8) ![]u8 {
    const key = deriveSm4Key(key_raw);
    var iv: [16]u8 = undefined;
    compat.randomBytes(&iv);
    const padded = try pkcs7Pad(allocator, plaintext);
    defer allocator.free(padded);
    const out = try allocator.alloc(u8, 16 + padded.len);
    @memcpy(out[0..16], &iv);
    var cbc = gmlib.sm4.SM4_CBC.init(&key, &iv);
    cbc.encrypt(padded, out[16..]);
    return out;
}

pub fn sm4CbcDecrypt(allocator: std.mem.Allocator, enc_data: []const u8, key_raw: []const u8) ![]u8 {
    if (enc_data.len < 32 or (enc_data.len - 16) % 16 != 0) return error.InvalidCiphertext;
    const key = deriveSm4Key(key_raw);
    var iv: [16]u8 = enc_data[0..16].*;
    const ct = enc_data[16..];
    const plain_padded = try allocator.alloc(u8, ct.len);
    errdefer allocator.free(plain_padded);
    var cbc = gmlib.sm4.SM4_CBC.init(&key, &iv);
    cbc.decrypt(ct, plain_padded);
    const unpadded = try pkcs7Unpad(plain_padded);
    const out = try allocator.dupe(u8, unpadded);
    allocator.free(plain_padded);
    return out;
}

// ═══════════════════════════════════════════════════════════════════
//  ZUC stream cipher (GM/T 0001)
//  Pack: [iv 16][ciphertext]
// ═══════════════════════════════════════════════════════════════════

fn deriveZucKey(key_raw: []const u8) [16]u8 {
    return deriveSm4Key(key_raw);
}

pub fn zucEncrypt(allocator: std.mem.Allocator, plaintext: []const u8, key_raw: []const u8) ![]u8 {
    const key = deriveZucKey(key_raw);
    var iv: [16]u8 = undefined;
    compat.randomBytes(&iv);
    const out = try allocator.alloc(u8, 16 + plaintext.len);
    @memcpy(out[0..16], &iv);
    var z = gmlib.zuc.ZUC.init(&key, &iv);
    z.crypt(plaintext, out[16..]);
    return out;
}

pub fn zucDecrypt(allocator: std.mem.Allocator, enc_data: []const u8, key_raw: []const u8) ![]u8 {
    if (enc_data.len < 16) return error.InvalidCiphertext;
    const key = deriveZucKey(key_raw);
    var iv: [16]u8 = enc_data[0..16].*;
    const ct = enc_data[16..];
    const out = try allocator.alloc(u8, ct.len);
    errdefer allocator.free(out);
    var z = gmlib.zuc.ZUC.init(&key, &iv);
    z.crypt(ct, out);
    return out;
}

// ═══════════════════════════════════════════════════════════════════
//  SM2 hybrid encryption (public key in hex as pipeline key)
//  Pack: SM2 ciphertext bytes (C1||C3||C2 default format) then Base64 outside.
// ═══════════════════════════════════════════════════════════════════


pub fn sm2Encrypt(allocator: std.mem.Allocator, plaintext: []const u8, pubkey_hex: []const u8) ![]u8 {
    if (comptime builtin.os.tag == .freestanding) return error.UnsupportedOnWasm;
    const pk_bytes = try hexDecodeAlloc(allocator, pubkey_hex);
    defer allocator.free(pk_bytes);
    const pub_key = try gmlib.sm2.kp.publicKeyFromSec1(pk_bytes);
    const ct = try gmlib.sm2.encryption.encrypt(
        std.Options.debug_io,
        allocator,
        plaintext,
        pub_key,
        .c1c3c2,
    );
    defer ct.deinit(allocator);
    return try ct.toBytes(allocator);
}

pub fn sm2Decrypt(allocator: std.mem.Allocator, enc_data: []const u8, privkey_hex: []const u8) ![]u8 {
    if (comptime builtin.os.tag == .freestanding) return error.UnsupportedOnWasm;
    const sk_bytes = try hexDecodeAlloc(allocator, privkey_hex);
    defer allocator.free(sk_bytes);
    if (sk_bytes.len != 32) return error.InvalidPrivateKey;
    var sk: [32]u8 = undefined;
    @memcpy(&sk, sk_bytes[0..32]);
    const ct = try gmlib.sm2.encryption.Ciphertext.fromBytes(allocator, enc_data, .c1c3c2);
    defer ct.deinit(allocator);
    return try gmlib.sm2.encryption.decrypt(allocator, ct, sk);
}

pub fn sm2GenerateKeyPair() struct { public_hex: [130]u8, private_hex: [64]u8 } {
    if (comptime builtin.os.tag == .freestanding) {
        return .{ .public_hex = .{0} ** 130, .private_hex = .{0} ** 64 };
    }
    const kp = gmlib.sm2.kp.generateKeyPair(std.Options.debug_io);
    const pub_u = kp.getPublicKeyUncompressed();
    var public_hex: [130]u8 = undefined;
    const hex = "0123456789abcdef";
    for (pub_u, 0..) |b, i| {
        public_hex[i * 2] = hex[b >> 4];
        public_hex[i * 2 + 1] = hex[b & 0x0f];
    }
    var private_hex: [64]u8 = undefined;
    for (kp.private_key, 0..) |b, i| {
        private_hex[i * 2] = hex[b >> 4];
        private_hex[i * 2 + 1] = hex[b & 0x0f];
    }
    return .{ .public_hex = public_hex, .private_hex = private_hex };
}

fn hexDecodeAlloc(allocator: std.mem.Allocator, hex_str: []const u8) ![]u8 {
    const trimmed = std.mem.trim(u8, hex_str, " \t\r\n");
    if (trimmed.len == 0 or trimmed.len % 2 != 0) return error.InvalidHex;
    const out = try allocator.alloc(u8, trimmed.len / 2);
    errdefer allocator.free(out);
    var i: usize = 0;
    while (i < out.len) : (i += 1) {
        const hi = hexNibble(trimmed[i * 2]) orelse return error.InvalidHex;
        const lo = hexNibble(trimmed[i * 2 + 1]) orelse return error.InvalidHex;
        out[i] = (@as(u8, hi) << 4) | @as(u8, lo);
    }
    return out;
}

fn hexNibble(c: u8) ?u4 {
    return switch (c) {
        '0'...'9' => @intCast(c - '0'),
        'a'...'f' => @intCast(c - 'a' + 10),
        'A'...'F' => @intCast(c - 'A' + 10),
        else => null,
    };
}

test "ecoji round-trip" {
    const allocator = std.testing.allocator;
    const enc = try ecojiEncode(allocator, "hello ecoji");
    defer allocator.free(enc);
    try std.testing.expect(enc.len > 0);
    const dec = try ecojiDecode(allocator, enc);
    defer allocator.free(dec);
    try std.testing.expectEqualStrings("hello ecoji", dec);
}

test "gmlib sm3 abc" {
    const dig = gmlib.sm3.hash("abc");
    const expect = [_]u8{
        0x66, 0xc7, 0xf0, 0xf4, 0x62, 0xee, 0xed, 0xd9, 0xd1, 0xf2, 0xd4, 0x6b, 0xdc, 0x10, 0xe4, 0xe2,
        0x41, 0x67, 0xc4, 0x87, 0x5c, 0xf2, 0xf7, 0xa2, 0x29, 0x7d, 0xa0, 0x2b, 0x8f, 0x4b, 0xa8, 0xe0,
    };
    try std.testing.expectEqualSlices(u8, &expect, &dig);
}

test "zuc round-trip" {
    const allocator = std.testing.allocator;
    const enc = try zucEncrypt(allocator, "zuc-test", "key");
    defer allocator.free(enc);
    const dec = try zucDecrypt(allocator, enc, "key");
    defer allocator.free(dec);
    try std.testing.expectEqualStrings("zuc-test", dec);
}

test "sm2 encrypt decrypt" {
    const allocator = std.testing.allocator;
    const keys = sm2GenerateKeyPair();
    const enc = try sm2Encrypt(allocator, "sm2 hello", &keys.public_hex);
    defer allocator.free(enc);
    const dec = try sm2Decrypt(allocator, enc, &keys.private_hex);
    defer allocator.free(dec);
    try std.testing.expectEqualStrings("sm2 hello", dec);
}
