import { sha256, nowISO, id, cleanEmail } from './util.mjs';
import { env } from './env.mjs';

const SESSION_COOKIE = 'rmc_session';
const SESSION_DAYS = Number(env('SESSION_DAYS') || 7);
const MAX_ATTEMPTS = 8;
const ATTEMPT_WINDOW_MS = 15 * 60 * 1000;

/* ------------------------------------------------------------------ */
/* Passwords                                                          */
/* ------------------------------------------------------------------ */

// PBKDF2-SHA256 through Web Crypto: available in Node 20, in Netlify Functions
// and in Cloudflare Workers, unlike node:crypto's scryptSync.
const PBKDF2_ITERATIONS = 100000; // Workers caps PBKDF2 at 100000 iterations
const PBKDF2_LENGTH = 32;

// Web Crypto (globalThis.crypto) exists in Node 20, Netlify Functions and
// Cloudflare Workers. node:crypto in Workers does not expose .subtle, so the
// global is used deliberately.
const webcrypto = globalThis.crypto;

export function randomToken(bytes = 32) {
  const buf = new Uint8Array(bytes);
  webcrypto.getRandomValues(buf);
  let binary = '';
  for (const byte of buf) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function safeEqual(a, b) {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i += 1) diff |= a[i] ^ b[i];
  return diff === 0;
}

function toHex(bytes) {
  return Array.from(new Uint8Array(bytes))
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');
}

function fromHex(hex) {
  const out = new Uint8Array(hex.length / 2);
  for (let i = 0; i < out.length; i += 1) out[i] = parseInt(hex.substr(i * 2, 2), 16);
  return out;
}

async function pbkdf2(password, saltBytes, iterations) {
  const key = await webcrypto.subtle.importKey('raw', new TextEncoder().encode(String(password)), 'PBKDF2', false, ['deriveBits']);
  const bits = await webcrypto.subtle.deriveBits(
    { name: 'PBKDF2', salt: saltBytes, iterations, hash: 'SHA-256' },
    key,
    PBKDF2_LENGTH * 8,
  );
  return new Uint8Array(bits);
}

export async function hashPassword(password) {
  const salt = webcrypto.getRandomValues(new Uint8Array(16));
  const hash = await pbkdf2(password, salt, PBKDF2_ITERATIONS);
  return `pbkdf2$${PBKDF2_ITERATIONS}$${toHex(salt)}$${toHex(hash)}`;
}

export async function verifyPassword(password, stored) {
  if (!stored || typeof stored !== 'string') return false;
  const [scheme, iterations, salt, hash] = stored.split('$');
  if (scheme !== 'pbkdf2' || !iterations || !salt || !hash) return false;
  const candidate = await pbkdf2(password, fromHex(salt), Number(iterations));
  const expected = fromHex(hash);
  if (candidate.length !== expected.length) return false;
  let diff = 0;
  for (let i = 0; i < candidate.length; i += 1) diff |= candidate[i] ^ expected[i];
  return diff === 0;
}

/* ------------------------------------------------------------------ */
/* Users                                                              */
/* ------------------------------------------------------------------ */

export async function getUserById(s, userId) {
  if (!userId) return null;
  return s.get(`user/${userId}`, { type: 'json' });
}

export async function getUserByEmail(s, email) {
  const normalised = cleanEmail(email);
  if (!normalised) return null;
  const index = await s.get(`useremail/${sha256(normalised)}`, { type: 'json' });
  if (!index?.id) return null;
  return getUserById(s, index.id);
}

export async function saveUser(s, user) {
  await s.setJSON(`user/${user.id}`, user);
  await s.setJSON(`useremail/${sha256(user.email)}`, { id: user.id });
  return user;
}

export async function createUser(s, { email, password, name, mobile = '', role = 'customer' }) {
  const normalised = cleanEmail(email);
  const user = {
    id: id('usr_'),
    email: normalised,
    name: String(name || '').slice(0, 80),
    mobile: String(mobile || '').slice(0, 20),
    role,
    passwordHash: await hashPassword(password),
    createdAt: nowISO(),
    updatedAt: nowISO(),
  };
  return saveUser(s, user);
}

