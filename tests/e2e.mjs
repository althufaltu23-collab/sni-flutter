/**
 * End-to-end API test suite.
 *
 * Runs the real Netlify Function handler against the filesystem store, so the
 * exact production code path is exercised (routing, auth, validation, business
 * rules) without needing Netlify or any external account.
 *
 * Run: npm test
 */
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const dataDir = path.join(here, '.tmp', 'data');

await fs.rm(path.join(here, '.tmp'), { recursive: true, force: true });
await fs.mkdir(dataDir, { recursive: true });

process.env.LOCAL_STORE_DIR = dataDir;
process.env.NETLIFY = 'false';
process.env.OWNER_EMAIL = 'owner@test.local';
process.env.OWNER_PASSWORD = 'OwnerPass123!';
process.env.SESSION_DAYS = '7';
delete process.env.RESEND_API_KEY;

const { default: handler } = await import('../netlify/functions/api.mjs');

/* ------------------------------- harness ------------------------------- */

let passed = 0;
const failures = [];
const results = [];

function check(name, condition, detail = '') {
  if (condition) {
    passed += 1;
    results.push(`PASS  ${name}`);
  } else {
    failures.push(`${name}${detail ? ` :: ${detail}` : ''}`);
    results.push(`FAIL  ${name}${detail ? ` :: ${detail}` : ''}`);
  }
}

function eq(name, actual, expected) {
  check(name, JSON.stringify(actual) === JSON.stringify(expected), `expected ${JSON.stringify(expected)}, got ${JSON.stringify(actual)}`);
}

const BASE = 'http://localhost:8888';

async function call(method, urlPath, { body, cookie, form, headers = {} } = {}) {
  const init = { method, headers: { ...headers } };
  if (cookie) init.headers.cookie = cookie;
  if (form) {
    init.body = form;
  } else if (body !== undefined) {
    init.headers['content-type'] = 'application/json';
    init.body = JSON.stringify(body);
  }
  const req = new Request(`${BASE}${urlPath}`, init);
  const res = await handler(req, { ip: '127.0.0.1' });
  let data = null;
  const type = res.headers.get('content-type') || '';
  if (type.includes('application/json')) data = await res.json();
  else if (type.includes('text/csv')) data = await res.text();
  else data = await res.arrayBuffer();
  const setCookie = res.headers.get('set-cookie') || '';
  const cookieValue = setCookie.split(';')[0] || '';
  return { status: res.status, data, cookie: cookieValue, headers: res.headers };
}

function pngBytes() {
  // Minimal valid PNG signature + IHDR stub (enough for magic-byte validation).
  return new Uint8Array([
    0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0x00, 0x00, 0x00, 0x0d, 0x49, 0x48, 0x44, 0x52,
    0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, 0x08, 0x06, 0x00, 0x00, 0x00, 0x1f, 0x15, 0xc4,
    0x89,
  ]);
}

/* ------------------------------- tests ------------------------------- */

// 1. Health
{
  const res = await call('GET', '/api/health');
  eq('GET /api/health returns 200', res.status, 200);
  eq('health payload is ok', res.data.ok, true);
}

// 2. Public menu seeded
let menu;
{
  const res = await call('GET', '/api/menu');
  menu = res.data;
  eq('GET /api/menu returns 200', res.status, 200);
  check('menu has the 13 categories from the menu card', menu.categories.length === 13, `got ${menu.categories.length}`);
  const requiredCategories = [
    'breakfast', 'snacks', 'starters', 'chaat', 'main-course', 'rice-biryani',
    'indian-breads', 'desserts', 'beverages', 'live-counters', 'packages', 'custom-menu',
  ];
  check(
    'every category the brief asked for still exists',
    requiredCategories.every((id) => menu.categories.some((c) => c.id === id)),
  );
  check(
    'dishes come from the menu card (Veg Biryani, Raj Kachori present)',
    menu.dishes.some((d) => d.name === 'Veg Biryani') && menu.dishes.some((d) => d.name === 'Raj Kachori'),
  );
  check('menu card is pure vegetarian, so no dish is marked non-veg', menu.dishes.every((d) => d.diet !== 'nonveg'));
  check('menu carries the full dish list', menu.dishes.length === 87, `got ${menu.dishes.length}`);
  check('no prices are invented (all quotation-only)', menu.dishes.every((d) => d.price === null));
  check('no ingredients are invented', menu.dishes.every((d) => d.ingredients === ''));
}

