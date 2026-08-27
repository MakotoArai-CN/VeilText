const std = @import("std");
const compat = @import("../compat.zig");

// SM4 (GM/T 0002-2012) — pure Zig, public standard algorithm.
// Pack format for pipeline transport: [iv 16][ciphertext N] then Base64-wrapped by engine.

pub const block_size = 16;
pub const key_size = 16;

const SBOX = [_]u8{
    0xd6, 0x90, 0xe9, 0xfe, 0xcc, 0xe1, 0x3d, 0xb7, 0x16, 0xb6, 0x14, 0xc2, 0x28, 0xfb, 0x2c, 0x05,
    0x2b, 0x67, 0x9a, 0x76, 0x2a, 0xbe, 0x04, 0xc3, 0xaa, 0x44, 0x13, 0x26, 0x49, 0x86, 0x06, 0x99,
    0x9c, 0x42, 0x50, 0xf4, 0x91, 0xef, 0x98, 0x7a, 0x33, 0x54, 0x0b, 0x43, 0xed, 0xcf, 0xac, 0x62,
    0xe4, 0xb3, 0x1c, 0xa9, 0xc9, 0x08, 0xe8, 0x95, 0x80, 0xdf, 0x94, 0xfa, 0x75, 0x8f, 0x3f, 0xa6,
    0x47, 0x07, 0xa7, 0xfc, 0xf3, 0x73, 0x17, 0xba, 0x83, 0x59, 0x3c, 0x19, 0xe6, 0x85, 0x4f, 0xa8,
    0x68, 0x6b, 0x81, 0xb2, 0x71, 0x64, 0xda, 0x8b, 0xf8, 0xeb, 0x0f, 0x4b, 0x70, 0x56, 0x9d, 0x35,
    0x1e, 0x24, 0x0e, 0x5e, 0x63, 0x58, 0xd1, 0xa2, 0x25, 0x22, 0x7c, 0x3b, 0x01, 0x21, 0x78, 0x87,
    0xd4, 0x00, 0x46, 0x57, 0x9f, 0xd3, 0x27, 0x52, 0x4c, 0x36, 0x02, 0xe7, 0xa0, 0xc4, 0xc8, 0x9e,
    0xea, 0xbf, 0x8a, 0xd2, 0x40, 0xc7, 0x38, 0xb5, 0xa3, 0xf7, 0xf2, 0xce, 0xf9, 0x61, 0x15, 0xa1,
    0xe0, 0xae, 0x5d, 0xa4, 0x9b, 0x34, 0x1a, 0x55, 0xad, 0x93, 0x32, 0x30, 0xf5, 0x8c, 0xb1, 0xe3,
    0x1d, 0xf6, 0xe2, 0x2e, 0x82, 0x66, 0xca, 0x60, 0xc0, 0x29, 0x23, 0xab, 0x0d, 0x53, 0x4e, 0x6f,
    0xd5, 0xdb, 0x37, 0x45, 0xde, 0xfd, 0x8e, 0x2f, 0x03, 0xff, 0x6a, 0x72, 0x6d, 0x6c, 0x5b, 0x51,
    0x8d, 0x1b, 0xaf, 0x92, 0xbb, 0xdd, 0xbc, 0x7f, 0x11, 0xd9, 0x5c, 0x41, 0x1f, 0x10, 0x5a, 0xd8,
    0x0a, 0xc1, 0x31, 0x88, 0xa5, 0xcd, 0x7b, 0xbd, 0x2d, 0x74, 0xd0, 0x12, 0xb8, 0xe5, 0xb4, 0xb0,
    0x89, 0x69, 0x97, 0x4a, 0x0c, 0x96, 0x77, 0x7e, 0x65, 0xb9, 0xf1, 0x09, 0xc5, 0x6e, 0xc6, 0x84,
    0x18, 0xf0, 0x7d, 0xec, 0x3a, 0xdc, 0x4d, 0x20, 0x79, 0xee, 0x5f, 0x3e, 0xd7, 0xcb, 0x39, 0x48,
};

const FK = [_]u32{ 0xa3b1bac6, 0x56aa3350, 0x677d9197, 0xb27022dc };

const CK = [_]u32{
    0x00070e15, 0x1c232a31, 0x383f464d, 0x545b6269, 0x70777e85, 0x8c939aa1, 0xa8afb6bd, 0xc4cbd2d9,
    0xe0e7eef5, 0xfc030a11, 0x181f262d, 0x343b4249, 0x50575e65, 0x6c737a81, 0x888f969d, 0xa4abb2b9,
    0xc0c7ced5, 0xdce3eaf1, 0xf8ff060d, 0x141b2229, 0x30373e45, 0x4c535a61, 0x686f767d, 0x848b9299,
    0xa0a7aeb5, 0xbcc3cad1, 0xd8dfe6ed, 0xf4fb0209, 0x10171e25, 0x2c333a41, 0x484f565d, 0x646b7279,
};

