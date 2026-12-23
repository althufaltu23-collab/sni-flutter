import { api, esc, money, toast } from './api.js';
import { initSite, getCart, updateQty, removeFromCart, clearCart, cartTotals, cartLineHTML } from './site.js';

const EVENT_TYPES = [
  'Wedding',
  'Wedding reception',
  'Engagement',
  'Birthday',
  'Housewarming',
  'Corporate event',
  'Festival / Pooja',
  'Anniversary',
  'Other',
];

function renderSelection() {
  const host = document.querySelector('[data-selection]');
  const emptyHost = document.querySelector('[data-selection-empty]');
  const submitBtn = document.querySelector('[data-submit]');
  if (!host) return;

  const cart = getCart();
  if (!cart.length) {
    host.innerHTML = '';
    if (emptyHost) emptyHost.hidden = false;
    if (submitBtn) submitBtn.disabled = true;
    const totalEl = document.querySelector('[data-selection-total]');
    if (totalEl) totalEl.textContent = '—';
    return;
  }
  if (emptyHost) emptyHost.hidden = true;
  if (submitBtn) submitBtn.disabled = false;

  host.innerHTML = cart.map((item) => cartLineHTML(item, { context: 'booking' })).join('');

  host.querySelectorAll('[data-qty]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const id = btn.getAttribute('data-id');
      const item = getCart().find((i) => i.dishId === id);
      if (item) updateQty(id, item.qty + Number(btn.getAttribute('data-qty')));
      renderSelection();
    });
  });
  host.querySelectorAll('[data-remove]').forEach((btn) => {
    btn.addEventListener('click', () => {
      removeFromCart(btn.getAttribute('data-remove'));
      renderSelection();
    });
  });

  const totals = cartTotals(cart);
  const totalEl = document.querySelector('[data-selection-total]');
  if (totalEl) totalEl.textContent = totals.hasPriced ? money(totals.pricedTotal) : 'On quotation';
  const note = document.querySelector('[data-selection-note]');
  if (note) {
    note.hidden = !totals.hasQuotationOnly;
    note.textContent = totals.hasQuotationOnly
      ? 'Dishes marked "price on quotation" are quoted per plate once we know your guest count and menu mix. Nothing is charged online.'
      : '';
  }
}

function fillEventTypes() {
  const select = document.querySelector('#eventType');
  if (!select) return;
  select.innerHTML = `<option value="">Select event type</option>${EVENT_TYPES.map(
    (type) => `<option value="${esc(type)}">${esc(type)}</option>`,
  ).join('')}`;
}

function setFieldError(name, message) {
  const field = document.querySelector(`[data-field="${name}"]`);
  if (!field) return;
  const error = field.querySelector('.error');
  const input = field.querySelector('input, select, textarea');
  if (error) error.textContent = message || '';
  if (input) input.setAttribute('aria-invalid', message ? 'true' : 'false');
}

function clearErrors() {
  document.querySelectorAll('[data-field]').forEach((field) => {
    const error = field.querySelector('.error');
    if (error) error.textContent = '';
    const input = field.querySelector('input, select, textarea');
    if (input) input.removeAttribute('aria-invalid');
  });
}

async function prefill() {
  const dateInput = document.querySelector('#eventDate');
  if (dateInput) {
    const today = new Date();
    const iso = today.toISOString().slice(0, 10);
    dateInput.min = iso;
  }
  try {
    const { user } = await api('/api/auth/me');
    if (!user) return;
    const name = document.querySelector('#name');
    const email = document.querySelector('#email');
    const mobile = document.querySelector('#mobile');
    if (name && !name.value) name.value = user.name || '';
    if (email && !email.value) email.value = user.email || '';
    if (mobile && !mobile.value) mobile.value = user.mobile || '';
  } catch {
    /* guest booking is fine */
  }
}