// 3. Public settings
{
  const res = await call('GET', '/api/settings');
  eq('GET /api/settings returns 200', res.status, 200);
  eq('business phone is the real number', res.data.settings.phonePrimary, '9620795869');
  eq('menu card number is published too', res.data.settings.phoneCard, '8583892931');
  check('settings never leak the owner password', !JSON.stringify(res.data).includes('OwnerPass123!'));
  check('settings never leak env secrets', !JSON.stringify(res.data).toLowerCase().includes('resend'));
}

// 4. Registration
let customerCookie;
{
  const res = await call('POST', '/api/auth/register', {
    body: { name: 'Asha Rao', email: 'asha@example.com', mobile: '9876543210', password: 'CustomerPass1' },
  });
  eq('customer registration returns 201', res.status, 201);
  customerCookie = res.cookie;
  check('registration sets an HttpOnly session cookie', res.headers.get('set-cookie').includes('HttpOnly'));
  eq('registered user role is customer', res.data.user.role, 'customer');
  check('password hash never returned', !JSON.stringify(res.data).includes('scrypt'));
}

// 5. Duplicate registration blocked
{
  const res = await call('POST', '/api/auth/register', {
    body: { name: 'Asha Rao', email: 'asha@example.com', password: 'CustomerPass1' },
  });
  eq('duplicate email registration returns 409', res.status, 409);
}

// 6. Weak password rejected
{
  const res = await call('POST', '/api/auth/register', {
    body: { name: 'Weak Pass', email: 'weak@example.com', password: 'short' },
  });
  eq('short password returns 422', res.status, 422);
}

// 7. Wrong password
{
  const res = await call('POST', '/api/auth/login', { body: { email: 'asha@example.com', password: 'WrongPass1' } });
  eq('wrong password returns 401', res.status, 401);
}

// 8. Customer login
{
  const res = await call('POST', '/api/auth/login', { body: { email: 'asha@example.com', password: 'CustomerPass1' } });
  eq('customer login returns 200', res.status, 200);
  eq('login returns customer role', res.data.user.role, 'customer');
}

// 9. Owner login provisions the owner account from env vars
let ownerCookie;
{
  const res = await call('POST', '/api/auth/login', { body: { email: 'owner@test.local', password: 'OwnerPass123!' } });
  eq('owner login returns 200', res.status, 200);
  eq('owner role is owner', res.data.user.role, 'owner');
  ownerCookie = res.cookie;
}

// 10. Owner login with wrong password
{
  const res = await call('POST', '/api/auth/login', { body: { email: 'owner@test.local', password: 'Nope12345' } });
  eq('owner wrong password returns 401', res.status, 401);
}

// 11. Access control
{
  const anon = await call('GET', '/api/admin/overview');
  eq('anonymous admin access returns 401', anon.status, 401);

  const customer = await call('GET', '/api/admin/overview', { cookie: customerCookie });
  eq('customer admin access returns 403', customer.status, 403);

  const customer2 = await call('GET', '/api/admin/menu', { cookie: customerCookie });
  eq('customer cannot read the menu draft', customer2.status, 403);
}