fn rotl(x: u32, n: u32) u32 {
    return std.math.rotl(u32, x, n);
}

fn loadBe(b: *const [4]u8) u32 {
    return (@as(u32, b[0]) << 24) | (@as(u32, b[1]) << 16) | (@as(u32, b[2]) << 8) | @as(u32, b[3]);
}

fn storeBe(v: u32, out: *[4]u8) void {
    out[0] = @truncate(v >> 24);
    out[1] = @truncate(v >> 16);
    out[2] = @truncate(v >> 8);
    out[3] = @truncate(v);
}

fn tau(a: u32) u32 {
    const b0 = SBOX[@intCast((a >> 24) & 0xff)];
    const b1 = SBOX[@intCast((a >> 16) & 0xff)];
    const b2 = SBOX[@intCast((a >> 8) & 0xff)];
    const b3 = SBOX[@intCast(a & 0xff)];
    return (@as(u32, b0) << 24) | (@as(u32, b1) << 16) | (@as(u32, b2) << 8) | @as(u32, b3);
}

fn l(b: u32) u32 {
    return b ^ rotl(b, 2) ^ rotl(b, 10) ^ rotl(b, 18) ^ rotl(b, 24);
}

fn lPrime(b: u32) u32 {
    return b ^ rotl(b, 13) ^ rotl(b, 23);
}

fn t(x: u32) u32 {
    return l(tau(x));
}

fn tPrime(x: u32) u32 {
    return lPrime(tau(x));
}

pub const KeySchedule = struct {
    rk: [32]u32,

    pub fn expand(key: *const [key_size]u8) KeySchedule {
        var mk: [4]u32 = undefined;
        var i: usize = 0;
        while (i < 4) : (i += 1) {
            mk[i] = loadBe(key[i * 4 ..][0..4]);
        }
        var k: [36]u32 = undefined;
        k[0] = mk[0] ^ FK[0];
        k[1] = mk[1] ^ FK[1];
        k[2] = mk[2] ^ FK[2];
        k[3] = mk[3] ^ FK[3];
        var rk: [32]u32 = undefined;
        i = 0;
        while (i < 32) : (i += 1) {
            k[i + 4] = k[i] ^ tPrime(k[i + 1] ^ k[i + 2] ^ k[i + 3] ^ CK[i]);
            rk[i] = k[i + 4];
        }
        return .{ .rk = rk };
    }

    pub fn encryptBlock(self: KeySchedule, in: *const [block_size]u8, out: *[block_size]u8) void {
        var x: [36]u32 = undefined;
        x[0] = loadBe(in[0..4]);
        x[1] = loadBe(in[4..8]);
        x[2] = loadBe(in[8..12]);
        x[3] = loadBe(in[12..16]);
        var i: usize = 0;
        while (i < 32) : (i += 1) {
            x[i + 4] = x[i] ^ t(x[i + 1] ^ x[i + 2] ^ x[i + 3] ^ self.rk[i]);
        }
        storeBe(x[35], out[0..4]);
        storeBe(x[34], out[4..8]);
        storeBe(x[33], out[8..12]);
        storeBe(x[32], out[12..16]);
    }

    pub fn decryptBlock(self: KeySchedule, in: *const [block_size]u8, out: *[block_size]u8) void {
        // reverse round keys
        var rev = self;
        var i: usize = 0;
        while (i < 16) : (i += 1) {
            const tmp = rev.rk[i];
            rev.rk[i] = rev.rk[31 - i];
            rev.rk[31 - i] = tmp;
        }
        rev.encryptBlock(in, out);
    }
};

fn deriveKey(key_raw: []const u8) [key_size]u8 {
    if (key_raw.len == key_size) return key_raw[0..key_size].*;
    // SM3-based derivation for arbitrary password keys
    var dig: [32]u8 = undefined;
    const sm3 = @import("sm3.zig");
    sm3.SM3.hash(key_raw, &dig);
    return dig[0..key_size].*;
}

fn pkcs7Pad(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    const pad: u8 = @intCast(block_size - (data.len % block_size));
    const out = try allocator.alloc(u8, data.len + pad);
    @memcpy(out[0..data.len], data);
    @memset(out[data.len..], pad);
    return out;
}

