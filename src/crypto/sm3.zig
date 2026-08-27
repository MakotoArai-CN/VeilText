const std = @import("std");

// SM3 (GM/T 0004-2012) — pure Zig, public standard algorithm.
// IV and constants from the official specification.

pub const digest_length = 32;
pub const block_length = 64;

const IV = [_]u32{
    0x7380166F, 0x4914B2B9, 0x172442D7, 0xDA8A0600,
    0xA96F30BC, 0x163138AA, 0xE38DEE4D, 0xB0FB0E4E,
};

fn rotl(x: u32, n: u32) u32 {
    return std.math.rotl(u32, x, n);
}

fn t(j: u32) u32 {
    return if (j <= 15) 0x79CC4519 else 0x7A879D8A;
}

fn ff(j: u32, x: u32, y: u32, z: u32) u32 {
    return if (j <= 15) x ^ y ^ z else (x & y) | (x & z) | (y & z);
}

fn gg(j: u32, x: u32, y: u32, z: u32) u32 {
    return if (j <= 15) x ^ y ^ z else (x & y) | (~x & z);
}

fn p0(x: u32) u32 {
    return x ^ rotl(x, 9) ^ rotl(x, 17);
}

fn p1(x: u32) u32 {
    return x ^ rotl(x, 15) ^ rotl(x, 23);
}

pub const SM3 = struct {
    s: [8]u32 = IV,
    buf: [block_length]u8 = undefined,
    buf_len: usize = 0,
    total_len: u64 = 0,

    pub fn init() SM3 {
        return .{};
    }

    pub fn hash(msg: []const u8, out: *[digest_length]u8) void {
        var d = SM3.init();
        d.update(msg);
        d.final(out);
    }

    pub fn update(self: *SM3, msg: []const u8) void {
        self.total_len +%= msg.len;
        var off: usize = 0;
        if (self.buf_len != 0) {
            const need = block_length - self.buf_len;
            if (msg.len >= need) {
                @memcpy(self.buf[self.buf_len..][0..need], msg[0..need]);
                self.compress(self.buf[0..block_length]);
                self.buf_len = 0;
                off = need;
            } else {
                @memcpy(self.buf[self.buf_len..][0..msg.len], msg);
                self.buf_len += msg.len;
                return;
            }
        }
        while (off + block_length <= msg.len) {
            self.compress(msg[off..][0..block_length]);
            off += block_length;
        }
        const rem = msg[off..];
        if (rem.len > 0) {
            @memcpy(self.buf[0..rem.len], rem);
            self.buf_len = rem.len;
        }
    }

    pub fn final(self: *SM3, out: *[digest_length]u8) void {
        const bits: u64 = self.total_len * 8;
        // append 0x80
        self.buf[self.buf_len] = 0x80;
        self.buf_len += 1;
        if (self.buf_len > 56) {
            @memset(self.buf[self.buf_len..], 0);
            self.compress(self.buf[0..block_length]);
            @memset(self.buf[0..56], 0);
        } else {
            @memset(self.buf[self.buf_len..56], 0);
        }
        // length big-endian 64-bit
        var i: usize = 0;
        while (i < 8) : (i += 1) {
            self.buf[63 - i] = @truncate(bits >> @intCast(i * 8));
        }
        self.compress(self.buf[0..block_length]);
        for (self.s, 0..) |w, idx| {
            out[idx * 4 + 0] = @truncate(w >> 24);
            out[idx * 4 + 1] = @truncate(w >> 16);
            out[idx * 4 + 2] = @truncate(w >> 8);
            out[idx * 4 + 3] = @truncate(w);
        }
        self.* = SM3.init();
    }

    fn compress(self: *SM3, block: *const [block_length]u8) void {
        var w: [68]u32 = undefined;
        var w1: [64]u32 = undefined;
        var j: usize = 0;
        while (j < 16) : (j += 1) {
            w[j] = (@as(u32, block[j * 4]) << 24) |
                (@as(u32, block[j * 4 + 1]) << 16) |
                (@as(u32, block[j * 4 + 2]) << 8) |
                @as(u32, block[j * 4 + 3]);
        }
        j = 16;
        while (j < 68) : (j += 1) {
            w[j] = p1(w[j - 16] ^ w[j - 9] ^ rotl(w[j - 3], 15)) ^ rotl(w[j - 13], 7) ^ w[j - 6];
        }
        j = 0;
        while (j < 64) : (j += 1) {
            w1[j] = w[j] ^ w[j + 4];
        }

        var a = self.s[0];
        var b = self.s[1];
        var c = self.s[2];
        var d = self.s[3];
        var e = self.s[4];
        var f = self.s[5];
        var g = self.s[6];
        var h = self.s[7];

        j = 0;
        while (j < 64) : (j += 1) {
            const jj: u32 = @intCast(j);
            const ss1 = rotl(rotl(a, 12) +% e +% rotl(t(jj), jj % 32), 7);
            const ss2 = ss1 ^ rotl(a, 12);
            const tt1 = ff(jj, a, b, c) +% d +% ss2 +% w1[j];
            const tt2 = gg(jj, e, f, g) +% h +% ss1 +% w[j];
            d = c;
            c = rotl(b, 9);
            b = a;
            a = tt1;
            h = g;
            g = rotl(f, 19);
            f = e;
            e = p0(tt2);
        }

        self.s[0] ^= a;
        self.s[1] ^= b;
        self.s[2] ^= c;
        self.s[3] ^= d;
        self.s[4] ^= e;
        self.s[5] ^= f;
        self.s[6] ^= g;
        self.s[7] ^= h;
    }
};

