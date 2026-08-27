//! Plaintext plausibility scoring for smart decode.
//!
//! The smart-decode search needs one question answered well: "is this buffer
//! more likely to be readable content than the buffer it came from?" The old
//! engine answered it with a pile of shape-specific reject rules, which meant
//! any input whose shape nobody had anticipated silently decoded to nothing.
//!
//! This module answers it with a single bounded score in 0..1000 built from
//! evidence that generalizes: byte-class composition, UTF-8 validity, English
//! letter/bigram statistics, and a small common-word dictionary. Nothing here
//! knows about a specific codec, so adding a codec does not require adding
//! rules here.

const std = @import("std");

/// Short, high-frequency English words. Matching these is the strongest cheap
/// signal that a buffer is real text rather than an alphabet that happens to
/// decode. Kept small so lookup stays comptime-cheap.
const COMMON_WORDS = std.StaticStringMap(void).initComptime(.{
    .{"the"},   .{"be"},    .{"to"},     .{"of"},    .{"and"},   .{"a"},
    .{"in"},    .{"that"},  .{"have"},   .{"it"},    .{"for"},   .{"not"},
    .{"on"},    .{"with"},  .{"as"},     .{"you"},   .{"do"},    .{"at"},
    .{"this"},  .{"but"},   .{"his"},    .{"by"},    .{"from"},  .{"they"},
    .{"we"},    .{"say"},   .{"her"},    .{"she"},   .{"or"},    .{"an"},
    .{"will"},  .{"my"},    .{"one"},    .{"all"},   .{"would"}, .{"there"},
    .{"their"}, .{"what"},  .{"so"},     .{"up"},    .{"out"},   .{"if"},
    .{"about"}, .{"who"},   .{"get"},    .{"which"}, .{"go"},    .{"me"},
    .{"when"},  .{"make"},  .{"can"},    .{"like"},  .{"time"},  .{"no"},
    .{"just"},  .{"him"},   .{"know"},   .{"take"},  .{"into"},  .{"year"},
    .{"your"},  .{"good"},  .{"some"},   .{"could"}, .{"them"},  .{"see"},
    .{"other"}, .{"than"},  .{"then"},   .{"now"},   .{"look"},  .{"only"},
    .{"come"},  .{"over"},  .{"also"},   .{"back"},  .{"after"}, .{"use"},
    .{"two"},   .{"how"},   .{"our"},    .{"work"},  .{"first"}, .{"well"},
    .{"way"},   .{"even"},  .{"new"},    .{"want"},  .{"any"},   .{"these"},
    .{"give"},  .{"most"},  .{"is"},     .{"are"},   .{"was"},   .{"were"},
    .{"been"},  .{"has"},   .{"had"},    .{"said"},  .{"more"},  .{"very"},
    .{"hello"}, .{"world"}, .{"test"},   .{"user"},  .{"name"},  .{"error"},
    .{"data"},  .{"file"},  .{"code"},   .{"text"},  .{"here"},  .{"secret"},
    .{"key"},   .{"flag"},  .{"pass"},   .{"login"}, .{"admin"}, .{"message"},
});

/// The 40 most frequent English bigrams, used as a cheap language model.
const COMMON_BIGRAMS = [_][2]u8{
    .{ 't', 'h' }, .{ 'h', 'e' }, .{ 'i', 'n' }, .{ 'e', 'r' }, .{ 'a', 'n' },
    .{ 'r', 'e' }, .{ 'o', 'n' }, .{ 'a', 't' }, .{ 'e', 'n' }, .{ 'n', 'd' },
    .{ 't', 'i' }, .{ 'e', 's' }, .{ 'o', 'r' }, .{ 't', 'e' }, .{ 'o', 'f' },
    .{ 'e', 'd' }, .{ 'i', 's' }, .{ 'i', 't' }, .{ 'a', 'l' }, .{ 'a', 'r' },
    .{ 's', 't' }, .{ 't', 'o' }, .{ 'n', 't' }, .{ 'n', 'g' }, .{ 's', 'e' },
    .{ 'h', 'a' }, .{ 'a', 's' }, .{ 'o', 'u' }, .{ 'i', 'o' }, .{ 'l', 'e' },
    .{ 'v', 'e' }, .{ 'c', 'o' }, .{ 'm', 'e' }, .{ 'd', 'e' }, .{ 'h', 'i' },
    .{ 'r', 'i' }, .{ 'r', 'o' }, .{ 'i', 'c' }, .{ 'n', 'e' }, .{ 'e', 'a' },
};

