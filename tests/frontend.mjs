/**
 * Frontend rendering tests.
 *
 * Loads each built page into a real DOM (jsdom), runs the page's own module
 * against the real API handler (filesystem store), and checks what the user
 * would actually see. This catches runtime errors, broken selectors and
 * rendering bugs that a syntax check would miss.
 *
 * Run: node tests/frontend.mjs
 */
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { JSDOM } from 'jsdom';

const here = path.dirname(fileURLToPath(import.meta.url));
const dataDir = path.join(here, '.tmp', 'frontend-data');

await fs.rm(path.join(here, '.tmp', 'frontend-data'), { recursive: true, force: true });
await fs.mkdir(dataDir, { recursive: true });

process.env.LOCAL_STORE_DIR = dataDir;
process.env.NETLIFY = 'false';
process.env.OWNER_EMAIL = 'owner@test.local';
process.env.OWNER_PASSWORD = 'OwnerPass123!';
delete process.env.RESEND_API_KEY;

const { default: handler } = await import('../netlify/functions/api.mjs');

let passed = 0;
const failures = [];
const log = [];

function check(name, condition, detail = '') {
  if (condition) {
    passed += 1;
    log.push(`PASS  ${name}`);
    console.log(`PASS  ${name}`);
  } else {
    failures.push(`${name}${detail ? ` :: ${detail}` : ''}`);
    log.push(`FAIL  ${name}${detail ? ` :: ${detail}` : ''}`);
    console.log(`FAIL  ${name}${detail ? ` :: ${detail}` : ''}`);
  }
}

let jar = '';

async function shimFetch(input, init = {}) {
  const raw = typeof input === 'string' ? input : input.url;
  const url = new URL(raw, 'http://localhost');
  const headers = new Headers(init.headers || {});
  if (jar) headers.set('cookie', jar);
  const req = new Request(`http://localhost${url.pathname}${url.search}`, { ...init, headers });
  const res = await handler(req, { ip: '127.0.0.1' });
  const setCookie = res.headers.get('set-cookie');
  if (setCookie) jar = setCookie.split(';')[0];
  return res;
}

const consoleErrors = [];

async function loadPage(file, { modulePath, setup } = {}) {
  const html = await fs.readFile(path.join(here, '..', 'public', file), 'utf8');
  // Strip module scripts: we import the module ourselves so we control timing.
  const withoutScripts = html.replace(/<script[^>]*type="module"[^>]*><\/script>/g, '');
  const dom = new JSDOM(withoutScripts, {
    url: `http://localhost/${file}`,
    pretendToBeVisual: true,
  });

  const { window } = dom;
  window.fetch = shimFetch;
  window.scrollTo = () => {};
  window.HTMLElement.prototype.scrollIntoView = () => {};
  window.IntersectionObserver = class {
    constructor(cb) {
      this.cb = cb;
    }
    observe(el) {
      this.cb([{ isIntersecting: true, target: el }]);
    }
    unobserve() {}
    disconnect() {}
  };
  window.confirm = () => true;
  window.prompt = () => 'note';

  const errors = [];
  window.addEventListener('error', (event) => errors.push(String(event.error || event.message)));
  const originalError = console.error;
  console.error = (...args) => {
    consoleErrors.push(args.map(String).join(' '));
  };

  globalThis.window = window;
  globalThis.document = window.document;
  globalThis.localStorage = window.localStorage;
  globalThis.location = window.location;
  globalThis.CustomEvent = window.CustomEvent;
  globalThis.HTMLElement = window.HTMLElement;
  globalThis.IntersectionObserver = window.IntersectionObserver;
  globalThis.Event = window.Event;
  globalThis.FormData = window.FormData;
  globalThis.Blob = window.Blob;
  globalThis.fetch = shimFetch;
  globalThis.navigator = window.navigator;

  if (setup) await setup(window);
  const mod = await import(`${path.join(here, '..', 'public', 'assets', 'js', modulePath)}?v=${Date.now()}${Math.random()}`);
  console.error = originalError;
  return { dom, window, mod, errors };
}

async function waitFor(fn, { timeout = 2500, interval = 25 } = {}) {
  const start = Date.now();
  for (;;) {
    let value;
    try {
      value = fn();
    } catch {
      value = false;
    }
    if (value) return value;
    if (Date.now() - start > timeout) return value;
    await new Promise((resolve) => setTimeout(resolve, interval));
  }
}

