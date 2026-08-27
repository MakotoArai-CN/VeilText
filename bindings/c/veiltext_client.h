/* Minimal C client for VeilText HTTP API.
 *
 * Link with libcurl. For offline transforms, load
 * zig-out/bin/Wasm/veiltext-core.wasm via wasmtime/wasmer.
 */
#ifndef VEILTEXT_CLIENT_H
#define VEILTEXT_CLIENT_H

#ifdef __cplusplus
extern "C" {
#endif

/* POST JSON to base_url + path. Caller frees *out_body with free().
 * Returns HTTP status, or -1 on transport failure.
 */
int veiltext_http_post(const char *base_url, const char *path,
                       const char *json_body, char **out_body);

#ifdef __cplusplus
}
#endif
#endif
