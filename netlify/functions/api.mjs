import { env } from './_lib/env.mjs';
/**
 * Ranjith Modi Catering & Food Service - API
 *
 * One Netlify Function serving /api/* (see netlify.toml).
 * Storage: Netlify Blobs (see _lib/store.mjs).
 *
 * Security model
 *  - Customers and the owner authenticate with scrypt-hashed passwords.
 *  - Sessions are random 256-bit tokens stored as SHA-256 hashes, delivered in
 *    HttpOnly + Secure + SameSite=Lax cookies.
 *  - Every owner route re-checks the session role server-side. The browser is
 *    never trusted to say who it is.
 *  - Writes are rejected when the Origin header is a different site.
 *  - Login, registration, booking and upload endpoints are rate limited.
 *  - Uploads are limited to 4 MB JPEG/PNG/WebP and validated by magic bytes.
 *  - Payment proofs live under a private key prefix and are only served to the
 *    owner or the customer who owns the booking.
 *  - No secret ever reaches the browser: only PUBLIC_* style data is returned.
 */
import { store, listAll, listJSON, STORES } from './_lib/store.mjs';
import * as A from './_lib/auth.mjs';
import { randomToken } from './_lib/auth.mjs';
import {
  ok,
  fail,
  clean,
  cleanEmail,
  cleanMobile,
  id,
  shortId,
  bookingRef,
  nowISO,
  toNumber,
  round2,
  isISODate,
  parseBody,
  clientIp,
  rateLimit,
  sameOrigin,
} from './_lib/util.mjs';
import { notify, ownerEmail, whatsappLink } from './_lib/notify.mjs';
import { ensureSeeded, defaultSettings } from './_lib/seed.mjs';

const MAX_UPLOAD_BYTES = 4 * 1024 * 1024;
const BOOKING_STATUSES = [
  'new',
  'under_review',
  'quoted',
  'quote_accepted',
  'quote_declined',
  'confirmed',
  'completed',
  'cancelled',
];

let seeded = false;
async function data() {
  const s = await store(STORES.data);
  if (!seeded) {
    await ensureSeeded(s);
    seeded = true;
  }
  return s;
}

/* ------------------------------------------------------------------ */
/* Helpers                                                            */
/* ------------------------------------------------------------------ */

function withCookie(response, cookie) {
  const headers = new Headers(response.headers);
  headers.append('set-cookie', cookie);
  return new Response(response.body, { status: response.status, headers });
}

function matchRoute(pattern, pathname) {
  // Trailing "/*" captures the remaining path in params.splat (used for
  // image keys, which contain a "/" prefix such as "img/abc.png").
  if (pattern.endsWith('/*')) {
    const base = pattern.slice(0, -2);
    if (!pathname.startsWith(`${base}/`)) return null;
    try {
      return { splat: decodeURIComponent(pathname.slice(base.length + 1)) };
    } catch {
      return null;
    }
  }
  const want = pattern.split('/').filter(Boolean);
  const got = pathname.split('/').filter(Boolean);
  if (want.length !== got.length) return null;
  const params = {};
  for (let i = 0; i < want.length; i += 1) {
    if (want[i].startsWith(':')) {
      try {
        params[want[i].slice(1)] = decodeURIComponent(got[i]);
      } catch {
        return null;
      }
    } else if (want[i] !== got[i]) {
      return null;
    }
  }
  return params;
}

function publicDish(dish) {
  return {
    id: dish.id,
    name: dish.name,
    categoryId: dish.categoryId,
    description: dish.description || '',
    ingredients: dish.ingredients || '',
    allergens: dish.allergens || '',
    diet: dish.diet || null,
    price: typeof dish.price === 'number' ? dish.price : null,
    available: dish.available !== false,
    featured: Boolean(dish.featured),
    image: dish.image || (dish.imageKey ? `/api/image/${dish.imageKey}` : ''),
    order: dish.order || 0,
  };
}

function publicSettings(settings) {
  const s = settings || defaultSettings();
  return {
    businessName: s.businessName,
    tagline: s.tagline,
    phonePrimary: s.phonePrimary,
    phoneSecondary: s.phoneSecondary,
    phoneCard: s.phoneCard || '',
    whatsapp: s.whatsapp,
    whatsappLink: whatsappLink(
      s.whatsapp,
      `Hello ${s.businessName}, I would like to enquire about catering.`,
    ),
    email: s.email,
    serviceAreas: s.serviceAreas || [],
    announcement: s.announcement || '',
    advancePercent: s.advancePercent,
    paymentInstructions: s.paymentInstructions,
    upiId: s.upiId,
    bank: s.bank,
    testimonials: s.testimonials || [],
    googleAuth: Boolean(env('GOOGLE_CLIENT_ID') && env('GOOGLE_CLIENT_SECRET')),
  };
}

function quoteTotals(input, guestsFallback = 0) {
  const guests = Math.max(0, Math.round(toNumber(input.guests, guestsFallback)));
  const perPlate = Math.max(0, round2(toNumber(input.perPlate, 0)));
  const extras = (Array.isArray(input.extras) ? input.extras : [])
    .map((e) => ({ label: clean(e.label, 80) || 'Extra', amount: round2(toNumber(e.amount, 0)) }))
    .filter((e) => e.label && e.amount !== 0);
  const discounts = (Array.isArray(input.discounts) ? input.discounts : [])
    .map((d) => ({ label: clean(d.label, 80) || 'Discount', amount: Math.abs(round2(toNumber(d.amount, 0))) }))
    .filter((d) => d.label && d.amount !== 0);
  const subtotal = round2(perPlate * guests);
  const extrasTotal = round2(extras.reduce((sum, e) => sum + e.amount, 0));
  const discountsTotal = round2(discounts.reduce((sum, d) => sum + d.amount, 0));
  const total = Math.max(0, round2(subtotal + extrasTotal - discountsTotal));
  return { guests, perPlate, extras, discounts, subtotal, extrasTotal, discountsTotal, total };
}

async function readMenu(s, { draft = false } = {}) {
  const key = draft ? 'menu_draft' : 'menu';
  const menu = (await s.get(key, { type: 'json' })) || (await s.get('menu', { type: 'json' }));
  return menu || { categories: [], dishes: [], publishedAt: null };
}

async function saveMenu(s, menu, { draft = true } = {}) {
  await s.setJSON(draft ? 'menu_draft' : 'menu', menu);
}

async function getBooking(s, bookingId) {
  if (!bookingId) return null;
  return s.get(`booking/${bookingId}`, { type: 'json' });
}

async function saveBooking(s, booking) {
  booking.updatedAt = nowISO();
  await s.setJSON(`booking/${booking.id}`, booking);
  return booking;
}

function canAccessBooking(user, booking) {
  if (!user || !booking) return false;
  if (user.role === 'owner') return true;
  if (booking.customerId && booking.customerId === user.id) return true;
  return Boolean(booking.email && user.email && booking.email === user.email);
}

function bookingSummary(booking) {
  return {
    id: booking.id,
    ref: booking.ref,
    name: booking.name,
    mobile: booking.mobile,
    email: booking.email || '',
    eventDate: booking.eventDate,
    eventType: booking.eventType,
    location: booking.location,
    guests: booking.guests,
    status: booking.status,
    paymentStatus: booking.paymentStatus || 'not_due',
    items: booking.items || [],
    quote: booking.quote || null,
    advance: booking.advance || null,
    createdAt: booking.createdAt,
    updatedAt: booking.updatedAt,
    message: booking.message || '',
    specialRequirements: booking.specialRequirements || '',
    timeline: booking.timeline || [],
  };
}

