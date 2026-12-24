import { createHash } from 'node:crypto';

export const JSON_HEADERS = {
  'content-type': 'application/json; charset=utf-8',
  'cache-control': 'no-store',
};

export function json(data, status = 200, extraHeaders = {}) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { ...JSON_HEADERS, ...extraHeaders },
  });
}

export function fail(status, message, details) {
  return json({ ok: false, error: message, ...(details ? { details } : {}) }, status);
}

export function ok(data = {}, status = 200, extraHeaders = {}) {
  return json({ ok: true, ...data }, status, extraHeaders);
}

const webcrypto = globalThis.crypto;

function randomHex(bytes) {
  const buf = new Uint8Array(bytes);
  webcrypto.getRandomValues(buf);
  return Array.from(buf)
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');
}

export function id(prefix = '') {
  return `${prefix}${webcrypto.randomUUID()}`;
}

export function shortId(prefix = '') {
  return `${prefix}${randomHex(8)}`;
}

/** Booking reference like RMC-261223-4F7A */
export function bookingRef(date = new Date()) {
  const y = String(date.getUTCFullYear()).slice(2);
  const m = String(date.getUTCMonth() + 1).padStart(2, '0');
  const d = String(date.getUTCDate()).padStart(2, '0');
  return `RMC-${y}${m}${d}-${randomHex(2).toUpperCase()}`;
}

export function nowISO() {
  return new Date().toISOString();
}

export function sha256(value) {
  return createHash('sha256').update(String(value)).digest('hex');
}

export function clean(value, max = 500) {
  if (value === undefined || value === null) return '';
  return String(value).replace(/[\u0000-\u0008\u000b\u000c\u000e-\u001f]/g, '').trim().slice(0, max);
}

export function cleanEmail(value) {
  const email = clean(value, 200).toLowerCase();
  return /^[^\s@]+@[^\s@]+\.[a-z]{2,}$/i.test(email) ? email : '';
}

/** Indian mobile: 10 digits starting 6-9, optionally prefixed with +91 / 0 */
export function cleanMobile(value) {
  const digits = String(value || '').replace(/[^\d]/g, '');
  const local = digits.length > 10 ? digits.slice(-10) : digits;
  return /^[6-9]\d{9}$/.test(local) ? local : '';
}

export function toNumber(value, fallback = 0) {
  const n = Number(value);
  return Number.isFinite(n) ? n : fallback;
}

export function round2(n) {
  return Math.round((Number(n) + Number.EPSILON) * 100) / 100;
}

export function isISODate(value) {
  return /^\d{4}-\d{2}-\d{2}$/.test(String(value || '')) && !Number.isNaN(Date.parse(value));
}

export function parseBody(req) {
  return req
    .json()
    .catch(() => null)
    .then((body) => (body && typeof body === 'object' ? body : {}));
}

/** Best-effort client IP for rate limiting. */
export function clientIp(req, context) {
  const header = req.headers.get('x-nf-client-connection-ip') || req.headers.get('x-forwarded-for') || '';
  if (header) return header.split(',')[0].trim();
  return context?.ip || 'unknown';
}

/**
 * Best-effort fixed-window rate limit. Blobs has no atomic increment, so this
 * is a deterrent, not a guarantee. Netlify's edge also rate-limits abuse.
 */
export async function rateLimit(s, bucket, key, limit, windowMs) {
  const storeKey = `ratelimit/${bucket}/${sha256(key)}`;
  const current = await s.get(storeKey, { type: 'json' });
  const now = Date.now();
  if (!current || now - current.start > windowMs) {
    await s.setJSON(storeKey, { start: now, count: 1 });
    return { allowed: true, remaining: limit - 1 };
  }
  if (current.count >= limit) {
    return { allowed: false, retryAfter: Math.ceil((current.start + windowMs - now) / 1000) };
  }
  await s.setJSON(storeKey, { start: current.start, count: current.count + 1 });
  return { allowed: true, remaining: limit - current.count - 1 };
}

export function sameOrigin(req, extraOrigins = []) {
  const origin = req.headers.get('origin');
  if (!origin) return true; // same-origin form posts and server-side calls
  const host = req.headers.get('host');
  try {
    const o = new URL(origin);
    if (host && o.host === host) return true;
    return extraOrigins.some((allowed) => {
      try {
        return new URL(allowed).host === o.host;
      } catch {
        return false;
      }
    });
  } catch {
    return false;
  }
}

export function formatINR(amount) {
  const n = Number(amount) || 0;
  return `₹${n.toLocaleString('en-IN', { maximumFractionDigits: 2 })}`;
}
