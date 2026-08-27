const std = @import("std");

// ═══════════════════════════════════════════════════════════════════
//  ROT family
// ═══════════════════════════════════════════════════════════════════

pub fn rot47(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    const out = try allocator.alloc(u8, data.len);
    for (data, 0..) |c, i| {
        if (c >= 33 and c <= 126) {
            out[i] = @intCast(33 + ((@as(u16, c) - 33 + 47) % 94));
        } else out[i] = c;
    }
    return out;
}

pub fn rot5(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    const out = try allocator.alloc(u8, data.len);
    for (data, 0..) |c, i| {
        out[i] = if (c >= '0' and c <= '9') @intCast('0' + ((c - '0' + 5) % 10)) else c;
    }
    return out;
}

// ═══════════════════════════════════════════════════════════════════
//  Atbash (A↔Z, a↔z)
// ═══════════════════════════════════════════════════════════════════

pub fn atbash(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    const out = try allocator.alloc(u8, data.len);
    for (data, 0..) |c, i| {
        out[i] = switch (c) {
            'A'...'Z' => 'Z' - (c - 'A'),
            'a'...'z' => 'z' - (c - 'a'),
            else => c,
        };
    }
    return out;
}

// ═══════════════════════════════════════════════════════════════════
//  Vigenère (key required, A-Z only; non-letters pass through)
// ═══════════════════════════════════════════════════════════════════

pub fn vigenereEncrypt(allocator: std.mem.Allocator, data: []const u8, key: []const u8) ![]u8 {
    if (key.len == 0) return error.MissingKey;
    const out = try allocator.alloc(u8, data.len);
    var ki: usize = 0;
    for (data, 0..) |c, i| {
        if ((c >= 'A' and c <= 'Z') or (c >= 'a' and c <= 'z')) {
            const shift = letterShift(key[ki % key.len]) orelse 0;
            ki += 1;
            out[i] = shiftLetter(c, shift);
        } else out[i] = c;
    }
    return out;
}

pub fn vigenereDecrypt(allocator: std.mem.Allocator, data: []const u8, key: []const u8) ![]u8 {
    if (key.len == 0) return error.MissingKey;
    const out = try allocator.alloc(u8, data.len);
    var ki: usize = 0;
    for (data, 0..) |c, i| {
        if ((c >= 'A' and c <= 'Z') or (c >= 'a' and c <= 'z')) {
            const shift = letterShift(key[ki % key.len]) orelse 0;
            ki += 1;
            out[i] = shiftLetter(c, @as(i16, 26) - shift);
        } else out[i] = c;
    }
    return out;
}

fn letterShift(c: u8) ?i16 {
    return switch (c) {
        'A'...'Z' => c - 'A',
        'a'...'z' => c - 'a',
        else => null,
    };
}

fn shiftLetter(c: u8, shift: i16) u8 {
    if (c >= 'A' and c <= 'Z') {
        const v = @mod(@as(i16, c - 'A') + shift, 26);
        return @intCast('A' + v);
    }
    if (c >= 'a' and c <= 'z') {
        const v = @mod(@as(i16, c - 'a') + shift, 26);
        return @intCast('a' + v);
    }
    return c;
}

// ═══════════════════════════════════════════════════════════════════
//  Morse (ITU, letters/digits/basic punct; words separated by " / ")
// ═══════════════════════════════════════════════════════════════════

const MorsePair = struct { ch: u8, code: []const u8 };