function publicBooking(booking) {
  const summary = bookingSummary(booking);
  return {
    ...summary,
    // Proof keys are private; the customer sees their own through /api/proof.
    advance: booking.advance
      ? {
          ...booking.advance,
          payments: (booking.advance.payments || []).map((p) => ({
            ...p,
            proofKey: p.proofKey || '',
          })),
        }
      : null,
  };
}

/* ------------------------------------------------------------------ */
/* Routes                                                             */
/* ------------------------------------------------------------------ */

const routes = [];
function route(method, pattern, auth, handler) {
  routes.push({ method, pattern, auth, handler });
}

/* ---------------- public ---------------- */

route('GET', '/health', 'none', async () => ok({ service: 'ranjith-modi-catering', time: nowISO() }));

route('GET', '/menu', 'none', async ({ data: s }) => {
  const menu = await readMenu(s);
  const dishes = (menu.dishes || [])
    .filter((d) => d.available !== false)
    .sort((a, b) => (a.order || 0) - (b.order || 0));
  return ok({
    categories: (menu.categories || []).slice().sort((a, b) => (a.order || 0) - (b.order || 0)),
    dishes: dishes.map(publicDish),
    publishedAt: menu.publishedAt || null,
  });
});

route('GET', '/settings', 'none', async ({ data: s }) => {
  const settings = (await s.get('settings', { type: 'json' })) || defaultSettings();
  return ok({ settings: publicSettings(settings) });
});

route('GET', '/gallery', 'none', async ({ data: s }) => {
  const items = await listJSON(s, 'gallery/');
  items.sort((a, b) => (a.order || 0) - (b.order || 0));
  return ok({
    items: items.map((g) => ({
      id: g.id,
      title: g.title || '',
      caption: g.caption || '',
      category: g.category || 'food',
      image: g.imageKey ? `/api/image/${g.imageKey}` : '',
    })),
  });
});

route('GET', '/image/*', 'none', async ({ params }) => {
  if (!String(params.splat || '').startsWith('img/')) return fail(404, 'Not found');
  const uploads = await store(STORES.uploads);
  const entry = await uploads.getWithMetadata(params.splat, { type: 'arrayBuffer' });
  if (!entry) return fail(404, 'Not found');
  return new Response(entry.data, {
    headers: {
      'content-type': entry.metadata?.contentType || 'application/octet-stream',
      'cache-control': 'public, max-age=31536000, immutable',
      'x-content-type-options': 'nosniff',
    },
  });
});

route('GET', '/proof/*', 'user', async ({ params, user }) => {
  if (!String(params.splat || '').startsWith('proof/')) return fail(404, 'Not found');
  const uploads = await store(STORES.uploads);
  const entry = await uploads.getWithMetadata(params.splat, { type: 'arrayBuffer' });
  if (!entry) return fail(404, 'Not found');
  if (user.role !== 'owner') {
    const ownerId = entry.metadata?.customerId;
    if (!ownerId || ownerId !== user.id) return fail(403, 'Not allowed');
  }
  return new Response(entry.data, {
    headers: {
      'content-type': entry.metadata?.contentType || 'application/octet-stream',
      'cache-control': 'private, no-store',
      'x-content-type-options': 'nosniff',
    },
  });
});

route('POST', '/bookings', 'none', async ({ req, body, user, data: s, context }) => {
  const ip = clientIp(req, context);
  const limit = await rateLimit(s, 'booking', ip, 15, 60 * 60 * 1000);
  if (!limit.allowed) return fail(429, 'Too many booking requests. Please call us directly.');

  const name = clean(body.name, 80);
  const mobile = cleanMobile(body.mobile);
  const email = cleanEmail(body.email);
  const eventDate = clean(body.eventDate, 10);
  const eventType = clean(body.eventType, 60);
  const location = clean(body.location, 200);
  const guests = Math.round(toNumber(body.guests, 0));
  const specialRequirements = clean(body.specialRequirements, 600);
  const message = clean(body.message, 900);

  const errors = {};
  if (name.length < 2) errors.name = 'Please enter your name.';
  if (!mobile) errors.mobile = 'Please enter a valid 10-digit Indian mobile number.';
  if (!isISODate(eventDate)) errors.eventDate = 'Please choose a valid event date.';
  if (!eventType) errors.eventType = 'Please choose an event type.';
  if (!location) errors.location = 'Please enter the event location.';
  if (!(guests >= 1 && guests <= 20000)) errors.guests = 'Please enter a guest count between 1 and 20000.';
  if (Object.keys(errors).length) return fail(422, 'Please check the highlighted fields.', errors);

  const today = new Date().toISOString().slice(0, 10);
  if (eventDate < today) return fail(422, 'The event date cannot be in the past.', { eventDate: 'Date is in the past.' });

  const menu = await readMenu(s);
  const dishIndex = new Map((menu.dishes || []).map((d) => [d.id, d]));
  const rawItems = Array.isArray(body.items) ? body.items.slice(0, 200) : [];
  const items = [];
  for (const raw of rawItems) {
    const dish = dishIndex.get(String(raw?.dishId || ''));
    if (!dish || dish.available === false) continue;
    const qty = Math.max(1, Math.min(1000, Math.round(toNumber(raw?.qty, 1))));
    items.push({
      dishId: dish.id,
      name: dish.name,
      categoryId: dish.categoryId,
      qty,
      unitPrice: typeof dish.price === 'number' ? dish.price : null,
      quotationOnly: typeof dish.price !== 'number',
    });
  }

  const priced = items.filter((i) => typeof i.unitPrice === 'number');
  const itemsTotal = round2(priced.reduce((sum, i) => sum + i.unitPrice * i.qty, 0));
  const hasQuotationOnly = items.some((i) => i.quotationOnly);

  const customerId = user?.id || null;
  const booking = {
    id: id('bkg_'),
    ref: bookingRef(),
    customerId,
    name,
    mobile,
    email: email || user?.email || '',
    eventDate,
    eventType,
    location,
    guests,
    items,
    itemsTotal,
    hasQuotationOnly,
    specialRequirements,
    message,
    status: 'new',
    quote: null,
    advance: null,
    paymentStatus: 'not_due',
    timeline: [{ at: nowISO(), event: 'Booking request received', by: 'customer' }],
    createdAt: nowISO(),
    updatedAt: nowISO(),
  };

  await saveBooking(s, booking);

  await notify(s, {
    type: 'booking_created',
    title: `New booking request ${booking.ref}`,
    body: `${name} (${mobile}) requested ${eventType} on ${eventDate} for ${guests} guests at ${location}.`,
    audience: 'owner',
    bookingId: booking.id,
    emailTo: ownerEmail(),
  });

  await notify(s, {
    type: 'booking_confirmation',
    title: `We received your booking request ${booking.ref}`,
    body: `Thank you ${name}. Your request for ${eventType} on ${eventDate} (${guests} guests) is with us. Reference: ${booking.ref}. We will send a quotation shortly.`,
    audience: 'customer',
    customerId: customerId,
    bookingId: booking.id,
    emailTo: email || undefined,
  });

  return ok(
    {
      booking: {
        id: booking.id,
        ref: booking.ref,
        status: booking.status,
        eventDate: booking.eventDate,
        guests: booking.guests,
        itemsTotal,
        hasQuotationOnly,
      },
      whatsapp: whatsappLink(
        (await s.get('settings', { type: 'json' }))?.whatsapp,
        `Hello, I submitted booking ${booking.ref} for ${eventDate} (${guests} guests).`,
      ),
    },
    201,
  );
});

