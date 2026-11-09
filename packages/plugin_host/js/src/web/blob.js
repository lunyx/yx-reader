import { concatBytes, toArrayBuffer, toU8, utf8Decode, utf8Encode } from '../bytes.js';

export class Blob {
  #bytes;
  constructor(parts = [], options = {}) {
    this.#bytes = concatBytes(parts.map((p) =>
      p instanceof Blob ? p._bytes() : typeof p === 'string' ? utf8Encode(p) : toU8(p)));
    this.type = options.type ? String(options.type).toLowerCase() : '';
  }
  get size() { return this.#bytes.byteLength; }
  _bytes() { return this.#bytes; }
  async text() { return utf8Decode(this.#bytes); }
  async arrayBuffer() { return toArrayBuffer(this.#bytes); }
  slice(start = 0, end = this.size, type = '') { return new Blob([this.#bytes.slice(start, end)], { type }); }
}

export class File extends Blob {
  constructor(parts, name, options = {}) {
    super(parts, options);
    this.name = String(name);
    this.lastModified = options.lastModified ?? Date.now();
  }
}
