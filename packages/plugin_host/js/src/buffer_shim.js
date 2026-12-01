// Injected by esbuild so bundled libraries (urlencode -> iconv-lite) can use
// Buffer. It is module-scoped, not a global: plugins don't get Buffer, as in LNReader.
export { Buffer } from 'buffer';
