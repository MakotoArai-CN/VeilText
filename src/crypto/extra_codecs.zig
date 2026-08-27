const std = @import("std");
const base = @import("base.zig");

// ═══════════════════════════════════════════════════════════════════
//  Base45 (RFC 9285 / QR alphanumeric)
// ═══════════════════════════════════════════════════════════════════

const b45_alphabet = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ $%*+-./:";

fn b45Val(c: u8) ?u8 {
    return switch (c) {
        '0'...'9' => c - '0',
        'A'...'Z' => c - 'A' + 10,
        ' ' => 36,
        '$' => 37,
        '%' => 38,
        '*' => 39,
        '+' => 40,
        '-' => 41,
        '.' => 42,
        '/' => 43,
        ':' => 44,
        else => null,
    };
}

pub fn base45Encode(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    var out: std.ArrayListUnmanaged(u8) = .empty;
    errdefer out.deinit(allocator);
    var i: usize = 0;
    while (i < data.len) {
        if (i + 1 < data.len) {
            const n: u32 = (@as(u32, data[i]) << 8) | data[i + 1];
            const c = n % 45;
            const d = (n / 45) % 45;
            const e = n / (45 * 45);
            try out.append(allocator, b45_alphabet[c]);
            try out.append(allocator, b45_alphabet[d]);
            try out.append(allocator, b45_alphabet[e]);
            i += 2;
        } else {
            const n: u32 = data[i];
            const c = n % 45;
            const d = n / 45;
            try out.append(allocator, b45_alphabet[c]);
            try out.append(allocator, b45_alphabet[d]);
            i += 1;
        }
    }
    return try out.toOwnedSlice(allocator);
}

pub fn base45Decode(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    if (data.len == 0) return try allocator.dupe(u8, "");
    if (data.len % 3 == 1) return error.InvalidBase45Length;
    var out: std.ArrayListUnmanaged(u8) = .empty;
    errdefer out.deinit(allocator);
    var i: usize = 0;
    while (i < data.len) {
        if (i + 2 < data.len) {
            const c = b45Val(data[i]) orelse return error.InvalidBase45Char;
            const d = b45Val(data[i + 1]) orelse return error.InvalidBase45Char;
            const e = b45Val(data[i + 2]) orelse return error.InvalidBase45Char;
            const n: u32 = @as(u32, c) + @as(u32, d) * 45 + @as(u32, e) * 45 * 45;
            if (n > 0xffff) return error.InvalidBase45Value;
            try out.append(allocator, @truncate(n >> 8));
            try out.append(allocator, @truncate(n));
            i += 3;
        } else {
            const c = b45Val(data[i]) orelse return error.InvalidBase45Char;
            const d = b45Val(data[i + 1]) orelse return error.InvalidBase45Char;
            const n: u32 = @as(u32, c) + @as(u32, d) * 45;
            if (n > 0xff) return error.InvalidBase45Value;
            try out.append(allocator, @truncate(n));
            i += 2;
        }
    }
    return try out.toOwnedSlice(allocator);
}

pub fn base45Confidence(data: []const u8) i32 {
    if (data.len < 2) return 0;
    for (data) |c| {
        if (b45Val(c) == null) return 0;
    }
    // Prefer strings that actually use Base45-only punctuation or spaces.
    var special: usize = 0;
    var pct: usize = 0;
    for (data) |c| {
        if (c == ' ' or c == '$' or c == '%' or c == '*' or c == '+' or c == '-' or c == '.' or c == '/' or c == ':') special += 1;
        if (c == '%') pct += 1;
    }
    // Lone '%' without valid %HH is classic Base45, not URL-encoding.
    if (pct > 0) return 86;
    if (special > 0) return 80;
    // Pure alnum Base45 is weak vs base64/base62 — need length.
    if (data.len < 6) return 0;
    return if (data.len >= 10) 62 else 50;
}

// ═══════════════════════════════════════════════════════════════════
//  Base62 (0-9A-Za-z) — big-endian integer encoding of bytes
// ═══════════════════════════════════════════════════════════════════