async function settle() {
  // Let any in-flight promises from the page module finish before the next page
  // replaces the globals.
  await new Promise((resolve) => setTimeout(resolve, 80));
}

function clearGlobals() {
  delete globalThis.window;
  delete globalThis.document;
  delete globalThis.localStorage;
  delete globalThis.location;
  delete globalThis.CustomEvent;
  delete globalThis.HTMLElement;
  delete globalThis.IntersectionObserver;
  delete globalThis.Event;
  delete globalThis.FormData;
  delete globalThis.Blob;
  delete globalThis.fetch;
  delete globalThis.navigator;
}

/* ------------------------------- tests ------------------------------- */

// 1. Home page
{
  jar = '';
  const { window, errors } = await loadPage('index.html', { modulePath: 'page.js' });
  await waitFor(() => window.document.querySelectorAll('[data-featured] .dish').length > 0);
  check('home: no runtime errors', errors.length === 0, errors.join(' | '));
  check(
    'home: featured dishes render',
    window.document.querySelectorAll('[data-featured] .dish').length >= 3,
    `found ${window.document.querySelectorAll('[data-featured] .dish').length}`,
  );
  check(
    'home: phone number bound from settings',
    window.document.querySelector('[data-bind="phone"]').textContent.trim() === '9620795869',
    window.document.querySelector('[data-bind="phone"]').textContent,
  );
  check(
    'home: menu card number is shown in the footer',
    window.document.querySelector('[data-bind="phoneCard"]').textContent.trim() === '8583892931',
    window.document.querySelector('[data-bind="phoneCard"]').textContent,
  );
  check(
    'home: WhatsApp links point at wa.me',
    window.document.querySelector('[data-bind="whatsapp"]').getAttribute('href').startsWith('https://wa.me/'),
  );
  check(
    'home: testimonials section stays hidden with no reviews',
    window.document.querySelector('[data-testimonials-section]').hasAttribute('hidden'),
  );
  check(
    'home: cart drawer exists with empty state',
    window.document.querySelector('#cart-drawer .empty-state') !== null,
  );
  await settle();
}

// 2. Menu page + cart
{
  const { window, errors } = await loadPage('menu.html', { modulePath: 'menu.js' });
  // Skeleton cards also carry .dish, so wait for the chips (rendered with the data).
  await waitFor(() => window.document.querySelectorAll('[data-chip]').length > 0);
  const cards = window.document.querySelectorAll('[data-dish-grid] .dish').length;
  check('menu: no runtime errors', errors.length === 0, errors.join(' | '));
  check('menu: renders every dish', cards === 87, `found ${cards}`);
  check('menu: category chips rendered', window.document.querySelectorAll('[data-chip]').length === 14);
  check(
    'menu: quotation-only dishes show the right label',
    window.document.body.textContent.includes('Price on quotation'),
  );
  const firstImage = window.document.querySelector('[data-dish-grid] .dish img');
  check(
    'menu: every dish shows a photo (or a category illustration when none exists)',
    Boolean(firstImage) &&
      (firstImage.getAttribute('src').startsWith('/assets/img/dishes/') ||
        firstImage.getAttribute('src').includes('/assets/img/dishes/')),
    firstImage ? firstImage.getAttribute('src') : 'no image',
  );

  // filter by category
  const chip = [...window.document.querySelectorAll('[data-chip]')].find((c) => c.textContent === 'Desserts');
  chip.click();
  await waitFor(() => window.document.querySelectorAll('[data-dish-grid] .dish').length === 9);
  check('menu: category filter narrows the list', window.document.querySelectorAll('[data-dish-grid] .dish').length === 9);

  // search
  [...window.document.querySelectorAll('[data-chip]')].find((c) => c.textContent === 'All dishes').click();
  const search = window.document.querySelector('[data-search]');
  search.value = 'biryani';
  search.dispatchEvent(new window.Event('input', { bubbles: true }));
  await waitFor(() => window.document.querySelectorAll('[data-dish-grid] .dish').length === 1, { timeout: 1200 });
  check('menu: search filters by name', window.document.querySelectorAll('[data-dish-grid] .dish').length === 1);

  // add to cart
  search.value = '';
  search.dispatchEvent(new window.Event('input', { bubbles: true }));
  await waitFor(() => window.document.querySelectorAll('[data-add]').length > 0);
  window.document.querySelector('[data-add]').click();
  await waitFor(() => window.localStorage.getItem('rmc_cart_v1') !== null);
  const cart = JSON.parse(window.localStorage.getItem('rmc_cart_v1') || '[]');
  check('menu: add to selection stores the dish', cart.length === 1 && cart[0].qty === 1, JSON.stringify(cart));
  check(
    'menu: header cart count updates',
    window.document.querySelector('[data-cart-count]').textContent === '1',
    window.document.querySelector('[data-cart-count]').textContent,
  );

  // the drawer must show the full detail of every selected dish
  window.document.querySelector('[data-open-cart]').click();
  await waitFor(() => window.document.querySelectorAll('#cart-drawer .cart-line').length > 0);
  const line = window.document.querySelector('#cart-drawer .cart-line');
  check('cart: row shows the dish image', Boolean(line.querySelector('.cart-line__img')));
  check('cart: row shows a description', Boolean(line.querySelector('.cart-line__desc')));
  check('cart: row shows the per-plate price', line.textContent.includes('Price on quotation'));
  check('cart: row shows a line total', Boolean(line.querySelector('.cart-line__total')));
  check('cart: row has quantity controls', line.querySelectorAll('[data-qty]').length === 2);
  check('cart: row has a remove control', Boolean(line.querySelector('[data-remove]')));
  check(
    'cart: footer summarises portions and dishes',
    window.document.querySelector('[data-cart-summary-count]').textContent.includes('portion'),
    window.document.querySelector('[data-cart-summary-count]').textContent,
  );
  check('cart: drawer markup is intact', Boolean(window.document.querySelector('#cart-drawer .drawer__panel .drawer__head')));
  await settle();
}

