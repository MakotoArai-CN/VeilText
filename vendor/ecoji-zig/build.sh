#!/bin/sh

# exit if any command fails
set -e

# build the C and wasm libraries
cd library
./build.sh

# build the C example command line application that uses the C library
cd ../example_c
./build.sh

#build the javascript example command line application that uses the wasm library
cd ../example_wasm
./build.sh

