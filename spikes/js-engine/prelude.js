// Minimal host shim for the engine spike. Real host will be fuller.
(() => {
  const L = globalThis.__libs;
  class Headers {
    constructor(init) { this._m = {}; if (init) for (const [k, v] of (init instanceof Headers ? Object.entries(init._m) : Object.entries(init))) this.set(k, v); }
    set(k, v) { this._m[String(k).toLowerCase()] = String(v); }
    append(k, v) { this.set(k, v); }
    get(k) { const v = this._m[String(k).toLowerCase()]; return v === undefined ? null : v; }
    has(k) { return String(k).toLowerCase() in this._m; }
    forEach(cb) { for (const [k, v] of Object.entries(this._m)) cb(v, k, this); }
    toObject() { return { ...this._m }; }
  }
  const toBytes = (b) => b instanceof Uint8Array ? b : b instanceof ArrayBuffer ? new Uint8Array(b) : new Uint8Array(0);
  class Response {
    constructor(r) { this.status = r.status; this.ok = r.status >= 200 && r.status < 300; this.url = r.url; this.headers = new Headers(r.headers); this._b = toBytes(r.body); }
    async text() { return new TextDecoder().decode(this._b); }
    async json() { return JSON.parse(await this.text()); }
    async arrayBuffer() { return this._b.buffer.slice(this._b.byteOffset, this._b.byteOffset + this._b.byteLength); }
  }
  const hdrObj = (h) => !h ? {} : h instanceof Headers ? h.toObject() : { ...h };
  globalThis.Headers = Headers; globalThis.Response = Response;
  globalThis.fetch = async (url, init = {}) => {
    let body = init.body;
    if (typeof body === 'string') body = new TextEncoder().encode(body);
    const r = await __host_fetch(String(url), init.method || 'GET', hdrObj(init.headers), body == null ? null : (() => { const b = toBytes(body); return b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength); })());
    return new Response(r);
  };
  const makeInit = (init) => ({ ...init, headers: { 'Accept': '*/*', ...hdrObj(init && init.headers) } });
  const fetchApi = (url, init) => fetch(url, makeInit(init));
  const fetchText = async (url, init) => { try { const r = await fetchApi(url, init); return r.ok ? await r.text() : ''; } catch { return ''; } };
  const fetchProto = async (protoInit, url, init) => {
    const root = L.parseProto(protoInit.proto).root;
    const Req = root.lookupType(protoInit.requestType);
    const err = Req.verify(protoInit.requestData); if (err) throw new Error('Invalid Proto');
    const enc = Req.encode(protoInit.requestData).finish();
    const body = new Uint8Array(5 + enc.length);
    new DataView(body.buffer).setUint32(1, enc.length); body.set(enc, 5);
    const r = await fetch(url, { method: 'POST', ...makeInit(init), body });
    const p = new Uint8Array(await r.arrayBuffer());
    const len = new DataView(p.buffer, p.byteOffset).getUint32(1);
    return root.lookupType(protoInit.responseType).decode(p.slice(5, 5 + len));
  };
  const NovelStatus = { Unknown: 'Unknown', Ongoing: 'Ongoing', Completed: 'Completed', Licensed: 'Licensed', PublishingFinished: 'Publishing Finished', Cancelled: 'Cancelled', OnHiatus: 'On Hiatus' };
  const FilterTypes = { TextInput: 'Text', Picker: 'Picker', CheckboxGroup: 'Checkbox', Switch: 'Switch', ExcludableCheckboxGroup: 'XCheckbox' };
  const packages = {
    cheerio: L.cheerio, htmlparser2: L.htmlparser2, dayjs: L.dayjs,
    '@libs/fetch': { fetchApi, fetchText, fetchProto },
    '@libs/novelStatus': { NovelStatus }, '@libs/filterInputs': { FilterTypes },
    '@libs/defaultCover': { defaultCover: 'https://github.com/LNReader/lnreader-plugins/blob/main/icons/src/coverNotAvailable.webp?raw=true' },
    '@libs/isAbsoluteUrl': { isUrlAbsolute: (u) => /^[a-z][a-z\d+\-.]*:/i.test(u) },
    '@libs/aes': { gcm: L.gcm }, '@libs/utils': { utf8ToBytes: L.utf8ToBytes, bytesToUtf8: L.bytesToUtf8 },
  };
  globalThis.__plugins = {};
  globalThis.__loadPlugin = (key, code) => {
    const req = (n) => { if (n in packages) return packages[n]; throw new Error('Unknown module ' + n); };
    const p = Function('require', 'module', 'const exports = module.exports = {};\n' + code + ';\nreturn exports.default')(req, {});
    globalThis.__plugins[key] = p;
    return { id: p.id, name: p.name, version: p.version };
  };
  globalThis.__defaultFilters = (p) => Object.fromEntries(Object.entries(p.filters || {}).map(([k, f]) => [k, { type: f.type, value: f.value }]));
})();