const b62_alphabet = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz";

fn b62Val(c: u8) ?u8 {
    return switch (c) {
        '0'...'9' => c - '0',
        'A'...'Z' => c - 'A' + 10,
        'a'...'z' => c - 'a' + 36,
        else => null,
    };
}

pub fn base62Encode(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    if (data.len == 0) return try allocator.dupe(u8, "0");
    // Count leading zero bytes -> leading '0' chars.
    var leading_zeros: usize = 0;
    while (leading_zeros < data.len and data[leading_zeros] == 0) leading_zeros += 1;
    if (leading_zeros == data.len) {
        const out = try allocator.alloc(u8, leading_zeros);
        @memset(out, '0');
        return out;
    }

    // size estimate: log62(256) ~ 1.37 * len
    var digits = try allocator.alloc(u8, data.len * 2 + 8);
    defer allocator.free(digits);
    var dig_len: usize = 0;

    for (data[leading_zeros..]) |byte| {
        var carry: u32 = byte;
        var j: usize = 0;
        while (j < dig_len or carry != 0) : (j += 1) {
            const val: u32 = if (j < dig_len) @as(u32, digits[j]) * 256 + carry else carry;
            digits[j] = @intCast(val % 62);
            carry = val / 62;
            if (j >= dig_len) dig_len = j + 1;
        }
    }

    const out = try allocator.alloc(u8, leading_zeros + dig_len);
    @memset(out[0..leading_zeros], '0');
    var i: usize = 0;
    while (i < dig_len) : (i += 1) {
        out[leading_zeros + i] = b62_alphabet[digits[dig_len - 1 - i]];
    }
    return out;
}

pub fn base62Decode(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    if (data.len == 0) return error.InvalidBase62Length;
    var leading_zeros: usize = 0;
    while (leading_zeros < data.len and data[leading_zeros] == '0') leading_zeros += 1;
    if (leading_zeros == data.len) {
        const out = try allocator.alloc(u8, leading_zeros);
        @memset(out, 0);
        return out;
    }

    var bytes = try allocator.alloc(u8, data.len);
    defer allocator.free(bytes);
    var byt_len: usize = 0;

    for (data[leading_zeros..]) |c| {
        const v = b62Val(c) orelse return error.InvalidBase62Char;
        var carry: u32 = v;
        var j: usize = 0;
        while (j < byt_len or carry != 0) : (j += 1) {
            const val: u32 = if (j < byt_len) @as(u32, bytes[j]) * 62 + carry else carry;
            bytes[j] = @truncate(val);
            carry = val >> 8;
            if (j >= byt_len) byt_len = j + 1;
        }
    }

    const out = try allocator.alloc(u8, leading_zeros + byt_len);
    @memset(out[0..leading_zeros], 0);
    var i: usize = 0;
    while (i < byt_len) : (i += 1) {
        out[leading_zeros + i] = bytes[byt_len - 1 - i];
    }
    return out;
}

pub fn base62Confidence(data: []const u8) i32 {
    if (data.len < 4) return 0;
    var has_digit = false;
    var has_upper = false;
    var has_lower = false;
    for (data) |c| {
        if (b62Val(c) == null) return 0;
        if (c >= '0' and c <= '9') has_digit = true;
        if (c >= 'A' and c <= 'Z') has_upper = true;
        if (c >= 'a' and c <= 'z') has_lower = true;
    }
    // Base62 typically mixes classes; pure alpha is more often words/base64.
    if (!(has_digit and (has_upper or has_lower))) return 40;
    // Base62 is a pure radix conversion: it imposes no length quantum, no
    // padding and no reserved characters, so "this is valid Base62" says
    // almost nothing — every Base64 body, hex digest and English word without
    // punctuation qualifies. Confidence is therefore capped below the codecs
    // that do carry structure, and the decode has to win on the plaintext it
    // produces rather than on how well the input "matched".
    if (has_digit and has_upper and has_lower) return 62;
    if (has_digit and (has_upper or has_lower) and data.len >= 8) return 58;
    return 50;
}

