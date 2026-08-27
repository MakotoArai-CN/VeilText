#!/bin/sh

# exit if any command fails
set -e

# build the example commands and link them against the C library
zig cc -I../library cmd.c ../library/libecoji.a -o ecoji
zig cc -I../library encode.c ../library/libecoji.a -o encode
zig cc -I../library decode.c ../library/libecoji.a -o decode