const morse_table = [_]MorsePair{
    .{ .ch = 'A', .code = ".-" },
    .{ .ch = 'B', .code = "-..." },
    .{ .ch = 'C', .code = "-.-." },
    .{ .ch = 'D', .code = "-.." },
    .{ .ch = 'E', .code = "." },
    .{ .ch = 'F', .code = "..-." },
    .{ .ch = 'G', .code = "--." },
    .{ .ch = 'H', .code = "...." },
    .{ .ch = 'I', .code = ".." },
    .{ .ch = 'J', .code = ".---" },
    .{ .ch = 'K', .code = "-.-" },
    .{ .ch = 'L', .code = ".-.." },
    .{ .ch = 'M', .code = "--" },
    .{ .ch = 'N', .code = "-." },
    .{ .ch = 'O', .code = "---" },
    .{ .ch = 'P', .code = ".--." },
    .{ .ch = 'Q', .code = "--.-" },
    .{ .ch = 'R', .code = ".-." },
    .{ .ch = 'S', .code = "..." },
    .{ .ch = 'T', .code = "-" },
    .{ .ch = 'U', .code = "..-" },
    .{ .ch = 'V', .code = "...-" },
    .{ .ch = 'W', .code = ".--" },
    .{ .ch = 'X', .code = "-..-" },
    .{ .ch = 'Y', .code = "-.--" },
    .{ .ch = 'Z', .code = "--.." },
    .{ .ch = '0', .code = "-----" },
    .{ .ch = '1', .code = ".----" },
    .{ .ch = '2', .code = "..---" },
    .{ .ch = '3', .code = "...--" },
    .{ .ch = '4', .code = "....-" },
    .{ .ch = '5', .code = "....." },
    .{ .ch = '6', .code = "-...." },
    .{ .ch = '7', .code = "--..." },
    .{ .ch = '8', .code = "---.." },
    .{ .ch = '9', .code = "----." },
    .{ .ch = '.', .code = ".-.-.-" },
    .{ .ch = ',', .code = "--..--" },
    .{ .ch = '?', .code = "..--.." },
    .{ .ch = '\'', .code = ".----." },
    .{ .ch = '!', .code = "-.-.--" },
    .{ .ch = '/', .code = "-..-." },
    .{ .ch = '(', .code = "-.--." },
    .{ .ch = ')', .code = "-.--.-" },
    .{ .ch = '&', .code = ".-..." },
    .{ .ch = ':', .code = "---..." },
    .{ .ch = ';', .code = "-.-.-." },
    .{ .ch = '=', .code = "-...-" },
    .{ .ch = '+', .code = ".-.-." },
    .{ .ch = '-', .code = "-....-" },
    .{ .ch = '_', .code = "..--.-" },
    .{ .ch = '"', .code = ".-..-." },
    .{ .ch = '$', .code = "...-..-" },
    .{ .ch = '@', .code = ".--.-." },
};

fn morseFor(ch: u8) ?[]const u8 {
    const up: u8 = if (ch >= 'a' and ch <= 'z') ch - 32 else ch;
    for (morse_table) |p| {
        if (p.ch == up) return p.code;
    }
    return null;
}

fn charForMorse(code: []const u8) ?u8 {
    for (morse_table) |p| {
        if (std.mem.eql(u8, p.code, code)) return p.ch;
    }
    return null;
}

pub fn morseEncode(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    var out: std.ArrayListUnmanaged(u8) = .empty;
    errdefer out.deinit(allocator);
    var first = true;
    var i: usize = 0;
    while (i < data.len) {
        const c = data[i];
        if (c == ' ' or c == '\t' or c == '\n' or c == '\r') {
            // collapse whitespace to word separator
            if (!first) try out.appendSlice(allocator, " / ");
            while (i < data.len and (data[i] == ' ' or data[i] == '\t' or data[i] == '\n' or data[i] == '\r')) i += 1;
            continue;
        }
        const code = morseFor(c) orelse return error.UnsupportedMorseChar;
        if (!first) try out.append(allocator, ' ');
        try out.appendSlice(allocator, code);
        first = false;
        i += 1;
    }
    return try out.toOwnedSlice(allocator);
}

pub fn morseDecode(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    var out: std.ArrayListUnmanaged(u8) = .empty;
    errdefer out.deinit(allocator);
    // Normalize: treat " / " or " /" or "/" between tokens as word break.
    var i: usize = 0;
    var token_start: ?usize = null;
    const flushToken = struct {
        fn call(start: usize, end: usize, o: *std.ArrayListUnmanaged(u8), a: std.mem.Allocator) !void {
            if (end <= start) return;
            const tok = std.mem.trim(u8, data_slice(start, end), " \t");
            if (tok.len == 0) return;
            if (std.mem.eql(u8, tok, "/")) {
                try o.append(a, ' ');
                return;
            }
            const ch = charForMorse(tok) orelse return error.InvalidMorseToken;
            try o.append(a, ch);
        }
        fn data_slice(start: usize, end: usize) []const u8 {
            _ = start;
            _ = end;
            return "";
        }
    };
    _ = flushToken;

    while (i <= data.len) : (i += 1) {
        const at_end = i == data.len;
        const c: u8 = if (at_end) ' ' else data[i];
        if (c == '.' or c == '-') {
            if (token_start == null) token_start = i;
            continue;
        }
        if (token_start) |s| {
            const tok = data[s..i];
            const ch = charForMorse(tok) orelse return error.InvalidMorseToken;
            try out.append(allocator, ch);
            token_start = null;
        }
        if (at_end) break;
        if (c == '/') {
            try out.append(allocator, ' ');
            // skip spaces around /
            while (i + 1 < data.len and data[i + 1] == ' ') i += 1;
            continue;
        }
        if (c == ' ' or c == '\t' or c == '\n' or c == '\r') {
            // letter separator; multiple spaces with / handled above
            continue;
        }
        return error.InvalidMorseChar;
    }
    return try out.toOwnedSlice(allocator);
}

