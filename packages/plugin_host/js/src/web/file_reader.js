// Minimal FileReader (some plugins feature-detect or use it like LNReader's fetch helpers).
import { bytesToBase64 } from './base64.js';
import { decodeText } from '../libs/text.js';
import { toArrayBuffer } from '../bytes.js';

export class FileReader {
  static EMPTY = 0; static LOADING = 1; static DONE = 2;
  readyState = 0; result = null; error = null;
  onload = null; onloadend = null; onerror = null; onabort = null;
  #listeners = {};

  addEventListener(type, fn) { (this.#listeners[type] ??= []).push(fn); }
  removeEventListener(type, fn) { this.#listeners[type] = (this.#listeners[type] ?? []).filter((f) => f !== fn); }
  abort() {}

  #emit(type) {
    const event = { type, target: this };
    this[`on${type}`]?.(event);
    for (const fn of this.#listeners[type] ?? []) fn(event);
  }
  #run(blob, produce) {
    this.readyState = 1;
    Promise.resolve()
      .then(() => produce(blob._bytes()))
      .then((r) => { this.result = r; this.readyState = 2; this.#emit('load'); this.#emit('loadend'); },
        (e) => { this.error = e; this.readyState = 2; this.#emit('error'); this.#emit('loadend'); });
  }
  readAsText(blob, encoding) { this.#run(blob, (b) => decodeText(b, encoding)); }
  readAsArrayBuffer(blob) { this.#run(blob, (b) => toArrayBuffer(b)); }
  readAsDataURL(blob) { this.#run(blob, (b) => `data:${blob.type || 'application/octet-stream'};base64,${bytesToBase64(b)}`); }
}
