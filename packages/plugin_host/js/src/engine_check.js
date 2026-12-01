// Imported first by index.js: fail fast with a clear error if the JS engine
// lacks a global the prelude relies on. Engines (or their adapters) must provide these.
const REQUIRED = ['URL', 'URLSearchParams', 'TextEncoder', 'TextDecoder',
  'setTimeout', 'clearTimeout', 'setInterval', 'clearInterval', 'AbortController', 'console'];
for (const name of REQUIRED) {
  if (typeof globalThis[name] === 'undefined') throw new Error(`JS engine is missing required global "${name}"`);
}