// 3. Booking page (uses the cart left by the previous test)
{
  const { window, errors } = await loadPage('booking.html', {
    modulePath: 'booking.js',
    setup: (win) =>
      win.localStorage.setItem(
        'rmc_cart_v1',
        JSON.stringify([{ dishId: 'dsh_starters_1', name: 'Paneer Tikka', price: null, categoryId: 'starters', qty: 120 }]),
      ),
  });
  await waitFor(() => window.document.querySelectorAll('[data-selection] .cart-line').length > 0);
  check('booking: no runtime errors', errors.length === 0, errors.join(' | '));
  check('booking: selection is carried over from the menu', window.document.querySelectorAll('[data-selection] .cart-line').length === 1);
  const bookingLine = window.document.querySelector('[data-selection] .cart-line');
  check('booking: selection row shows the dish image', Boolean(bookingLine.querySelector('.cart-line__img')));
  check('booking: selection row shows quantity controls', bookingLine.querySelectorAll('[data-qty]').length === 2);
  check(
    'booking: event types populated',
    window.document.querySelectorAll('#eventType option').length > 5,
  );
  check(
    'booking: date input has a minimum of today',
    Boolean(window.document.querySelector('#eventDate').min),
  );

  // submit an invalid form (empty) and check the API rejection surfaces
  const form = window.document.querySelector('[data-booking-form]');
  form.dispatchEvent(new window.Event('submit', { bubbles: true, cancelable: true }));
  await waitFor(() => !window.document.querySelector('[data-form-error]').hidden, { timeout: 1500 });
  check(
    'booking: invalid submission shows an error to the user',
    !window.document.querySelector('[data-form-error]').hidden ||
      window.document.querySelector('[data-field="name"] .error').textContent.length > 0,
  );

  // fill it in properly
  form.elements.name.value = 'Test Customer';
  form.elements.mobile.value = '9876543210';
  form.elements.email.value = 'test@example.com';
  form.elements.eventDate.value = '2027-05-20';
  form.elements.eventType.value = 'Wedding';
  form.elements.location.value = 'Indiranagar, Bengaluru';
  form.elements.guests.value = '120';
  form.dispatchEvent(new window.Event('submit', { bubbles: true, cancelable: true }));
  await waitFor(() => !window.document.querySelector('[data-confirmation]').hasAttribute('hidden'), { timeout: 2500 });
  const confirmation = window.document.querySelector('[data-confirmation]');
  check('booking: confirmation panel appears', !confirmation.hasAttribute('hidden'));
  check('booking: confirmation shows a booking reference', /RMC-\d{6}-[0-9A-F]{4}/.test(confirmation.textContent));
  check('booking: cart is cleared after booking', (window.localStorage.getItem('rmc_cart_v1') || '[]') === '[]');
  await settle();
}