/// Hex digest helper matching other hash modules.
pub fn hashHex(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    var dig: [digest_length]u8 = undefined;
    SM3.hash(data, &dig);
    const out = try allocator.alloc(u8, digest_length * 2);
    const hex = "0123456789abcdef";
    for (0..digest_length) |i| {
        out[i * 2] = hex[dig[i] >> 4];
        out[i * 2 + 1] = hex[dig[i] & 0x0f];
    }
    return out;
}

test "SM3 empty string" {
    // GM/T 0004-2012: SM3("") =
    // 1ab21d8355cfa17f8e61194831e81a8f22bec8c728fefb747ed035eb5082aa2b
    var out: [32]u8 = undefined;
    SM3.hash("", &out);
    const expected = [_]u8{
        0x1a, 0xb2, 0x1d, 0x83, 0x55, 0xcf, 0xa1, 0x7f, 0x8e, 0x61, 0x19, 0x48, 0x31, 0xe8, 0x1a, 0x8f,
        0x22, 0xbe, 0xc8, 0xc7, 0x28, 0xfe, 0xfb, 0x74, 0x7e, 0xd0, 0x35, 0xeb, 0x50, 0x82, 0xaa, 0x2b,
    };
    try std.testing.expectEqualSlices(u8, &expected, &out);
}

test "SM3 abc" {
    // SM3("abc") =
    // 66c7f0f462eeedd9d1f2d46bdc10e4e24167c4875cf2f7a2297da02b8f4ba8e0
    var out: [32]u8 = undefined;
    SM3.hash("abc", &out);
    const expected = [_]u8{
        0x66, 0xc7, 0xf0, 0xf4, 0x62, 0xee, 0xed, 0xd9, 0xd1, 0xf2, 0xd4, 0x6b, 0xdc, 0x10, 0xe4, 0xe2,
        0x41, 0x67, 0xc4, 0x87, 0x5c, 0xf2, 0xf7, 0xa2, 0x29, 0x7d, 0xa0, 0x2b, 0x8f, 0x4b, 0xa8, 0xe0,
    };
    try std.testing.expectEqualSlices(u8, &expected, &out);
}
