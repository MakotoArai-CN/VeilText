# Ecoji Zig | 🏣🔉🦐🩻🍉👷🔬🙋

[Ecoji](https://github.com/keith-turner/ecoji) implementation in
[Zig](https://ziglang.org/) that provides C and
[wasm](https://webassembly.org/) libraries. The C library could potentially be
used to provide Ecoji support to any language and the wasm library could be
used to provide Ecoji support in web pages.

 * [Library code](./library/README.md)
 * [C example](./example_c/README.md)
 * [wasm example](./example_wasm/README.md)

The [implementation](https://github.com/keith-turner/ecoji/tree/gh-pages) of [ecoji.io](https://ecoji.io) uses the wasm generated from this project.  Its implementation was switched from golang wasm because the zig wasm was so much smaller.

## Building

With at least zig 0.15.1, run the [build.sh](./build.sh) script to build all libraries and examples.

```sh
./build.sh
```

## Zig is awesome

Wrote this project to learn Zig and get some hands on experience with the
language. The experience was very positive, the following are some things in Zig
that I really liked.

 * Reading and writing directly to/from I/O buffers like [here](https://codeberg.org/keith-turner/ecoji-zig/src/commit/322d0c6235682fdcfc176411f47e304b2b4c0d8f/library/ecoji.zig#L343) and [here](https://codeberg.org/keith-turner/ecoji-zig/src/commit/322d0c6235682fdcfc176411f47e304b2b4c0d8f/library/ecoji.zig#L446-L448).  In other languages, data is written to a temporary array and then copied to the I/O buffer.
 * Executing Zig code at compile to generate static data structures like [this](https://codeberg.org/keith-turner/ecoji-zig/src/commit/322d0c6235682fdcfc176411f47e304b2b4c0d8f/library/ecoji.zig#L64-L103).  The golang version of Ecoji generated Go code as a precompile step.  The Zig implementation is much more succinct and less cumbersome.
 * [Used](https://codeberg.org/keith-turner/ecoji-zig/src/commit/322d0c6235682fdcfc176411f47e304b2b4c0d8f/library/ecoji.zig#L41-L42) the variable length integer types for 10 bit Ecoji ordinals and 21 bit unicode code points.
 * Embedding test code [directly](https://codeberg.org/keith-turner/ecoji-zig/src/commit/322d0c6235682fdcfc176411f47e304b2b4c0d8f/library/ecoji.zig#L475-L484) in the code.
 * When writing code you often know of code paths that are not expected to be taken like [this](https://codeberg.org/keith-turner/ecoji-zig/src/commit/b5436bc6fa18569c1c007b370dad1eb4a7573760/library/ecoji.zig#L175-L179). Zigs language level support for this concept enables writing really clear and correct code.  In other languages, I will usually raise an error for these cases.  However that may not properly capture the semantics of it being a bug in the code.
 * Zig forces dealing with the null case in a very concise way that avoid lots of boiler plate code like [this](https://codeberg.org/keith-turner/ecoji-zig/src/commit/b5436bc6fa18569c1c007b370dad1eb4a7573760/library/ecoji.zig#L285-L288).  This leads to more concise and correct code because the null case can not be easily ignored like in other languages.
 * Error handling in Zig is similar to golang, however Zig makes it so much more concise and pleasant to deal with like [this](https://codeberg.org/keith-turner/ecoji-zig/src/commit/b5436bc6fa18569c1c007b370dad1eb4a7573760/library/ecoji.zig#L346-L349) and [this](https://codeberg.org/keith-turner/ecoji-zig/src/commit/b5436bc6fa18569c1c007b370dad1eb4a7573760/library/ecoji.zig#L321).
 * Zig has duck typing which is an awesome language feature, but I did not get a chance to use it.
 * Zigs handing of arrays covers when the length is known at runtime, known at compile time, and unknown.  Once you learn the nuances of this its very powerful like [this](https://codeberg.org/keith-turner/ecoji-zig/src/commit/b5436bc6fa18569c1c007b370dad1eb4a7573760/library/ecoji-wasm.zig#L47-L52)
 * The wasm code produced by Zig is orders of maginuted smaller than the wasm code produced by Golang.  This is because golang includes a large runtime component in its wasm code that does GC and other things.
