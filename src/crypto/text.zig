const std = @import("std");

/// ROT13 for ASCII letters; other bytes pass through.
pub fn rot13(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    const out = try allocator.alloc(u8, data.len);
    for (data, 0..) |c, i| {
        out[i] = switch (c) {
            'A'...'M', 'a'...'m' => c + 13,
            'N'...'Z', 'n'...'z' => c - 13,
            else => c,
        };
    }
    return out;
}

/// XOR every byte with a repeating key. Empty key is an error.
pub fn xorBytes(allocator: std.mem.Allocator, data: []const u8, key: []const u8) ![]u8 {
    if (key.len == 0) return error.MissingKey;
    const out = try allocator.alloc(u8, data.len);
    for (data, 0..) |c, i| {
        out[i] = c ^ key[i % key.len];
    }
    return out;
}

/// Reverse byte order (CTF "三重封印" style layer).
pub fn reverseBytes(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    const out = try allocator.alloc(u8, data.len);
    if (data.len == 0) return out;
    var i: usize = 0;
    while (i < data.len) : (i += 1) {
        out[i] = data[data.len - 1 - i];
    }
    return out;
}

/// Percent-encode bytes (uppercase hex).
pub fn urlEncode(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    var out: std.ArrayListUnmanaged(u8) = .empty;
    errdefer out.deinit(allocator);
    const hex = "0123456789ABCDEF";
    for (data) |c| {
        const unreserved = (c >= 'A' and c <= 'Z') or
            (c >= 'a' and c <= 'z') or
            (c >= '0' and c <= '9') or
            c == '-' or c == '_' or c == '.' or c == '~';
        if (unreserved) {
            try out.append(allocator, c);
        } else {
            try out.append(allocator, '%');
            try out.append(allocator, hex[c >> 4]);
            try out.append(allocator, hex[c & 0x0f]);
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

/// Percent-decode. Invalid sequences return error.
pub fn urlDecode(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    var out: std.ArrayListUnmanaged(u8) = .empty;
    errdefer out.deinit(allocator);
    var i: usize = 0;
    while (i < data.len) {
        const c = data[i];
        if (c == '%') {
            if (i + 2 >= data.len) return error.InvalidPercentEncoding;
            const hi = hexNibble(data[i + 1]) orelse return error.InvalidPercentEncoding;
            const lo = hexNibble(data[i + 2]) orelse return error.InvalidPercentEncoding;
            try out.append(allocator, (@as(u8, hi) << 4) | @as(u8, lo));
            i += 3;
        } else if (c == '+') {
            try out.append(allocator, ' ');
            i += 1;
        } else {
            try out.append(allocator, c);
            i += 1;
        }
    }
    return try out.toOwnedSlice(allocator);
}

test "rot13 round-trip" {
    const allocator = std.testing.allocator;
    const a = try rot13(allocator, "Hello, World!");
    defer allocator.free(a);
    try std.testing.expectEqualStrings("Uryyb, Jbeyq!", a);
    const b = try rot13(allocator, a);
    defer allocator.free(b);
    try std.testing.expectEqualStrings("Hello, World!", b);
}

test "xor round-trip" {
    const allocator = std.testing.allocator;
    const enc = try xorBytes(allocator, "secret", "key");
    defer allocator.free(enc);
    const dec = try xorBytes(allocator, enc, "key");
    defer allocator.free(dec);
    try std.testing.expectEqualStrings("secret", dec);
}

test "url encode/decode" {
    const allocator = std.testing.allocator;
    const enc = try urlEncode(allocator, "a b/c");
    defer allocator.free(enc);
    try std.testing.expectEqualStrings("a%20b%2Fc", enc);
    const dec = try urlDecode(allocator, enc);
    defer allocator.free(dec);
    try std.testing.expectEqualStrings("a b/c", dec);
}


test "reverseBytes round-trip" {
    const allocator = std.testing.allocator;
    const a = try reverseBytes(allocator, "Hello");
    defer allocator.free(a);
    try std.testing.expectEqualStrings("olleH", a);
    const b = try reverseBytes(allocator, a);
    defer allocator.free(b);
    try std.testing.expectEqualStrings("Hello", b);
}