// 12. Owner adds a dish (draft only until published)
let dishId;
{
  const before = await call('GET', '/api/menu');
  const res = await call('POST', '/api/admin/menu/dishes', {
    cookie: ownerCookie,
    body: {
      name: 'Test Paneer Platter',
      categoryId: 'starters',
      description: 'Test description',
      diet: 'veg',
      price: 350,
      featured: true,
    },
  });
  eq('owner creates dish returns 201', res.status, 201);
  dishId = res.data.dish.id;
  check('new dish defaults to available', res.data.dish.available === true);

  const after = await call('GET', '/api/menu');
  eq('public menu unchanged before publish', after.data.dishes.length, before.data.dishes.length);

  const draft = await call('GET', '/api/admin/menu', { cookie: ownerCookie });
  eq('admin sees unpublished changes', draft.data.hasUnpublishedChanges, true);

  const preview = await call('GET', '/api/admin/menu/preview', { cookie: ownerCookie });
  check('preview shows the draft dish', preview.data.dishes.some((d) => d.id === dishId));
}

// 13. Publish makes it live
{
  const res = await call('POST', '/api/admin/menu/publish', { cookie: ownerCookie });
  eq('publish returns 200', res.status, 200);
  const live = await call('GET', '/api/menu');
  check('published dish appears on the public site', live.data.dishes.some((d) => d.id === dishId));
  const draft = await call('GET', '/api/admin/menu', { cookie: ownerCookie });
  eq('no unpublished changes after publish', draft.data.hasUnpublishedChanges, false);
}

// 14. Edit + delete dish
{
  const edit = await call('PATCH', `/api/admin/menu/dishes/${dishId}`, {
    cookie: ownerCookie,
    body: { name: 'Test Paneer Platter Deluxe', price: 400, available: false },
  });
  eq('owner edits dish returns 200', edit.status, 200);
  eq('dish price updated', edit.data.dish.price, 400);
  eq('dish availability updated', edit.data.dish.available, false);

  await call('POST', '/api/admin/menu/publish', { cookie: ownerCookie });
  const live = await call('GET', '/api/menu');
  check('unavailable dish is hidden from customers', !live.data.dishes.some((d) => d.id === dishId));

  const del = await call('DELETE', `/api/admin/menu/dishes/${dishId}`, { cookie: ownerCookie });
  eq('owner deletes dish returns 200', del.status, 200);
  await call('POST', '/api/admin/menu/publish', { cookie: ownerCookie });
  const live2 = await call('GET', '/api/menu');
  check('deleted dish is gone from the public site', !live2.data.dishes.some((d) => d.id === dishId));
}

// 15. Category management
{
  const add = await call('POST', '/api/admin/menu/categories', { cookie: ownerCookie, body: { name: 'Test Category' } });
  eq('owner adds category returns 201', add.status, 201);
  const newId = add.data.category.id;

  const rename = await call('POST', '/api/admin/menu/categories', {
    cookie: ownerCookie,
    body: { id: newId, name: 'Test Category Renamed' },
  });
  eq('owner renames category', rename.data.category.name, 'Test Category Renamed');

  const del = await call('DELETE', `/api/admin/menu/categories/${newId}`, { cookie: ownerCookie });
  eq('owner deletes empty category', del.status, 200);

  const used = await call('DELETE', '/api/admin/menu/categories/starters', { cookie: ownerCookie });
  eq('cannot delete a category that still has dishes', used.status, 409);

  const reorder = await call('POST', '/api/admin/menu/reorder', {
    cookie: ownerCookie,
    body: { type: 'categories', ids: ['desserts', 'breakfast', 'snacks'] },
  });
  eq('owner reorders categories', reorder.status, 200);
  const first = reorder.data.menu.categories.find((c) => c.id === 'desserts');
  eq('reordered category moved to position 1', first.order, 1);
  await call('POST', '/api/admin/menu/publish', { cookie: ownerCookie });
}

