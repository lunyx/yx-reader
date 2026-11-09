// @libs/fetch: mirrors LNReader src/plugins/helpers/fetch.ts.
// The User-Agent is applied by the host's HTTP client, not here.
import { parse as parseProto } from 'protobufjs';
import { Headers } from '../web/headers.js';
import { fetch } from '../web/fetch.js';
import { decodeText } from './text.js';

const DEFAULT_HEADERS = {
  'Connection': 'keep-alive',
  'Accept': '*/*',
  'Accept-Language': '*',
  'Sec-Fetch-Mode': 'cors',
  'Accept-Encoding': 'gzip, deflate',
  'Cache-Control': 'max-age=0',
};

// Same merge rules as LNReader's makeInit: plain-object headers are merged over
// the defaults; a Headers instance is left as is; no headers means defaults.
function makeInit(init) {
  if (init?.headers) {
    if (init.headers instanceof Headers) return init;
    return { ...init, headers: { ...DEFAULT_HEADERS, ...init.headers } };
  }
  return { ...init, headers: { ...DEFAULT_HEADERS } };
}

export function fetchApi(url, init) {
  return fetch(url, makeInit(init));
}

/** Returns '' on any failure, like LNReader. */
export async function fetchText(url, init, encoding) {
  try {
    const res = await fetch(url, makeInit(init));
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    return await decodeText(await res.bytes(), encoding);
  } catch {
    return '';
  }
}

/** gRPC-web over protobuf, as LNReader's fetchProto. */
export async function fetchProto(protoInit, url, init) {
  const root = parseProto(protoInit.proto).root;
  const RequestMessage = root.lookupType(protoInit.requestType);
  if (RequestMessage.verify(protoInit.requestData)) throw new Error('Invalid Proto');
  const encoded = RequestMessage.encode(protoInit.requestData).finish();
  const body = new Uint8Array(5 + encoded.length); // 1 flag byte + 4-byte big-endian length
  new DataView(body.buffer).setUint32(1, encoded.length);
  body.set(encoded, 5);

  const res = await fetch(url, { method: 'POST', ...makeInit(init), body });
  const payload = await res.bytes();
  if (payload.length < 5) throw new Error(`Invalid gRPC-web response (HTTP ${res.status}, ${payload.length} bytes)`);
  const length = new DataView(payload.buffer, payload.byteOffset, payload.byteLength).getUint32(1);
  return root.lookupType(protoInit.responseType).decode(payload.subarray(5, 5 + length));
}
