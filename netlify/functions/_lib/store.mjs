/**
 * Storage adapter.
 *
 * On Netlify it uses Netlify Blobs (built into the platform, no extra account).
 * Everywhere else (local dev, the test harness) it falls back to a
 * filesystem-backed store with the same interface, so the exact same code
 * runs in both places.
 *
 * Interface used by the app:
 *   get(key, {type}) / getWithMetadata(key, {type}) / set(key, value, {metadata})
 *   setJSON(key, value) / delete(key) / list({prefix})
 */
import fs from 'node:fs/promises';
import path from 'node:path';

// Netlify only sets NETLIFY="true" while a build is running. A deployed
// function does not receive it, so detection must not rely on it alone:
// deployed functions do get SITE_ID (and run inside a Lambda sandbox), while a
// local run or the test harness gets neither.
const IS_NETLIFY = Boolean(
  process.env.NETLIFY === 'true' ||
    process.env.SITE_ID ||
    process.env.NETLIFY_BLOBS_CONTEXT ||
    process.env.AWS_LAMBDA_FUNCTION_NAME,
);
const LOCAL_ROOT = process.env.LOCAL_STORE_DIR || path.join(process.cwd(), '.local-data');

function encKey(key) {
  return Buffer.from(String(key), 'utf8').toString('base64url');
}

function toBuffer(value) {
  if (typeof value === 'string') return Buffer.from(value, 'utf8');
  if (Buffer.isBuffer(value)) return value;
  if (value instanceof ArrayBuffer) return Buffer.from(new Uint8Array(value));
  if (ArrayBuffer.isView(value)) return Buffer.from(value.buffer, value.byteOffset, value.byteLength);
  if (value && typeof value.arrayBuffer === 'function') return value.arrayBuffer().then((ab) => Buffer.from(new Uint8Array(ab)));
  return Buffer.from(String(value), 'utf8');
}

function decode(buf, type) {
  if (type === 'json') return JSON.parse(buf.toString('utf8'));
  if (type === 'arrayBuffer') return buf.buffer.slice(buf.byteOffset, buf.byteOffset + buf.byteLength);
  if (type === 'blob') return new Blob([buf]);
  return buf.toString('utf8');
}

class LocalStore {
  constructor(name) {
    this.name = name;
    this.dir = path.join(LOCAL_ROOT, name);
  }

  async _ensure() {
    await fs.mkdir(this.dir, { recursive: true });
  }

  _bin(key) {
    return path.join(this.dir, `${encKey(key)}.bin`);
  }

  _meta(key) {
    return path.join(this.dir, `${encKey(key)}.meta.json`);
  }

  async get(key, { type = 'text' } = {}) {
    try {
      const buf = await fs.readFile(this._bin(key));
      return decode(buf, type);
    } catch (err) {
      if (err.code === 'ENOENT') return null;
      throw err;
    }
  }

  async getWithMetadata(key, { type = 'text' } = {}) {
    const data = await this.get(key, { type });
    if (data === null) return null;
    let metadata = {};
    try {
      metadata = JSON.parse(await fs.readFile(this._meta(key), 'utf8'));
    } catch {
      metadata = {};
    }
    return { data, metadata, etag: '"local"' };
  }

  async set(key, value, { metadata } = {}) {
    await this._ensure();
    const buf = await toBuffer(value);
    await fs.writeFile(this._bin(key), buf);
    await fs.writeFile(this._meta(key), JSON.stringify(metadata || {}));
    return { modified: true };
  }

  async setJSON(key, value, opts = {}) {
    return this.set(key, JSON.stringify(value), opts);
  }

  async delete(key) {
    try {
      await fs.unlink(this._bin(key));
    } catch {
      /* already gone */
    }
    try {
      await fs.unlink(this._meta(key));
    } catch {
      /* already gone */
    }
  }

  async list({ prefix = '' } = {}) {
    await this._ensure();
    const files = await fs.readdir(this.dir);
    const blobs = [];
    for (const file of files) {
      if (!file.endsWith('.bin')) continue;
      const key = Buffer.from(file.slice(0, -4), 'base64url').toString('utf8');
      if (prefix && !key.startsWith(prefix)) continue;
      blobs.push({ key });
    }
    blobs.sort((a, b) => a.key.localeCompare(b.key));
    return { blobs, directories: [] };
  }
}

/* ------------------------------------------------------------------ */
/* Cloudflare KV adapter (used when the Worker passes its KV binding)  */
/* ------------------------------------------------------------------ */

let kvBinding = null;

export function setKvStore(kv) {
  kvBinding = kv;
}

class KvStore {
  constructor(kv, name) {
    this.kv = kv;
    this.prefix = `${name}:`;
  }

  _key(key) {
    return `${this.prefix}${key}`;
  }

  async get(key, { type = 'text' } = {}) {
    const value = await this.kv.get(this._key(key), type === 'text' ? 'text' : type);
    return value === null || value === undefined ? null : value;
  }

  async getWithMetadata(key, { type = 'text' } = {}) {
    const result = await this.kv.getWithMetadata(this._key(key), type === 'text' ? 'text' : type);
    if (!result || result.value === null || result.value === undefined) return null;
    return { data: result.value, metadata: result.metadata || {}, etag: '"kv"' };
  }

  async set(key, value, { metadata } = {}) {
    let body = value;
    if (value instanceof ArrayBuffer) body = value;
    else if (ArrayBuffer.isView(value)) body = value.buffer.slice(value.byteOffset, value.byteOffset + value.byteLength);
    else if (typeof value !== 'string') body = String(value);
    await this.kv.put(this._key(key), body, metadata ? { metadata } : undefined);
    return { modified: true };
  }

  async setJSON(key, value, opts = {}) {
    return this.set(key, JSON.stringify(value), opts);
  }

  async delete(key) {
    await this.kv.delete(this._key(key));
  }

  async list({ prefix = '' } = {}) {
    const result = await this.kv.list({ prefix: this._key(prefix) });
    return {
      blobs: (result.keys || []).map((entry) => ({ key: entry.name.slice(this.prefix.length) })),
      cursor: result.cursor,
    };
  }
}

let blobsModule = null;

async function remoteStore(name) {
  if (!blobsModule) blobsModule = await import('@netlify/blobs');
  // Strong consistency: sessions and admin edits are read back immediately
  // after they are written, so eventual consistency would show stale data.
  return blobsModule.getStore({ name, consistency: 'strong' });
}

const cache = new Map();

export async function store(name) {
  if (!cache.has(name)) {
    let instance;
    if (kvBinding) instance = new KvStore(kvBinding, name);
    else if (IS_NETLIFY) instance = await remoteStore(name);
    else instance = new LocalStore(name);
    cache.set(name, instance);
  }
  return cache.get(name);
}

/** List every key under a prefix (handles pagination on Netlify). */
export async function listAll(s, prefix = '') {
  const keys = [];
  let cursor = undefined;
  for (;;) {
    const page = await s.list({ prefix, ...(cursor ? { cursor } : {}) });
    for (const blob of page.blobs || []) keys.push(blob.key);
    cursor = page.cursor;
    if (!cursor) break;
    if (keys.length > 5000) break; // safety valve
  }
  return keys;
}

/** Read every JSON object under a prefix. */
export async function listJSON(s, prefix) {
  const keys = await listAll(s, prefix);
  const out = [];
  for (const key of keys) {
    const value = await s.get(key, { type: 'json' });
    if (value) out.push(value);
  }
  return out;
}

export const STORES = {
  data: 'rmc-data',
  uploads: 'rmc-uploads',
};

export { IS_NETLIFY };
