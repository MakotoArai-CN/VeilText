#include "ecoji.h"
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>

/*
 * Example command that can encoded and decode ecoji data to/from stdin/stdout.
 */
int main(int argc, char *argv[]) {
  if (argc == 2 && argv[1][0] == 'd') {
    return ecoji_decode(STDIN_FILENO, STDOUT_FILENO);
  } else if (argc == 4 && argv[1][0] == 'e') {
    if (argv[2][0] == '1') {
      return ecoji_encode(V1, STDIN_FILENO, STDOUT_FILENO, atoi(argv[3]));
    } else if (argv[2][0] == '2') {
      return ecoji_encode(V2, STDIN_FILENO, STDOUT_FILENO, atoi(argv[3]));
    }
  }

  printf("Usage: %s d\n", argv[0]);
  printf("       %s e 1|2 <wrap>\n", argv[0]);
  return 1;
}
