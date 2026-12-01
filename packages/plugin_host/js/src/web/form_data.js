import { Blob, File } from './blob.js';
import { concatBytes, utf8Encode } from '../bytes.js';

export class FormData {
  #entries = [];
  append(name, value, filename) { this.#entries.push([String(name), normalise(value, filename)]); }
  set(name, value, filename) { this.delete(name); this.append(name, value, filename); }
  get(name) { const e = this.#entries.find(([k]) => k === String(name)); return e ? e[1] : null; }
  getAll(name) { return this.#entries.filter(([k]) => k === String(name)).map(([, v]) => v); }
  has(name) { return this.#entries.some(([k]) => k === String(name)); }
  delete(name) { this.#entries = this.#entries.filter(([k]) => k !== String(name)); }
  forEach(cb, thisArg) { for (const [k, v] of this.#entries) cb.call(thisArg, v, k, this); }
  *entries() { yield* this.#entries; }
  *keys() { for (const [k] of this.#entries) yield k; }
  *values() { for (const [, v] of this.#entries) yield v; }
  [Symbol.iterator]() { return this.entries(); }
}

function normalise(value, filename) {
  if (value instanceof Blob) {
    return value instanceof File && filename === undefined ? value : new File([value], filename ?? 'blob', { type: value.type });
  }
  return String(value);
}

const escapeName = (s) => s.replace(/\r/g, '%0D').replace(/\n/g, '%0A').replace(/"/g, '%22');

/** Serialises as multipart/form-data, as browsers do. */
export function encodeMultipart(form) {
  const boundary = '----yxFormBoundary' + Math.random().toString(36).slice(2) + Date.now().toString(36);
  const parts = [];
  for (const [name, value] of form) {
    let head = `--${boundary}\r\nContent-Disposition: form-data; name="${escapeName(name)}"`;
    if (value instanceof File) {
      head += `; filename="${escapeName(value.name)}"\r\nContent-Type: ${value.type || 'application/octet-stream'}\r\n\r\n`;
      parts.push(utf8Encode(head), value._bytes(), utf8Encode('\r\n'));
    } else {
      parts.push(utf8Encode(`${head}\r\n\r\n${value.replace(/\r?\n|\r/g, '\r\n')}\r\n`));
    }
  }
  parts.push(utf8Encode(`--${boundary}--\r\n`));
  return { body: concatBytes(parts), contentType: `multipart/form-data; boundary=${boundary}` };
}
