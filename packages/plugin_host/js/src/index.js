// Entry point of the plugin runtime bundle (built by tool/build_js.sh).
// Evaluated once per plugin runtime, after the engine has registered
// `__yx_host`. Exposes `__yx`, the only object Dart calls into.

import './engine_check.js';
import { Headers } from './web/headers.js';
import { Blob, File } from './web/blob.js';
import { FormData } from './web/form_data.js';
import { FileReader } from './web/file_reader.js';
import { Response, fetch } from './web/fetch.js';
import { atob, btoa } from './web/base64.js';
import { initStorage, applyStorageUpdate, setWebStorage } from './libs/storage.js';
import { loadPlugin, callPlugin } from './loader.js';

// Browser globals plugins assume (React Native provides these in LNReader).
Object.assign(globalThis, { Headers, Blob, File, FormData, FileReader, Response, fetch, atob, btoa });

let initialised = false;

Object.defineProperty(globalThis, '__yx', {
  enumerable: false,
  value: Object.freeze({
    /** @param {string} contextJson {pluginId, storage, localStorage, sessionStorage} */
    init(contextJson) {
      if (initialised) throw new Error('Runtime already initialised');
      const ctx = JSON.parse(contextJson);
      initStorage(ctx.storage, ctx.localStorage ?? undefined, ctx.sessionStorage ?? undefined);
      initialised = true;
      return true;
    },
    load(code) {
      if (!initialised) throw new Error('Runtime not initialised');
      return loadPlugin(code);
    },
    call: callPlugin,
    storageUpdate(key, itemJson) { applyStorageUpdate(key, itemJson); return true; },
    setWebStorage(json) { const w = JSON.parse(json); setWebStorage(w.localStorage ?? undefined, w.sessionStorage ?? undefined); return true; },
  }),
});