pub fn morseConfidence(data: []const u8) i32 {
    if (data.len < 1) return 0;
    var dots: usize = 0;
    var dashes: usize = 0;
    var others: usize = 0;
    for (data) |c| {
        switch (c) {
            '.' => dots += 1,
            '-' => dashes += 1,
            ' ', '/', '\t', '\n', '\r' => {},
            else => others += 1,
        }
    }
    if (others > 0) return 0;
    if (dots + dashes < 1) return 0;
    return if (dots > 0 and dashes > 0) 92 else 80;
}

// ═══════════════════════════════════════════════════════════════════
//  Bacon cipher (I/J and U/V merged; A/B or a/b or ./-)
// ═══════════════════════════════════════════════════════════════════

const bacon_codes = [_][]const u8{
    "aaaaa", "aaaab", "aaaba", "aaabb", "aabaa",
    "aabab", "aabba", "aabbb", "abaaa", "abaab",
    "ababa", "ababb", "abbaa", "abbab", "abbba",
    "abbbb", "baaaa", "baaab", "baaba", "baabb",
    "babaa", "babab", "babba", "babbb",
};

fn baconIndex(c: u8) ?usize {
    const up: u8 = if (c >= 'a' and c <= 'z') c - 32 else c;
    if (up < 'A' or up > 'Z') return null;
    return switch (up) {
        'J' => 8,
        'K'...'U' => up - 'A' - 1,
        'V' => 19,
        'W'...'Z' => up - 'A' - 2,
        else => up - 'A',
    };
}

fn baconCharAt(idx: usize) u8 {
    return switch (idx) {
        0...8 => @intCast('A' + idx),
        9...19 => @intCast('A' + idx + 1),
        20...23 => @intCast('A' + idx + 2),
        else => 'A',
    };
}

pub fn baconEncode(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    var out: std.ArrayListUnmanaged(u8) = .empty;
    errdefer out.deinit(allocator);
    var first = true;
    for (data) |c| {
        if (c == ' ') {
            if (!first) try out.append(allocator, ' ');
            try out.append(allocator, '/');
            first = false;
            continue;
        }
        const idx = baconIndex(c) orelse return error.UnsupportedBaconChar;
        if (!first) try out.append(allocator, ' ');
        try out.appendSlice(allocator, bacon_codes[idx]);
        first = false;
    }
    return try out.toOwnedSlice(allocator);
}

fn normalizeBaconBit(c: u8) ?u8 {
    return switch (c) {
        'a', 'A', '.' => 'a',
        'b', 'B', '-' => 'b',
        else => null,
    };
}

pub fn baconDecode(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    var bits: std.ArrayListUnmanaged(u8) = .empty;
    defer bits.deinit(allocator);
    var out: std.ArrayListUnmanaged(u8) = .empty;
    errdefer out.deinit(allocator);

    const flush = struct {
        fn call(b: *std.ArrayListUnmanaged(u8), o: *std.ArrayListUnmanaged(u8), a: std.mem.Allocator) !void {
            if (b.items.len == 0) return;
            if (b.items.len % 5 != 0) return error.InvalidBaconLength;
            var i: usize = 0;
            while (i < b.items.len) : (i += 5) {
                const code = b.items[i .. i + 5];
                var found: ?u8 = null;
                for (bacon_codes, 0..) |bc, idx| {
                    if (std.mem.eql(u8, bc, code)) {
                        // map index back; J/V collapsed
                        found = baconCharAt(idx);
                        break;
                    }
                }
                try o.append(a, found orelse return error.InvalidBaconCode);
            }
            b.clearRetainingCapacity();
        }
    }.call;

    for (data) |c| {
        if (c == ' ' or c == '\t' or c == '\n' or c == '\r') continue;
        if (c == '/') {
            try flush(&bits, &out, allocator);
            try out.append(allocator, ' ');
            continue;
        }
        const bit = normalizeBaconBit(c) orelse return error.InvalidBaconChar;
        try bits.append(allocator, bit);
    }
    try flush(&bits, &out, allocator);
    return try out.toOwnedSlice(allocator);
}