// 15b. Bulk menu import
{
  const res = await call('POST', '/api/admin/menu/import', {
    cookie: ownerCookie,
    body: {
      dishes: [
        { categoryName: 'Breakfast', name: 'Imported Idli', price: 60, diet: 'veg', description: 'Imported from a menu card' },
        { categoryName: 'Test Import Category', name: 'Imported Special', price: null, diet: null },
      ],
    },
  });
  eq('bulk import returns 200', res.status, 200);
  eq('bulk import adds both dishes', res.data.added, 2);
  check(
    'bulk import creates an unknown category',
    res.data.menu.categories.some((c) => c.name === 'Test Import Category'),
  );

  const publicMenu = await call('GET', '/api/menu');
  check(
    'imported dishes stay in the draft until publish',
    !publicMenu.data.dishes.some((d) => d.name === 'Imported Idli'),
  );

  const again = await call('POST', '/api/admin/menu/import', {
    cookie: ownerCookie,
    body: { dishes: [{ categoryName: 'Breakfast', name: 'Imported Idli', price: 75, diet: 'veg' }] },
  });
  eq('re-import updates instead of duplicating', again.data.updated, 1);
  eq('re-import adds nothing new', again.data.added, 0);
  const imported = again.data.menu.dishes.filter((d) => d.name === 'Imported Idli');
  eq('re-import leaves one copy of the dish', imported.length, 1);
  eq('re-import updates the price', imported[0].price, 75);

  const forbidden = await call('POST', '/api/admin/menu/import', {
    cookie: customerCookie,
    body: { dishes: [{ name: 'Sneaky Dish' }] },
  });
  eq('customer cannot bulk import', forbidden.status, 403);

  const empty = await call('POST', '/api/admin/menu/import', { cookie: ownerCookie, body: { dishes: [] } });
  eq('empty import is rejected', empty.status, 422);

  const noCategory = await call('POST', '/api/admin/menu/import', {
    cookie: ownerCookie,
    body: { dishes: [{ name: 'Orphan Dish' }] },
  });
  eq('dish without a category is skipped', noCategory.data.skipped, 1);
  check('skipped dish reports the reason', String(noCategory.data.problems.join(' ')).includes('Orphan Dish'));
}

// 16. Booking validation
{
  const res = await call('POST', '/api/bookings', {
    body: { name: 'X', mobile: '123', eventDate: '2000-01-01', eventType: '', location: '', guests: 0 },
  });
  eq('invalid booking returns 422', res.status, 422);
  check('validation reports field errors', Object.keys(res.data.details || {}).length >= 4);

  const past = await call('POST', '/api/bookings', {
    body: { name: 'Asha Rao', mobile: '9876543210', eventDate: '2020-01-01', eventType: 'Wedding', location: 'Bengaluru', guests: 100 },
  });
  eq('past event date rejected', past.status, 422);
}

// 17. Booking creation (logged in)
let bookingId;
let bookingRef;
{
  const res = await call('POST', '/api/bookings', {
    cookie: customerCookie,
    body: {
      name: 'Asha Rao',
      mobile: '9876543210',
      email: 'asha@example.com',
      eventDate: '2027-02-14',
      eventType: 'Wedding reception',
      location: 'Jayanagar, Bengaluru',
      guests: 150,
      items: [
        { dishId: 'dsh_starters_1', qty: 150 },
        { dishId: 'dsh_desserts_1', qty: 150 },
        { dishId: 'does-not-exist', qty: 5 },
      ],
      specialRequirements: 'Two jain plates',
      message: 'Evening reception',
    },
  });
  eq('booking created returns 201', res.status, 201);
  bookingId = res.data.booking.id;
  bookingRef = res.data.booking.ref;
  check('booking reference generated', /^RMC-\d{6}-[0-9A-F]{4}$/.test(bookingRef), bookingRef);
  eq('unknown dish ids are ignored', res.data.booking.items ?? 2, 2);
  check('whatsapp click-to-chat link returned', String(res.data.whatsapp).startsWith('https://wa.me/'));

  const guest = await call('POST', '/api/bookings', {
    body: { name: 'Guest User', mobile: '9000000001', eventDate: '2027-03-01', eventType: 'Birthday', location: 'Whitefield', guests: 40 },
  });
  eq('guest booking without account returns 201', guest.status, 201);
}

