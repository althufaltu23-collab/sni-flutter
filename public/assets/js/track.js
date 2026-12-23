import { api, esc, money, fmtDate, STATUS_LABELS, PAYMENT_LABELS, toast, qs } from './api.js';
import { initSite } from './site.js';

function render(booking) {
  const host = document.querySelector('[data-track-result]');
  if (!host) return;
  host.hidden = false;
  host.innerHTML = `
    <div class="card">
      <div class="booking-card__head">
        <div>
          <p class="eyebrow">Booking ${esc(booking.ref)}</p>
          <h2 style="margin:0">${esc(booking.eventType)} · ${esc(fmtDate(booking.eventDate))}</h2>
        </div>
        <span class="status-pill status-pill--${esc(booking.status)}">${esc(STATUS_LABELS[booking.status] || booking.status)}</span>
      </div>
      <div class="kv">
        <div><dt>Guests</dt><dd>${esc(booking.guests)}</dd></div>
        <div><dt>Location</dt><dd>${esc(booking.location)}</dd></div>
        <div><dt>Payment</dt><dd>${esc(PAYMENT_LABELS[booking.paymentStatus] || '—')}</dd></div>
        <div><dt>Quotation</dt><dd>${
          booking.quote
            ? `${money(booking.quote.total)} · ${esc(booking.quote.status)}`
            : 'Being prepared'
        }</dd></div>
      </div>
      <p class="small muted">For quotations, payments and full details, sign in to your customer portal.</p>
      <a class="btn btn--primary btn--sm" href="/login.html?next=%2Fportal.html">Open my portal</a>
    </div>`;
}

async function main() {
  await initSite();
  const form = document.querySelector('[data-track-form]');
  const prefilled = qs('ref');
  if (form && prefilled) form.ref.value = prefilled;

  if (form) {
    form.addEventListener('submit', async (event) => {
      event.preventDefault();
      const errorBox = document.querySelector('[data-track-error]');
      if (errorBox) errorBox.hidden = true;
      try {
        const { booking } = await api(
          `/api/bookings/track?ref=${encodeURIComponent(form.ref.value.trim())}&mobile=${encodeURIComponent(
            form.mobile.value.trim(),
          )}`,
        );
        render(booking);
      } catch (err) {
        if (errorBox) {
          errorBox.hidden = false;
          errorBox.textContent = err.message;
        }
      }
    });
  }
}

main();