pub fn baconConfidence(data: []const u8) i32 {
    if (data.len < 5) return 0;
    var ab: usize = 0;
    var other: usize = 0;
    for (data) |c| {
        if (normalizeBaconBit(c) != null) ab += 1 else if (c == ' ' or c == '/' or c == '\n' or c == '\r' or c == '\t') {} else other += 1;
    }
    if (other > 0 or ab < 5) return 0;
    return if (ab % 5 == 0) 88 else 70;
}

// ═══════════════════════════════════════════════════════════════════
//  Keyboard shift (QWERTY right/left by 1) — encode = shift right
// ═══════════════════════════════════════════════════════════════════

const qwerty_rows = [_][]const u8{
    "1234567890-=",
    "qwertyuiop[]\\",
    "asdfghjkl;'",
    "zxcvbnm,./",
    "QWERTYUIOP{}|",
    "ASDFGHJKL:\"",
    "ZXCVBNM<>?",
    "!@#$%^&*()_+",
};

fn keyboardShiftChar(c: u8, dir: i2) u8 {
    for (qwerty_rows) |row| {
        for (row, 0..) |ch, i| {
            if (ch == c) {
                if (dir > 0) {
                    if (i + 1 < row.len) return row[i + 1];
                    return row[0];
                } else {
                    if (i > 0) return row[i - 1];
                    return row[row.len - 1];
                }
            }
        }
    }
    return c;
}

pub fn keyboardShiftEncode(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    const out = try allocator.alloc(u8, data.len);
    for (data, 0..) |c, i| out[i] = keyboardShiftChar(c, 1);
    return out;
}

pub fn keyboardShiftDecode(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    const out = try allocator.alloc(u8, data.len);
    for (data, 0..) |c, i| out[i] = keyboardShiftChar(c, -1);
    return out;
}

// ═══════════════════════════════════════════════════════════════════
//  Rail fence (key = rail count as decimal string, default 3)
// ═══════════════════════════════════════════════════════════════════

fn parseRails(key: []const u8) usize {
    if (key.len == 0) return 3;
    var n: usize = 0;
    for (key) |c| {
        if (c < '0' or c > '9') return 3;
        n = n * 10 + (c - '0');
        if (n > 32) return 32;
    }
    return if (n < 2) 3 else n;
}

pub fn railFenceEncode(allocator: std.mem.Allocator, data: []const u8, key: []const u8) ![]u8 {
    const rails = parseRails(key);
    if (data.len <= rails) return try allocator.dupe(u8, data);
    var rows = try allocator.alloc(std.ArrayListUnmanaged(u8), rails);
    defer {
        for (rows) |*r| r.deinit(allocator);
        allocator.free(rows);
    }
    for (rows) |*r| r.* = .empty;

    var row: usize = 0;
    var down = true;
    for (data) |c| {
        try rows[row].append(allocator, c);
        if (down) {
            if (row + 1 == rails) {
                down = false;
                row -= 1;
            } else row += 1;
        } else {
            if (row == 0) {
                down = true;
                row += 1;
            } else row -= 1;
        }
    }
    var out: std.ArrayListUnmanaged(u8) = .empty;
    errdefer out.deinit(allocator);
    for (rows) |r| try out.appendSlice(allocator, r.items);
    return try out.toOwnedSlice(allocator);
}

