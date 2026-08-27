const std = @import("std");
const ecoji = @import("ecoji.zig");
const c_api = @cImport(@cInclude("ecoji.h"));

const buffer_sizes = 16 * 1024;

fn translate_err(err: anyerror) c_api.ecoji_result {
    switch (err) {
        error.IllegalEcoji => return .{ .amount = 0, .err = c_api.ILLEGAL_CHAR },
        else => return .{ .amount = 0, .err = c_api.IO_ERROR },
    }
}

pub export fn ecoji_decode(input_fd: c_int, output_fd: c_int) c_api.ecoji_error {
    // allocate io buffers on the stack
    var inbuff: [buffer_sizes]u8 = undefined;
    var outbuff: [buffer_sizes]u8 = undefined;

    var buffr = std.fs.File.reader(.{ .handle = input_fd }, &inbuff);
    var buffw = std.fs.File.writer(.{ .handle = output_fd }, &outbuff);
    ecoji.decode(&buffr.interface, &buffw.interface) catch |err| {
        return translate_err(err).err;
    };
    // flush any output data that may be buffered
    buffw.end() catch |err| {
        return translate_err(err).err;
    };
    return 0;
}

pub export fn ecoji_encode(version: c_api.ecoji_version, input_fd: c_int, output_fd: c_int, wrap: u32) c_api.ecoji_error {
    // allocate io buffers on the stack
    var inbuff: [buffer_sizes]u8 = undefined;
    var outbuff: [buffer_sizes]u8 = undefined;

    var buffr = std.fs.File.reader(.{ .handle = input_fd }, &inbuff);
    var buffw = std.fs.File.writer(.{ .handle = output_fd }, &outbuff);
    ecoji.encode(&buffr.interface, &buffw.interface, version, wrap) catch |err| {
        return translate_err(err).err;
    };
    // flush any output data that may be buffered
    buffw.end() catch |err| {
        return translate_err(err).err;
    };
    return 0;
}

pub export fn ecoji_encode_bytes(version: c_api.ecoji_version, input: [*]u8, input_len: usize, output: [*]u8, output_len: usize) c_api.ecoji_result {
    var reader = std.Io.Reader.fixed(input[0..input_len]);
    var writer = std.Io.Writer.fixed(output[0..output_len]);

    ecoji.encode(&reader, &writer, version, 0) catch |err| return translate_err(err);
    const pos = output_len - writer.unusedCapacityLen();
    return .{ .amount = pos, .err = c_api.NONE };
}

pub export fn ecoji_decode_bytes(input: [*]u8, input_len: usize, output: [*]u8, output_len: usize) c_api.ecoji_result {
    var reader = std.Io.Reader.fixed(input[0..input_len]);
    var writer = std.Io.Writer.fixed(output[0..output_len]);

    ecoji.decode(&reader, &writer) catch |err| return translate_err(err);
    const pos = output_len - writer.unusedCapacityLen();
    return .{ .amount = pos, .err = c_api.NONE };
}

pub export fn ecoji_encode_len(size: usize) usize {
    return ecoji.encode_len(size);
}

pub export fn ecoji_decode_len(size: usize) usize {
    return ecoji.decode_len(size);
}