fn pkcs7Unpad(data: []const u8) ![]const u8 {
    if (data.len == 0 or data.len % block_size != 0) return error.InvalidPadding;
    const pad = data[data.len - 1];
    if (pad == 0 or pad > block_size) return error.InvalidPadding;
    const start = data.len - pad;
    for (data[start..]) |b| {
        if (b != pad) return error.InvalidPadding;
    }
    return data[0..start];
}

/// Encrypt with SM4-CBC. Output: [iv 16][ciphertext].
pub fn encryptCbc(allocator: std.mem.Allocator, plaintext: []const u8, key_raw: []const u8) ![]u8 {
    const key = deriveKey(key_raw);
    const ks = KeySchedule.expand(&key);
    const padded = try pkcs7Pad(allocator, plaintext);
    defer allocator.free(padded);

    var iv: [block_size]u8 = undefined;
    compat.randomBytes(&iv);

    const out = try allocator.alloc(u8, block_size + padded.len);
    @memcpy(out[0..block_size], &iv);

    var prev = iv;
    var off: usize = 0;
    while (off < padded.len) : (off += block_size) {
        var block: [block_size]u8 = undefined;
        var i: usize = 0;
        while (i < block_size) : (i += 1) {
            block[i] = padded[off + i] ^ prev[i];
        }
        var enc: [block_size]u8 = undefined;
        ks.encryptBlock(&block, &enc);
        @memcpy(out[block_size + off ..][0..block_size], &enc);
        prev = enc;
    }
    return out;
}

/// Decrypt SM4-CBC payload [iv 16][ciphertext].
pub fn decryptCbc(allocator: std.mem.Allocator, enc_data: []const u8, key_raw: []const u8) ![]u8 {
    if (enc_data.len < block_size * 2 or (enc_data.len - block_size) % block_size != 0)
        return error.InvalidCiphertext;

    const key = deriveKey(key_raw);
    const ks = KeySchedule.expand(&key);
    const iv = enc_data[0..block_size];
    const ct = enc_data[block_size..];

    const plain_padded = try allocator.alloc(u8, ct.len);
    errdefer allocator.free(plain_padded);

    var prev: [block_size]u8 = iv.*;
    var off: usize = 0;
    while (off < ct.len) : (off += block_size) {
        const block = ct[off..][0..block_size];
        var dec: [block_size]u8 = undefined;
        ks.decryptBlock(block, &dec);
        var i: usize = 0;
        while (i < block_size) : (i += 1) {
            plain_padded[off + i] = dec[i] ^ prev[i];
        }
        prev = block.*;
    }

    const unpadded = try pkcs7Unpad(plain_padded);
    const out = try allocator.dupe(u8, unpadded);
    allocator.free(plain_padded);
    return out;
}

test "SM4 block encrypt official vector" {
    // GB/T 32907-2016 example:
    // key  = 0123456789abcdeffedcba9876543210
    // plain= 0123456789abcdeffedcba9876543210
    // cipher=681edf34d206965e86b3e94f536e4246
    const key = [_]u8{ 0x01, 0x23, 0x45, 0x67, 0x89, 0xab, 0xcd, 0xef, 0xfe, 0xdc, 0xba, 0x98, 0x76, 0x54, 0x32, 0x10 };
    const plain = [_]u8{ 0x01, 0x23, 0x45, 0x67, 0x89, 0xab, 0xcd, 0xef, 0xfe, 0xdc, 0xba, 0x98, 0x76, 0x54, 0x32, 0x10 };
    const expect = [_]u8{ 0x68, 0x1e, 0xdf, 0x34, 0xd2, 0x06, 0x96, 0x5e, 0x86, 0xb3, 0xe9, 0x4f, 0x53, 0x6e, 0x42, 0x46 };
    const ks = KeySchedule.expand(&key);
    var out: [16]u8 = undefined;
    ks.encryptBlock(&plain, &out);
    try std.testing.expectEqualSlices(u8, &expect, &out);
    var back: [16]u8 = undefined;
    ks.decryptBlock(&out, &back);
    try std.testing.expectEqualSlices(u8, &plain, &back);
}

test "SM4-CBC round-trip" {
    const allocator = std.testing.allocator;
    const msg = "国密SM4测试消息 hello";
    const enc = try encryptCbc(allocator, msg, "password");
    defer allocator.free(enc);
    const dec = try decryptCbc(allocator, enc, "password");
    defer allocator.free(dec);
    try std.testing.expectEqualStrings(msg, dec);
}
