const compat = @import("../compat.zig");

pub fn bytes(buf: []u8) void {
    compat.randomBytes(buf);
}
