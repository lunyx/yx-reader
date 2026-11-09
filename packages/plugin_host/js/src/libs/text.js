import { hostCall } from '../host.js';
import { utf8Decode } from '../bytes.js';

const UTF8 = new Set(['utf-8', 'utf8', 'unicode-1-1-utf-8']);

/** Decodes bytes with a WHATWG encoding label. Non-UTF-8 is decoded by the host. */
export async function decodeText(bytes, encoding) {
  if (!encoding || UTF8.has(String(encoding).trim().toLowerCase())) return utf8Decode(bytes);
  const { data } = await hostCall('text.decode', { encoding: String(encoding) }, bytes);
  return data.text;
}