export function publicUser(user) {
  if (!user) return null;
  return {
    id: user.id,
    email: user.email,
    name: user.name,
    mobile: user.mobile,
    role: user.role,
    createdAt: user.createdAt,
  };
}

/* ------------------------------------------------------------------ */
/* Owner bootstrap                                                    */
/* ------------------------------------------------------------------ */

export function ownerConfigured() {
  return Boolean(env('OWNER_EMAIL') && env('OWNER_PASSWORD'));
}

/**
 * The owner account is created on the first successful login using the
 * OWNER_EMAIL / OWNER_PASSWORD environment variables. The password is stored
 * only as a scrypt hash; the plain value never touches the database.
 */
export async function ensureOwnerAccount(s, email, password) {
  const ownerEmail = cleanEmail(env('OWNER_EMAIL'));
  if (!ownerEmail || !env('OWNER_PASSWORD')) return { ok: false, reason: 'not_configured' };

  const existing = await getUserByEmail(s, ownerEmail);
  if (existing) {
    if (!(await verifyPassword(password, existing.passwordHash))) return { ok: false, reason: 'bad_credentials' };
    if (existing.role !== 'owner') {
      existing.role = 'owner';
      await saveUser(s, existing);
    }
    return { ok: true, user: existing };
  }

  if (cleanEmail(email) !== ownerEmail) return { ok: false, reason: 'bad_credentials' };
  const candidate = String(password || '');
  const expected = String(env('OWNER_PASSWORD'));
  const a = Buffer.from(candidate);
  const b = Buffer.from(expected);
  if (a.length !== b.length || !safeEqual(a, b)) return { ok: false, reason: 'bad_credentials' };

  const user = await createUser(s, {
    email: ownerEmail,
    password: expected,
    name: 'Owner',
    role: 'owner',
  });
  return { ok: true, user, created: true };
}

/* ------------------------------------------------------------------ */
/* Sessions                                                           */
/* ------------------------------------------------------------------ */

export async function createSession(s, user) {
  const token = randomToken(32);
  const expiresAt = Date.now() + SESSION_DAYS * 24 * 60 * 60 * 1000;
  await s.setJSON(`session/${sha256(token)}`, {
    userId: user.id,
    role: user.role,
    createdAt: Date.now(),
    expiresAt,
  });
  return { token, expiresAt };
}

export function sessionCookie(token, maxAgeSeconds = SESSION_DAYS * 86400) {
  return `${SESSION_COOKIE}=${token}; Path=/; HttpOnly; Secure; SameSite=Lax; Max-Age=${maxAgeSeconds}`;
}

export function clearSessionCookie() {
  return `${SESSION_COOKIE}=; Path=/; HttpOnly; Secure; SameSite=Lax; Max-Age=0`;
}

export function readCookie(req, name) {
  const header = req.headers.get('cookie') || '';
  for (const part of header.split(';')) {
    const [k, ...rest] = part.trim().split('=');
    if (k === name) return rest.join('=');
  }
  return null;
}

export async function getSession(s, req) {
  const token = readCookie(req, SESSION_COOKIE);
  if (!token) return null;
  const record = await s.get(`session/${sha256(token)}`, { type: 'json' });
  if (!record) return null;
  if (record.expiresAt && record.expiresAt < Date.now()) {
    await s.delete(`session/${sha256(token)}`);
    return null;
  }
  const user = await getUserById(s, record.userId);
  if (!user) return null;
  return { user, record, token };
}

export async function destroySession(s, req) {
  const token = readCookie(req, SESSION_COOKIE);
  if (token) await s.delete(`session/${sha256(token)}`);
}

/* ------------------------------------------------------------------ */
/* Login throttling                                                   */
/* ------------------------------------------------------------------ */

export async function loginThrottle(s, key) {
  const storeKey = `authfail/${sha256(key)}`;
  const record = (await s.get(storeKey, { type: 'json' })) || { count: 0, start: Date.now() };
  if (Date.now() - record.start > ATTEMPT_WINDOW_MS) {
    record.count = 0;
    record.start = Date.now();
  }
  return {
    async recordFailure() {
      record.count += 1;
      await s.setJSON(storeKey, record);
    },
    async reset() {
      await s.delete(storeKey);
    },
    get blocked() {
      return record.count >= MAX_ATTEMPTS;
    },
  };
}