route('GET', '/bookings/track', 'none', async ({ query, data: s }) => {
  const ref = clean(query.get('ref'), 40).toUpperCase();
  const mobile = cleanMobile(query.get('mobile'));
  if (!ref || !mobile) return fail(422, 'Enter your booking reference and mobile number.');
  const bookings = await listJSON(s, 'booking/');
  const booking = bookings.find((b) => String(b.ref).toUpperCase() === ref && b.mobile === mobile);
  if (!booking) return fail(404, 'No booking found for that reference and mobile number.');
  return ok({ booking: publicBooking(booking) });
});

/* ---------------- auth ---------------- */

route('POST', '/auth/register', 'none', async ({ req, body, data: s, context }) => {
  const ip = clientIp(req, context);
  const limit = await rateLimit(s, 'register', ip, 8, 60 * 60 * 1000);
  if (!limit.allowed) return fail(429, 'Too many sign-up attempts. Please try again later.');

  const name = clean(body.name, 80);
  const email = cleanEmail(body.email);
  const mobile = cleanMobile(body.mobile);
  const password = String(body.password || '');
  const errors = {};
  if (name.length < 2) errors.name = 'Please enter your name.';
  if (!email) errors.email = 'Please enter a valid email address.';
  if (mobile && !mobile) errors.mobile = 'Enter a valid mobile number.';
  if (password.length < 8) errors.password = 'Use at least 8 characters.';
  if (Object.keys(errors).length) return fail(422, 'Please check the highlighted fields.', errors);

  if (await A.getUserByEmail(s, email)) {
    return fail(409, 'An account with this email already exists. Please log in instead.');
  }

  const user = await A.createUser(s, { email, password, name, mobile });
  const { token } = await A.createSession(s, user);
  return withCookie(
    ok({ user: A.publicUser(user) }, 201),
    A.sessionCookie(token),
  );
});

route('POST', '/auth/login', 'none', async ({ req, body, data: s, context }) => {
  const ip = clientIp(req, context);
  const email = cleanEmail(body.email);
  const password = String(body.password || '');
  const throttleKey = `${ip}:${email}`;
  const throttle = await A.loginThrottle(s, throttleKey);
  if (throttle.blocked) return fail(429, 'Too many failed attempts. Please wait 15 minutes.');

  if (!email || !password) return fail(422, 'Enter your email and password.');

  // Owner account is provisioned from env vars on first successful login.
  const owner = await A.ensureOwnerAccount(s, email, password);
  if (owner.ok) {
    await throttle.reset();
    const { token } = await A.createSession(s, owner.user);
    return withCookie(ok({ user: A.publicUser(owner.user) }), A.sessionCookie(token));
  }

  const user = await A.getUserByEmail(s, email);
  if (!user || !(await A.verifyPassword(password, user.passwordHash))) {
    await throttle.recordFailure();
    return fail(401, 'Email or password is incorrect.');
  }

  await throttle.reset();
  const { token } = await A.createSession(s, user);
  return withCookie(ok({ user: A.publicUser(user) }), A.sessionCookie(token));
});


/* ---------------- Google sign-in (optional) ---------------- */

function googleRedirectUri() {
  const base = (env('PUBLIC_SITE_URL') || 'https://sni-flutter.aryansjha14.workers.dev').replace(/\/$/, '');
  return `${base}/api/auth/google/callback`;
}

route('GET', '/auth/google/start', 'none', async ({ query }) => {
  const clientId = env('GOOGLE_CLIENT_ID');
  const clientSecret = env('GOOGLE_CLIENT_SECRET');
  if (!clientId || !clientSecret) return fail(503, 'Google sign-in is not configured yet.');

  const state = randomToken(16);
  const next = clean(query.get('next'), 120) || '/portal.html';
  const url = new URL('https://accounts.google.com/o/oauth2/v2/auth');
  url.searchParams.set('client_id', clientId);
  url.searchParams.set('redirect_uri', googleRedirectUri());
  url.searchParams.set('response_type', 'code');
  url.searchParams.set('scope', 'openid email profile');
  url.searchParams.set('state', state);
  url.searchParams.set('prompt', 'select_account');

  return new Response(null, {
    status: 302,
    headers: {
      location: url.toString(),
      'set-cookie': `rmc_oauth=${state}.${encodeURIComponent(next)}; Path=/; HttpOnly; Secure; SameSite=Lax; Max-Age=600`,
      'cache-control': 'no-store',
    },
  });
});

route('GET', '/auth/google/callback', 'none', async ({ req, query, data: s }) => {
  const clientId = env('GOOGLE_CLIENT_ID');
  const clientSecret = env('GOOGLE_CLIENT_SECRET');
  if (!clientId || !clientSecret) return fail(503, 'Google sign-in is not configured yet.');

  const code = clean(query.get('code'), 500);
  const state = clean(query.get('state'), 100);
  const cookie = A.readCookie(req, 'rmc_oauth') || '';
  const [cookieState, cookieNext] = cookie.split('.');
  const next = cookieNext && cookieNext.startsWith('/') ? decodeURIComponent(cookieNext) : '/portal.html';

  if (!code || !state || !cookieState || state !== cookieState) {
    return fail(400, 'Google sign-in could not be verified. Please go back and try again.');
  }

  let payload;
  try {
    const tokenRes = await fetch('https://oauth2.googleapis.com/token', {
      method: 'POST',
      headers: { 'content-type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({
        code,
        client_id: clientId,
        client_secret: clientSecret,
        redirect_uri: googleRedirectUri(),
        grant_type: 'authorization_code',
      }),
    });
    if (!tokenRes.ok) return fail(502, 'Google sign-in failed. Please try again.');
    const token = await tokenRes.json();
    const parts = String(token.id_token || '').split('.');
    if (parts.length < 2) return fail(502, 'Google did not return an identity token.');
    payload = JSON.parse(Buffer.from(parts[1].replace(/-/g, '+').replace(/_/g, '/'), 'base64').toString('utf8'));
  } catch {
    return fail(502, 'Google sign-in failed. Please try again.');
  }

  if (payload.aud !== clientId) return fail(400, 'Google sign-in could not be verified.');
  if (payload.exp && payload.exp * 1000 < Date.now()) return fail(400, 'Google sign-in expired. Please try again.');
  const email = cleanEmail(payload.email);
  if (!email) return fail(400, 'Google did not share an email address.');
  if (payload.email_verified === false) return fail(400, 'Please verify your Google email address first.');

  let user = await A.getUserByEmail(s, email);
  if (!user) {
    user = await A.createUser(s, {
      email,
      password: randomToken(24),
      name: clean(payload.name, 80) || email.split('@')[0],
      role: 'customer',
    });
    user.googleId = payload.sub || '';
    await A.saveUser(s, user);
  }

  const { token } = await A.createSession(s, user);
  return new Response(null, {
    status: 302,
    headers: { location: next, 'set-cookie': A.sessionCookie(token), 'cache-control': 'no-store' },
  });
});

route('POST', '/auth/logout', 'none', async ({ req, data: s }) => {
  await A.destroySession(s, req);
  return withCookie(ok({}), A.clearSessionCookie());
});

route('GET', '/auth/me', 'none', async ({ user }) => ok({ user: A.publicUser(user) }));

/* ---------------- customer ---------------- */

route('GET', '/me/bookings', 'user', async ({ user, data: s }) => {
  const bookings = await listJSON(s, 'booking/');
  const mine = bookings
    .filter((b) => canAccessBooking(user, b))
    .sort((a, b) => String(b.createdAt).localeCompare(String(a.createdAt)));
  return ok({ bookings: mine.map(publicBooking) });
});

route('GET', '/me/bookings/:bookingId', 'user', async ({ params, user, data: s }) => {
  const booking = await getBooking(s, params.bookingId);
  if (!booking) return fail(404, 'Booking not found.');
  if (!canAccessBooking(user, booking)) return fail(403, 'You do not have access to this booking.');
  return ok({ booking: publicBooking(booking) });
});

