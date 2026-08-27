export { load, VeilText, VeilTextError, ALGOS } from './veiltext.js';
export { default } from './veiltext.js';
export const ALGO_GROUPS = [
  { id:'base', label:'Base', items:['base64','base64url','base32','base16','base58','base85','base45','base62'] },
  { id:'crypto', label:'Crypto', items:['aes_256_gcm','aes_128_gcm','chacha20_poly1305','xchacha20_poly1305','xsalsa20_poly1305','aes_256_cbc','sm4_cbc','zuc'] },
  { id:'hash', label:'Hash', items:['sha1','sha256','sha384','sha512','sha3_256','sha3_512','blake2b_256','blake3','sm3','md5'] },
  { id:'text', label:'Text / Emoji', items:['rot13','rot47','rot5','url_encode','xor','reverse','emoji_text','ecoji','quoted_printable','uuencode','zlib_base64','morse','atbash','bacon','vigenere','keyboard_shift','rail_fence','zero_width'] },
  { id:'js', label:'JS / BF', items:['js_hex_escape','js_unicode_escape','js_binary_string','js_jjencode','js_aaencode','js_jsfuck','js_eval_wrap','js_constructor_wrap','js_base36_tostring','bf_text','bf_emoji'] },
];
export function needsKey(algo){
  const k=String(algo||'');
  return k.includes('aes')||k.includes('chacha')||k.includes('xsalsa')||k.includes('sm4')||k==='zuc'||k==='sm2'||k==='xor'||k==='vigenere'||k==='rail_fence';
}
