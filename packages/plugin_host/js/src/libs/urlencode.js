// Lightweight stand-in for the `urlencode` package (encode/decode), the part
// LNReader exposes. The real package pulls in iconv-lite (~480 KB of charset
// tables, nearly half the bundle) and no plugin in the official repository uses
// it. UTF-8 and Latin-1 are supported; other charsets throw a clear error.

const UTF8 = new Set(['utf8', 'utf-8']);
const LATIN1 = new Set(['latin1', 'iso-8859-1', 'binary']);

function charsetOf(charset) {
  const c = String(charset ?? 'utf8').toLowerCase();
  if (UTF8.has(c)) return 'utf8';
  if (LATIN1.has(c)) return 'latin1';
  throw new Error(`urlencode: charset "${charset}" is not supported (only utf8 and latin1)`);
}

export function encode(str, charset) {
  if (charsetOf(charset) === 'utf8') return encodeURIComponent(str);
  let out = '';
  for (const ch of String(str)) {
    const c = ch.charCodeAt(0);
    if (c > 255) throw new Error('urlencode: character outside Latin-1');
    out += /[A-Za-z0-9\-_.!~*'()]/.test(ch) ? ch : '%' + c.toString(16).toUpperCase().padStart(2, '0');
  }
  return out;
}

export function decode(str, charset) {
  if (charsetOf(charset) === 'utf8') return decodeURIComponent(str);
  return String(str).replace(/%([0-9a-fA-F]{2})/g, (_, h) => String.fromCharCode(parseInt(h, 16)));
}