route('POST', '/me/bookings/:bookingId/quote', 'user', async ({ params, body, user, data: s }) => {
  const booking = await getBooking(s, params.bookingId);
  if (!booking) return fail(404, 'Booking not found.');
  if (!canAccessBooking(user, booking)) return fail(403, 'You do not have access to this booking.');
  if (!booking.quote || booking.quote.status !== 'sent') return fail(409, 'There is no quotation waiting for your response.');

  const action = clean(body.action, 20);
  if (!['accept', 'reject'].includes(action)) return fail(422, 'Choose accept or reject.');

  booking.quote.status = action === 'accept' ? 'accepted' : 'rejected';
  booking.quote.respondedAt = nowISO();
  booking.status = action === 'accept' ? 'quote_accepted' : 'quote_declined';
  if (action === 'accept') {
    booking.paymentStatus = 'due';
    booking.advance = {
      amount: round2((booking.quote.total * (booking.quote.advancePercent || 50)) / 100),
      percent: booking.quote.advancePercent || 50,
      payments: booking.advance?.payments || [],
    };
  }
  booking.timeline = booking.timeline || [];
  booking.timeline.push({
    at: nowISO(),
    event: action === 'accept' ? 'Customer accepted the quotation' : 'Customer declined the quotation',
    by: 'customer',
  });
  await saveBooking(s, booking);

  await notify(s, {
    type: action === 'accept' ? 'quote_accepted' : 'quote_declined',
    title: `${booking.ref}: quotation ${action === 'accept' ? 'accepted' : 'declined'}`,
    body: `${booking.name} (${booking.mobile}) ${action === 'accept' ? 'accepted' : 'declined'} the quotation of ₹${booking.quote.total}.`,
    audience: 'owner',
    bookingId: booking.id,
    emailTo: ownerEmail(),
  });

  return ok({ booking: publicBooking(booking) });
});

route('POST', '/me/bookings/:bookingId/payments', 'user', async ({ req, params, body, user, data: s, context }) => {
  const booking = await getBooking(s, params.bookingId);
  if (!booking) return fail(404, 'Booking not found.');
  if (!canAccessBooking(user, booking)) return fail(403, 'You do not have access to this booking.');
  if (!booking.quote || booking.quote.status !== 'accepted') {
    return fail(409, 'Advance payment is only available after you accept the quotation.');
  }

  const ip = clientIp(req, context);
  const limit = await rateLimit(s, 'payment', ip, 20, 60 * 60 * 1000);
  if (!limit.allowed) return fail(429, 'Too many submissions. Please try again later.');

  const utr = clean(body.utr, 60);
  const note = clean(body.note, 300);
  const proofKey = clean(body.proofKey, 120);
  if (utr.length < 6) return fail(422, 'Enter the UTR / transaction reference from your bank or UPI app.', { utr: 'Too short.' });
  if (proofKey && !proofKey.startsWith('proof/')) return fail(422, 'Invalid proof file.');

  booking.advance = booking.advance || { amount: 0, percent: 50, payments: [] };
  booking.advance.payments = booking.advance.payments || [];
  const payment = {
    id: id('pay_'),
    utr,
    note,
    proofKey,
    amount: booking.advance.amount || 0,
    status: 'pending',
    submittedAt: nowISO(),
    submittedBy: user.id,
    verifiedAt: null,
    verificationNotes: '',
  };
  booking.advance.payments.push(payment);
  booking.paymentStatus = 'pending_verification';
  booking.timeline = booking.timeline || [];
  booking.timeline.push({ at: nowISO(), event: `Payment reference ${utr} submitted`, by: 'customer' });
  await saveBooking(s, booking);

  await notify(s, {
    type: 'payment_submitted',
    title: `${booking.ref}: payment reference submitted`,
    body: `${booking.name} submitted UTR ${utr} for ₹${payment.amount}. Verify it in your bank/UPI account before approving.`,
    audience: 'owner',
    bookingId: booking.id,
    emailTo: ownerEmail(),
  });

  return ok({ booking: publicBooking(booking) }, 201);
});

route('POST', '/uploads', 'user', async ({ req, user, context, data: s, query }) => {
  const ip = clientIp(req, context);
  const limit = await rateLimit(s, 'upload', ip, 40, 60 * 60 * 1000);
  if (!limit.allowed) return fail(429, 'Too many uploads. Please try again later.');

  const purpose = query.get('purpose') === 'proof' ? 'proof' : 'img';
  if (purpose === 'img' && user.role !== 'owner') return fail(403, 'Only the owner can upload menu and gallery images.');

  let form;
  try {
    form = await req.formData();
  } catch {
    return fail(400, 'Expected a multipart form upload.');
  }
  const file = form.get('file');
  if (!file || typeof file === 'string') return fail(422, 'Choose an image file.');
  if (file.size > MAX_UPLOAD_BYTES) return fail(413, 'Images must be 4 MB or smaller.');

  const buffer = Buffer.from(await file.arrayBuffer());
  const kind = sniffImage(buffer);
  if (!kind) return fail(415, 'Only JPEG, PNG or WebP images are accepted.');

  const key = `${purpose}/${shortId()}${kind.ext}`;
  const uploads = await store(STORES.uploads);
  await uploads.set(key, buffer, {
    metadata: {
      contentType: kind.mime,
      size: buffer.length,
      uploadedBy: user.id,
      customerId: user.id,
      createdAt: nowISO(),
    },
  });

  return ok({ key, url: purpose === 'img' ? `/api/image/${key}` : `/api/proof/${key}` }, 201);
});

/* ---------------- owner: dashboard ---------------- */

route('GET', '/admin/overview', 'owner', async ({ data: s }) => {
  const bookings = await listJSON(s, 'booking/');
  const notifications = (await listJSON(s, 'notif/'))
    .filter((n) => n.audience === 'owner')
    .sort((a, b) => String(b.createdAt).localeCompare(String(a.createdAt)))
    .slice(0, 8);

  const counts = Object.fromEntries(BOOKING_STATUSES.map((st) => [st, 0]));
  let quotedValue = 0;
  let advanceVerified = 0;
  let pendingPayments = 0;
  for (const b of bookings) {
    counts[b.status] = (counts[b.status] || 0) + 1;
    if (b.quote && ['sent', 'accepted'].includes(b.quote.status)) quotedValue += b.quote.total || 0;
    for (const p of b.advance?.payments || []) {
      if (p.status === 'verified') advanceVerified += p.amount || 0;
      if (p.status === 'pending') pendingPayments += 1;
    }
  }

  const today = new Date().toISOString().slice(0, 10);
  const upcoming = bookings
    .filter((b) => b.eventDate >= today && !['cancelled', 'completed'].includes(b.status))
    .sort((a, b) => String(a.eventDate).localeCompare(String(b.eventDate)))
    .slice(0, 6)
    .map(bookingSummary);

  const recent = bookings
    .slice()
    .sort((a, b) => String(b.createdAt).localeCompare(String(a.createdAt)))
    .slice(0, 6)
    .map(bookingSummary);

  return ok({
    totals: {
      bookings: bookings.length,
      counts,
      quotedValue: round2(quotedValue),
      advanceVerified: round2(advanceVerified),
      pendingPayments,
      customers: new Set(bookings.map((b) => b.mobile)).size,
    },
    upcoming,
    recent,
    notifications,
  });
});

