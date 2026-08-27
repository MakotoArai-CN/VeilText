const std = @import("std");

// Fixed 256-symbol alphabet: one Unicode codepoint per byte value.
// Encode maps each input byte to alphabet[byte]; decode reverses it.
// This is true text<->emoji reversible encoding (not Brainfuck emoji).

pub const alphabet_codepoints = [_]u21{
    0x1F600, 0x1F601, 0x1F602, 0x1F603, 0x1F604, 0x1F605, 0x1F606, 0x1F607,
    0x1F608, 0x1F609, 0x1F60A, 0x1F60B, 0x1F60C, 0x1F60D, 0x1F60E, 0x1F60F,
    0x1F610, 0x1F611, 0x1F612, 0x1F613, 0x1F614, 0x1F615, 0x1F616, 0x1F617,
    0x1F618, 0x1F619, 0x1F61A, 0x1F61B, 0x1F61C, 0x1F61D, 0x1F61E, 0x1F61F,
    0x1F620, 0x1F621, 0x1F622, 0x1F623, 0x1F624, 0x1F625, 0x1F626, 0x1F627,
    0x1F628, 0x1F629, 0x1F62A, 0x1F62B, 0x1F62C, 0x1F62D, 0x1F62E, 0x1F62F,
    0x1F630, 0x1F631, 0x1F632, 0x1F633, 0x1F634, 0x1F635, 0x1F636, 0x1F637,
    0x1F638, 0x1F639, 0x1F63A, 0x1F63B, 0x1F63C, 0x1F63D, 0x1F63E, 0x1F63F,
    0x1F640, 0x1F641, 0x1F642, 0x1F643, 0x1F644, 0x1F645, 0x1F646, 0x1F647,
    0x1F648, 0x1F649, 0x1F64A, 0x1F64B, 0x1F64C, 0x1F64D, 0x1F64E, 0x1F64F,
    0x1F300, 0x1F301, 0x1F302, 0x1F303, 0x1F304, 0x1F305, 0x1F306, 0x1F307,
    0x1F308, 0x1F309, 0x1F30A, 0x1F30B, 0x1F30C, 0x1F30D, 0x1F30E, 0x1F30F,
    0x1F310, 0x1F311, 0x1F312, 0x1F313, 0x1F314, 0x1F315, 0x1F316, 0x1F317,
    0x1F318, 0x1F319, 0x1F31A, 0x1F31B, 0x1F31C, 0x1F31D, 0x1F31E, 0x1F31F,
    0x1F320, 0x1F321, 0x1F322, 0x1F323, 0x1F324, 0x1F325, 0x1F326, 0x1F327,
    0x1F328, 0x1F329, 0x1F32A, 0x1F32B, 0x1F32C, 0x1F32D, 0x1F32E, 0x1F32F,
    0x1F330, 0x1F331, 0x1F332, 0x1F333, 0x1F334, 0x1F335, 0x1F336, 0x1F337,
    0x1F338, 0x1F339, 0x1F33A, 0x1F33B, 0x1F33C, 0x1F33D, 0x1F33E, 0x1F33F,
    0x1F340, 0x1F341, 0x1F342, 0x1F343, 0x1F344, 0x1F345, 0x1F346, 0x1F347,
    0x1F348, 0x1F349, 0x1F34A, 0x1F34B, 0x1F34C, 0x1F34D, 0x1F34E, 0x1F34F,
    0x1F350, 0x1F351, 0x1F352, 0x1F353, 0x1F354, 0x1F355, 0x1F356, 0x1F357,
    0x1F358, 0x1F359, 0x1F35A, 0x1F35B, 0x1F35C, 0x1F35D, 0x1F35E, 0x1F35F,
    0x1F360, 0x1F361, 0x1F362, 0x1F363, 0x1F364, 0x1F365, 0x1F366, 0x1F367,
    0x1F368, 0x1F369, 0x1F36A, 0x1F36B, 0x1F36C, 0x1F36D, 0x1F36E, 0x1F36F,
    0x1F370, 0x1F371, 0x1F372, 0x1F373, 0x1F374, 0x1F375, 0x1F376, 0x1F377,
    0x1F378, 0x1F379, 0x1F37A, 0x1F37B, 0x1F37C, 0x1F37D, 0x1F37E, 0x1F37F,
    0x1F380, 0x1F381, 0x1F382, 0x1F383, 0x1F384, 0x1F385, 0x1F386, 0x1F387,
    0x1F388, 0x1F389, 0x1F38A, 0x1F38B, 0x1F38C, 0x1F38D, 0x1F38E, 0x1F38F,
    0x1F390, 0x1F391, 0x1F392, 0x1F393, 0x1F394, 0x1F395, 0x1F396, 0x1F397,
    0x1F398, 0x1F399, 0x1F39A, 0x1F39B, 0x1F39C, 0x1F39D, 0x1F39E, 0x1F39F,
    0x1F3A0, 0x1F3A1, 0x1F3A2, 0x1F3A3, 0x1F3A4, 0x1F3A5, 0x1F3A6, 0x1F3A7,
    0x1F3A8, 0x1F3A9, 0x1F3AA, 0x1F3AB, 0x1F3AC, 0x1F3AD, 0x1F3AE, 0x1F3AF,
};

