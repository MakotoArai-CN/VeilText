#!/bin/sh

# exit if any command fails
set -e

# run tests
zig test ecoji.zig

# build the C library
zig build-lib -O ReleaseSafe -I. -lc ecoji-c.zig --name ecoji

# build the wasm library
zig build-exe -O ReleaseSafe ecoji-wasm.zig -target wasm32-freestanding -fno-entry --export=ecoji_encode_bytes --export=ecoji_decode_bytes --export=ecoji_allocate --export=ecoji_deallocate --export=ecoji_encode_len --export=ecoji_decode_len --name ecoji
