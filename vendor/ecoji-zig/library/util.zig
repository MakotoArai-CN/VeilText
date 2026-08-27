const std = @import("std");

pub fn skipNewLines(reader: *std.Io.Reader) !?u21 {
    var char = try readCodePoint(reader) orelse return null;
    while (char == '\n' or char == '\r') {
        char = try readCodePoint(reader) orelse return null;
    }
    return char;
}

// TODO push upstream to zig std lib Reader type
fn readCodePoint(reader: *std.Io.Reader) !?u21 {
    const first = reader.peekByte() catch |err| {
        if (err == error.EndOfStream) {
            return null;
        }
        return err;
    };
    const len = try std.unicode.utf8ByteSequenceLength(first);
    switch (len) {
        1 => return try reader.takeByte(),
        2 => {
            const buf = try reader.takeArray(2);
            return try std.unicode.utf8Decode2(buf.*);
        },
        3 => {
            const buf = try reader.takeArray(3);
            return try std.unicode.utf8Decode3(buf.*);
        },
        4 => {
            const buf = try reader.takeArray(4);
            return try std.unicode.utf8Decode4(buf.*);
        },
        else => unreachable,
    }
}