pub fn encode(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    // Worst case: each codepoint is 4 UTF-8 bytes.
    var out: std.ArrayListUnmanaged(u8) = .empty;
    errdefer out.deinit(allocator);
    try out.ensureTotalCapacity(allocator, data.len * 4);
    for (data) |b| {
        var buf: [4]u8 = undefined;
        const n = try std.unicode.utf8Encode(alphabet_codepoints[b], &buf);
        try out.appendSlice(allocator, buf[0..n]);
    }
    return try out.toOwnedSlice(allocator);
}

pub fn decode(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    var out: std.ArrayListUnmanaged(u8) = .empty;
    errdefer out.deinit(allocator);
    var i: usize = 0;
    while (i < data.len) {
        const len = std.unicode.utf8ByteSequenceLength(data[i]) catch return error.InvalidEmojiEncoding;
        if (i + len > data.len) return error.InvalidEmojiEncoding;
        const cp = std.unicode.utf8Decode(data[i .. i + len]) catch return error.InvalidEmojiEncoding;
        const byte = codepointToByte(cp) orelse return error.InvalidEmojiEncoding;
        try out.append(allocator, byte);
        i += len;
    }
    return try out.toOwnedSlice(allocator);
}

fn codepointToByte(cp: u21) ?u8 {
    // Linear scan is fine for 256 symbols and keeps the table simple.
    for (alphabet_codepoints, 0..) |sym, idx| {
        if (sym == cp) return @intCast(idx);
    }
    return null;
}

/// Feature check for smart-decode: mostly alphabet codepoints and length >= 1.
pub fn looksLike(data: []const u8) bool {
    if (data.len < 4) return false;
    var i: usize = 0;
    var count: usize = 0;
    while (i < data.len) {
        const len = std.unicode.utf8ByteSequenceLength(data[i]) catch return false;
        if (i + len > data.len) return false;
        const cp = std.unicode.utf8Decode(data[i .. i + len]) catch return false;
        if (codepointToByte(cp) == null) return false;
        count += 1;
        i += len;
    }
    return count >= 1;
}

test "emoji text round-trip ascii" {
    const allocator = std.testing.allocator;
    const plain = "Hello, emoji!";
    const enc = try encode(allocator, plain);
    defer allocator.free(enc);
    try std.testing.expect(enc.len > plain.len);
    const dec = try decode(allocator, enc);
    defer allocator.free(dec);
    try std.testing.expectEqualStrings(plain, dec);
}

test "emoji text round-trip utf8" {
    const allocator = std.testing.allocator;
    const plain = "你好世界";
    const enc = try encode(allocator, plain);
    defer allocator.free(enc);
    const dec = try decode(allocator, enc);
    defer allocator.free(dec);
    try std.testing.expectEqualStrings(plain, dec);
}

test "emoji text round-trip binary" {
    const allocator = std.testing.allocator;
    var plain: [256]u8 = undefined;
    for (&plain, 0..) |*b, i| b.* = @intCast(i);
    const enc = try encode(allocator, &plain);
    defer allocator.free(enc);
    const dec = try decode(allocator, enc);
    defer allocator.free(dec);
    try std.testing.expectEqualSlices(u8, &plain, dec);
}

