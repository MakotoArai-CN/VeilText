#ifndef ECOJI_H
#define ECOJI_H

#include <stddef.h>
#include <stdint.h>
#include <stdio.h>

/*
 * API for C library that implements ecoji.
 */

typedef enum { V1 = 1, V2 = 2 } ecoji_version;

typedef enum { NONE, ILLEGAL_CHAR, IO_ERROR } ecoji_error;

typedef struct {
  size_t amount;
  ecoji_error err;
} ecoji_result;

/*
 * Decodes ecoji from an input file descriptor and writes it to the output file
 * descriptor.  If successful returns an error of NONE.
 */
ecoji_error ecoji_decode(int input_fd, int output_fd);

/*
 * Encodes data from an input file descriptor as ecoji, using the specified
 * ecoji version, and writes to the output file descriptor.  If wrap is nonzero
 * will insert new lines after outputing more than wrap characters. If
 * successful returns an error of NONE.
 */
ecoji_error ecoji_encode(ecoji_version version, int input_fd, int output_fd,
                         uint32_t wrap);

/*
 * Computes the maximum size of the output data when encoding data of a given
 * input length.  Actual encoded lenght may be less.
 */
size_t ecoji_encode_len(size_t input_len);

/*
 * Encodes data from an input array as ecoji, using the specified ecoji version,
 * and writes to the output array.  Call ecoji_encode_len() to determine the
 * output array size.  Returns the actual size of the encoded data as long as
 * there was no error. If successful returns an error of NONE.
 */
ecoji_result ecoji_encode_bytes(ecoji_version version, char *input,
                                size_t input_len, char *output,
                                size_t output_len);

/*
 * Computes the maximum size of the output data when decoding data of a given
 * input length.  Actual decoded lenght may be less.
 */
size_t ecoji_decode_len(size_t input_len);

/*
 * Decodes ecoji from an input array and writes it to the output array.  Call
 * ecoji_decode_len()  to determine the output array size. Returns the actual
 * size of the decoded data as long as there was not error. If successful
 * returns an error of NONE.
 */
ecoji_result ecoji_decode_bytes(char *input, size_t input_len, char *output,
                                size_t output_len);

#endif
