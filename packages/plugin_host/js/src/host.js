// The single channel from JS to Dart. Dart registers `__yx_host(op, json, bytes)`
// returning a Promise of { json, bytes }. Op names and payloads are defined in
// lib/src/runtime/host_bridge.dart; keep both sides in sync.
import { toArrayBuffer, toU8 } from './bytes.js';

const native = globalThis.__yx_host;
delete globalThis.__yx_host; // plugins must not call the host directly

/**
 * @param {string} op
 * @param {object} args JSON-serialisable
 * @param {Uint8Array|null} [bytes]
 * @returns {Promise<{data: any, bytes: Uint8Array}>}
 */
export async function hostCall(op, args, bytes) {
  if (typeof native !== 'function') throw new Error('Host bridge unavailable');
  const reply = await native(op, JSON.stringify(args ?? null), bytes == null ? null : toArrayBuffer(toU8(bytes)));
  return { data: reply.json ? JSON.parse(reply.json) : null, bytes: toU8(reply.bytes) };
}

/** Fire-and-forget host call (write-behind persistence). Errors are logged. */
export function hostSend(op, args) {
  hostCall(op, args).catch((e) => console.warn(`host op ${op} failed: ${e && e.message}`));
}
