#include "ecoji.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/*
 * Example command that will decode ecoji supplied as an argument on the command
 * line.
 */
int main(int argc, char *argv[]) {
  size_t inlen = strlen(argv[1]);
  size_t outlen =
      ecoji_decode_len(inlen) + 1; // add one for eventual null terminator
  char *outbuffer = malloc(outlen);
  ecoji_result result = ecoji_decode_bytes(argv[1], inlen, outbuffer, outlen);
  if (result.err != NONE) {
    return -1;
  }
  // null terminate to make a C string
  outbuffer[result.amount] = 0;
  printf("%s\n", outbuffer);
  free(outbuffer);
}
