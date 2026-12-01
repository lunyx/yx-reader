// Browser-style fetch/Response on top of the host's "fetch" op.
import { Blob } from './blob.js';
import { FormData, encodeMultipart } from './form_data.js';
import { Headers, headersToObject } from './headers.js';
import { hostCall } from '../host.js';
import { toArrayBuffer, toU8, utf8Decode, utf8Encode } from '../bytes.js';

export class Response {
  #bytes;
  #used = false;

  constructor(body = null, init = {}) {
    this.#bytes = body == null ? new Uint8Array(0)
      : typeof body === 'string' ? utf8Encode(body)
      : body instanceof Blob ? body._bytes()
      : toU8(body);
    this.status = init.status ?? 200;
    this.statusText = init.statusText ?? '';
    this.ok = this.status >= 200 && this.status < 300;
    this.headers = new Headers(init.headers);
    this.url = init.url ?? '';
    this.redirected = init.redirected ?? false;
    this.type = 'basic';
  }

  get bodyUsed() { return this.#used; }
  #consume() {
    if (this.#used) throw new TypeError('Body has already been consumed.');
    this.#used = true;
    return this.#bytes;
  }
  async text() { return utf8Decode(this.#consume()); }
  async json() { return JSON.parse(await this.text()); }
  async arrayBuffer() { return toArrayBuffer(this.#consume()); }
  async bytes() { return new Uint8Array(this.#consume()); }
  async blob() { return new Blob([this.#consume()], { type: this.headers.get('content-type') ?? '' }); }
  clone() {
    if (this.#used) throw new TypeError('Body has already been consumed.');
    return new Response(this.#bytes.slice(), this);
  }
}

function encodeBody(body, headers) {
  if (body == null) return null;
  const setType = (t) => { if (!headers.has('content-type')) headers.set('content-type', t); };
  if (typeof body === 'string') { setType('text/plain;charset=UTF-8'); return utf8Encode(body); }
  if (body instanceof URLSearchParams) { setType('application/x-www-form-urlencoded;charset=UTF-8'); return utf8Encode(body.toString()); }
  if (body instanceof FormData) {
    const { body: bytes, contentType } = encodeMultipart(body);
    headers.set('content-type', contentType);
    return bytes;
  }
  if (body instanceof Blob) { if (body.type) setType(body.type); return body._bytes(); }
  return toU8(body);
}

const abortError = (signal) => signal.reason ?? Object.assign(new Error('The operation was aborted.'), { name: 'AbortError' });

export async function fetch(input, init = {}) {
  const url = typeof input === 'string' ? input : input instanceof URL ? input.href : String(input?.url ?? input);
  const method = String(init.method ?? input?.method ?? 'GET').toUpperCase();
  const headers = new Headers(init.headers ?? input?.headers);
  const body = encodeBody(init.body, headers);
  if (body && (method === 'GET' || method === 'HEAD')) throw new TypeError('Request with GET/HEAD method cannot have body.');
  const signal = init.signal;
  if (signal?.aborted) throw abortError(signal);

  // Network failures reject with TypeError('Failed to fetch…'), as in browsers;
  // the Dart host relies on this to tell network errors from plugin bugs.
  const request = hostCall('fetch', { url, method, headers: headersToObject(headers), redirect: init.redirect ?? 'follow' }, body)
    .catch((e) => { throw new TypeError(`Failed to fetch ${url}: ${e?.message ?? e}`); });
  const reply = await (signal
    ? Promise.race([request, new Promise((_, reject) => signal.addEventListener('abort', () => reject(abortError(signal)), { once: true }))])
    : request);
  const { status, statusText, url: finalUrl, headers: responseHeaders, redirected } = reply.data;
  return new Response(reply.bytes, { status, statusText, url: finalUrl, headers: responseHeaders, redirected });
}