route('GET', '/admin/bookings', 'owner', async ({ query, data: s }) => {
  const status = clean(query.get('status'), 30);
  const q = clean(query.get('q'), 80).toLowerCase();
  let bookings = await listJSON(s, 'booking/');
  if (status && status !== 'all') bookings = bookings.filter((b) => b.status === status);
  if (q) {
    bookings = bookings.filter((b) =>
      [b.ref, b.name, b.mobile, b.email, b.location, b.eventType]
        .filter(Boolean)
        .some((v) => String(v).toLowerCase().includes(q)),
    );
  }
  bookings.sort((a, b) => String(b.createdAt).localeCompare(String(a.createdAt)));
  return ok({ bookings: bookings.map(bookingSummary), statuses: BOOKING_STATUSES });
});

route('GET', '/admin/bookings/:bookingId', 'owner', async ({ params, data: s }) => {
  const booking = await getBooking(s, params.bookingId);
  if (!booking) return fail(404, 'Booking not found.');
  const settings = (await s.get('settings', { type: 'json' })) || defaultSettings();
  return ok({ booking: bookingSummary(booking), settings: publicSettings(settings) });
});

route('PATCH', '/admin/bookings/:bookingId', 'owner', async ({ params, body, user, data: s }) => {
  const booking = await getBooking(s, params.bookingId);
  if (!booking) return fail(404, 'Booking not found.');
  const status = clean(body.status, 30);
  const note = clean(body.note, 400);
  if (status && !BOOKING_STATUSES.includes(status)) return fail(422, 'Unknown booking status.');
  if (status) booking.status = status;
  booking.timeline = booking.timeline || [];
  if (status) booking.timeline.push({ at: nowISO(), event: `Status set to ${status}`, by: user.email });
  if (note) booking.timeline.push({ at: nowISO(), event: note, by: user.email });
  await saveBooking(s, booking);
  return ok({ booking: bookingSummary(booking) });
});

route('POST', '/admin/bookings/:bookingId/quote', 'owner', async ({ params, body, user, data: s }) => {
  const booking = await getBooking(s, params.bookingId);
  if (!booking) return fail(404, 'Booking not found.');

  const settings = (await s.get('settings', { type: 'json' })) || defaultSettings();
  const totals = quoteTotals(body, booking.guests);
  if (totals.perPlate <= 0) return fail(422, 'Enter a per-plate price greater than zero.', { perPlate: 'Required' });
  if (totals.guests <= 0) return fail(422, 'Enter the number of guests for the quotation.');

  const validUntil = isISODate(clean(body.validUntil, 10)) ? clean(body.validUntil, 10) : '';
  const send = body.send === true || body.send === 'true';
  const advancePercent = Math.min(100, Math.max(0, toNumber(body.advancePercent, settings.advancePercent ?? 50)));

  const quote = {
    perPlate: totals.perPlate,
    guests: totals.guests,
    extras: totals.extras,
    discounts: totals.discounts,
    subtotal: totals.subtotal,
    extrasTotal: totals.extrasTotal,
    discountsTotal: totals.discountsTotal,
    total: totals.total,
    notes: clean(body.notes, 900),
    validUntil,
    advancePercent,
    status: send ? 'sent' : 'draft',
    sentAt: send ? nowISO() : null,
    respondedAt: booking.quote?.respondedAt || null,
    createdBy: user.email,
    updatedAt: nowISO(),
  };

  booking.quote = quote;
  if (send) booking.status = 'quoted';
  booking.timeline = booking.timeline || [];
  booking.timeline.push({
    at: nowISO(),
    event: send ? `Quotation sent: ₹${quote.total} (${quote.guests} guests × ₹${quote.perPlate})` : 'Quotation saved as draft',
    by: user.email,
  });
  await saveBooking(s, booking);

  if (send) {
    await notify(s, {
      type: 'quotation_sent',
      title: `Quotation for booking ${booking.ref}`,
      body: `Your quotation is ready: ${quote.guests} guests × ₹${quote.perPlate} = ₹${quote.subtotal}${
        quote.extrasTotal ? `, extras ₹${quote.extrasTotal}` : ''
      }${quote.discountsTotal ? `, discounts ₹${quote.discountsTotal}` : ''}. Total ₹${quote.total}.${
        quote.validUntil ? ` Valid until ${quote.validUntil}.` : ''
      }`,
      audience: 'customer',
      customerId: booking.customerId,
      bookingId: booking.id,
      emailTo: booking.email || undefined,
    });
  }

  return ok({ booking: bookingSummary(booking) });
});

route('POST', '/admin/bookings/:bookingId/payments/:paymentId/verify', 'owner', async ({ params, body, user, data: s }) => {
  const booking = await getBooking(s, params.bookingId);
  if (!booking) return fail(404, 'Booking not found.');
  const payment = (booking.advance?.payments || []).find((p) => p.id === params.paymentId);
  if (!payment) return fail(404, 'Payment not found.');

  const decision = clean(body.decision, 20);
  if (!['verified', 'rejected'].includes(decision)) return fail(422, 'Choose verified or rejected.');

  payment.status = decision;
  payment.verifiedAt = nowISO();
  payment.verifiedBy = user.email;
  payment.verificationNotes = clean(body.notes, 400);

  const verifiedTotal = booking.advance.payments
    .filter((p) => p.status === 'verified')
    .reduce((sum, p) => sum + (p.amount || 0), 0);
  booking.advance.verifiedTotal = round2(verifiedTotal);
  const required = booking.advance.amount || 0;
  booking.paymentStatus =
    required > 0 && verifiedTotal >= required ? 'advance_received' : verifiedTotal > 0 ? 'partially_received' : 'pending_verification';
  if (booking.paymentStatus === 'advance_received' && booking.status === 'quote_accepted') {
    booking.status = 'confirmed';
  }

  booking.timeline = booking.timeline || [];
  booking.timeline.push({
    at: nowISO(),
    event: `Payment ${payment.utr} ${decision}${payment.verificationNotes ? ` — ${payment.verificationNotes}` : ''}`,
    by: user.email,
  });
  await saveBooking(s, booking);

  await notify(s, {
    type: decision === 'verified' ? 'payment_verified' : 'payment_rejected',
    title: `${booking.ref}: advance payment ${decision}`,
    body:
      decision === 'verified'
        ? `We have verified your payment of ₹${payment.amount} (UTR ${payment.utr}). Your booking is confirmed.`
        : `We could not verify the payment reference ${payment.utr}. ${payment.verificationNotes || 'Please contact us.'}`,
    audience: 'customer',
    customerId: booking.customerId,
    bookingId: booking.id,
    emailTo: booking.email || undefined,
  });

  return ok({ booking: bookingSummary(booking) });
});

route('GET', '/admin/customers', 'owner', async ({ data: s }) => {
  const bookings = await listJSON(s, 'booking/');
  const users = await listJSON(s, 'user/');
  const map = new Map();
  for (const b of bookings) {
    const key = b.mobile || b.email || b.id;
    const existing = map.get(key) || {
      name: b.name,
      mobile: b.mobile,
      email: b.email,
      bookings: 0,
      lastEventDate: '',
      hasAccount: false,
      totalQuoted: 0,
    };
    existing.bookings += 1;
    existing.name = b.name || existing.name;
    existing.email = existing.email || b.email;
    if (b.eventDate > existing.lastEventDate) existing.lastEventDate = b.eventDate;
    if (b.quote?.total) existing.totalQuoted += b.quote.total;
    map.set(key, existing);
  }
  for (const u of users) {
    if (u.role !== 'customer') continue;
    const key = u.mobile || u.email;
    const existing = map.get(key);
    if (existing) existing.hasAccount = true;
    else
      map.set(key, {
        name: u.name,
        mobile: u.mobile,
        email: u.email,
        bookings: 0,
        lastEventDate: '',
        hasAccount: true,
        totalQuoted: 0,
      });
  }
  return ok({
    customers: Array.from(map.values()).sort((a, b) => b.bookings - a.bookings),
  });
});

