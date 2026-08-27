const std = @import("std");

// Host-seeded entropy pool for freestanding wasm builds.
var rng_pool: [256]u8 = undefined;
var rng_idx: usize = 0;
var rng_ready: bool = false;

pub fn seed(src: []const u8) void {
    if (src.len == 0) return;
    var i: usize = 0;
    while (i < src.len) : (i += 1) {
        rng_pool[(rng_idx + i) % rng_pool.len] ^= src[i];
    }
    rng_idx = (rng_idx + src.len) % rng_pool.len;
    rng_ready = true;
}

pub fn ensureReady() void {
    if (rng_ready) return;
    var i: usize = 0;
    while (i < rng_pool.len) : (i += 1) {
        rng_pool[i] = @truncate(i *% 0x9E +% 0x5A);
    }
    rng_ready = true;
}

pub fn fill(buf: []u8) void {
    ensureReady();
    for (buf, 0..) |*b, i| {
        b.* = rng_pool[(rng_idx + i) % rng_pool.len];
        rng_pool[(rng_idx + i) % rng_pool.len] +%= 0x3C;
    }
    rng_idx = (rng_idx + buf.len) % rng_pool.len;
}
