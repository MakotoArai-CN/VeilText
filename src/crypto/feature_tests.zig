const std = @import("std");
const engine = @import("engine.zig");
const gm_ecoji = @import("gm_ecoji.zig");

fn roundTrip(allocator: std.mem.Allocator, plain: []const u8, steps: []const engine.PipelineStep) !void {
    const enc = try engine.executePipeline(allocator, plain, steps);
    defer allocator.free(enc.ciphertext);
    defer allocator.free(enc.description);
    const dec = try engine.executeReversePipeline(allocator, enc.ciphertext, steps);
    defer allocator.free(dec.ciphertext);
    defer allocator.free(dec.description);
    try std.testing.expectEqualStrings(plain, dec.ciphertext);
}

test "feature: ecoji pipeline" {
    const a = std.testing.allocator;
    try roundTrip(a, "ecoji hello 你好", &[_]engine.PipelineStep{.{ .step_type = .ecoji }});
}

test "feature: emoji_text pipeline" {
    const a = std.testing.allocator;
    try roundTrip(a, "emoji text 测试", &[_]engine.PipelineStep{.{ .step_type = .emoji_text }});
}

test "feature: sm3 known vector" {
    const a = std.testing.allocator;
    const enc = try engine.executePipeline(a, "abc", &[_]engine.PipelineStep{.{ .step_type = .hash_sm3 }});
    defer a.free(enc.ciphertext);
    defer a.free(enc.description);
    try std.testing.expectEqualStrings("66c7f0f462eeedd9d1f2d46bdc10e4e24167c4875cf2f7a2297da02b8f4ba8e0", enc.ciphertext);
}

test "feature: sm4_cbc pipeline" {
    const a = std.testing.allocator;
    try roundTrip(a, "国密SM4", &[_]engine.PipelineStep{.{ .step_type = .sm4_cbc, .key = "password" }});
}

test "feature: zuc pipeline" {
    const a = std.testing.allocator;
    try roundTrip(a, "ZUC stream", &[_]engine.PipelineStep{.{ .step_type = .zuc, .key = "password" }});
}

test "feature: sm2 pipeline" {
    const a = std.testing.allocator;
    const keys = gm_ecoji.sm2GenerateKeyPair();
    const enc_steps = [_]engine.PipelineStep{.{ .step_type = .sm2, .key = &keys.public_hex }};
    const enc = try engine.executePipeline(a, "sm2 payload", &enc_steps);
    defer a.free(enc.ciphertext);
    defer a.free(enc.description);
    const dec_steps = [_]engine.PipelineStep{.{ .step_type = .sm2, .key = &keys.private_hex }};
    const dec = try engine.executeReversePipeline(a, enc.ciphertext, &dec_steps);
    defer a.free(dec.ciphertext);
    defer a.free(dec.description);
    try std.testing.expectEqualStrings("sm2 payload", dec.ciphertext);
}

test "feature: multi-layer auto decode" {
    const a = std.testing.allocator;
    // base64 -> ecoji
    const steps = [_]engine.PipelineStep{
        .{ .step_type = .base64 },
        .{ .step_type = .ecoji },
    };
    const enc = try engine.executePipeline(a, "auto-decode-me", &steps);
    defer a.free(enc.ciphertext);
    defer a.free(enc.description);

    const result = try engine.autoDecode(a, enc.ciphertext, &.{}, .{});
    defer result.deinit(a);
    try std.testing.expectEqualStrings("auto-decode-me", result.plaintext);
    try std.testing.expect(result.steps.len >= 1);
}

test "feature: layered base64+url+rot13 auto decode" {
    const a = std.testing.allocator;
    const steps = [_]engine.PipelineStep{
        .{ .step_type = .rot13 },
        .{ .step_type = .url_encode },
        .{ .step_type = .base64 },
    };
    const enc = try engine.executePipeline(a, "Hello Smart Decode", &steps);
    defer a.free(enc.ciphertext);
    defer a.free(enc.description);
    const result = try engine.autoDecode(a, enc.ciphertext, &.{}, .{ .max_depth = 8 });
    defer result.deinit(a);
    try std.testing.expectEqualStrings("Hello Smart Decode", result.plaintext);
}