pub fn railFenceDecode(allocator: std.mem.Allocator, data: []const u8, key: []const u8) ![]u8 {
    const rails = parseRails(key);
    if (data.len <= rails) return try allocator.dupe(u8, data);

    // mark pattern
    const pattern = try allocator.alloc(usize, data.len);
    defer allocator.free(pattern);
    var row: usize = 0;
    var down = true;
    for (pattern) |*p| {
        p.* = row;
        if (down) {
            if (row + 1 == rails) {
                down = false;
                row -= 1;
            } else row += 1;
        } else {
            if (row == 0) {
                down = true;
                row += 1;
            } else row -= 1;
        }
    }
    var counts = try allocator.alloc(usize, rails);
    defer allocator.free(counts);
    @memset(counts, 0);
    for (pattern) |p| counts[p] += 1;

    var offsets = try allocator.alloc(usize, rails);
    defer allocator.free(offsets);
    var acc: usize = 0;
    for (counts, 0..) |c, i| {
        offsets[i] = acc;
        acc += c;
    }
    var taken = try allocator.alloc(usize, rails);
    defer allocator.free(taken);
    @memset(taken, 0);

    const out = try allocator.alloc(u8, data.len);
    for (pattern, 0..) |p, i| {
        out[i] = data[offsets[p] + taken[p]];
        taken[p] += 1;
    }
    return out;
}

// ═══════════════════════════════════════════════════════════════════
//  Zero-width steganography (bits in ZWSP/ZWNJ)
//  UTF-8: U+200B = E2 80 8B, U+200C = E2 80 8C
//  Format: ZW chars only stream of bits, MSB first, padded to byte.
// ═══════════════════════════════════════════════════════════════════

const zw0 = [_]u8{ 0xe2, 0x80, 0x8b }; // bit 0
const zw1 = [_]u8{ 0xe2, 0x80, 0x8c }; // bit 1

pub fn zeroWidthEncode(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    var out: std.ArrayListUnmanaged(u8) = .empty;
    errdefer out.deinit(allocator);
    for (data) |byte| {
        var b = byte;
        var bit: u4 = 0;
        while (bit < 8) : (bit += 1) {
            const bitv = (b & 0x80) != 0;
            b <<= 1;
            try out.appendSlice(allocator, if (bitv) &zw1 else &zw0);
        }
    }
    return try out.toOwnedSlice(allocator);
}

pub fn zeroWidthDecode(allocator: std.mem.Allocator, data: []const u8) ![]u8 {
    var bits: std.ArrayListUnmanaged(u1) = .empty;
    defer bits.deinit(allocator);
    var i: usize = 0;
    while (i + 2 < data.len) {
        if (data[i] == 0xe2 and data[i + 1] == 0x80 and data[i + 2] == 0x8b) {
            try bits.append(allocator, 0);
            i += 3;
        } else if (data[i] == 0xe2 and data[i + 1] == 0x80 and data[i + 2] == 0x8c) {
            try bits.append(allocator, 1);
            i += 3;
        } else if (data[i] == ' ' or data[i] == '\n' or data[i] == '\r' or data[i] == '\t') {
            i += 1;
        } else {
            // allow carrier text around ZW — skip non-ZW
            i += 1;
        }
    }
    if (bits.items.len < 8) return error.InvalidZeroWidth;
    const out_len = bits.items.len / 8;
    const out = try allocator.alloc(u8, out_len);
    var bi: usize = 0;
    for (0..out_len) |oi| {
        var byte: u8 = 0;
        var k: u4 = 0;
        while (k < 8) : (k += 1) {
            byte = (byte << 1) | bits.items[bi];
            bi += 1;
        }
        out[oi] = byte;
    }
    return out;
}

pub fn zeroWidthConfidence(data: []const u8) i32 {
    var zw: usize = 0;
    var i: usize = 0;
    while (i + 2 < data.len) {
        if (data[i] == 0xe2 and data[i + 1] == 0x80 and (data[i + 2] == 0x8b or data[i + 2] == 0x8c)) {
            zw += 1;
            i += 3;
        } else i += 1;
    }
    if (zw < 8) return 0;
    return if (zw % 8 == 0) 94 else 80;
}

// ═══════════════════════════════════════════════════════════════════
//  Confidence helpers for ROT47 / Atbash (used by engine)
// ═══════════════════════════════════════════════════════════════════

