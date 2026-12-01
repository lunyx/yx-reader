// @libs/storage: mirrors LNReader src/plugins/helpers/storage.ts.
// LNReader's API is synchronous, so the plugin's storage lives in this runtime
// (loaded from the host at start-up) and writes are persisted write-behind.
// This runtime is the only writer for its plugin, except host-initiated
// updates (e.g. the settings screen), which arrive via __yx.storageUpdate.
import { hostSend } from '../host.js';

const items = new Map(); // key -> JSON string of { created, value, expires? }
let webStorage = { local: undefined, session: undefined };

export function initStorage(snapshot, local, session) {
  items.clear();
  for (const [k, v] of Object.entries(snapshot ?? {})) items.set(k, v);
  webStorage = { local, session };
}

export function applyStorageUpdate(key, itemJson) {
  if (itemJson == null) items.delete(key); else items.set(key, itemJson);
}

export function setWebStorage(local, session) { webStorage = { local, session }; }

export class Storage {
  set(key, value, expires) {
    const item = { created: new Date(), value, expires: expires instanceof Date ? expires.getTime() : expires };
    const json = JSON.stringify(item);
    items.set(String(key), json);
    hostSend('storage.set', { key: String(key), item: json });
  }
  get(key, raw) {
    const stored = items.get(String(key));
    if (!stored) return undefined;
    const item = JSON.parse(stored);
    if (item.expires) {
      if (Date.now() > item.expires) { this.delete(key); return undefined; }
      if (raw) item.expires = new Date(item.expires).getTime();
    }
    return raw ? item : item.value;
  }
  delete(key) {
    items.delete(String(key));
    hostSend('storage.delete', { key: String(key) });
  }
  clearAll() { for (const k of this.getAllKeys()) this.delete(k); }
  getAllKeys() { return [...items.keys()]; }
}

export class LocalStorage { get() { return webStorage.local; } }
export class SessionStorage { get() { return webStorage.session; } }
