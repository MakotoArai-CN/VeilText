# Ecoji library

Below is guide to the code in this directory.

 * [ecoji.zig](ecoji.zig) implements Ecoji in zig.  Has a few public functions that support encoding/decoding streams of data.
 * [ecoji.h](ecoji.h) defines a C API for ecoji.
 * [ecoji-c.zig](ecoji-c.zig) glue code that implements the C API, defined in ecoji.h, in Zig.  Calls public functions in ecoji.zig.
 * [ecoji-wasm.zig](ecoji-wasm.zig) glue code that implements a wasm API in Zig.  Calls public functions in ecoji.zig.  All exported functions in this file are meant to be called directly by javascript.
 * [build.sh](build.sh) builds a C static library and wasm static library.  Any C code can use ecoji.h and this static library to encode/decode ecoji.