pub fn rot47Confidence(data: []const u8) i32 {
    if (data.len < 4) return 0;
    var printable: usize = 0;
    var shiftedish: usize = 0;
    for (data) |c| {
        if (c >= 33 and c <= 126) {
            printable += 1;
            if (c < 'A' or (c > 'Z' and c < 'a') or c > 'z') shiftedish += 1;
        }
    }
    if (printable * 100 / data.len < 90) return 0;
    // Prefer when punctuation/digits dominate (typical ROT47 ciphertext look)
    if (shiftedish * 100 / data.len >= 30) return 68;
    return 45;
}

pub fn atbashConfidence(data: []const u8) i32 {
    if (data.len < 4) return 0;
    var letters: usize = 0;
    for (data) |c| {
        if ((c >= 'A' and c <= 'Z') or (c >= 'a' and c <= 'z')) letters += 1;
    }
    if (letters * 100 / data.len < 60) return 0;
    // Probe: if atbash raises english score, boost confidence.
    var tmp: [256]u8 = undefined;
    if (data.len > tmp.len) return 48;
    for (data, 0..) |c, i| {
        tmp[i] = switch (c) {
            'A'...'Z' => 'Z' - (c - 'A'),
            'a'...'z' => 'z' - (c - 'a'),
            else => c,
        };
    }
    // crude vowel gain
    var before_v: i32 = 0;
    var after_v: i32 = 0;
    for (data) |c| {
        const lc = if (c >= 'A' and c <= 'Z') c + 32 else c;
        if (lc == 'e' or lc == 't' or lc == 'a' or lc == 'o' or lc == 'i' or lc == 'n' or lc == 's') before_v += 1;
    }
    for (tmp[0..data.len]) |c| {
        const lc = if (c >= 'A' and c <= 'Z') c + 32 else c;
        if (lc == 'e' or lc == 't' or lc == 'a' or lc == 'o' or lc == 'i' or lc == 'n' or lc == 's') after_v += 1;
    }
    if (after_v > before_v) return 72;
    if (after_v == before_v and letters >= 4) return 55;
    return 48; // weak; engine requires English improvement
}

test "rot47 round-trip" {
    const a = std.testing.allocator;
    const e = try rot47(a, "Hello!");
    defer a.free(e);
    const d = try rot47(a, e);
    defer a.free(d);
    try std.testing.expectEqualStrings("Hello!", d);
}

test "atbash round-trip" {
    const a = std.testing.allocator;
    const e = try atbash(a, "Hello");
    defer a.free(e);
    try std.testing.expectEqualStrings("Svool", e);
    const d = try atbash(a, e);
    defer a.free(d);
    try std.testing.expectEqualStrings("Hello", d);
}

test "vigenere round-trip" {
    const a = std.testing.allocator;
    const e = try vigenereEncrypt(a, "AttackAtDawn", "LEMON");
    defer a.free(e);
    const d = try vigenereDecrypt(a, e, "LEMON");
    defer a.free(d);
    try std.testing.expectEqualStrings("AttackAtDawn", d);
}

test "morse round-trip" {
    const a = std.testing.allocator;
    const e = try morseEncode(a, "SOS HELP");
    defer a.free(e);
    const d = try morseDecode(a, e);
    defer a.free(d);
    try std.testing.expectEqualStrings("SOS HELP", d);
}

test "bacon round-trip" {
    const a = std.testing.allocator;
    const e = try baconEncode(a, "HI");
    defer a.free(e);
    const d = try baconDecode(a, e);
    defer a.free(d);
    try std.testing.expectEqualStrings("HI", d);
}

test "keyboard shift round-trip" {
    const a = std.testing.allocator;
    const e = try keyboardShiftEncode(a, "hello");
    defer a.free(e);
    const d = try keyboardShiftDecode(a, e);
    defer a.free(d);
    try std.testing.expectEqualStrings("hello", d);
}

test "rail fence round-trip" {
    const a = std.testing.allocator;
    const e = try railFenceEncode(a, "WEAREDISCOVEREDFLEEATONCE", "3");
    defer a.free(e);
    const d = try railFenceDecode(a, e, "3");
    defer a.free(d);
    try std.testing.expectEqualStrings("WEAREDISCOVEREDFLEEATONCE", d);
}

test "zero width round-trip" {
    const a = std.testing.allocator;
    const e = try zeroWidthEncode(a, "Hi");
    defer a.free(e);
    const d = try zeroWidthDecode(a, e);
    defer a.free(d);
    try std.testing.expectEqualStrings("Hi", d);
}