/// Relative English letter frequency in parts per 10,000, index 0 = 'a'.
/// (Entries sum to ~10,000; 'e' = 12.70%, 'z' = 0.07%.)
const LETTER_FREQ = [26]u16{
    817, 150, 278, 425, 1270, 223, 202, 609, 697, 15,
    77,  403, 241, 675, 751,  193, 10,  599, 633, 906,
    276, 98,  236, 15,  197,  7,
};

pub const Composition = struct {
    len: usize,
    letters: usize,
    digits: usize,
    spaces: usize,
    punct: usize,
    /// Bytes < 32 that are not tab/newline/carriage-return, plus DEL.
    controls: usize,
    /// Bytes >= 128.
    high: usize,
    /// NUL bytes specifically — near-certain evidence of binary.
    nulls: usize,
    valid_utf8: bool,

    pub fn printableRatio(self: Composition) u32 {
        if (self.len == 0) return 0;
        const printable = self.letters + self.digits + self.spaces + self.punct;
        return @intCast(printable * 100 / self.len);
    }

    pub fn controlRatio(self: Composition) u32 {
        if (self.len == 0) return 0;
        return @intCast(self.controls * 100 / self.len);
    }

    pub fn letterRatio(self: Composition) u32 {
        if (self.len == 0) return 0;
        return @intCast(self.letters * 100 / self.len);
    }
};

pub fn analyze(data: []const u8) Composition {
    var c: Composition = .{
        .len = data.len,
        .letters = 0,
        .digits = 0,
        .spaces = 0,
        .punct = 0,
        .controls = 0,
        .high = 0,
        .nulls = 0,
        .valid_utf8 = std.unicode.utf8ValidateSlice(data),
    };
    for (data) |ch| {
        if (ch == 0) {
            c.nulls += 1;
            c.controls += 1;
        } else if (ch == '\n' or ch == '\r' or ch == '\t' or ch == ' ') {
            c.spaces += 1;
        } else if (ch < 32 or ch == 127) {
            c.controls += 1;
        } else if (ch >= 128) {
            c.high += 1;
        } else if ((ch >= 'a' and ch <= 'z') or (ch >= 'A' and ch <= 'Z')) {
            c.letters += 1;
        } else if (ch >= '0' and ch <= '9') {
            c.digits += 1;
        } else {
            c.punct += 1;
        }
    }
    return c;
}

/// True when the buffer contains bytes that essentially never occur in text a
/// user would want to read. This is the one hard gate in the search: a decode
/// producing binary is rejected outright rather than merely scored low.
pub fn looksBinary(data: []const u8) bool {
    if (data.len == 0) return true;
    const c = analyze(data);
    if (c.nulls > 0) return true;
    if (c.valid_utf8 and c.controlRatio() == 0) return false;
    // Allow a little control noise in long buffers, none in short ones.
    const budget: u32 = if (data.len >= 64) 2 else 0;
    return c.controlRatio() > budget;
}