test "feature: smart decode must not overdecode base64 NestedOK" {
    const a = std.testing.allocator;
    const enc = try engine.executePipeline(a, "NestedOK", &[_]engine.PipelineStep{.{ .step_type = .base64 }});
    defer a.free(enc.ciphertext);
    defer a.free(enc.description);
    const decoded = try engine.autoDecode(a, enc.ciphertext, &.{}, .{});
    defer decoded.deinit(a);
    try std.testing.expectEqualStrings("NestedOK", decoded.plaintext);
}

test "feature: smart decode keeps Password and peels its base64" {
    const a = std.testing.allocator;

    const plain = try engine.autoDecode(a, "Password", &.{}, .{});
    defer plain.deinit(a);
    try std.testing.expectEqualStrings("Password", plain.plaintext);
    try std.testing.expectEqual(@as(usize, 0), plain.steps.len);

    const padded = try engine.autoDecode(a, "UGFzc3dvcmQ=", &.{}, .{});
    defer padded.deinit(a);
    try std.testing.expectEqualStrings("Password", padded.plaintext);

    const abc = try engine.autoDecode(a, "YWJjZGVm", &.{}, .{});
    defer abc.deinit(a);
    try std.testing.expectEqualStrings("abcdef", abc.plaintext);

    const foo = try engine.autoDecode(a, "Zm9vYmFy", &.{}, .{});
    defer foo.deinit(a);
    try std.testing.expectEqualStrings("foobar", foo.plaintext);

    const alpha = try engine.autoDecode(a, "ABCDEFGH", &.{}, .{});
    defer alpha.deinit(a);
    try std.testing.expectEqualStrings("ABCDEFGH", alpha.plaintext);
}

test "feature: high-value codecs round-trip multi-round" {
    const a = std.testing.allocator;
    const general = [_][]const u8{ "Hi", "Hello VeilText!", "Cat", "a=b 你好", "0123456789" };
    const alpha_upper = [_][]const u8{ "HI", "HELLO", "CAT", "SOS HELP" };
    const general_steps = [_]engine.StepType{
        .base45,
        .base62,
        .rot47,
        .quoted_printable,
        .uuencode,
        .zlib_base64,
        .keyboard_shift,
        .zero_width,
    };
    // Round 1 + 2
    var round: usize = 0;
    while (round < 2) : (round += 1) {
        for (general_steps) |st| {
            for (general) |sample| {
                try roundTrip(a, sample, &[_]engine.PipelineStep{.{ .step_type = st }});
            }
        }
        for (alpha_upper) |sample| {
            try roundTrip(a, sample, &[_]engine.PipelineStep{.{ .step_type = .morse }});
            try roundTrip(a, sample, &[_]engine.PipelineStep{.{ .step_type = .atbash }});
            if (std.mem.indexOfScalar(u8, sample, ' ') == null) {
                try roundTrip(a, sample, &[_]engine.PipelineStep{.{ .step_type = .bacon }});
            }
        }
        try roundTrip(a, "0123456789", &[_]engine.PipelineStep{.{ .step_type = .rot5 }});
        try roundTrip(a, "AttackAtDawn", &[_]engine.PipelineStep{.{ .step_type = .vigenere, .key = "LEMON" }});
        try roundTrip(a, "WEAREDISCOVEREDFLEEATONCE", &[_]engine.PipelineStep{.{ .step_type = .rail_fence, .key = "3" }});
    }
}

