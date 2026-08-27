# Javascript and wasm example

This directory contains a javascript command line [example](ecoji-cmd.js) that
uses the wasm library from [../library](../library).  This example code can be
run using nodejs.  Currently this example expects the wasm file to be in the
directory where it runs and that is why the [build script](./build.sh) copies
it. Below is what running this looks like. 

```
echo "Zig is awesome" | node ./ecoji-cmd.js e
🐺🪲💙🌱💝📘🦪🤒💞🙁🛫🧖
```

The following resources were useful when creating the wasm library and example.

https://ziglang.org/documentation/master/#WebAssembly
https://blog.mjgrzymek.com/blog/zigwasm