/// Fraction (0..100) of alphabetic runs that are common English words.
fn dictionaryHitRatio(data: []const u8) u32 {
    var words: usize = 0;
    var hits: usize = 0;
    var buf: [32]u8 = undefined;
    var n: usize = 0;

    for (data) |ch| {
        const is_alpha = (ch >= 'a' and ch <= 'z') or (ch >= 'A' and ch <= 'Z');
        if (is_alpha) {
            if (n < buf.len) {
                buf[n] = if (ch >= 'A' and ch <= 'Z') ch + 32 else ch;
                n += 1;
            } else {
                n = buf.len + 1; // mark as over-long, cannot be a common word
            }
            continue;
        }
        if (n > 0 and n <= buf.len) {
            words += 1;
            if (COMMON_WORDS.has(buf[0..n])) hits += 1;
        } else if (n > buf.len) {
            words += 1;
        }
        n = 0;
    }
    if (n > 0 and n <= buf.len) {
        words += 1;
        if (COMMON_WORDS.has(buf[0..n])) hits += 1;
    } else if (n > buf.len) {
        words += 1;
    }

    if (words == 0) return 0;
    return @intCast(hits * 100 / words);
}

/// Fraction (0..100) of adjacent letter pairs that are common English bigrams.
fn bigramRatio(data: []const u8) u32 {
    var pairs: usize = 0;
    var hits: usize = 0;
    var prev: ?u8 = null;

    for (data) |ch| {
        const lower: ?u8 = if (ch >= 'a' and ch <= 'z')
            ch
        else if (ch >= 'A' and ch <= 'Z')
            ch + 32
        else
            null;

        if (lower) |cur| {
            if (prev) |p| {
                pairs += 1;
                for (COMMON_BIGRAMS) |bg| {
                    if (bg[0] == p and bg[1] == cur) {
                        hits += 1;
                        break;
                    }
                }
            }
            prev = cur;
        } else {
            prev = null;
        }
    }
    if (pairs == 0) return 0;
    return @intCast(hits * 100 / pairs);
}

/// Chi-square-style closeness of letter distribution to English, mapped to
/// 0..100 (higher = closer). Distinguishes real text from cipher alphabets
/// such as ROT13/Atbash output, which are letters but wrongly distributed.
fn letterFrequencyFit(data: []const u8) u32 {
    var counts = [_]usize{0} ** 26;
    var total: usize = 0;
    for (data) |ch| {
        const lower: u8 = if (ch >= 'A' and ch <= 'Z') ch + 32 else ch;
        if (lower >= 'a' and lower <= 'z') {
            counts[lower - 'a'] += 1;
            total += 1;
        }
    }
    if (total < 8) return 50; // too little evidence — stay neutral

    // Sum of absolute deviation from expected frequency, in parts per 10,000.
    var deviation: u32 = 0;
    for (counts, 0..) |cnt, i| {
        const observed: u32 = @intCast(cnt * 10_000 / total);
        const expected: u32 = LETTER_FREQ[i];
        deviation += if (observed > expected) observed - expected else expected - observed;
    }
    // Short real samples land near 9000 because each letter is quantized to a
    // large share; cipher alphabets and base blobs sit above 9100. Map the
    // discriminating 8500..10500 band onto 100..0 and clamp outside it.
    if (deviation <= 8500) return 100;
    if (deviation >= 10_500) return 0;
    return @intCast(100 - ((deviation - 8500) * 100 / 2000));
}

/// Vowel share of letters, as a percentage. Real text sits near 35-45%;
/// base-alphabet noise skews low, and some cipher outputs skew high.
fn vowelRatio(data: []const u8) u32 {
    var letters: usize = 0;
    var vowels: usize = 0;
    for (data) |ch| {
        const lower: u8 = if (ch >= 'A' and ch <= 'Z') ch + 32 else ch;
        if (lower >= 'a' and lower <= 'z') {
            letters += 1;
            if (lower == 'a' or lower == 'e' or lower == 'i' or lower == 'o' or lower == 'u') {
                vowels += 1;
            }
        }
    }
    if (letters == 0) return 0;
    return @intCast(vowels * 100 / letters);
}