test "feature: smart decode multi-round new codecs" {
    const a = std.testing.allocator;

    // Round A: distinctive formats
    {
        const enc = try engine.executePipeline(a, "SOS HELP", &[_]engine.PipelineStep{.{ .step_type = .morse }});
        defer a.free(enc.ciphertext);
        defer a.free(enc.description);
        const d = try engine.autoDecode(a, enc.ciphertext, &.{}, .{ .max_depth = 6 });
        defer d.deinit(a);
        try std.testing.expectEqualStrings("SOS HELP", d.plaintext);
    }
    {
        const enc = try engine.executePipeline(a, "HELLO", &[_]engine.PipelineStep{.{ .step_type = .bacon }});
        defer a.free(enc.ciphertext);
        defer a.free(enc.description);
        const d = try engine.autoDecode(a, enc.ciphertext, &.{}, .{ .max_depth = 6 });
        defer d.deinit(a);
        try std.testing.expectEqualStrings("HELLO", d.plaintext);
    }
    {
        const enc = try engine.executePipeline(a, "Hi", &[_]engine.PipelineStep{.{ .step_type = .zero_width }});
        defer a.free(enc.ciphertext);
        defer a.free(enc.description);
        const d = try engine.autoDecode(a, enc.ciphertext, &.{}, .{ .max_depth = 6 });
        defer d.deinit(a);
        try std.testing.expectEqualStrings("Hi", d.plaintext);
    }
    {
        const enc = try engine.executePipeline(a, "quoted=yes", &[_]engine.PipelineStep{.{ .step_type = .quoted_printable }});
        defer a.free(enc.ciphertext);
        defer a.free(enc.description);
        const d = try engine.autoDecode(a, enc.ciphertext, &.{}, .{ .max_depth = 6 });
        defer d.deinit(a);
        try std.testing.expectEqualStrings("quoted=yes", d.plaintext);
    }
    {
        const enc = try engine.executePipeline(a, "Cat", &[_]engine.PipelineStep{.{ .step_type = .uuencode }});
        defer a.free(enc.ciphertext);
        defer a.free(enc.description);
        const d = try engine.autoDecode(a, enc.ciphertext, &.{}, .{ .max_depth = 6 });
        defer d.deinit(a);
        try std.testing.expectEqualStrings("Cat", d.plaintext);
    }
    {
        const enc = try engine.executePipeline(a, "zlib payload multi", &[_]engine.PipelineStep{.{ .step_type = .zlib_base64 }});
        defer a.free(enc.ciphertext);
        defer a.free(enc.description);
        const d = try engine.autoDecode(a, enc.ciphertext, &.{}, .{ .max_depth = 6 });
        defer d.deinit(a);
        try std.testing.expectEqualStrings("zlib payload multi", d.plaintext);
    }

    // Round B: layered base45/base62 + base64 (selected outer steps help; also free auto)
    {
        const steps = [_]engine.PipelineStep{
            .{ .step_type = .base45 },
            .{ .step_type = .base64 },
        };
        const enc = try engine.executePipeline(a, "Layer45", &steps);
        defer a.free(enc.ciphertext);
        defer a.free(enc.description);
        const d = try engine.autoDecode(a, enc.ciphertext, &steps, .{ .max_depth = 8 });
        defer d.deinit(a);
        try std.testing.expectEqualStrings("Layer45", d.plaintext);
    }
    {
        const steps = [_]engine.PipelineStep{
            .{ .step_type = .base62 },
            .{ .step_type = .base64 },
        };
        const enc = try engine.executePipeline(a, "Layer62OK", &steps);
        defer a.free(enc.ciphertext);
        defer a.free(enc.description);
        const d = try engine.autoDecode(a, enc.ciphertext, &steps, .{ .max_depth = 8 });
        defer d.deinit(a);
        try std.testing.expectEqualStrings("Layer62OK", d.plaintext);
    }
    // Free/selected smart decode of base45 alone (selected avoids base45/base62 alphabet collisions)
    {
        const steps = [_]engine.PipelineStep{.{ .step_type = .base45 }};
        const enc = try engine.executePipeline(a, "Hello!!", &steps);
        defer a.free(enc.ciphertext);
        defer a.free(enc.description);
        const d = try engine.autoDecode(a, enc.ciphertext, &steps, .{ .max_depth = 6 });
        defer d.deinit(a);
        try std.testing.expectEqualStrings("Hello!!", d.plaintext);
    }
    {
        const steps = [_]engine.PipelineStep{.{ .step_type = .base62 }};
        const enc = try engine.executePipeline(a, "Hello62", &steps);
        defer a.free(enc.ciphertext);
        defer a.free(enc.description);
        const d = try engine.autoDecode(a, enc.ciphertext, &steps, .{ .max_depth = 6 });
        defer d.deinit(a);
        try std.testing.expectEqualStrings("Hello62", d.plaintext);
    }

    // Round C: selected-step classical / keyed
    {
        const steps = [_]engine.PipelineStep{.{ .step_type = .rot47 }};
        const enc = try engine.executePipeline(a, "Hello ROT47!", &steps);
        defer a.free(enc.ciphertext);
        defer a.free(enc.description);
        const d = try engine.autoDecode(a, enc.ciphertext, &steps, .{ .max_depth = 4 });
        defer d.deinit(a);
        try std.testing.expectEqualStrings("Hello ROT47!", d.plaintext);
    }
    {
        const steps = [_]engine.PipelineStep{.{ .step_type = .vigenere, .key = "LEMON" }};
        const enc = try engine.executePipeline(a, "AttackAtDawn", &steps);
        defer a.free(enc.ciphertext);
        defer a.free(enc.description);
        const d = try engine.autoDecode(a, enc.ciphertext, &steps, .{ .key = "LEMON", .max_depth = 4 });
        defer d.deinit(a);
        try std.testing.expectEqualStrings("AttackAtDawn", d.plaintext);
    }
    {
        const steps = [_]engine.PipelineStep{.{ .step_type = .rail_fence, .key = "3" }};
        const enc = try engine.executePipeline(a, "WEAREDISCOVERED", &steps);
        defer a.free(enc.ciphertext);
        defer a.free(enc.description);
        const d = try engine.autoDecode(a, enc.ciphertext, &steps, .{ .key = "3", .max_depth = 4 });
        defer d.deinit(a);
        try std.testing.expectEqualStrings("WEAREDISCOVERED", d.plaintext);
    }

    // Round D: must not over-peel natural words
    for ([_][]const u8{ "Password", "NestedOK", "Hello Smart Decode", "plain text" }) |s| {
        const d = try engine.autoDecode(a, s, &.{}, .{});
        defer d.deinit(a);
        try std.testing.expectEqualStrings(s, d.plaintext);
    }
}