// ═══════════════════════════════════════════════════════════════════
//  Quoted-Printable (RFC 2045 simplified)
// ═══════════════════════════════════════════════════════════════════

pub fn quotedPrintableEncode(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    var out: std.ArrayListUnmanaged(u8) = .empty;
    errdefer out.deinit(allocator);
    const hex = "0123456789ABCDEF";
    var line_len: usize = 0;
    for (data) |c| {
        // Always encode '=' so round-trips are lossless (RFC allows encoding any octet).
        const literal = ((c >= 33 and c <= 60) or (c >= 62 and c <= 126)) and c != '=';
        const need: usize = if (literal) 1 else if (c == 9 or c == 32) 1 else 3;
        if (line_len + need > 75) {
            try out.appendSlice(allocator, "=\r\n");
            line_len = 0;
        }
        if (literal or c == 9 or c == 32) {
            try out.append(allocator, c);
            line_len += 1;
        } else {
            try out.append(allocator, '=');
            try out.append(allocator, hex[c >> 4]);
            try out.append(allocator, hex[c & 0x0f]);
            line_len += 3;
        }
    }
    return try out.toOwnedSlice(allocator);
}

fn hexNibble(c: u8) ?u4 {
    return switch (c) {
        '0'...'9' => @intCast(c - '0'),
        'a'...'f' => @intCast(c - 'a' + 10),
        'A'...'F' => @intCast(c - 'A' + 10),
        else => null,
    };
}

pub fn quotedPrintableDecode(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    var out: std.ArrayListUnmanaged(u8) = .empty;
    errdefer out.deinit(allocator);
    var i: usize = 0;
    while (i < data.len) {
        const c = data[i];
        if (c == '=') {
            if (i + 1 < data.len and data[i + 1] == '\n') {
                i += 2;
                continue;
            }
            if (i + 2 < data.len and data[i + 1] == '\r' and data[i + 2] == '\n') {
                i += 3;
                continue;
            }
            if (i + 2 >= data.len) return error.InvalidQuotedPrintable;
            const hi = hexNibble(data[i + 1]) orelse return error.InvalidQuotedPrintable;
            const lo = hexNibble(data[i + 2]) orelse return error.InvalidQuotedPrintable;
            try out.append(allocator, (@as(u8, hi) << 4) | @as(u8, lo));
            i += 3;
        } else {
            try out.append(allocator, c);
            i += 1;
        }
    }
    return try out.toOwnedSlice(allocator);
}

pub fn quotedPrintableConfidence(data: []const u8) i32 {
    if (std.mem.indexOfScalar(u8, data, '=') == null) return 0;
    var i: usize = 0;
    var eq_hex: usize = 0;
    var soft: usize = 0;
    while (i < data.len) {
        if (data[i] == '=') {
            if (i + 1 < data.len and data[i + 1] == '\n') {
                soft += 1;
                i += 2;
                continue;
            }
            if (i + 2 < data.len and data[i + 1] == '\r' and data[i + 2] == '\n') {
                soft += 1;
                i += 3;
                continue;
            }
            if (i + 2 >= data.len) return 0;
            if (hexNibble(data[i + 1]) == null or hexNibble(data[i + 2]) == null) return 0;
            eq_hex += 1;
            i += 3;
        } else i += 1;
    }
    if (eq_hex == 0 and soft == 0) return 0;
    return if (eq_hex + soft >= 1) 86 else 0;
}

// ═══════════════════════════════════════════════════════════════════
//  UUencode (classic begin/end optional; body lines accepted)
// ═══════════════════════════════════════════════════════════════════