/// Whether the buffer contains at least one recognizable English word, or is
/// short enough that the dictionary cannot be expected to fire. Used as a hard
/// gate on transforms that only make sense if the output is readable.
pub fn hasDictionaryWords(data: []const u8) bool {
    var buf: [32]u8 = undefined;
    var n: usize = 0;
    var longest: usize = 0;

    for (data) |ch| {
        const is_alpha = (ch >= 'a' and ch <= 'z') or (ch >= 'A' and ch <= 'Z');
        if (is_alpha) {
            if (n < buf.len) {
                buf[n] = if (ch >= 'A' and ch <= 'Z') ch + 32 else ch;
                n += 1;
            }
            continue;
        }
        if (n > 0) {
            if (COMMON_WORDS.has(buf[0..n])) return true;
            longest = @max(longest, n);
        }
        n = 0;
    }
    if (n > 0) {
        if (COMMON_WORDS.has(buf[0..n])) return true;
        longest = @max(longest, n);
    }

    // No dictionary hit. Accept anyway only when there was never a real word
    // to find — a couple of short letter runs prove nothing either way.
    return longest < 3;
}

/// Score how plausible `data` is as final, human-meaningful output.
/// Range 0..1000. This is the search's objective function: the decode path
/// whose result scores highest wins, so the scale must be comparable across
/// completely different codecs.
pub fn score(data: []const u8) i32 {
    if (data.len == 0) return 0;
    const c = analyze(data);

    // Binary is never a plausible final answer.
    if (c.nulls > 0) return 0;
    if (c.controlRatio() > 5) return 0;
    if (!c.valid_utf8 and c.high > 0) {
        // Invalid UTF-8 with high bytes is byte soup, not text in any encoding.
        return 0;
    }

    var s: i32 = 0;

    // ── Base: printable, well-formed bytes ────────────────────────────
    // Count valid non-ASCII as "readable" too, so UTF-8 text is not punished.
    const high_ratio: u32 = @intCast(c.high * 100 / c.len);
    const readable_ratio: u32 = @min(c.printableRatio() + high_ratio, 100);
    s += @intCast(readable_ratio * 2); // 0..200
    if (c.valid_utf8) s += 60;
    if (c.controls == 0) s += 60;

    // Non-ASCII that is valid UTF-8 is usually real text (CJK, accents, emoji)
    // and must not be punished for failing English tests. But "decodes as
    // UTF-8" is a weak property on short buffers — a couple of random bytes
    // form a valid sequence often enough that garbage would collect this bonus
    // and outrank real words. Require the non-ASCII to look like actual script:
    // enough of it to not be incidental, and made of characters that carry
    // meaning rather than combining marks or lone symbols.
    const utf8_text = c.valid_utf8 and c.high > 0 and isMeaningfulScript(data);
    if (utf8_text) s += 180;

    // Text made mostly of invisible code points carries no information for a
    // reader — it is a steganographic carrier, never a final answer. Without
    // this it scores as rich UTF-8 content and outranks the message inside it.
    const invisible = invisibleRatio(data);
    if (invisible >= 50) return @max(0, s - 400 - @as(i32, @intCast(invisible * 4)));

    // ── Language evidence ─────────────────────────────────────────────
    // These are ratios, so a buffer with two letters can report a perfect
    // bigram rate. Weight the whole block by how much evidence actually
    // backs it, or short symbol soup outscores real words.
    if (c.letters >= 3) {
        const dict = dictionaryHitRatio(data);
        const bigrams = bigramRatio(data);
        const freq = letterFrequencyFit(data);
        const vowels = vowelRatio(data);

        // Full weight at 16+ letters, proportionally less below that.
        const evidence: i32 = @intCast(@min(c.letters, @as(usize, 16)));

        var lang: i32 = 0;
        lang += @intCast(dict * 3); // 0..300 — strongest signal
        lang += @intCast(bigrams * 2); // 0..200
        lang += @intCast(freq); // 0..100

        // Plausible vowel share. Cipher alphabets and base blobs miss this.
        if (vowels >= 25 and vowels <= 55) {
            lang += 60;
        } else if (vowels < 10 or vowels > 70) {
            lang -= 80;
        }

        s += @divTrunc(lang * evidence, 16);
    } else if (!utf8_text) {
        // Digits/punctuation only (IDs, numbers, JSON scalars). Legitimate,
        // but weaker evidence than language, so it should lose to real text.
        s += 40;
    }

    // ── Structure evidence ────────────────────────────────────────────
    // Word boundaries strongly indicate prose rather than a token blob.
    if (c.spaces > 0 and c.spaces * 100 / c.len <= 30) s += 70;

    // Recognizable structured-data punctuation (JSON, URLs, code).
    if (hasStructuralMarkers(data)) s += 70;

    // Punctuation soup is characteristic of a wrong decode.
    const punct_ratio = c.punct * 100 / c.len;
    if (punct_ratio > 40) s -= @intCast(punct_ratio * 3);

    // Symbol vocabulary. Real content — prose, code, JSON, tokens — reuses a
    // small set of punctuation marks. A wrong decode (XOR under the wrong
    // alignment, say) scatters symbols across the ASCII range, producing many
    // distinct marks that each appear once. That dispersion is one of the few
    // signals that separates two buffers which are both fully printable.
    const distinct = distinctPunctuation(data);
    if (distinct > 3) s -= @intCast((distinct - 3) * 25);

    if (s < 0) return 0;
    if (s > 1000) return 1000;
    return s;
}

