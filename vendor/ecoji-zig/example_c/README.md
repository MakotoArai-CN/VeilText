# C examples

This direcory contains the following examples of using the C library created in [../library](../library).

 * [cmd.c](cmd.c) example that can decode/encode data from stdin and write to stdout.
 * [decode.c](decode.c) example that decodes a string passed on the command line.
 * [encode.c](encode.c) example that encodes a string passed on the command line.
 * [build.sh](build.sh) script that builds the examples and links them against the ecoji C static library.

Below is what running these examples look like. 

```
$ echo "Zig is awesome" | ./ecoji e 2 72
🐺🪲💙🌱💝📘🦪🤒💞🙁🛫🧖
$ echo 🐺🪲💙🌱💝📘🦪🤒💞🙁🛫🧖 | ./ecoji d
Zig is awesome
$ ./encode "Zig is awesome"
🐺🪲💙🌱💝📘🦪🤒💞🙁🛫🛼
$ ./decode 🐺🪲💙🌱💝📘🦪🤒💞🙁🛫🛼
Zig is awesome
$ echo "not ecoji data" | ./ecoji d
$ echo $?
2
```

The ecoji executable built from cmd.c can be used to run the [ecoji
tests](https://github.com/keith-turner/ecoji/tree/main/test_scripts).  Doing
this ensures the Zig implementation passes all the Ecoji test.