pub fn uuEncode(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    var out: std.ArrayListUnmanaged(u8) = .empty;
    errdefer out.deinit(allocator);
    try out.appendSlice(allocator, "begin 644 data\n");
    var i: usize = 0;
    while (i < data.len) {
        const chunk_len = @min(@as(usize, 45), data.len - i);
        try out.append(allocator, @intCast(chunk_len + 32));
        var j: usize = 0;
        while (j < chunk_len) {
            const b0: u8 = data[i + j];
            const b1: u8 = if (j + 1 < chunk_len) data[i + j + 1] else 0;
            const b2: u8 = if (j + 2 < chunk_len) data[i + j + 2] else 0;
            const n: u32 = (@as(u32, b0) << 16) | (@as(u32, b1) << 8) | b2;
            try out.append(allocator, @intCast(((n >> 18) & 0x3f) + 32));
            try out.append(allocator, @intCast(((n >> 12) & 0x3f) + 32));
            try out.append(allocator, @intCast(((n >> 6) & 0x3f) + 32));
            try out.append(allocator, @intCast((n & 0x3f) + 32));
            j += 3;
        }
        try out.append(allocator, '\n');
        i += chunk_len;
    }
    try out.appendSlice(allocator, "`\nend\n");
    return try out.toOwnedSlice(allocator);
}

fn uuChar(c: u8) u8 {
    // Space(32)..'_'(95); '`' is zero.
    if (c == '`') return 0;
    if (c < 32 or c > 95) return 0xff;
    return c - 32;
}

pub fn uuDecode(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    var out: std.ArrayListUnmanaged(u8) = .empty;
    errdefer out.deinit(allocator);
    var lines = std.mem.splitScalar(u8, data, '\n');
    var started = false;
    while (lines.next()) |raw_line| {
        var line = raw_line;
        if (line.len > 0 and line[line.len - 1] == '\r') line = line[0 .. line.len - 1];
        if (line.len == 0) continue;
        if (std.mem.startsWith(u8, line, "begin ")) {
            started = true;
            continue;
        }
        if (std.mem.eql(u8, line, "end")) break;
        if (!started and (line[0] < 32 or line[0] > 96)) continue;
        started = true;
        const len_char = uuChar(line[0]);
        if (len_char == 0xff) return error.InvalidUuencode;
        const expected = len_char;
        if (expected == 0) continue;
        var produced: usize = 0;
        var i: usize = 1;
        while (i + 3 < line.len and produced < expected) : (i += 4) {
            const a = uuChar(line[i]);
            const b = uuChar(line[i + 1]);
            const c = uuChar(line[i + 2]);
            const d = uuChar(line[i + 3]);
            if (a == 0xff or b == 0xff or c == 0xff or d == 0xff) return error.InvalidUuencode;
            const n: u32 = (@as(u32, a) << 18) | (@as(u32, b) << 12) | (@as(u32, c) << 6) | d;
            if (produced < expected) {
                try out.append(allocator, @truncate(n >> 16));
                produced += 1;
            }
            if (produced < expected) {
                try out.append(allocator, @truncate(n >> 8));
                produced += 1;
            }
            if (produced < expected) {
                try out.append(allocator, @truncate(n));
                produced += 1;
            }
        }
    }
    if (out.items.len == 0) return error.InvalidUuencode;
    return try out.toOwnedSlice(allocator);
}

pub fn uuConfidence(data: []const u8) i32 {
    if (std.mem.indexOf(u8, data, "begin ") != null and std.mem.indexOf(u8, data, "\nend") != null) return 96;
    // body-only: lines starting with length char and printable.
    if (data.len < 8) return 0;
    var lines: usize = 0;
    var ok_lines: usize = 0;
    var it = std.mem.splitScalar(u8, data, '\n');
    while (it.next()) |raw| {
        var line = raw;
        if (line.len > 0 and line[line.len - 1] == '\r') line = line[0 .. line.len - 1];
        if (line.len == 0) continue;
        lines += 1;
        if (line[0] >= 32 and line[0] <= 96 and line.len >= 1) ok_lines += 1;
    }
    if (lines >= 2 and ok_lines == lines and data[0] >= 32 and data[0] <= 77) return 60;
    return 0;
}