/// Whether non-ASCII content looks like real script rather than incidental
/// bytes that happen to form valid UTF-8.
///
/// A wrong decode routinely produces a byte pair that is technically valid
/// UTF-8 — a combining diacritic, a stray box-drawing glyph, a private-use
/// codepoint. Those must not earn the "this is real text" bonus, or garbage
/// like "~2~\u{356}r" outranks "foobar". Real non-ASCII text instead shows up
/// as a meaningful share of the buffer, in ranges people actually write in.
fn isMeaningfulScript(data: []const u8) bool {
    var total: usize = 0;
    var script: usize = 0;

    var it = std.unicode.Utf8Iterator{ .bytes = data, .i = 0 };
    while (it.nextCodepoint()) |cp| {
        total += 1;
        if (cp < 0x80) continue;
        const meaningful = switch (cp) {
            // Combining marks attach to a base character; alone they are noise.
            0x0300...0x036F => false,
            0x1AB0...0x1AFF => false,
            0x20D0...0x20FF => false,
            0xFE20...0xFE2F => false,
            // Private use and specials carry no defined meaning.
            0xE000...0xF8FF => false,
            0xFFF0...0xFFFF => false,
            // Latin-1 supplement punctuation/symbols (¡¢£¤¥¦§...) — common in
            // mojibake, rare in text people paste deliberately.
            0x00A0...0x00BF => false,
            0x00D7, 0x00F7 => false,
            else => true,
        };
        if (meaningful) script += 1;
    }

    if (total == 0) return false;
    // Incidental non-ASCII is a small fraction of an otherwise ASCII buffer.
    // Genuine non-English text is dominated by its own script.
    return script * 100 / total >= 30;
}

/// Percentage of code points that render as nothing: zero-width space/joiner,
/// word joiner, BOM, and the directional-formatting range. Used to recognize
/// steganographic carriers, which are valid UTF-8 but unreadable.
fn invisibleRatio(data: []const u8) u32 {
    var total: usize = 0;
    var hidden: usize = 0;
    var it = std.unicode.Utf8Iterator{ .bytes = data, .i = 0 };
    while (it.nextCodepoint()) |cp| {
        total += 1;
        const is_hidden = switch (cp) {
            0x200B...0x200F => true, // zero-width space/non-joiner/joiner, LRM/RLM
            0x202A...0x202E => true, // directional embedding/override
            0x2060...0x2064 => true, // word joiner, invisible operators
            0xFEFF => true, // BOM / zero-width no-break space
            else => false,
        };
        if (is_hidden) hidden += 1;
    }
    if (total == 0) return 0;
    return @intCast(hidden * 100 / total);
}

