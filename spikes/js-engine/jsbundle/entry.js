import { load } from 'cheerio';
import { Parser } from 'htmlparser2';
import dayjs from 'dayjs';
import { parse as parseProto } from 'protobufjs';
import { gcm } from '@noble/ciphers/aes.js';
import { utf8ToBytes, bytesToUtf8 } from '@noble/ciphers/utils.js';
globalThis.__libs = { cheerio: { load }, htmlparser2: { Parser }, dayjs, parseProto, gcm, utf8ToBytes, bytesToUtf8 };