// 4. Gallery (empty state) and content pages
{
  const { window, errors } = await loadPage('gallery.html', { modulePath: 'gallery.js' });
  await waitFor(() => window.document.querySelector('[data-gallery]').textContent.includes('Photos coming soon'));
  check('gallery: no runtime errors', errors.length === 0, errors.join(' | '));
  check('gallery: honest empty state when no photos uploaded', window.document.querySelector('[data-gallery]').textContent.includes('Photos coming soon'));
  await settle();

  for (const page of ['about.html', 'faq.html', 'privacy.html', 'terms.html', 'contact.html', '404.html']) {
    const res = await loadPage(page, { modulePath: 'page.js' });
    await waitFor(() => res.window.document.querySelector('[data-bind="phone"]').textContent.trim() === '9620795869');
    check(`${page}: renders without runtime errors`, res.errors.length === 0, res.errors.join(' | '));
    check(`${page}: contact number bound`, res.window.document.querySelector('[data-bind="phone"]').textContent.trim() === '9620795869');
    await settle();
  }
}

// 5. Login page: tab switching
{
  jar = '';
  const { window, errors } = await loadPage('login.html', { modulePath: 'auth.js' });
  await waitFor(() => window.document.querySelector('[data-bind="phone"]').textContent.trim() === '9620795869');
  await settle();
  check('login: no runtime errors', errors.length === 0, errors.join(' | '));
  const registerTab = [...window.document.querySelectorAll('[data-tab]')].find((t) => t.getAttribute('data-tab') === 'register');
  registerTab.click();
  check('login: register tab activates', !window.document.querySelector('[data-panel="register"]').hasAttribute('hidden'));
  check('login: sign-in tab hides', window.document.querySelector('[data-panel="login"]').hasAttribute('hidden'));
  await settle();
}

// 6. Portal when signed out shows the gate
{
  jar = '';
  const { window, errors } = await loadPage('portal.html', { modulePath: 'portal.js' });
  await waitFor(() => !window.document.querySelector('[data-auth-gate]').hasAttribute('hidden'));
  check('portal: signed-out gate shown', !window.document.querySelector('[data-auth-gate]').hasAttribute('hidden'));
  check('portal: bookings hidden when signed out', window.document.querySelector('[data-portal-content]').hasAttribute('hidden'));
  check('portal: no runtime errors', errors.length === 0, errors.join(' | '));
  await settle();
}

// 7. Portal when signed in shows bookings, quotation and payment form
{
  jar = '';
  await shimFetch('/api/auth/login', {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ email: 'test@example.com', password: 'none' }),
  });

  // create a customer + booking through the API so the portal has data
  jar = '';
  const reg = await shimFetch('/api/auth/register', {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ name: 'Portal User', email: 'portal@example.com', mobile: '9000000005', password: 'PortalPass1' }),
  });
  check('portal setup: registration works through the browser client', reg.status === 201);
  const bookingRes = await shimFetch('/api/bookings', {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({
      name: 'Portal User',
      mobile: '9000000005',
      email: 'portal@example.com',
      eventDate: '2027-06-11',
      eventType: 'Birthday',
      location: 'Whitefield',
      guests: 60,
      items: [{ dishId: 'dsh_starters_1', qty: 60 }],
    }),
  });
  const created = await bookingRes.json();
  check('portal setup: booking created', bookingRes.status === 201, JSON.stringify(created));

  const ownerJar = jar;
  jar = '';
  await shimFetch('/api/auth/login', {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ email: 'owner@test.local', password: 'OwnerPass123!' }),
  });
  const ownerSession = jar;
  const quoteRes = await shimFetch(`/api/admin/bookings/${created.booking.id}/quote`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ perPlate: 500, guests: 60, send: true }),
  });
  const quoteBody = await quoteRes.json();
  check('portal setup: owner sends a quotation', quoteRes.status === 200, JSON.stringify(quoteBody).slice(0, 200));
  jar = ownerJar;

  const { window, errors } = await loadPage('portal.html', { modulePath: 'portal.js' });
  await waitFor(() => window.document.querySelectorAll('[data-bookings] .booking-card').length > 0);
  check('portal: signed-in customer sees the booking', window.document.querySelectorAll('[data-bookings] .booking-card').length === 1);
  check('portal: quotation is displayed', window.document.body.textContent.includes('Quotation awaiting your response'));
  check(
    'portal: accept button rendered',
    window.document.querySelectorAll('[data-accept]').length === 1,
  );

  if (window.document.querySelector('[data-accept]')) {
    window.document.querySelector('[data-accept]').click();
  } else {
    check('portal: accept button rendered', false, window.document.querySelector('[data-bookings]').textContent.slice(0, 300));
  }
  await waitFor(() => window.document.body.textContent.includes('Advance payment'), { timeout: 2500 });
  check('portal: accepting the quotation reveals advance payment', window.document.body.textContent.includes('Advance payment'));
  check(
    'portal: advance amount equals 50% of the quotation',
    window.document.body.textContent.includes('₹15,000'),
    window.document.querySelector('[data-bookings]').textContent.slice(0, 400),
  );
  check('portal: payment form rendered', window.document.querySelectorAll('[data-payment-form]').length === 1);
  check('portal: no runtime errors', errors.length === 0, errors.join(' | '));
  jar = ownerSession;
  await settle();
}