/* ---------------- owner: menu management ---------------- */

route('GET', '/admin/menu', 'owner', async ({ data: s }) => {
  const draft = await readMenu(s, { draft: true });
  const live = await readMenu(s);
  const draftHash = JSON.stringify({ c: draft.categories, d: draft.dishes });
  const liveHash = JSON.stringify({ c: live.categories, d: live.dishes });
  return ok({
    menu: draft,
    hasUnpublishedChanges: draftHash !== liveHash,
    publishedAt: live.publishedAt || null,
  });
});

route('POST', '/admin/menu/dishes', 'owner', async ({ body, data: s }) => {
  const draft = await readMenu(s, { draft: true });
  const name = clean(body.name, 100);
  if (name.length < 2) return fail(422, 'Enter a dish name.', { name: 'Required' });
  const categoryId = clean(body.categoryId, 60);
  if (!draft.categories.some((c) => c.id === categoryId)) return fail(422, 'Choose a valid category.');

  const price = body.price === null || body.price === '' || body.price === undefined ? null : Math.max(0, round2(toNumber(body.price, 0)));
  const dish = {
    id: id('dsh_'),
    name,
    categoryId,
    description: clean(body.description, 600),
    ingredients: clean(body.ingredients, 600),
    allergens: clean(body.allergens, 400),
    diet: ['veg', 'nonveg'].includes(body.diet) ? body.diet : null,
    price,
    available: body.available !== false,
    featured: Boolean(body.featured),
    imageKey: clean(body.imageKey, 120),
    order: draft.dishes.filter((d) => d.categoryId === categoryId).length + 1,
    placeholder: false,
    createdAt: nowISO(),
    updatedAt: nowISO(),
  };
  draft.dishes.push(dish);
  await saveMenu(s, draft);
  return ok({ dish, menu: draft }, 201);
});

route('PATCH', '/admin/menu/dishes/:dishId', 'owner', async ({ params, body, data: s }) => {
  const draft = await readMenu(s, { draft: true });
  const dish = draft.dishes.find((d) => d.id === params.dishId);
  if (!dish) return fail(404, 'Dish not found.');

  if (body.name !== undefined) {
    const name = clean(body.name, 100);
    if (name.length < 2) return fail(422, 'Enter a dish name.', { name: 'Required' });
    dish.name = name;
  }
  if (body.categoryId !== undefined) {
    const categoryId = clean(body.categoryId, 60);
    if (!draft.categories.some((c) => c.id === categoryId)) return fail(422, 'Choose a valid category.');
    dish.categoryId = categoryId;
  }
  if (body.description !== undefined) dish.description = clean(body.description, 600);
  if (body.ingredients !== undefined) dish.ingredients = clean(body.ingredients, 600);
  if (body.allergens !== undefined) dish.allergens = clean(body.allergens, 400);
  if (body.diet !== undefined) dish.diet = ['veg', 'nonveg'].includes(body.diet) ? body.diet : null;
  if (body.price !== undefined) {
    dish.price = body.price === null || body.price === '' ? null : Math.max(0, round2(toNumber(body.price, 0)));
  }
  if (body.available !== undefined) dish.available = Boolean(body.available);
  if (body.featured !== undefined) dish.featured = Boolean(body.featured);
  if (body.imageKey !== undefined) dish.imageKey = clean(body.imageKey, 120);
  if (body.placeholder !== undefined) dish.placeholder = Boolean(body.placeholder);
  dish.updatedAt = nowISO();

  await saveMenu(s, draft);
  return ok({ dish, menu: draft });
});

route('DELETE', '/admin/menu/dishes/:dishId', 'owner', async ({ params, data: s }) => {
  const draft = await readMenu(s, { draft: true });
  const before = draft.dishes.length;
  draft.dishes = draft.dishes.filter((d) => d.id !== params.dishId);
  if (draft.dishes.length === before) return fail(404, 'Dish not found.');
  await saveMenu(s, draft);
  return ok({ menu: draft });
});

route('POST', '/admin/menu/categories', 'owner', async ({ body, data: s }) => {
  const draft = await readMenu(s, { draft: true });
  const name = clean(body.name, 60);
  if (name.length < 2) return fail(422, 'Enter a category name.', { name: 'Required' });

  const existingId = clean(body.id, 60);
  if (existingId) {
    const category = draft.categories.find((c) => c.id === existingId);
    if (!category) return fail(404, 'Category not found.');
    category.name = name;
    await saveMenu(s, draft);
    return ok({ category, menu: draft });
  }

  const slug =
    name
      .toLowerCase()
      .replace(/[^a-z0-9]+/g, '-')
      .replace(/^-|-$/g, '')
      .slice(0, 40) || shortId('cat-');
  if (draft.categories.some((c) => c.id === slug)) return fail(409, 'A category with that name already exists.');
  const category = { id: slug, name, order: draft.categories.length + 1 };
  draft.categories.push(category);
  await saveMenu(s, draft);
  return ok({ category, menu: draft }, 201);
});

route('DELETE', '/admin/menu/categories/:categoryId', 'owner', async ({ params, data: s }) => {
  const draft = await readMenu(s, { draft: true });
  const used = draft.dishes.some((d) => d.categoryId === params.categoryId);
  if (used) return fail(409, 'Move or delete the dishes in this category first.');
  const before = draft.categories.length;
  draft.categories = draft.categories.filter((c) => c.id !== params.categoryId);
  if (draft.categories.length === before) return fail(404, 'Category not found.');
  await saveMenu(s, draft);
  return ok({ menu: draft });
});

route('POST', '/admin/menu/reorder', 'owner', async ({ body, data: s }) => {
  const draft = await readMenu(s, { draft: true });
  const ids = Array.isArray(body.ids) ? body.ids.map((v) => String(v)) : [];
  if (!ids.length) return fail(422, 'Provide the new order.');

  if (body.type === 'categories') {
    ids.forEach((cid, index) => {
      const category = draft.categories.find((c) => c.id === cid);
      if (category) category.order = index + 1;
    });
  } else {
    ids.forEach((dishId, index) => {
      const dish = draft.dishes.find((d) => d.id === dishId);
      if (dish) dish.order = index + 1;
    });
  }
  await saveMenu(s, draft);
  return ok({ menu: draft });
});

route('POST', '/admin/menu/publish', 'owner', async ({ user, data: s }) => {
  const draft = await readMenu(s, { draft: true });
  const live = {
    categories: draft.categories,
    dishes: draft.dishes,
    publishedAt: nowISO(),
    publishedBy: user.email,
  };
  await s.setJSON('menu', live);
  return ok({ publishedAt: live.publishedAt, menu: live });
});

/**
 * Bulk import — paste a whole menu in one go.
 * Body: { dishes: [{ name, categoryId?, categoryName?, price?, diet?, description?,
 *                    ingredients?, allergens?, available?, featured? }] }
 * Dishes are merged by (category + name): existing dishes are updated in place,
 * new ones are added. Import writes to the draft, so nothing is public until the
 * owner presses Publish.
 */
