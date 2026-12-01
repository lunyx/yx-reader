// Plugin loading and method dispatch.
import { load } from 'cheerio';
import { Parser } from 'htmlparser2';
import dayjs from 'dayjs';
import { encode, decode } from 'urlencode';
import { gcm } from '@noble/ciphers/aes.js';
import { utf8ToBytes, bytesToUtf8 } from '@noble/ciphers/utils.js';
import { fetchApi, fetchText, fetchProto } from './libs/fetch.js';
import { NovelStatus, FilterTypes, defaultCover, isUrlAbsolute } from './libs/constants.js';
import { Storage, LocalStorage, SessionStorage } from './libs/storage.js';

// `defaultCover` as the plugins repository's src/types/constants.ts defines it (differs from @libs/defaultCover).
const PLUGIN_REPO_DEFAULT_COVER = 'https://github.com/LNReader/lnreader-plugins/blob/main/icons/src/coverNotAvailable.jpg?raw=true';

// The module surface LNReader exposes to plugins (src/plugins/pluginManager.ts).
const modules = Object.freeze({
  'htmlparser2': { Parser },
  'cheerio': { load },
  'dayjs': dayjs,
  'urlencode': { encode, decode },
  '@libs/novelStatus': { NovelStatus },
  '@libs/fetch': { fetchApi, fetchText, fetchProto },
  '@libs/isAbsoluteUrl': { isUrlAbsolute },
  '@libs/filterInputs': { FilterTypes },
  '@libs/defaultCover': { defaultCover },
  '@libs/aes': { gcm },
  '@libs/utils': { utf8ToBytes, bytesToUtf8 },
  // The plugins repository's own `src/types/constants.ts` (a TS path alias that two multisrc plugins,
  // novelfire and novelphoenix, still `require` at runtime). Not in LNReader's list, where those
  // plugins get `undefined` and fail on a novel without a cover.
  '@/types/constants': { NovelStatus, defaultCover: PLUGIN_REPO_DEFAULT_COVER },
});

const METHODS = new Set(['popularNovels', 'searchNovels', 'parseNovel', 'parsePage', 'parseChapter', 'resolveUrl']);

let plugin = null;

function requireModule(name) {
  if (name === '@libs/storage') {
    return { storage: new Storage(), localStorage: new LocalStorage(), sessionStorage: new SessionStorage() };
  }
  if (Object.prototype.hasOwnProperty.call(modules, name)) return modules[name];
  // LNReader returns undefined here; keep that for compatibility but make it visible.
  console.warn(`plugin requested unknown module "${name}"`);
  return undefined;
}

/** Evaluates plugin code the way LNReader does and returns its metadata. */
export function loadPlugin(code) {
  if (plugin) throw new Error('A plugin is already loaded in this runtime');
  // eslint-disable-next-line no-new-func
  const loaded = Function('require', 'module',
    `const exports = module.exports = {};\n${code};\nreturn exports.default`)(requireModule, {});
  if (!loaded || typeof loaded !== 'object') throw new Error('Plugin did not export a default object');
  for (const key of ['id', 'name', 'site', 'version']) {
    if (typeof loaded[key] !== 'string' || !loaded[key]) throw new Error(`Plugin is missing "${key}"`);
  }
  for (const m of ['popularNovels', 'parseNovel', 'parseChapter', 'searchNovels']) {
    if (typeof loaded[m] !== 'function') throw new Error(`Plugin is missing method "${m}"`);
  }
  plugin = loaded;
  return {
    id: loaded.id,
    name: loaded.name,
    site: loaded.site,
    version: loaded.version,
    icon: loaded.icon ?? null,
    iconUrl: loaded.iconUrl ?? null,
    lang: loaded.lang ?? null,
    filters: loaded.filters ?? null,
    pluginSettings: loaded.pluginSettings ?? null,
    imageRequestInit: loaded.imageRequestInit ?? null,
    webStorageUtilized: !!loaded.webStorageUtilized,
    customJS: loaded.customJS ?? null,
    customCSS: loaded.customCSS ?? null,
    methods: [...METHODS].filter((m) => typeof loaded[m] === 'function'),
  };
}

/** Calls a plugin method with JSON arguments; resolves with its raw result. */
export async function callPlugin(method, argsJson) {
  if (!plugin) throw new Error('No plugin loaded');
  if (!METHODS.has(method)) throw new Error(`Unknown plugin method "${method}"`);
  if (typeof plugin[method] !== 'function') throw new Error(`Plugin does not implement "${method}"`);
  return await plugin[method](...JSON.parse(argsJson));
}