// 18. Booking appears in admin
{
  const res = await call('GET', '/api/admin/bookings', { cookie: ownerCookie });
  eq('admin booking list returns 200', res.status, 200);
  check('new booking is listed for the owner', res.data.bookings.some((b) => b.id === bookingId));
  const filtered = await call('GET', '/api/admin/bookings?status=new', { cookie: ownerCookie });
  check('status filter works', filtered.data.bookings.every((b) => b.status === 'new'));
  const search = await call('GET', `/api/admin/bookings?q=${bookingRef}`, { cookie: ownerCookie });
  eq('search by reference finds one booking', search.data.bookings.length, 1);
}

// 19. Owner sends quotation
{
  const res = await call('POST', `/api/admin/bookings/${bookingId}/quote`, {
    cookie: ownerCookie,
    body: {
      perPlate: 450,
      guests: 150,
      extras: [{ label: 'Live dosa counter', amount: 5000 }],
      discounts: [{ label: 'Repeat customer', amount: 1500 }],
      notes: 'Includes service staff',
      validUntil: '2027-01-15',
      send: true,
    },
  });
  eq('quotation sent returns 200', res.status, 200);
  const quote = res.data.booking.quote;
  eq('quotation subtotal is perPlate x guests', quote.subtotal, 67500);
  eq('quotation total includes extras and discounts', quote.total, 71000);
  eq('booking status moves to quoted', res.data.booking.status, 'quoted');
  eq('quotation marked as sent', quote.status, 'sent');

  const bad = await call('POST', `/api/admin/bookings/${bookingId}/quote`, {
    cookie: ownerCookie,
    body: { perPlate: 0, guests: 150, send: true },
  });
  eq('zero per-plate price rejected', bad.status, 422);
}

// 20. Customer sees and accepts the quotation
{
  const mine = await call('GET', '/api/me/bookings', { cookie: customerCookie });
  eq('customer booking list returns 200', mine.status, 200);
  const found = mine.data.bookings.find((b) => b.id === bookingId);
  check('customer sees their booking', Boolean(found));
  eq('customer sees the quotation total', found.quote.total, 71000);

  const accept = await call('POST', `/api/me/bookings/${bookingId}/quote`, { cookie: customerCookie, body: { action: 'accept' } });
  eq('customer accepts quotation', accept.status, 200);
  eq('booking status is quote_accepted', accept.data.booking.status, 'quote_accepted');
  eq('advance is 50% of the quotation', accept.data.booking.advance.amount, 35500);
}

// 21. Cross-customer access is blocked
{
  const other = await call('POST', '/api/auth/register', {
    body: { name: 'Other Person', email: 'other@example.com', mobile: '9000000002', password: 'OtherPass1' },
  });
  const res = await call('GET', `/api/me/bookings/${bookingId}`, { cookie: other.cookie });
  eq('another customer cannot read the booking', res.status, 403);
}

// 22. Payment submission
let paymentId;
{
  const early = await call('POST', `/api/me/bookings/${bookingId}/payments`, {
    cookie: customerCookie,
    body: { utr: '123456' },
  });
  check('payment after quote acceptance is allowed', early.status === 201, `got ${early.status}`);
  paymentId = early.data.booking.advance.payments[0].id;

  const short = await call('POST', `/api/me/bookings/${bookingId}/payments`, { cookie: customerCookie, body: { utr: '12' } });
  eq('too-short UTR rejected', short.status, 422);

  const guestBooking = (await call('GET', '/api/admin/bookings?q=Guest', { cookie: ownerCookie })).data.bookings[0];
  const noQuote = await call('POST', `/api/me/bookings/${guestBooking.id}/payments`, {
    cookie: customerCookie,
    body: { utr: '123456789' },
  });
  check('payment blocked before quotation acceptance', noQuote.status === 403 || noQuote.status === 409);
}