/// Number of distinct punctuation characters used. Meaningful text draws from
/// a small symbol vocabulary; garbled output samples the ASCII range broadly.
fn distinctPunctuation(data: []const u8) u32 {
    var seen = [_]bool{false} ** 128;
    var count: u32 = 0;
    for (data) |ch| {
        if (ch >= 128) continue;
        const is_punct = ch >= 33 and ch <= 126 and
            !((ch >= 'a' and ch <= 'z') or (ch >= 'A' and ch <= 'Z') or (ch >= '0' and ch <= '9'));
        if (is_punct and !seen[ch]) {
            seen[ch] = true;
            count += 1;
        }
    }
    return count;
}

/// Markers of structured text people actually paste: JSON, URLs, key=value,
/// code. Presence is decode-independent evidence that we landed on content.
fn hasStructuralMarkers(data: []const u8) bool {
    const markers = [_][]const u8{
        "http://", "https://", "://",  "{\"",  "\":",  "\":\"",
        "</",      "/>",       "()",   "();",  " = ",  "==",
        "@",       ".com",     ".org", ".net", "flag{", "CTF{",
    };
    for (markers) |m| {
        if (std.mem.indexOf(u8, data, m) != null) return true;
    }
    return false;
}

/// Confidence (0..100) that `data` is already a satisfying final answer, used
/// to decide whether to keep peeling. Deliberately distinct from `score`:
/// a buffer can be plausible text yet still obviously be an encoded layer.
pub fn terminalConfidence(data: []const u8) i32 {
    const s = score(data);
    return @intCast(@min(@as(i32, 100), @divTrunc(s * 100, 700)));
}

// ═══════════════════════════════════════════════════════════════════
//  Tests
// ═══════════════════════════════════════════════════════════════════

test "score: real text beats encoded blobs" {
    const plain = score("Hello, world! This is a test message.");
    const b64 = score("SGVsbG8sIHdvcmxkISBUaGlzIGlzIGEgdGVzdCBtZXNzYWdlLg==");
    try std.testing.expect(plain > b64);
}

test "score: real text beats rot13 of itself" {
    const plain = score("The quick brown fox jumps over the lazy dog");
    const rot = score("Gur dhvpx oebja sbk whzcf bire gur ynml qbt");
    try std.testing.expect(plain > rot);
}

test "score: binary scores zero" {
    try std.testing.expectEqual(@as(i32, 0), score(&[_]u8{ 0x00, 0x01, 0x02, 0xff }));
    try std.testing.expectEqual(@as(i32, 0), score(&[_]u8{ 0x8a, 0x1f, 0x00, 0x03, 0x91 }));
}

test "score: utf8 text is recognized" {
    try std.testing.expect(score("你好世界") > 300);
    try std.testing.expect(score("こんにちは") > 300);
}

test "score: short inputs still score" {
    try std.testing.expect(score("hi") > 0);
    try std.testing.expect(score("test") > 0);
}

test "looksBinary: separates text from bytes" {
    try std.testing.expect(!looksBinary("hello"));
    try std.testing.expect(!looksBinary("你好"));
    try std.testing.expect(looksBinary(&[_]u8{ 0x00, 0x01 }));
    try std.testing.expect(looksBinary(&[_]u8{ 0x8a, 0x1f, 0x03 }));
}

test "dictionary and bigram ratios respond to English" {
    try std.testing.expect(dictionaryHitRatio("the quick brown fox") > 0);
    try std.testing.expectEqual(@as(u32, 0), dictionaryHitRatio("xqzj vbnm"));
    try std.testing.expect(bigramRatio("the there then") > bigramRatio("xqzjvbnm"));
}

test "letter frequency fit prefers English over cipher alphabet" {
    const english = letterFrequencyFit("the quick brown fox jumps over the lazy dog and runs");
    const cipher = letterFrequencyFit("zqxjvkwyzqxjvkwyzqxjvkwyzqxjvkwyzqxjvkwy");
    try std.testing.expect(english > cipher);
}