route('POST', '/admin/menu/import', 'owner', async ({ body, data: s }) => {
  const incoming = Array.isArray(body.dishes) ? body.dishes.slice(0, 1000) : [];
  if (!incoming.length) return fail(422, 'Provide at least one dish to import.');
  const draft = await readMenu(s, { draft: true });

  const slugify = (value) =>
    String(value)
      .toLowerCase()
      .replace(/[^a-z0-9]+/g, '-')
      .replace(/^-|-$/g, '')
      .slice(0, 40);

  let added = 0;
  let updated = 0;
  let skipped = 0;
  const problems = [];

  for (const raw of incoming) {
    const name = clean(raw.name, 100);
    if (name.length < 2) {
      skipped += 1;
      continue;
    }

    // Resolve the category: by id, by name, or create it.
    let categoryId = clean(raw.categoryId, 60);
    const categoryName = clean(raw.categoryName, 60);
    if (!draft.categories.some((c) => c.id === categoryId)) {
      const byName = categoryName
        ? draft.categories.find((c) => c.name.toLowerCase() === categoryName.toLowerCase())
        : null;
      if (byName) {
        categoryId = byName.id;
      } else if (categoryName) {
        const id = slugify(categoryName) || shortId('cat-');
        if (!draft.categories.some((c) => c.id === id)) {
          draft.categories.push({ id, name: categoryName, order: draft.categories.length + 1 });
        }
        categoryId = id;
      } else {
        problems.push(`${name}: no matching category`);
        skipped += 1;
        continue;
      }
    }

    const price =
      raw.price === null || raw.price === undefined || raw.price === ''
        ? null
        : Math.max(0, round2(toNumber(raw.price, 0)));
    const diet = ['veg', 'nonveg'].includes(raw.diet) ? raw.diet : null;
    const existing = draft.dishes.find(
      (d) => d.categoryId === categoryId && d.name.toLowerCase() === name.toLowerCase(),
    );

    if (existing) {
      existing.price = price;
      existing.diet = diet;
      if (raw.description !== undefined) existing.description = clean(raw.description, 600);
      if (raw.ingredients !== undefined) existing.ingredients = clean(raw.ingredients, 600);
      if (raw.allergens !== undefined) existing.allergens = clean(raw.allergens, 400);
      if (raw.available !== undefined) existing.available = Boolean(raw.available);
      if (raw.featured !== undefined) existing.featured = Boolean(raw.featured);
      existing.placeholder = false;
      existing.updatedAt = nowISO();
      updated += 1;
    } else {
      draft.dishes.push({
        id: id('dsh_'),
        name,
        categoryId,
        description: clean(raw.description, 600),
        ingredients: clean(raw.ingredients, 600),
        allergens: clean(raw.allergens, 400),
        diet,
        price,
        available: raw.available === undefined ? true : Boolean(raw.available),
        featured: Boolean(raw.featured),
        imageKey: clean(raw.imageKey, 120),
        order: draft.dishes.filter((d) => d.categoryId === categoryId).length + 1,
        placeholder: false,
        createdAt: nowISO(),
        updatedAt: nowISO(),
      });
      added += 1;
    }
  }

  await saveMenu(s, draft);
  return ok({ added, updated, skipped, problems, menu: draft }, added || updated ? 200 : 422);
});

route('GET', '/admin/menu/preview', 'owner', async ({ data: s }) => {
  const draft = await readMenu(s, { draft: true });
  return ok({
    categories: draft.categories.slice().sort((a, b) => (a.order || 0) - (b.order || 0)),
    dishes: draft.dishes.slice().sort((a, b) => (a.order || 0) - (b.order || 0)).map(publicDish),
    preview: true,
  });
});

/* ---------------- owner: notifications, gallery, settings, reports ---------------- */

route('GET', '/admin/notifications', 'owner', async ({ data: s }) => {
  const items = (await listJSON(s, 'notif/'))
    .filter((n) => n.audience === 'owner')
    .sort((a, b) => String(b.createdAt).localeCompare(String(a.createdAt)))
    .slice(0, 200);
  return ok({ notifications: items, unread: items.filter((n) => !n.read).length });
});

route('POST', '/admin/notifications/read', 'owner', async ({ body, data: s }) => {
  const target = clean(body.id, 80);
  const items = await listJSON(s, 'notif/');
  let changed = 0;
  for (const item of items) {
    if (item.audience !== 'owner') continue;
    if (target && item.id !== target) continue;
    if (!item.read) {
      item.read = true;
      await s.setJSON(`notif/${item.id}`, item);
      changed += 1;
    }
  }
  return ok({ updated: changed });
});

route('GET', '/admin/gallery', 'owner', async ({ data: s }) => {
  const items = await listJSON(s, 'gallery/');
  items.sort((a, b) => (a.order || 0) - (b.order || 0));
  return ok({ items });
});

route('POST', '/admin/gallery', 'owner', async ({ body, data: s }) => {
  const title = clean(body.title, 100);
  const imageKey = clean(body.imageKey, 120);
  if (!imageKey) return fail(422, 'Upload an image first.', { imageKey: 'Required' });
  const item = {
    id: id('gal_'),
    title: title || 'Gallery image',
    caption: clean(body.caption, 300),
    category: ['food', 'events', 'breakfast', 'lunch', 'dinner', 'decoration'].includes(body.category)
      ? body.category
      : 'food',
    imageKey,
    order: (await listJSON(s, 'gallery/')).length + 1,
    createdAt: nowISO(),
  };
  await s.setJSON(`gallery/${item.id}`, item);
  return ok({ item }, 201);
});

route('PATCH', '/admin/gallery/:itemId', 'owner', async ({ params, body, data: s }) => {
  const item = await s.get(`gallery/${params.itemId}`, { type: 'json' });
  if (!item) return fail(404, 'Gallery item not found.');
  if (body.title !== undefined) item.title = clean(body.title, 100);
  if (body.caption !== undefined) item.caption = clean(body.caption, 300);
  if (body.category !== undefined && ['food', 'events', 'breakfast', 'lunch', 'dinner', 'decoration'].includes(body.category)) {
    item.category = body.category;
  }
  if (body.order !== undefined) item.order = Math.round(toNumber(body.order, item.order || 1));
  await s.setJSON(`gallery/${item.id}`, item);
  return ok({ item });
});

route('DELETE', '/admin/gallery/:itemId', 'owner', async ({ params, data: s }) => {
  const item = await s.get(`gallery/${params.itemId}`, { type: 'json' });
  if (!item) return fail(404, 'Gallery item not found.');
  await s.delete(`gallery/${params.itemId}`);
  return ok({});
});

route('GET', '/admin/settings', 'owner', async ({ data: s }) => {
  const settings = (await s.get('settings', { type: 'json' })) || defaultSettings();
  return ok({ settings });
});

route('PUT', '/admin/settings', 'owner', async ({ body, data: s }) => {
  const current = (await s.get('settings', { type: 'json' })) || defaultSettings();
  const next = { ...current };

  if (body.businessName !== undefined) next.businessName = clean(body.businessName, 120);
  if (body.tagline !== undefined) next.tagline = clean(body.tagline, 240);
  if (body.phonePrimary !== undefined) next.phonePrimary = clean(body.phonePrimary, 20);
  if (body.phoneSecondary !== undefined) next.phoneSecondary = clean(body.phoneSecondary, 20);
  if (body.phoneCard !== undefined) next.phoneCard = clean(body.phoneCard, 20);
  if (body.whatsapp !== undefined) next.whatsapp = String(body.whatsapp).replace(/[^\d]/g, '').slice(0, 15);
  if (body.email !== undefined) next.email = cleanEmail(body.email);
  if (body.serviceAreas !== undefined) {
    next.serviceAreas = (Array.isArray(body.serviceAreas) ? body.serviceAreas : [])
      .map((v) => clean(v, 60))
      .filter(Boolean)
      .slice(0, 40);
  }
  if (body.advancePercent !== undefined) next.advancePercent = Math.min(100, Math.max(0, toNumber(body.advancePercent, 50)));
  if (body.upiId !== undefined) next.upiId = clean(body.upiId, 80);
  if (body.paymentInstructions !== undefined) next.paymentInstructions = clean(body.paymentInstructions, 1200);
  if (body.announcement !== undefined) next.announcement = clean(body.announcement, 200);
  if (body.bank !== undefined && typeof body.bank === 'object') {
    next.bank = {
      accountName: clean(body.bank.accountName, 100),
      accountNumber: clean(body.bank.accountNumber, 40),
      ifsc: clean(body.bank.ifsc, 20).toUpperCase(),
      bankName: clean(body.bank.bankName, 80),
      branch: clean(body.bank.branch, 80),
    };
  }
  if (body.testimonials !== undefined) {
    next.testimonials = (Array.isArray(body.testimonials) ? body.testimonials : [])
      .map((t) => ({
        name: clean(t.name, 60),
        event: clean(t.event, 60),
        text: clean(t.text, 500),
      }))
      .filter((t) => t.name && t.text)
      .slice(0, 30);
  }
  next.updatedAt = nowISO();
  await s.setJSON('settings', next);
  return ok({ settings: next });
});

