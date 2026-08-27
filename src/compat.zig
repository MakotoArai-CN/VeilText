const std = @import("std");
const builtin = @import("builtin");

pub const Writer = std.Io.Writer;
pub const AllocatingWriter = std.Io.Writer.Allocating;

const is_freestanding = builtin.os.tag == .freestanding;

pub fn randomBytes(buffer: []u8) void {
    if (comptime is_freestanding) {
        @import("crypto/wasm_rng.zig").fill(buffer);
    } else {
        std.Options.debug_io.random(buffer);
    }
}

pub fn timestamp() i64 {
    if (comptime is_freestanding) return 0;
    return std.Io.Clock.real.now(std.Options.debug_io).toSeconds();
}

pub fn milliTimestamp() i64 {
    if (comptime is_freestanding) return 0;
    return std.Io.Clock.real.now(std.Options.debug_io).toMilliseconds();
}

pub fn cwd() std.Io.Dir {
    return std.Io.Dir.cwd();
}

pub fn makePath(path: []const u8) !void {
    if (comptime is_freestanding) return;
    try cwd().createDirPath(std.Options.debug_io, path);
}

/// Native-only Io handle. On freestanding this is not available.
pub fn processIo() std.Io {
    if (comptime is_freestanding) {
        @compileError("processIo is unavailable on freestanding targets");
    }
    return std.Options.debug_io;
}

/// Legacy alias for native modules (server, generator, asymmetric).
pub const io = if (is_freestanding)
    @as(std.Io, undefined)
else
    std.Options.debug_io;