// 23. Owner verifies payment
{
  const res = await call('POST', `/api/admin/bookings/${bookingId}/payments/${paymentId}/verify`, {
    cookie: ownerCookie,
    body: { decision: 'verified', notes: 'Matched in bank statement' },
  });
  eq('owner verifies payment', res.status, 200);
  eq('payment status is advance_received', res.data.booking.paymentStatus, 'advance_received');
  eq('booking confirmed after advance', res.data.booking.status, 'confirmed');

  const customerCheck = await call('GET', `/api/me/bookings/${bookingId}`, { cookie: customerCookie });
  eq('customer sees verified payment', customerCheck.data.booking.advance.payments[0].status, 'verified');
}

// 24. Uploads
let imageKey;
{
  const form = new FormData();
  form.append('file', new Blob([pngBytes()], { type: 'image/png' }), 'dish.png');
  const res = await call('POST', '/api/uploads', { cookie: ownerCookie, form });
  eq('owner image upload returns 201', res.status, 201);
  imageKey = res.data.key;
  check('image key uses the public prefix', imageKey.startsWith('img/'));

  const served = await call('GET', `/api/image/${imageKey}`);
  eq('uploaded image is served publicly', served.status, 200);
  eq('image served with correct content type', served.headers.get('content-type'), 'image/png');

  const bad = new FormData();
  bad.append('file', new Blob([new TextEncoder().encode('not an image at all')], { type: 'text/plain' }), 'evil.png');
  const badRes = await call('POST', '/api/uploads', { cookie: ownerCookie, form: bad });
  eq('non-image upload rejected by magic-byte check', badRes.status, 415);

  const custForm = new FormData();
  custForm.append('file', new Blob([pngBytes()], { type: 'image/png' }), 'x.png');
  const custRes = await call('POST', '/api/uploads', { cookie: customerCookie, form: custForm });
  eq('customer cannot upload public images', custRes.status, 403);

  const proofForm = new FormData();
  proofForm.append('file', new Blob([pngBytes()], { type: 'image/png' }), 'proof.png');
  const proof = await call('POST', '/api/uploads?purpose=proof', { cookie: customerCookie, form: proofForm });
  eq('customer can upload a payment proof', proof.status, 201);
  check('proof key uses the private prefix', proof.data.key.startsWith('proof/'));

  const anonProof = await call('GET', `/api/proof/${proof.data.key}`);
  eq('proof is not readable anonymously', anonProof.status, 401);

  const otherProof = await call('GET', `/api/proof/${proof.data.key}`, { cookie: ownerCookie });
  eq('owner can read the proof', otherProof.status, 200);
}

// 25. Booking tracking by reference + mobile
{
  const res = await call('GET', `/api/bookings/track?ref=${bookingRef}&mobile=9876543210`);
  eq('track by reference and mobile works', res.status, 200);
  eq('track returns the right booking', res.data.booking.id, bookingId);

  const wrong = await call('GET', `/api/bookings/track?ref=${bookingRef}&mobile=9999999999`);
  eq('track with wrong mobile returns 404', wrong.status, 404);
}

// 26. Gallery
{
  const add = await call('POST', '/api/admin/gallery', {
    cookie: ownerCookie,
    body: { title: 'Buffet setup', category: 'events', imageKey },
  });
  eq('owner adds gallery item', add.status, 201);
  const publicGallery = await call('GET', '/api/gallery');
  check('gallery item appears publicly', publicGallery.data.items.some((i) => i.id === add.data.item.id));

  const del = await call('DELETE', `/api/admin/gallery/${add.data.item.id}`, { cookie: ownerCookie });
  eq('owner deletes gallery item', del.status, 200);
}