test "feature: sha1 known vector" {
    const a = std.testing.allocator;
    const enc = try engine.executePipeline(a, "abc", &[_]engine.PipelineStep{.{ .step_type = .hash_sha1 }});
    defer a.free(enc.ciphertext);
    defer a.free(enc.description);
    try std.testing.expectEqualStrings("a9993e364706816aba3e25717850c26c9cd0d89d", enc.ciphertext);
}


test "feature: smart decode rot13 phrase free" {
    const a = std.testing.allocator;
    const d = try engine.autoDecode(a, "Uryyb Fzneg Qrpbqr", &.{}, .{ .max_depth = 8 });
    defer d.deinit(a);
    try std.testing.expectEqualStrings("Hello Smart Decode", d.plaintext);
}

test "feature: smart decode vigenere and rail with key free" {
    const a = std.testing.allocator;
    {
        const enc = try engine.executePipeline(a, "AttackAtDawn", &[_]engine.PipelineStep{.{ .step_type = .vigenere, .key = "LEMON" }});
        defer a.free(enc.ciphertext);
        defer a.free(enc.description);
        const d = try engine.autoDecode(a, enc.ciphertext, &.{}, .{ .key = "LEMON", .max_depth = 6 });
        defer d.deinit(a);
        try std.testing.expectEqualStrings("AttackAtDawn", d.plaintext);
    }
    {
        const enc = try engine.executePipeline(a, "WEAREDISCOVERED", &[_]engine.PipelineStep{.{ .step_type = .rail_fence, .key = "3" }});
        defer a.free(enc.ciphertext);
        defer a.free(enc.description);
        const d = try engine.autoDecode(a, enc.ciphertext, &.{}, .{ .key = "3", .max_depth = 6 });
        defer d.deinit(a);
        try std.testing.expectEqualStrings("WEAREDISCOVERED", d.plaintext);
    }
    {
        const enc = try engine.executePipeline(a, "Hello62", &[_]engine.PipelineStep{.{ .step_type = .base62 }});
        defer a.free(enc.ciphertext);
        defer a.free(enc.description);
        const d = try engine.autoDecode(a, enc.ciphertext, &.{}, .{ .max_depth = 6 });
        defer d.deinit(a);
        try std.testing.expectEqualStrings("Hello62", d.plaintext);
    }
}


