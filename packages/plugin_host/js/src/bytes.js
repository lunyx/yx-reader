// Byte helpers shared by the prelude.

/** Normalises ArrayBuffer / typed array / DataView / null to a Uint8Array. */
export function toU8(value) {
  if (value == null) return new Uint8Array(0);
  if (value instanceof Uint8Array) return value;
  if (value instanceof ArrayBuffer) return new Uint8Array(value);
  if (ArrayBuffer.isView(value)) return new Uint8Array(value.buffer, value.byteOffset, value.byteLength);
  throw new TypeError('Expected binary data');
}

/**
 * Exact-size ArrayBuffer copy. Binary data crosses to Dart as ArrayBuffer:
 * the engine converts typed arrays to slow boxed lists.
 */
export function toArrayBuffer(u8) {
  return u8.buffer.slice(u8.byteOffset, u8.byteOffset + u8.byteLength);
}

export const utf8Encode = (s) => new TextEncoder().encode(String(s));
export const utf8Decode = (b) => new TextDecoder().decode(toU8(b));

export function concatBytes(parts) {
  const total = parts.reduce((n, p) => n + p.byteLength, 0);
  const out = new Uint8Array(total);
  let offset = 0;
  for (const p of parts) { out.set(p, offset); offset += p.byteLength; }
  return out;
}
