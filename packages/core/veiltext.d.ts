export type AlgoKind = 'codec' | 'hash' | 'keyed';
export type AlgoName =
  | 'base16' | 'base32' | 'base58' | 'base64' | 'base85' | 'base64url | 'base45' | 'base62''
  | 'sm4_cbc' | 'zuc' | 'aes_128_gcm' | 'aes_256_gcm' | 'chacha20_poly1305'
  | 'xchacha20_poly1305' | 'xsalsa20_poly1305' | 'aes_256_cbc'
  | 'sha256' | 'sha384' | 'sha512' | 'sha3_256' | 'sha3_512' | 'blake2b_256' | 'blake3' | 'md5' | 'sm3'
  | 'rot13' | 'url_encode' | 'xor' | 'emoji_text' | 'ecoji'
  | 'js_hex_escape' | 'js_unicode_escape' | 'js_binary_string'
  | 'js_jjencode' | 'js_aaencode' | 'js_jsfuck'
  | 'js_eval_wrap' | 'js_constructor_wrap' | 'js_base36_tostring'
  | 'bf_text' | 'bf_emoji';
export type HashAlgoName =
  | 'sha256' | 'sha384' | 'sha512' | 'sha3_256' | 'sha3_512' | 'blake2b_256' | 'blake3' | 'md5' | 'sm3';
export interface AlgoMeta { id: number; kind: AlgoKind }
export interface TransformOptions { key?: string | ArrayBufferView | ArrayBuffer }
export interface SmartDecodeOptions { key?: string; maxDepth?: number }
export interface SmartDecodeResult {
  plaintext: string; description: string; attempts: number; still_encoded: boolean; steps: string[];
}
export const ALGOS: Readonly<Record<AlgoName, AlgoMeta>>;
export class VeilTextError extends Error { readonly code: number }
export type LoadSource = string | URL | Request | Response | Promise<Response> | ArrayBuffer | ArrayBufferView;
export function load(source: LoadSource): Promise<VeilText>;
export default load;
export class VeilText {
  readonly abiVersion: number;
  seedFromHost(bytes?: number): void;
  supportedAlgorithms(): string;
  listAlgorithms(): string[];
  encode(algo: AlgoName | number, input: string | ArrayBufferView | ArrayBuffer, opts?: TransformOptions): string;
  decode(algo: AlgoName | number, input: string | ArrayBufferView | ArrayBuffer, opts?: TransformOptions): string;
  decodeBytes(algo: AlgoName | number, input: string | ArrayBufferView | ArrayBuffer, opts?: TransformOptions): Uint8Array;
  hash(algo: HashAlgoName | number, input: string | ArrayBufferView | ArrayBuffer): string;
  smartDecode(input: string | ArrayBufferView | ArrayBuffer, opts?: SmartDecodeOptions): SmartDecodeResult;
  pipeline(steps: Array<string | { type: string; key?: string }>, input: string | ArrayBufferView | ArrayBuffer, direction?: 'encode' | 'decode'): string;
}