test "feature: triple seal xor reverse base64 with key" {
    const a = std.testing.allocator;
    const plain = "sk-pub-9db75e1478ad3760fd3e85f6b1d8eb1f527a76d40a424ab1";
    const steps = [_]engine.PipelineStep{
        .{ .step_type = .xor, .key = "CLAUDE" },
        .{ .step_type = .reverse },
        .{ .step_type = .base64 },
    };
    const enc = try engine.executePipeline(a, plain, &steps);
    defer a.free(enc.ciphertext);
    defer a.free(enc.description);
    try std.testing.expectEqualStrings(
        "ciclYXN4InVwMXd7InJ2YCd9ISB8MXAudSNxbSR/JyN0Y3Z/JyR8YnV9JnBzNyV1bicxJWwnMA==",
        enc.ciphertext,
    );

    const dec = try engine.executeReversePipeline(a, enc.ciphertext, &steps);
    defer a.free(dec.ciphertext);
    defer a.free(dec.description);
    try std.testing.expectEqualStrings(plain, dec.ciphertext);

    // Intermediate after base64 only
    const mid = try engine.executeReversePipeline(a, enc.ciphertext, &[_]engine.PipelineStep{.{ .step_type = .base64 }});
    defer a.free(mid.ciphertext);
    defer a.free(mid.description);

    // Manual reverse+xor on intermediate
    const text_xf = @import("text.zig");
    const rev = try text_xf.reverseBytes(a, mid.ciphertext);
    defer a.free(rev);
    const xored = try text_xf.xorBytes(a, rev, "CLAUDE");
    defer a.free(xored);
    try std.testing.expectEqualStrings(plain, xored);

    // Smart on intermediate alone with key must unlock
    const smart_mid = try engine.autoDecode(a, mid.ciphertext, &.{}, .{ .key = "CLAUDE", .max_depth = 4 });
    defer smart_mid.deinit(a);
    if (!std.mem.eql(u8, plain, smart_mid.plaintext)) {
        std.debug.print("\nMID_FAIL got_len={d} steps={d} desc={s}\n", .{ smart_mid.plaintext.len, smart_mid.steps.len, smart_mid.description });
        for (smart_mid.steps) |st| std.debug.print(" mid_step={s}\n", .{st.name()});
        const n = @min(@as(usize, 50), smart_mid.plaintext.len);
        std.debug.print(" mid_out={s}\n", .{smart_mid.plaintext[0..n]});
    }
    try std.testing.expectEqualStrings(plain, smart_mid.plaintext);

    // Smart on full ciphertext with key
    const smart = try engine.autoDecode(a, enc.ciphertext, &.{}, .{ .key = "CLAUDE", .max_depth = 8 });
    defer smart.deinit(a);
    try std.testing.expectEqualStrings(plain, smart.plaintext);
    try std.testing.expect(smart.steps.len >= 2);
}

