// Fetch-spec Headers, enough for plugin use. Names are case-insensitive.
export class Headers {
  #map = new Map(); // lower-case name -> value

  constructor(init) {
    if (init == null) return;
    if (init instanceof Headers) init.forEach((v, k) => this.append(k, v));
    else if (Array.isArray(init)) for (const [k, v] of init) this.append(k, v);
    else for (const k of Object.keys(init)) this.append(k, init[k]);
  }

  append(name, value) {
    const k = String(name).toLowerCase();
    const v = String(value);
    this.#map.set(k, this.#map.has(k) ? `${this.#map.get(k)}, ${v}` : v);
  }
  set(name, value) { this.#map.set(String(name).toLowerCase(), String(value)); }
  get(name) { const v = this.#map.get(String(name).toLowerCase()); return v === undefined ? null : v; }
  has(name) { return this.#map.has(String(name).toLowerCase()); }
  delete(name) { this.#map.delete(String(name).toLowerCase()); }
  forEach(cb, thisArg) { for (const [k, v] of this.#map) cb.call(thisArg, v, k, this); }
  *entries() { yield* [...this.#map.entries()].sort(([a], [b]) => (a < b ? -1 : a > b ? 1 : 0)); }
  *keys() { for (const [k] of this.entries()) yield k; }
  *values() { for (const [, v] of this.entries()) yield v; }
  [Symbol.iterator]() { return this.entries(); }
}

/** Plain-object view of any HeadersInit, preserving last-wins semantics. */
export function headersToObject(init) {
  const out = {};
  new Headers(init).forEach((v, k) => { out[k] = v; });
  return out;
}
