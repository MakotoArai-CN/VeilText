const std = @import("std");
const ecoji = @import("ecoji.zig");
const io = std.io;

/// Encode data in wasm memory writing the output to another location in wasm
/// memory.  Javascript code should call the allocate functions to get wasm
/// memory and then should populate the input array in wasm memory with data
/// from javascript memory. After calling this function, javascript code should
/// copy the output data from wasm memory to java script memory and deallocate
/// the wasm memory.
pub export fn ecoji_encode_bytes(input: [*]u8, input_len: usize, output: [*]u8, output_len: usize) i32 {
    var reader = std.Io.Reader.fixed(input[0..input_len]);
    var writer = std.Io.Writer.fixed(output[0..output_len]);

    ecoji.encode(&reader, &writer, 2, 0) catch return -1;
    return @intCast(output_len - writer.unusedCapacityLen());
}

/// Decode data in wasm memory writing the output to another location in wasm
/// memory.  Use the allocate functions in javascript to safely get wasm memory.
pub export fn ecoji_decode_bytes(input: [*]u8, input_len: usize, output: [*]u8, output_len: usize) i32 {
    var reader = std.Io.Reader.fixed(input[0..input_len]);
    var writer = std.Io.Writer.fixed(output[0..output_len]);

    ecoji.decode(&reader, &writer) catch return -1;
    return @intCast(output_len - writer.unusedCapacityLen());
}

/// Call this in javascript to allocate wasm memory to copy data in javascript
/// to/from wasm. This allows Zig to be in control of memory.  Prior to
/// creating this function, wrote javascript code that wrote data to arbitrary
/// locations in wasm memory and this corrupted Zig static data causing strange
/// errors.  Letting the Zig allocator inform javascript code where it is safe
/// to write to wasm memory should avoid this problem.
pub export fn ecoji_allocate(bytes: usize) i32 {
    if (bytes == 0)
        return 0;
    if (bytes < 0)
        return -1;
    // TODO handle request greater then 2^31 and return -1
    const fatPtr = std.heap.wasm_allocator.alloc(u8, @intCast(bytes)) catch return -1;
    // Coerce the fat pointer to just a pointer to the beginning of the array.
    const ptr: [*]u8 = fatPtr.ptr;
    return @intCast(@intFromPtr(ptr));
}

// Call this in javascript to deallocate wasm memory that was previously allocated.
pub export fn ecoji_deallocate(address: usize, len: usize) void {
    if (len == 0)
        return;
    const ptr: [*]u8 = @ptrFromInt(address);
    // In Zig, fat pointers are like little structs with a length and pointer
    // field.  To deallocate the memory, need to recreate the fat pointer from
    // the pointer. This lets the allocator know the location and length of the
    // array that was allocated.
    const fatPtr: []u8 = ptr[0..len];
    std.heap.wasm_allocator.free(fatPtr);
}

/// Computes the maximum size of the output data when encoding data of a given
/// input length.  Actual encoded lenght may be less.
pub export fn ecoji_encode_len(size: usize) usize {
    return ecoji.encode_len(size);
}

/// Computes the maximum size of the output data when decoding data of a given
/// input length.  Actual decoded lenght may be less.
pub export fn ecoji_decode_len(size: usize) usize {
    return ecoji.decode_len(size);
}