// ═══════════════════════════════════════════════════════════════════
//  zlib + Base64 transport wrapper
// ═══════════════════════════════════════════════════════════════════

pub fn zlibBase64Encode(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    const compressed = try zlibCompress(allocator, data);
    defer allocator.free(compressed);
    return try base.base64Encode(allocator, compressed);
}

pub fn zlibBase64Decode(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    const raw = try base.base64Decode(allocator, data);
    defer allocator.free(raw);
    return try zlibDecompress(allocator, raw);
}

fn zlibCompress(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    const flate = std.compress.flate;
    // output buffer for compressed bytes (header+body+footer overhead)
    var out_store = try allocator.alloc(u8, @max(data.len + 64, 256));
    defer allocator.free(out_store);
    var out_w: std.Io.Writer = .fixed(out_store);

    const window = try allocator.alloc(u8, flate.max_window_len);
    defer allocator.free(window);

    var comp = try flate.Compress.init(&out_w, window, .zlib, .level_1);
    try comp.writer.writeAll(data);
    try comp.writer.flush();
    try flate.Compress.finish(&comp);

    const n = out_w.end;
    return try allocator.dupe(u8, out_store[0..n]);
}

fn zlibDecompress(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    const flate = std.compress.flate;
    var in_r: std.Io.Reader = .fixed(data);
    const window = try allocator.alloc(u8, flate.max_window_len);
    defer allocator.free(window);
    var dec = flate.Decompress.init(&in_r, .zlib, window);
    return try dec.reader.allocRemaining(allocator, .unlimited);
}

pub fn zlibBase64Confidence(data: []const u8) i32 {
    // Must look like base64 and decode to zlib header 0x78 ..
    if (base64LooksOk(data) == 0) return 0;
    // Quick probe without full decode path when short.
    if (data.len < 8) return 0;
    return 74; // actual acceptance gated by reverseStep success + quality
}

fn base64LooksOk(data: []const u8) i32 {
    var clean: usize = 0;
    for (data) |c| {
        if (c == ' ' or c == '\n' or c == '\r' or c == '\t') continue;
        clean += 1;
        const ok = (c >= 'A' and c <= 'Z') or (c >= 'a' and c <= 'z') or (c >= '0' and c <= '9') or c == '+' or c == '/' or c == '=' or c == '-' or c == '_';
        if (!ok) return 0;
    }
    if (clean < 4) return 0;
    return 1;
}

test "base45 round-trip" {
    const a = std.testing.allocator;
    const enc = try base45Encode(a, "Hello!!");
    defer a.free(enc);
    const dec = try base45Decode(a, enc);
    defer a.free(dec);
    try std.testing.expectEqualStrings("Hello!!", dec);
}

test "base62 round-trip" {
    const a = std.testing.allocator;
    const enc = try base62Encode(a, "Hello, Base62!");
    defer a.free(enc);
    const dec = try base62Decode(a, enc);
    defer a.free(dec);
    try std.testing.expectEqualStrings("Hello, Base62!", dec);
}

test "quoted printable round-trip" {
    const a = std.testing.allocator;
    const enc = try quotedPrintableEncode(a, "a=b\n你好");
    defer a.free(enc);
    const dec = try quotedPrintableDecode(a, enc);
    defer a.free(dec);
    try std.testing.expectEqualStrings("a=b\n你好", dec);
}

test "uuencode round-trip" {
    const a = std.testing.allocator;
    const enc = try uuEncode(a, "Cat");
    defer a.free(enc);
    const dec = try uuDecode(a, enc);
    defer a.free(dec);
    try std.testing.expectEqualStrings("Cat", dec);
}

test "zlib base64 round-trip" {
    const a = std.testing.allocator;
    const enc = try zlibBase64Encode(a, "zlib compress me please!!!");
    defer a.free(enc);
    const dec = try zlibBase64Decode(a, enc);
    defer a.free(dec);
    try std.testing.expectEqualStrings("zlib compress me please!!!", dec);
}