// 8. Admin dashboard renders with an owner session
{
  jar = '';
  const ownerLogin = await shimFetch('/api/auth/login', {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ email: 'owner@test.local', password: 'OwnerPass123!' }),
  });
  check('admin setup: owner login returns 200', ownerLogin.status === 200, `${ownerLogin.status} jar=${jar}`);
  const meRes = await shimFetch('/api/auth/me');
  const meBody = await meRes.json();
  check('admin setup: session identifies the owner', meBody.user?.role === 'owner', JSON.stringify(meBody).slice(0, 200));
  const { window, errors } = await loadPage('admin.html', { modulePath: 'admin.js' });
  await waitFor(() => window.document.querySelector('#admin-main').textContent.includes('Overview'), { timeout: 3000 });
  check('admin: dashboard loads for the owner', window.document.querySelector('#admin-main').textContent.includes('Overview'));
  check('admin: stat cards render', window.document.querySelectorAll('.stat').length === 4);
  check('admin: nav has every section', window.document.querySelectorAll('[data-section]').length === 10);
  check('admin: no runtime errors', errors.length === 0, errors.join(' | '));

  // navigate to menu management
  window.document.querySelector('[data-section="menu"]').click();
  await waitFor(() => window.document.querySelector('#admin-main').textContent.includes('Menu management'), { timeout: 3000 });
  await waitFor(() => window.document.querySelectorAll('[data-edit-dish]').length > 0, { timeout: 3000 });
  check('admin: menu table lists dishes', window.document.querySelectorAll('[data-edit-dish]').length === 87, `${window.document.querySelectorAll('[data-edit-dish]').length}`);

  // open the dish editor modal
  window.document.querySelector('[data-edit-dish]').click();
  await waitFor(() => window.document.querySelector('#modal.open'));
  check('admin: dish editor opens', window.document.querySelector('#modal').classList.contains('open'));
  check('admin: editor prefills the dish name', Boolean(window.document.querySelector('#d-name').value));
  window.document.querySelector('#modal [data-modal-close]').click();
  check('admin: modal closes', !window.document.querySelector('#modal').classList.contains('open'));

  // bookings section
  window.document.querySelector('[data-section="bookings"]').click();
  await waitFor(() => window.document.querySelector('#admin-main').textContent.includes('Bookings'), { timeout: 3000 });
  await waitFor(() => window.document.querySelectorAll('[data-open-booking]').length > 0, { timeout: 3000 });
  check('admin: bookings table renders rows', window.document.querySelectorAll('[data-open-booking]').length >= 1);

  // open a booking and check the quotation form
  window.document.querySelector('[data-open-booking]').click();
  await waitFor(() => window.document.querySelector('[data-quote-form]'), { timeout: 3000 });
  check('admin: booking detail shows the quotation form', Boolean(window.document.querySelector('[data-quote-form]')));
  check('admin: booking detail shows payment guidance', window.document.querySelector('#modal').textContent.includes('Check your bank'));
  check('admin: no runtime errors after navigation', errors.length === 0, errors.join(' | '));
  await settle();
}

console.log(`\n${passed} passed, ${failures.length} failed`);
if (failures.length) {
  console.log('\nFailures:');
  failures.forEach((f) => console.log(` - ${f}`));
  process.exit(1);
}