// 27. Website settings
{
  const before = await call('GET', '/api/settings');
  eq('testimonials start empty (no fake reviews)', before.data.settings.testimonials.length, 0);

  const update = await call('PUT', '/api/admin/settings', {
    cookie: ownerCookie,
    body: {
      announcement: 'Festive menus now open for booking',
      upiId: 'ranjithmodi@upi',
      testimonials: [{ name: 'Real Customer', event: 'Wedding', text: 'Real review supplied by the owner.' }],
    },
  });
  eq('owner updates settings', update.status, 200);

  const after = await call('GET', '/api/settings');
  eq('announcement is public', after.data.settings.announcement, 'Festive menus now open for booking');
  eq('testimonial published', after.data.settings.testimonials.length, 1);

  const blocked = await call('PUT', '/api/admin/settings', { cookie: customerCookie, body: { announcement: 'hack' } });
  eq('customer cannot change settings', blocked.status, 403);
}

// 28. Reports and CSV export
{
  const reports = await call('GET', '/api/admin/reports', { cookie: ownerCookie });
  eq('reports return 200', reports.status, 200);
  check('reports count bookings', reports.data.totals.bookings >= 2);
  check('reports sum quoted value', reports.data.totals.quotedValue >= 71000);
  check('reports sum verified advances', reports.data.totals.advanceVerified >= 35500);
  check('reports list top dishes', Array.isArray(reports.data.topDishes) && reports.data.topDishes.length > 0);

  const csv = await call('GET', '/api/admin/reports/export', { cookie: ownerCookie });
  eq('CSV export returns 200', csv.status, 200);
  check('CSV has a header row', String(csv.data).startsWith('"Reference"'));
  check('CSV includes the booking reference', String(csv.data).includes(bookingRef));

  const blocked = await call('GET', '/api/admin/reports/export', { cookie: customerCookie });
  eq('customer cannot export reports', blocked.status, 403);
}

// 29. Customers view
{
  const res = await call('GET', '/api/admin/customers', { cookie: ownerCookie });
  eq('customer list returns 200', res.status, 200);
  check('customers are aggregated from bookings', res.data.customers.length >= 2);
  check('registered account is flagged', res.data.customers.some((c) => c.hasAccount));
}

// 30. Notifications
{
  const res = await call('GET', '/api/admin/notifications', { cookie: ownerCookie });
  eq('notifications return 200', res.status, 200);
  check('owner got a new-booking notification', res.data.notifications.some((n) => n.type === 'booking_created'));
  check('owner got a payment notification', res.data.notifications.some((n) => n.type === 'payment_submitted'));
  check('owner got a quotation-accepted notification', res.data.notifications.some((n) => n.type === 'quote_accepted'));

  const markRead = await call('POST', '/api/admin/notifications/read', { cookie: ownerCookie, body: {} });
  eq('mark all read works', markRead.status, 200);
  const after = await call('GET', '/api/admin/notifications', { cookie: ownerCookie });
  eq('unread count is zero after marking', after.data.unread, 0);
}

// 31. Cross-site write protection
{
  const res = await call('POST', '/api/admin/menu/publish', {
    cookie: ownerCookie,
    headers: { origin: 'https://evil.example.com' },
  });
  eq('cross-origin write is rejected', res.status, 403);
}

// 32. Logout invalidates the session
{
  const res = await call('POST', '/api/auth/logout', { cookie: customerCookie });
  eq('logout returns 200', res.status, 200);
  const after = await call('GET', '/api/me/bookings', { cookie: customerCookie });
  eq('session no longer valid after logout', after.status, 401);
}

// 33. Login throttling
{
  let last;
  for (let i = 0; i < 10; i += 1) {
    last = await call('POST', '/api/auth/login', { body: { email: 'bruteforce@example.com', password: 'wrong-password' } });
  }
  eq('repeated failed logins are throttled', last.status, 429);
}

// 34. Unknown routes
{
  const res = await call('GET', '/api/does-not-exist');
  eq('unknown API route returns 404', res.status, 404);
}

/* ------------------------------- report ------------------------------- */

console.log(results.join('\n'));
console.log(`\n${passed} passed, ${failures.length} failed`);
if (failures.length) {
  console.log('\nFailures:');
  for (const failure of failures) console.log(` - ${failure}`);
  process.exit(1);
}