route('GET', '/admin/reports', 'owner', async ({ query, data: s }) => {
  const from = isISODate(query.get('from')) ? query.get('from') : '';
  const to = isISODate(query.get('to')) ? query.get('to') : '';
  const bookings = (await listJSON(s, 'booking/')).filter((b) => {
    if (from && b.eventDate < from) return false;
    if (to && b.eventDate > to) return false;
    return true;
  });

  const byStatus = {};
  const byMonth = {};
  const dishCounts = new Map();
  let quoted = 0;
  let accepted = 0;
  let verified = 0;
  let guests = 0;

  for (const b of bookings) {
    byStatus[b.status] = (byStatus[b.status] || 0) + 1;
    guests += b.guests || 0;
    const month = String(b.eventDate).slice(0, 7);
    byMonth[month] = byMonth[month] || { month, bookings: 0, quoted: 0 };
    byMonth[month].bookings += 1;
    if (b.quote && ['sent', 'accepted'].includes(b.quote.status)) {
      quoted += b.quote.total || 0;
      byMonth[month].quoted += b.quote.total || 0;
    }
    if (b.quote?.status === 'accepted') accepted += b.quote.total || 0;
    for (const p of b.advance?.payments || []) if (p.status === 'verified') verified += p.amount || 0;
    for (const item of b.items || []) {
      dishCounts.set(item.name, (dishCounts.get(item.name) || 0) + (item.qty || 0));
    }
  }

  return ok({
    range: { from: from || null, to: to || null },
    totals: {
      bookings: bookings.length,
      guests,
      quotedValue: round2(quoted),
      acceptedValue: round2(accepted),
      advanceVerified: round2(verified),
    },
    byStatus,
    byMonth: Object.values(byMonth).sort((a, b) => a.month.localeCompare(b.month)),
    topDishes: Array.from(dishCounts.entries())
      .map(([name, qty]) => ({ name, qty }))
      .sort((a, b) => b.qty - a.qty)
      .slice(0, 15),
  });
});

route('GET', '/admin/reports/export', 'owner', async ({ data: s }) => {
  const bookings = await listJSON(s, 'booking/');
  const header = [
    'Reference',
    'Created',
    'Event date',
    'Event type',
    'Name',
    'Mobile',
    'Email',
    'Guests',
    'Location',
    'Status',
    'Quoted total',
    'Advance expected',
    'Advance verified',
    'Payment status',
  ];
  const rows = bookings.map((b) => {
    const verified = (b.advance?.payments || [])
      .filter((p) => p.status === 'verified')
      .reduce((sum, p) => sum + (p.amount || 0), 0);
    return [
      b.ref,
      b.createdAt,
      b.eventDate,
      b.eventType,
      b.name,
      b.mobile,
      b.email || '',
      b.guests,
      b.location,
      b.status,
      b.quote?.total ?? '',
      b.advance?.amount ?? '',
      round2(verified),
      b.paymentStatus || '',
    ];
  });
  const csv = [header, ...rows]
    .map((row) => row.map((cell) => `"${String(cell ?? '').replace(/"/g, '""')}"`).join(','))
    .join('\r\n');
  return new Response(csv, {
    headers: {
      'content-type': 'text/csv; charset=utf-8',
      'content-disposition': 'attachment; filename="ranjith-modi-catering-bookings.csv"',
      'cache-control': 'no-store',
    },
  });
});

/* ------------------------------------------------------------------ */
/* Image sniffing                                                     */
/* ------------------------------------------------------------------ */

function sniffImage(buffer) {
  if (!buffer || buffer.length < 12) return null;
  if (buffer[0] === 0xff && buffer[1] === 0xd8 && buffer[2] === 0xff) return { ext: '.jpg', mime: 'image/jpeg' };
  if (buffer[0] === 0x89 && buffer[1] === 0x50 && buffer[2] === 0x4e && buffer[3] === 0x47) return { ext: '.png', mime: 'image/png' };
  if (
    buffer.slice(0, 4).toString('ascii') === 'RIFF' &&
    buffer.slice(8, 12).toString('ascii') === 'WEBP'
  ) {
    return { ext: '.webp', mime: 'image/webp' };
  }
  return null;
}

/* ------------------------------------------------------------------ */
/* Dispatch                                                           */
/* ------------------------------------------------------------------ */

export default async (req, context) => {
  const url = new URL(req.url);
  let pathname = url.pathname;
  if (pathname.startsWith('/.netlify/functions/api')) pathname = pathname.slice('/.netlify/functions/api'.length) || '/';
  else if (pathname.startsWith('/api')) pathname = pathname.slice(4) || '/';
  if (!pathname.startsWith('/')) pathname = `/${pathname}`;
  const method = req.method.toUpperCase();

  if (method === 'OPTIONS') {
    return new Response(null, {
      status: 204,
      headers: {
        allow: 'GET,POST,PATCH,PUT,DELETE,OPTIONS',
        'cache-control': 'no-store',
      },
    });
  }

  const extraOrigins = (env('EXTRA_ALLOWED_ORIGINS') || '')
    .split(',')
    .map((v) => v.trim())
    .filter(Boolean);

  if (!['GET', 'HEAD', 'OPTIONS'].includes(method) && !sameOrigin(req, extraOrigins)) {
    return fail(403, 'Request rejected: unexpected origin.');
  }

  let matched = null;
  let params = null;
  for (const candidate of routes) {
    if (candidate.method !== method) continue;
    const result = matchRoute(candidate.pattern, pathname);
    if (result) {
      matched = candidate;
      params = result;
      break;
    }
  }
  if (!matched) return fail(404, 'Not found');

  try {
    const s = await data();
    // Resolve the session for every request: public routes ignore it, protected
    // routes require it, and /auth/me needs it to answer truthfully.
    const session = await A.getSession(s, req);
    const user = session?.user || null;
    if (matched.auth !== 'none') {
      if (!user) return fail(401, 'Please log in to continue.');
      if (matched.auth === 'owner' && user.role !== 'owner') return fail(403, 'Owner access only.');
    }

    const needsBody = ['POST', 'PATCH', 'PUT'].includes(method) && !pathname.startsWith('/uploads');
    const body = needsBody ? await parseBody(req) : {};

    const response = await matched.handler({ req, url, query: url.searchParams, params, body, user, data: s, context });
    return response instanceof Response ? response : ok(response || {});
  } catch (err) {
    console.error('API error', pathname, err);
    // Keep the last unexpected error in the store so it can be inspected from
    // the dashboard/API instead of only in the runtime logs.
    try {
      const dbg = await data();
      await dbg.setJSON('debug/last-error', {
        path: pathname,
        method,
        message: String((err && err.message) || err),
        stack: String((err && err.stack) || '').slice(0, 1500),
        at: nowISO(),
      });
    } catch {
      /* never let logging break the response */
    }
    return fail(500, 'Something went wrong on our side. Please try again or call us.');
  }
};
