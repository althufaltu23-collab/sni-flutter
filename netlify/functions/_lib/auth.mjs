import crypto from 'node:crypto';
import { sha256, nowISO, id, cleanEmail } from './util.mjs';

const SESSION_COOKIE = 'rmc_session';
const SESSION_DAYS = Number(process.env.SESSION_DAYS || 7);
const MAX_ATTEMPTS = 8;
const ATTEMPT_WINDOW_MS = 15 * 60 * 1000;

/* ------------------------------------------------------------------ */
/* Passwords                                                          */
/* ------------------------------------------------------------------ */

export function hashPassword(password) {
  const salt = crypto.randomBytes(16).toString('hex');
  const hash = crypto.scryptSync(String(password), salt, 64).toString('hex');
  return `scrypt$${salt}$${hash}`;
}

export function verifyPassword(password, stored) {
  if (!stored || typeof stored !== 'string') return false;
  const [scheme, salt, hash] = stored.split('$');
  if (scheme !== 'scrypt' || !salt || !hash) return false;
  const candidate = crypto.scryptSync(String(password), salt, 64);
  const expected = Buffer.from(hash, 'hex');
  if (candidate.length !== expected.length) return false;
  return crypto.timingSafeEqual(candidate, expected);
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
    passwordHash: hashPassword(password),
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
  return Boolean(process.env.OWNER_EMAIL && process.env.OWNER_PASSWORD);
}

/**
 * The owner account is created on the first successful login using the
 * OWNER_EMAIL / OWNER_PASSWORD environment variables. The password is stored
 * only as a scrypt hash; the plain value never touches the database.
 */
export async function ensureOwnerAccount(s, email, password) {
  const ownerEmail = cleanEmail(process.env.OWNER_EMAIL);
  if (!ownerEmail || !process.env.OWNER_PASSWORD) return { ok: false, reason: 'not_configured' };

  const existing = await getUserByEmail(s, ownerEmail);
  if (existing) {
    if (!verifyPassword(password, existing.passwordHash)) return { ok: false, reason: 'bad_credentials' };
    if (existing.role !== 'owner') {
      existing.role = 'owner';
      await saveUser(s, existing);
    }
    return { ok: true, user: existing };
  }

  if (cleanEmail(email) !== ownerEmail) return { ok: false, reason: 'bad_credentials' };
  const candidate = String(password || '');
  const expected = String(process.env.OWNER_PASSWORD);
  const a = Buffer.from(candidate);
  const b = Buffer.from(expected);
  if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) return { ok: false, reason: 'bad_credentials' };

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
  const token = crypto.randomBytes(32).toString('base64url');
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