function showConfirmation(booking, whatsapp) {
  const form = document.querySelector('[data-booking-form]');
  const panel = document.querySelector('[data-confirmation]');
  if (form) form.hidden = true;
  if (!panel) return;
  panel.hidden = false;
  panel.innerHTML = `
    <div class="card">
      <p class="eyebrow">Request received</p>
      <h2>Thank you — your request is with us</h2>
      <p class="lead">We have saved your booking request and will send a per-plate quotation. Keep this reference handy.</p>
      <div class="kv">
        <div><dt>Reference</dt><dd class="mono">${esc(booking.ref)}</dd></div>
        <div><dt>Event date</dt><dd>${esc(booking.eventDate)}</dd></div>
        <div><dt>Guests</dt><dd>${esc(booking.guests)}</dd></div>
        <div><dt>Status</dt><dd>New request</dd></div>
      </div>
      <div class="row mt-3">
        <a class="btn btn--primary" href="/portal.html">Open my booking portal</a>
        ${
          whatsapp
            ? `<a class="btn btn--quiet" href="${esc(whatsapp)}" target="_blank" rel="noopener">Message us on WhatsApp</a>`
            : ''
        }
        <a class="btn btn--quiet" href="/track.html?ref=${encodeURIComponent(booking.ref)}">Track this booking</a>
      </div>
      <p class="small muted mt-3">Nothing has been charged. Payment is only requested after you accept a quotation.</p>
    </div>`;
  panel.scrollIntoView({ behavior: 'smooth', block: 'start' });
}

async function submit(event) {
  event.preventDefault();
  clearErrors();
  const form = event.currentTarget;
  const btn = form.querySelector('[data-submit]');
  const errorBox = document.querySelector('[data-form-error]');
  if (errorBox) errorBox.hidden = true;

  const cart = getCart();
  if (!cart.length) {
    toast('Add at least one dish from the menu first.', 'bad');
    return;
  }

  const payload = {
    name: form.elements.name.value.trim(),
    mobile: form.elements.mobile.value.trim(),
    email: form.elements.email.value.trim(),
    eventDate: form.elements.eventDate.value,
    eventType: form.elements.eventType.value,
    location: form.elements.location.value.trim(),
    guests: Number(form.elements.guests.value),
    specialRequirements: form.elements.specialRequirements.value.trim(),
    message: form.elements.message.value.trim(),
    items: cart.map((i) => ({ dishId: i.dishId, qty: i.qty })),
  };

  btn.disabled = true;
  btn.textContent = 'Sending request…';
  try {
    const res = await api('/api/bookings', { method: 'POST', body: payload });
    clearCart();
    showConfirmation(res.booking, res.whatsapp);
    toast('Booking request sent', 'ok');
  } catch (err) {
    // No backend on this host: hand the enquiry to WhatsApp instead of failing.
    if (!err.status || err.status === 404 || err.status >= 500) {
      const lines = cart.map((i) => `• ${i.name} × ${i.qty}`).join('\n');
      const text = [
        `Hello, I would like a catering quotation.`,
        `Name: ${payload.name}`,
        `Mobile: ${payload.mobile}`,
        `Event: ${payload.eventType} on ${payload.eventDate}`,
        `Venue: ${payload.location}`,
        `Guests: ${payload.guests}`,
        payload.specialRequirements ? `Requirements: ${payload.specialRequirements}` : '',
        lines ? `Dishes:\n${lines}` : '',
      ]
        .filter(Boolean)
        .join('\n');
      const number = (window.RMC_SETTINGS && window.RMC_SETTINGS.whatsapp) || '919620795869';
      window.open(`https://wa.me/${number}?text=${encodeURIComponent(text)}`, '_blank', 'noopener');
      toast('Opening WhatsApp with your enquiry', 'ok');
      btn.disabled = false;
      btn.textContent = 'Send booking request';
      return;
    }
    if (err.details && Object.keys(err.details).length) {
      Object.entries(err.details).forEach(([field, message]) => setFieldError(field, message));
      toast('Please check the highlighted fields.', 'bad');
    } else {
      if (errorBox) {
        errorBox.hidden = false;
        errorBox.textContent = err.message;
      }
      toast(err.message, 'bad');
    }
  } finally {
    btn.disabled = false;
    btn.textContent = 'Send booking request';
  }
}

async function main() {
  await initSite();
  fillEventTypes();
  renderSelection();
  await prefill();
  window.addEventListener('rmc:cart', renderSelection);

  const form = document.querySelector('[data-booking-form]');
  if (form) form.addEventListener('submit', submit);
}

main();
