/* Owner dashboard. Every section renders into #admin-main.
   All data comes from /api/admin/* which re-checks the owner role server-side. */
import {
  api,
  esc,
  money,
  fmtDate,
  fmtDateTime,
  STATUS_LABELS,
  PAYMENT_LABELS,
  toast,
} from './api.js';
import { initSite } from './site.js';

const SECTIONS = [
  { id: 'overview', label: 'Overview' },
  { id: 'bookings', label: 'Bookings' },
  { id: 'quotations', label: 'Quotations' },
  { id: 'payments', label: 'Advance payments' },
  { id: 'customers', label: 'Customers' },
  { id: 'menu', label: 'Menu management' },
  { id: 'gallery', label: 'Gallery' },
  { id: 'notifications', label: 'Notifications' },
  { id: 'settings', label: 'Website settings' },
  { id: 'reports', label: 'Reports' },
];

const GALLERY_CATEGORIES = ['food', 'events', 'breakfast', 'lunch', 'dinner', 'decoration'];

const state = {
  user: null,
  section: 'overview',
  menu: null,
  settings: null,
  counts: { payments: 0, notifications: 0 },
  bookingsFilter: 'all',
  bookingsQuery: '',
};

/* ------------------------------ utilities ------------------------------ */

function main() {
  return document.querySelector('#admin-main');
}

const ART_CATEGORIES = new Set([
  'breakfast','snacks','starters','chaat','main-course','rice-biryani',
  'indian-breads','desserts','beverages','live-counters','packages','custom-menu',
]);

function categoryArt(categoryId) {
  return `/assets/img/dishes/${ART_CATEGORIES.has(categoryId) ? categoryId : 'default'}.svg`;
}

function statusPill(status) {
  return `<span class="status-pill status-pill--${esc(status)}">${esc(STATUS_LABELS[status] || status)}</span>`;
}

function loading() {
  main().innerHTML = `<div class="stack"><div class="skeleton" style="height:28px;width:40%"></div><div class="skeleton" style="height:90px"></div><div class="skeleton" style="height:90px"></div></div>`;
}

function openModal(title, body, foot = '') {
  const root = document.querySelector('#modal');
  root.innerHTML = `
    <div class="modal__backdrop" data-modal-close></div>
    <div class="modal__panel" role="dialog" aria-modal="true" aria-label="${esc(title)}">
      <div class="modal__head">
        <h2>${esc(title)}</h2>
        <button class="icon-btn" type="button" data-modal-close aria-label="Close">×</button>
      </div>
      <div class="modal__body">${body}</div>
      ${foot ? `<div class="modal__foot">${foot}</div>` : ''}
    </div>`;
  root.classList.add('open');
  document.body.classList.add('no-scroll');
  root.querySelectorAll('[data-modal-close]').forEach((btn) => btn.addEventListener('click', closeModal));
  return root;
}

function closeModal() {
  const root = document.querySelector('#modal');
  root.classList.remove('open');
  root.innerHTML = '';
  document.body.classList.remove('no-scroll');
}

function parseLines(value) {
  return String(value || '')
    .split('\n')
    .map((line) => line.trim())
    .filter(Boolean)
    .map((line) => {
      const [label, amount] = line.split('|');
      return { label: (label || '').trim(), amount: Number(String(amount || '').replace(/[^\d.-]/g, '')) || 0 };
    })
    .filter((row) => row.label);
}

function linesToText(rows) {
  return (rows || []).map((r) => `${r.label} | ${r.amount}`).join('\n');
}

/* ------------------------------ shell ------------------------------ */

function renderNav() {
  const nav = document.querySelector('#admin-nav');
  nav.innerHTML = SECTIONS.map((section) => {
    const badge =
      section.id === 'payments' && state.counts.payments
        ? `<span class="count">${state.counts.payments}</span>`
        : section.id === 'notifications' && state.counts.notifications
          ? `<span class="count">${state.counts.notifications}</span>`
          : '';
    return `<button type="button" data-section="${section.id}" aria-current="${
      state.section === section.id ? 'true' : 'false'
    }">${esc(section.label)}${badge}</button>`;
  }).join('');

  nav.querySelectorAll('[data-section]').forEach((btn) => {
    btn.addEventListener('click', () => {
      state.section = btn.getAttribute('data-section');
      renderNav();
      renderSection();
      window.scrollTo({ top: 0, behavior: 'smooth' });
    });
  });
}

async function refreshCounts() {
  try {
    const [notifications, bookings] = await Promise.all([
      api('/api/admin/notifications'),
      api('/api/admin/bookings'),
    ]);
    state.counts.notifications = notifications.unread || 0;
    state.counts.payments = bookings.bookings.reduce((sum, b) => {
      const pending = (b.advance?.payments || []).filter((p) => p.status === 'pending').length;
      return sum + pending;
    }, 0);
    renderNav();
  } catch {
    /* counts are cosmetic */
  }
}

/* ------------------------------ overview ------------------------------ */

async function renderOverview() {
  loading();
  const data = await api('/api/admin/overview');
  const t = data.totals;
  main().innerHTML = `
    <div class="admin-head">
      <h1>Overview</h1>
      <div class="row">
        <a class="btn btn--quiet btn--sm" href="/menu.html" target="_blank" rel="noopener">View live menu</a>
        <button class="btn btn--primary btn--sm" type="button" data-goto="bookings">Open bookings</button>
      </div>
    </div>
    <div class="grid grid--4">
      <div class="stat"><div class="stat__label">Total bookings</div><div class="stat__value">${t.bookings}</div><div class="stat__hint">${t.counts.new || 0} new requests</div></div>
      <div class="stat"><div class="stat__label">Quoted value</div><div class="stat__value">${money(t.quotedValue)}</div><div class="stat__hint">sent + accepted quotations</div></div>
      <div class="stat"><div class="stat__label">Advance verified</div><div class="stat__value">${money(t.advanceVerified)}</div><div class="stat__hint">${t.pendingPayments} awaiting verification</div></div>
      <div class="stat"><div class="stat__label">Customers</div><div class="stat__value">${t.customers}</div><div class="stat__hint">unique mobile numbers</div></div>
    </div>

    <div class="grid grid--2 mt-3">
      <section class="card">
        <div class="spread"><h2 style="font-size:1.15rem;margin:0">Upcoming events</h2><span class="tag">${data.upcoming.length}</span></div>
        <div class="stack mt-2">
          ${
            data.upcoming.length
              ? data.upcoming
                  .map(
                    (b) => `
            <button class="row" type="button" data-open-booking="${esc(b.id)}" style="border:0;background:transparent;text-align:left;cursor:pointer;width:100%;padding:8px 0;border-bottom:1px solid var(--line)">
              <div style="flex:1">
                <strong>${esc(fmtDate(b.eventDate))}</strong> · ${esc(b.eventType)}
                <div class="small muted">${esc(b.name)} · ${esc(b.guests)} guests · ${esc(b.location)}</div>
              </div>
              ${statusPill(b.status)}
            </button>`,
                  )
                  .join('')
              : '<p class="small muted">No upcoming events yet.</p>'
          }
        </div>
      </section>

      <section class="card">
        <div class="spread"><h2 style="font-size:1.15rem;margin:0">Latest requests</h2><span class="tag">${data.recent.length}</span></div>
        <div class="stack mt-2">
          ${
            data.recent.length
              ? data.recent
                  .map(
                    (b) => `
            <button class="row" type="button" data-open-booking="${esc(b.id)}" style="border:0;background:transparent;text-align:left;cursor:pointer;width:100%;padding:8px 0;border-bottom:1px solid var(--line)">
              <div style="flex:1">
                <strong class="mono">${esc(b.ref)}</strong>
                <div class="small muted">${esc(b.name)} · ${esc(fmtDate(b.eventDate))} · ${esc(b.guests)} guests</div>
              </div>
              ${statusPill(b.status)}
            </button>`,
                  )
                  .join('')
              : '<p class="small muted">No bookings yet.</p>'
          }
        </div>
      </section>
    </div>

    <section class="card mt-3">
      <div class="spread"><h2 style="font-size:1.15rem;margin:0">Recent notifications</h2><button class="btn btn--quiet btn--sm" type="button" data-goto="notifications">All notifications</button></div>
      <div class="stack mt-2">
        ${
          data.notifications.length
            ? data.notifications
                .map(
                  (n) => `<div style="padding:10px 0;border-bottom:1px solid var(--line)">
                    <strong>${esc(n.title)}</strong>
                    <div class="small muted">${esc(n.body)}</div>
                    <div class="small muted">${esc(fmtDateTime(n.createdAt))} · email: ${esc(
                      n.email?.sent ? 'sent' : n.email?.reason || 'not configured',
                    )}</div>
                  </div>`,
                )
                .join('')
            : '<p class="small muted">Nothing yet.</p>'
        }
      </div>
    </section>`;

  main().querySelectorAll('[data-goto]').forEach((btn) => {
    btn.addEventListener('click', () => {
      state.section = btn.getAttribute('data-goto');
      renderNav();
      renderSection();
    });
  });
  main().querySelectorAll('[data-open-booking]').forEach((btn) => {
    btn.addEventListener('click', () => openBooking(btn.getAttribute('data-open-booking')));
  });
}

/* ------------------------------ bookings ------------------------------ */

function bookingRows(bookings) {
  if (!bookings.length) {
    return `<tr><td colspan="6" class="center muted" style="padding:32px">No bookings match this filter.</td></tr>`;
  }
  return bookings
    .map(
      (b) => `
    <tr>
      <td class="mono">${esc(b.ref)}<div class="small muted">${esc(fmtDate(b.createdAt))}</div></td>
      <td>${esc(b.name)}<div class="small muted">${esc(b.mobile)}</div></td>
      <td>${esc(fmtDate(b.eventDate))}<div class="small muted">${esc(b.eventType)}</div></td>
      <td>${esc(b.guests)}<div class="small muted">${esc(b.location)}</div></td>
      <td>${statusPill(b.status)}${
        b.quote ? `<div class="small muted mt-2">Quote ${money(b.quote.total)} · ${esc(b.quote.status)}</div>` : ''
      }</td>
      <td><div class="row-actions"><button class="btn btn--quiet btn--sm" type="button" data-open-booking="${esc(
        b.id,
      )}">Open</button></div></td>
    </tr>`,
    )
    .join('');
}

async function renderBookings({ status = state.bookingsFilter, q = state.bookingsQuery } = {}) {
  loading();
  const query = new URLSearchParams();
  if (status && status !== 'all') query.set('status', status);
  if (q) query.set('q', q);
  const data = await api(`/api/admin/bookings?${query.toString()}`);
  state.bookingsFilter = status;
  state.bookingsQuery = q;

  main().innerHTML = `
    <div class="admin-head">
      <h1>Bookings</h1>
      <div class="row">
        <a class="btn btn--quiet btn--sm" href="/api/admin/reports/export">Export CSV</a>
      </div>
    </div>
    <div class="card card--flat mb-2">
      <div class="inline-form">
        <div class="field">
          <label for="filter-status">Status</label>
          <select id="filter-status" data-filter-status>
            <option value="all">All statuses</option>
            ${data.statuses
              .map(
                (s) =>
                  `<option value="${esc(s)}" ${s === status ? 'selected' : ''}>${esc(STATUS_LABELS[s] || s)}</option>`,
              )
              .join('')}
          </select>
        </div>
        <div class="field" style="flex:2 1 240px">
          <label for="filter-q">Search</label>
          <input id="filter-q" data-filter-q value="${esc(q || '')}" placeholder="Reference, name, mobile, location">
        </div>
        <button class="btn btn--primary btn--sm" type="button" data-apply-filter>Apply</button>
      </div>
    </div>
    <div class="table-wrap">
      <table class="data">
        <thead><tr><th>Reference</th><th>Customer</th><th>Event</th><th>Guests / venue</th><th>Status</th><th></th></tr></thead>
        <tbody>${bookingRows(data.bookings)}</tbody>
      </table>
    </div>`;

  const apply = () => {
    const statusEl = main().querySelector('[data-filter-status]');
    const qEl = main().querySelector('[data-filter-q]');
    renderBookings({ status: statusEl.value, q: qEl.value.trim() });
  };
  main().querySelector('[data-apply-filter]').addEventListener('click', apply);
  main().querySelector('[data-filter-q]').addEventListener('keydown', (event) => {
    if (event.key === 'Enter') apply();
  });
  main().querySelectorAll('[data-open-booking]').forEach((btn) => {
    btn.addEventListener('click', () => openBooking(btn.getAttribute('data-open-booking')));
  });
}

async function openBooking(bookingId) {
  const { booking } = await api(`/api/admin/bookings/${bookingId}`);
  const quote = booking.quote;
  const payments = booking.advance?.payments || [];

  const body = `
    <div class="spread">
      <div>
        <div class="mono">${esc(booking.ref)}</div>
        <h3 style="margin:4px 0">${esc(booking.eventType)} · ${esc(fmtDate(booking.eventDate))}</h3>
        <div class="small muted">${esc(booking.name)} · ${esc(booking.mobile)}${booking.email ? ` · ${esc(booking.email)}` : ''}</div>
      </div>
      ${statusPill(booking.status)}
    </div>

    <div class="kv">
      <div><dt>Guests</dt><dd>${esc(booking.guests)}</dd></div>
      <div><dt>Venue</dt><dd>${esc(booking.location)}</dd></div>
      <div><dt>Requested</dt><dd>${esc(fmtDateTime(booking.createdAt))}</dd></div>
      <div><dt>Payment</dt><dd>${esc(PAYMENT_LABELS[booking.paymentStatus] || booking.paymentStatus || '—')}</dd></div>
    </div>

    ${
      booking.specialRequirements
        ? `<p class="small"><strong>Special requirements:</strong> ${esc(booking.specialRequirements)}</p>`
        : ''
    }
    ${booking.message ? `<p class="small"><strong>Message:</strong> ${esc(booking.message)}</p>` : ''}

    <h4>Selected dishes</h4>
    ${
      (booking.items || []).length
        ? `<ul class="small" style="padding-left:18px">${booking.items
            .map(
              (item) =>
                `<li>${esc(item.name)} × ${esc(item.qty)}${
                  typeof item.unitPrice === 'number' ? ` — ${money(item.unitPrice)}/plate` : ' <span class="muted">(quotation)</span>'
                }</li>`,
            )
            .join('')}</ul>`
        : '<p class="small muted">No dishes selected.</p>'
    }

    <hr class="divider">

    <h4>Booking status</h4>
    <div class="inline-form">
      <div class="field">
        <label for="status-select">Set status</label>
        <select id="status-select">
          ${Object.keys(STATUS_LABELS)
            .map((s) => `<option value="${esc(s)}" ${s === booking.status ? 'selected' : ''}>${esc(STATUS_LABELS[s])}</option>`)
            .join('')}
        </select>
      </div>
      <div class="field" style="flex:2 1 220px">
        <label for="status-note">Internal note (optional)</label>
        <input id="status-note" maxlength="400" placeholder="Called customer, menu tasting on 20 Jan">
      </div>
      <button class="btn btn--quiet btn--sm" type="button" data-save-status>Save</button>
    </div>

    <hr class="divider">

    <h4>Quotation</h4>
    ${
      quote
        ? `<p class="small muted">Current: ${money(quote.perPlate)} × ${esc(quote.guests)} = ${money(quote.subtotal)}${
            quote.extrasTotal ? `, extras ${money(quote.extrasTotal)}` : ''
          }${quote.discountsTotal ? `, discounts ${money(quote.discountsTotal)}` : ''} → <strong>${money(
            quote.total,
          )}</strong> (${esc(quote.status)})</p>`
        : '<p class="small muted">No quotation yet.</p>'
    }
    <form data-quote-form class="form-grid form-grid--2">
      <div class="field"><label for="q-perplate">Per plate (₹)</label><input id="q-perplate" name="perPlate" type="number" min="0" step="1" required value="${esc(
        quote?.perPlate ?? '',
      )}"><span class="error"></span></div>
      <div class="field"><label for="q-guests">Guests</label><input id="q-guests" name="guests" type="number" min="1" step="1" required value="${esc(
        quote?.guests ?? booking.guests,
      )}"><span class="error"></span></div>
      <div class="field"><label for="q-extras">Extras (one per line: label | amount)</label><textarea id="q-extras" name="extras" placeholder="Live dosa counter | 5000">${esc(
        linesToText(quote?.extras),
      )}</textarea></div>
      <div class="field"><label for="q-discounts">Discounts (one per line: label | amount)</label><textarea id="q-discounts" name="discounts" placeholder="Repeat customer | 1500">${esc(
        linesToText(quote?.discounts),
      )}</textarea></div>
      <div class="field"><label for="q-notes">Notes shown to the customer</label><textarea id="q-notes" name="notes" maxlength="900">${esc(
        quote?.notes || '',
      )}</textarea></div>
      <div class="field"><label for="q-valid">Valid until</label><input id="q-valid" name="validUntil" type="date" value="${esc(
        quote?.validUntil || '',
      )}"></div>
      <div class="field"><label for="q-advance">Advance %</label><input id="q-advance" name="advancePercent" type="number" min="0" max="100" value="${esc(
        quote?.advancePercent ?? state.settings?.advancePercent ?? 50,
      )}"></div>
      <div class="field span-2"><div class="row">
        <button class="btn btn--quiet btn--sm" type="button" data-quote-save>Save draft</button>
        <button class="btn btn--primary btn--sm" type="button" data-quote-send>Send quotation to customer</button>
      </div></div>
    </form>

    <hr class="divider">

    <h4>Advance payments</h4>
    ${
      booking.advance
        ? `<p class="small muted">Expected advance: <strong>${money(booking.advance.amount)}</strong> (${esc(
            booking.advance.percent || 50,
          )}%). Verified: ${money(booking.advance.verifiedTotal || 0)}.</p>`
        : '<p class="small muted">Advance is calculated once the customer accepts the quotation.</p>'
    }
    ${
      payments.length
        ? `<div class="table-wrap"><table class="data"><thead><tr><th>UTR</th><th>Amount</th><th>Submitted</th><th>Proof</th><th>Status</th><th></th></tr></thead><tbody>${payments
            .map(
              (p) => `<tr>
                <td class="mono">${esc(p.utr)}${p.note ? `<div class="small muted">${esc(p.note)}</div>` : ''}</td>
                <td>${money(p.amount)}</td>
                <td class="small">${esc(fmtDateTime(p.submittedAt))}</td>
                <td>${p.proofKey ? `<a class="small" href="/api/proof/${esc(p.proofKey)}" target="_blank" rel="noopener">View</a>` : '<span class="small muted">—</span>'}</td>
                <td>${statusPill(p.status === 'verified' ? 'confirmed' : p.status === 'rejected' ? 'cancelled' : 'quoted').replace(
                  STATUS_LABELS.confirmed,
                  p.status,
                )}</td>
                <td><div class="row-actions">
                  ${
                    p.status === 'pending'
                      ? `<button class="btn btn--primary btn--sm" type="button" data-verify="${esc(p.id)}" data-decision="verified">Verify</button>
                         <button class="btn btn--quiet btn--sm" type="button" data-verify="${esc(p.id)}" data-decision="rejected">Reject</button>`
                      : `<span class="small muted">${esc(p.verificationNotes || '')}</span>`
                  }
                </div></td>
              </tr>`,
            )
            .join('')}</tbody></table></div>`
        : '<p class="small muted">No payment references submitted yet.</p>'
    }
    <div class="alert alert--warn mt-2 small">
      Check your bank / UPI account independently before approving. The system never marks a payment verified on its own,
      and never stores UPI PINs, OTPs or bank credentials.
    </div>

    <hr class="divider">
    <h4>Activity</h4>
    <ul class="timeline">${(booking.timeline || [])
      .slice()
      .reverse()
      .map((t) => `<li><strong>${esc(t.event)}</strong><br><span>${esc(fmtDateTime(t.at))}${t.by ? ` · ${esc(t.by)}` : ''}</span></li>`)
      .join('')}</ul>`;

  const root = openModal(`Booking ${booking.ref}`, body);

  root.querySelector('[data-save-status]').addEventListener('click', async () => {
    try {
      await api(`/api/admin/bookings/${bookingId}`, {
        method: 'PATCH',
        body: {
          status: root.querySelector('#status-select').value,
          note: root.querySelector('#status-note').value.trim(),
        },
      });
      toast('Booking updated', 'ok');
      closeModal();
      renderSection();
    } catch (err) {
      toast(err.message, 'bad');
    }
  });

  const submitQuote = async (send) => {
    const form = root.querySelector('[data-quote-form]');
    const payload = {
      perPlate: Number(form.elements.perPlate.value),
      guests: Number(form.elements.guests.value),
      extras: parseLines(form.elements.extras.value),
      discounts: parseLines(form.elements.discounts.value),
      notes: form.elements.notes.value.trim(),
      validUntil: form.elements.validUntil.value,
      advancePercent: Number(form.elements.advancePercent.value || 50),
      send,
    };
    const btn = send ? root.querySelector('[data-quote-send]') : root.querySelector('[data-quote-save]');
    btn.disabled = true;
    try {
      await api(`/api/admin/bookings/${bookingId}/quote`, { method: 'POST', body: payload });
      toast(send ? 'Quotation sent to the customer' : 'Quotation saved as draft', 'ok');
      closeModal();
      renderSection();
      refreshCounts();
    } catch (err) {
      toast(err.message, 'bad');
      btn.disabled = false;
    }
  };
  root.querySelector('[data-quote-save]').addEventListener('click', () => submitQuote(false));
  root.querySelector('[data-quote-send]').addEventListener('click', () => submitQuote(true));

  root.querySelectorAll('[data-verify]').forEach((btn) => {
    btn.addEventListener('click', async () => {
      const notes = window.prompt('Verification note (saved with the payment record):', '') ?? '';
      try {
        await api(`/api/admin/bookings/${bookingId}/payments/${btn.getAttribute('data-verify')}/verify`, {
          method: 'POST',
          body: { decision: btn.getAttribute('data-decision'), notes },
        });
        toast('Payment updated', 'ok');
        closeModal();
        renderSection();
        refreshCounts();
      } catch (err) {
        toast(err.message, 'bad');
      }
    });
  });
}

/* ------------------------------ quotations / payments ------------------------------ */

async function renderQuotations() {
  loading();
  const { bookings } = await api('/api/admin/bookings');
  const quoted = bookings.filter((b) => b.quote);
  main().innerHTML = `
    <div class="admin-head"><h1>Quotations</h1><span class="tag">${quoted.length}</span></div>
    <div class="table-wrap">
      <table class="data">
        <thead><tr><th>Reference</th><th>Customer</th><th>Event</th><th>Total</th><th>Quote status</th><th></th></tr></thead>
        <tbody>${
          quoted.length
            ? quoted
                .map(
                  (b) => `<tr>
              <td class="mono">${esc(b.ref)}</td>
              <td>${esc(b.name)}<div class="small muted">${esc(b.mobile)}</div></td>
              <td>${esc(fmtDate(b.eventDate))}<div class="small muted">${esc(b.guests)} guests</div></td>
              <td><strong>${money(b.quote.total)}</strong><div class="small muted">${money(b.quote.perPlate)}/plate</div></td>
              <td><span class="status-pill status-pill--${b.quote.status === 'accepted' ? 'confirmed' : b.quote.status === 'rejected' ? 'cancelled' : 'quoted'}">${esc(
                b.quote.status,
              )}</span></td>
              <td><button class="btn btn--quiet btn--sm" type="button" data-open-booking="${esc(b.id)}">Open</button></td>
            </tr>`,
                )
                .join('')
            : '<tr><td colspan="6" class="center muted" style="padding:32px">No quotations yet. Open a booking to create one.</td></tr>'
        }</tbody>
      </table>
    </div>`;
  main().querySelectorAll('[data-open-booking]').forEach((btn) => {
    btn.addEventListener('click', () => openBooking(btn.getAttribute('data-open-booking')));
  });
}

async function renderPayments() {
  loading();
  const { bookings } = await api('/api/admin/bookings');
  const rows = [];
  for (const booking of bookings) {
    for (const payment of booking.advance?.payments || []) {
      rows.push({ booking, payment });
    }
  }
  rows.sort((a, b) => String(b.payment.submittedAt).localeCompare(String(a.payment.submittedAt)));

  main().innerHTML = `
    <div class="admin-head"><h1>Advance payments</h1><span class="tag">${rows.filter((r) => r.payment.status === 'pending').length} pending</span></div>
    <div class="alert alert--warn small">Verify every payment against your own bank / UPI statement before approving. The website never contacts your bank.</div>
    <div class="table-wrap">
      <table class="data">
        <thead><tr><th>Reference</th><th>Customer</th><th>UTR</th><th>Amount</th><th>Submitted</th><th>Status</th><th></th></tr></thead>
        <tbody>${
          rows.length
            ? rows
                .map(
                  ({ booking, payment }) => `<tr>
              <td class="mono">${esc(booking.ref)}</td>
              <td>${esc(booking.name)}<div class="small muted">${esc(booking.mobile)}</div></td>
              <td class="mono">${esc(payment.utr)}</td>
              <td>${money(payment.amount)}</td>
              <td class="small">${esc(fmtDateTime(payment.submittedAt))}</td>
              <td><span class="status-pill status-pill--${payment.status === 'verified' ? 'confirmed' : payment.status === 'rejected' ? 'cancelled' : 'quoted'}">${esc(
                payment.status,
              )}</span></td>
              <td><div class="row-actions">
                <button class="btn btn--quiet btn--sm" type="button" data-open-booking="${esc(booking.id)}">Review</button>
                ${payment.proofKey ? `<a class="btn btn--quiet btn--sm" href="/api/proof/${esc(payment.proofKey)}" target="_blank" rel="noopener">Proof</a>` : ''}
              </div></td>
            </tr>`,
                )
                .join('')
            : '<tr><td colspan="7" class="center muted" style="padding:32px">No payment references yet.</td></tr>'
        }</tbody>
      </table>
    </div>`;
  main().querySelectorAll('[data-open-booking]').forEach((btn) => {
    btn.addEventListener('click', () => openBooking(btn.getAttribute('data-open-booking')));
  });
}

/* ------------------------------ customers ------------------------------ */

async function renderCustomers() {
  loading();
  const { customers } = await api('/api/admin/customers');
  main().innerHTML = `
    <div class="admin-head"><h1>Customers</h1><span class="tag">${customers.length}</span></div>
    <div class="table-wrap">
      <table class="data">
        <thead><tr><th>Name</th><th>Mobile</th><th>Email</th><th>Bookings</th><th>Last event</th><th>Quoted value</th><th>Account</th></tr></thead>
        <tbody>${
          customers.length
            ? customers
                .map(
                  (c) => `<tr>
              <td>${esc(c.name)}</td>
              <td class="mono">${esc(c.mobile || '—')}</td>
              <td class="small">${esc(c.email || '—')}</td>
              <td>${esc(c.bookings)}</td>
              <td>${c.lastEventDate ? esc(fmtDate(c.lastEventDate)) : '—'}</td>
              <td>${money(c.totalQuoted)}</td>
              <td>${c.hasAccount ? '<span class="badge badge--soft">Portal</span>' : '<span class="small muted">Guest</span>'}</td>
            </tr>`,
                )
                .join('')
            : '<tr><td colspan="7" class="center muted" style="padding:32px">No customers yet.</td></tr>'
        }</tbody>
      </table>
    </div>`;
}

/* ------------------------------ menu ------------------------------ */

async function renderMenu() {
  loading();
  const data = await api('/api/admin/menu');
  state.menu = data.menu;
  const categories = data.menu.categories.slice().sort((a, b) => (a.order || 0) - (b.order || 0));

  main().innerHTML = `
    <div class="admin-head">
      <div>
        <h1 style="margin:0">Menu management</h1>
        <p class="small muted" style="margin:4px 0 0">${
          data.hasUnpublishedChanges
            ? '<strong style="color:var(--warn)">You have unpublished changes.</strong> Customers still see the last published menu.'
            : `Published ${data.publishedAt ? esc(fmtDateTime(data.publishedAt)) : '—'}`
        }</p>
      </div>
      <div class="row">
        <button class="btn btn--quiet btn--sm" type="button" data-add-dish>+ New dish</button>
        <button class="btn btn--quiet btn--sm" type="button" data-import-menu>Bulk import</button>
        <button class="btn btn--quiet btn--sm" type="button" data-add-category>+ New category</button>
        <button class="btn btn--quiet btn--sm" type="button" data-preview>Preview</button>
        <button class="btn btn--primary btn--sm" type="button" data-publish ${
          data.hasUnpublishedChanges ? '' : 'disabled'
        }>Publish changes</button>
      </div>
    </div>

    <div class="card card--flat mb-2">
      <h3 style="font-size:1rem">Categories</h3>
      <div class="stack mt-2">
        ${categories
          .map(
            (category, index) => `
          <div class="spread" style="border-bottom:1px solid var(--line);padding:8px 0">
            <div><strong>${esc(category.name)}</strong> <span class="tag">${esc(
              data.menu.dishes.filter((d) => d.categoryId === category.id).length,
            )} dishes</span></div>
            <div class="row-actions">
              <button class="btn btn--quiet btn--sm" type="button" data-cat-up="${esc(category.id)}" ${
                index === 0 ? 'disabled' : ''
              } aria-label="Move up">↑</button>
              <button class="btn btn--quiet btn--sm" type="button" data-cat-down="${esc(category.id)}" ${
                index === categories.length - 1 ? 'disabled' : ''
              } aria-label="Move down">↓</button>
              <button class="btn btn--quiet btn--sm" type="button" data-cat-rename="${esc(category.id)}">Rename</button>
              <button class="btn btn--quiet btn--sm" type="button" data-cat-delete="${esc(category.id)}">Delete</button>
            </div>
          </div>`,
          )
          .join('')}
      </div>
    </div>

    ${categories
      .map((category) => {
        const dishes = data.menu.dishes
          .filter((d) => d.categoryId === category.id)
          .sort((a, b) => (a.order || 0) - (b.order || 0));
        if (!dishes.length) return '';
        return `
        <section class="card card--flat mb-2">
          <h3 style="font-size:1rem">${esc(category.name)}</h3>
          <div class="table-wrap mt-2">
            <table class="data">
              <thead><tr><th></th><th>Dish</th><th>Diet</th><th>Price</th><th>Available</th><th>Featured</th><th></th></tr></thead>
              <tbody>${dishes
                .map(
                  (dish) => `<tr>
                <td><img class="dish-thumb" src="${
                  dish.imageKey ? `/api/image/${esc(dish.imageKey)}` : esc(categoryArt(dish.categoryId))
                }" alt="" loading="lazy"></td>
                <td><strong>${esc(dish.name)}</strong>${
                  dish.placeholder ? ' <span class="badge badge--gold">Sample</span>' : ''
                }<div class="small muted">${esc(dish.description || 'No description')}</div></td>
                <td>${dish.diet ? esc(dish.diet) : '<span class="muted small">—</span>'}</td>
                <td>${typeof dish.price === 'number' ? money(dish.price) : '<span class="small muted">Quotation</span>'}</td>
                <td>${dish.available !== false ? 'Yes' : '<span class="muted">No</span>'}</td>
                <td>${dish.featured ? '★' : ''}</td>
                <td><div class="row-actions">
                  <button class="btn btn--quiet btn--sm" type="button" data-edit-dish="${esc(dish.id)}">Edit</button>
                  <button class="btn btn--quiet btn--sm" type="button" data-delete-dish="${esc(dish.id)}">Delete</button>
                </div></td>
              </tr>`,
                )
                .join('')}</tbody>
            </table>
          </div>
        </section>`;
      })
      .join('')}

    ${
      data.menu.dishes.length
        ? ''
        : '<div class="empty-state"><h3>No dishes yet</h3><p>Add your first dish — it appears on the website as soon as you publish.</p></div>'
    }`;

  bindMenuActions();
}

function bindMenuActions() {
  const root = main();
  const menu = state.menu;

  root.querySelector('[data-publish]')?.addEventListener('click', async () => {
    try {
      await api('/api/admin/menu/publish', { method: 'POST' });
      toast('Menu published — customers see your changes now', 'ok');
      renderMenu();
    } catch (err) {
      toast(err.message, 'bad');
    }
  });

  root.querySelector('[data-preview]')?.addEventListener('click', () => {
    window.open('/menu.html?preview=1', '_blank', 'noopener');
  });

  root.querySelector('[data-add-dish]')?.addEventListener('click', () => openDishEditor(null));

  root.querySelector('[data-import-menu]')?.addEventListener('click', () => openImportModal());

  root.querySelector('[data-add-category]')?.addEventListener('click', async () => {
    const name = window.prompt('New category name');
    if (!name) return;
    try {
      await api('/api/admin/menu/categories', { method: 'POST', body: { name } });
      toast('Category added', 'ok');
      renderMenu();
    } catch (err) {
      toast(err.message, 'bad');
    }
  });

  root.querySelectorAll('[data-cat-rename]').forEach((btn) => {
    btn.addEventListener('click', async () => {
      const id = btn.getAttribute('data-cat-rename');
      const current = menu.categories.find((c) => c.id === id);
      const name = window.prompt('Category name', current?.name || '');
      if (!name) return;
      try {
        await api('/api/admin/menu/categories', { method: 'POST', body: { id, name } });
        toast('Category renamed', 'ok');
        renderMenu();
      } catch (err) {
        toast(err.message, 'bad');
      }
    });
  });

  root.querySelectorAll('[data-cat-delete]').forEach((btn) => {
    btn.addEventListener('click', async () => {
      if (!window.confirm('Delete this category?')) return;
      try {
        await api(`/api/admin/menu/categories/${btn.getAttribute('data-cat-delete')}`, { method: 'DELETE' });
        toast('Category deleted', 'ok');
        renderMenu();
      } catch (err) {
        toast(err.message, 'bad');
      }
    });
  });

  const move = async (id, direction) => {
    const sorted = menu.categories.slice().sort((a, b) => (a.order || 0) - (b.order || 0));
    const index = sorted.findIndex((c) => c.id === id);
    const swap = index + direction;
    if (swap < 0 || swap >= sorted.length) return;
    [sorted[index], sorted[swap]] = [sorted[swap], sorted[index]];
    try {
      await api('/api/admin/menu/reorder', {
        method: 'POST',
        body: { type: 'categories', ids: sorted.map((c) => c.id) },
      });
      renderMenu();
    } catch (err) {
      toast(err.message, 'bad');
    }
  };
  root.querySelectorAll('[data-cat-up]').forEach((btn) =>
    btn.addEventListener('click', () => move(btn.getAttribute('data-cat-up'), -1)),
  );
  root.querySelectorAll('[data-cat-down]').forEach((btn) =>
    btn.addEventListener('click', () => move(btn.getAttribute('data-cat-down'), 1)),
  );

  root.querySelectorAll('[data-edit-dish]').forEach((btn) => {
    btn.addEventListener('click', () => openDishEditor(btn.getAttribute('data-edit-dish')));
  });

  root.querySelectorAll('[data-delete-dish]').forEach((btn) => {
    btn.addEventListener('click', async () => {
      if (!window.confirm('Delete this dish? Publish afterwards to remove it from the website.')) return;
      try {
        await api(`/api/admin/menu/dishes/${btn.getAttribute('data-delete-dish')}`, { method: 'DELETE' });
        toast('Dish deleted — remember to publish', 'ok');
        renderMenu();
      } catch (err) {
        toast(err.message, 'bad');
      }
    });
  });
}

function openImportModal() {
  const categories = state.menu.categories
    .slice()
    .sort((a, b) => (a.order || 0) - (b.order || 0))
    .map((c) => c.name)
    .join(', ');

  const body = `
    <p class="small muted">
      Paste your whole menu at once. One dish per line, columns separated by a vertical bar:
    </p>
    <pre class="small" style="background:var(--sand);padding:12px;border-radius:10px;overflow:auto">Category | Dish name | Price | Diet | Description
Breakfast | Idli | 60 | veg | Steamed rice cakes
Main Course | Chicken Curry | 180 | nonveg | Home style</pre>
    <p class="small muted">
      Price may be left empty for “price on quotation”. Diet is <span class="mono">veg</span>,
      <span class="mono">nonveg</span> or empty. Existing dishes with the same name in the same
      category are updated, not duplicated. A category that does not exist yet is created.
    </p>
    <p class="small muted">Known categories: ${esc(categories)}</p>
    <div class="field mt-2">
      <label for="import-text">Menu lines</label>
      <textarea id="import-text" rows="10" placeholder="Category | Dish name | Price | Diet | Description"></textarea>
      <span class="hint">Imports into the draft — press Publish afterwards to make it live.</span>
    </div>`;

  const foot = `<button class="btn btn--quiet btn--sm" type="button" data-modal-close>Cancel</button>
    <button class="btn btn--primary btn--sm" type="button" data-run-import>Import into draft</button>`;

  const root = openModal('Bulk import menu', body, foot);
  root.querySelectorAll('[data-modal-close]').forEach((btn) => btn.addEventListener('click', closeModal));

  root.querySelector('[data-run-import]').addEventListener('click', async () => {
    const text = root.querySelector('#import-text').value;
    const lines = text
      .split('\n')
      .map((line) => line.trim())
      .filter(Boolean);

    const dishes = [];
    for (const line of lines) {
      const parts = line.split('|').map((part) => part.trim());
      const [categoryName, name, price, diet, ...rest] = parts;
      if (!name) continue;
      const numeric = String(price || '').replace(/[^\d.]/g, '');
      dishes.push({
        categoryName: categoryName || '',
        name,
        price: numeric === '' ? null : Number(numeric),
        diet: ['veg', 'nonveg'].includes((diet || '').toLowerCase()) ? diet.toLowerCase() : null,
        description: rest.join(' | '),
      });
    }

    if (!dishes.length) {
      toast('Nothing to import — check the format', 'bad');
      return;
    }

    const btn = root.querySelector('[data-run-import]');
    btn.disabled = true;
    try {
      const result = await api('/api/admin/menu/import', { method: 'POST', body: { dishes } });
      toast(`${result.added} added, ${result.updated} updated — now press Publish`, 'ok');
      if (result.problems && result.problems.length) {
        window.alert(`Skipped lines:\n${result.problems.join('\n')}`);
      }
      closeModal();
      renderMenu();
    } catch (err) {
      toast(err.message, 'bad');
      btn.disabled = false;
    }
  });
}

function openDishEditor(dishId) {
  const menu = state.menu;
  const dish = dishId ? menu.dishes.find((d) => d.id === dishId) : null;
  const categories = menu.categories.slice().sort((a, b) => (a.order || 0) - (b.order || 0));

  const body = `
    <form data-dish-form class="form-grid form-grid--2">
      <div class="field span-2" data-field="name">
        <label for="d-name">Dish name *</label>
        <input id="d-name" name="name" required maxlength="100" value="${esc(dish?.name || '')}">
        <span class="error"></span>
      </div>
      <div class="field" data-field="categoryId">
        <label for="d-category">Category *</label>
        <select id="d-category" name="categoryId" required>
          ${categories
            .map(
              (c) =>
                `<option value="${esc(c.id)}" ${dish?.categoryId === c.id ? 'selected' : ''}>${esc(c.name)}</option>`,
            )
            .join('')}
        </select>
        <span class="error"></span>
      </div>
      <div class="field">
        <label for="d-diet">Food type</label>
        <select id="d-diet" name="diet">
          <option value="" ${!dish?.diet ? 'selected' : ''}>Not specified</option>
          <option value="veg" ${dish?.diet === 'veg' ? 'selected' : ''}>Vegetarian</option>
          <option value="nonveg" ${dish?.diet === 'nonveg' ? 'selected' : ''}>Non-vegetarian</option>
        </select>
      </div>
      <div class="field" data-field="price">
        <label for="d-price">Price per plate (₹)</label>
        <input id="d-price" name="price" type="number" min="0" step="1" value="${
          typeof dish?.price === 'number' ? esc(dish.price) : ''
        }" placeholder="Leave empty for quotation only">
        <span class="hint">Leave empty to show “Price on quotation”.</span>
        <span class="error"></span>
      </div>
      <div class="field">
        <label for="d-image">Dish photo</label>
        <input id="d-image" name="image" type="file" accept="image/jpeg,image/png,image/webp">
        <span class="hint">JPEG, PNG or WebP up to 4 MB.</span>
        <input type="hidden" name="imageKey" value="${esc(dish?.imageKey || '')}">
        <div class="mt-2" data-image-preview>${
          dish?.imageKey ? `<img src="/api/image/${esc(dish.imageKey)}" alt="" style="max-width:160px;border-radius:10px">` : ''
        }</div>
      </div>
      <div class="field span-2">
        <label for="d-desc">Description</label>
        <textarea id="d-desc" name="description" maxlength="600">${esc(dish?.description || '')}</textarea>
      </div>
      <div class="field span-2">
        <label for="d-ing">Ingredients (optional — only what you want to publish)</label>
        <textarea id="d-ing" name="ingredients" maxlength="600">${esc(dish?.ingredients || '')}</textarea>
      </div>
      <div class="field span-2">
        <label for="d-allergens">Allergen note (optional)</label>
        <input id="d-allergens" name="allergens" maxlength="400" value="${esc(dish?.allergens || '')}">
        <span class="hint">Only fill this in if you are sure of the allergen information for this dish.</span>
      </div>
      <div class="field field--check"><input id="d-available" name="available" type="checkbox" ${
        dish ? (dish.available !== false ? 'checked' : '') : 'checked'
      }><label for="d-available">Available on the menu</label></div>
      <div class="field field--check"><input id="d-featured" name="featured" type="checkbox" ${
        dish?.featured ? 'checked' : ''
      }><label for="d-featured">Feature on the home page</label></div>
    </form>`;

  const foot = `<button class="btn btn--quiet btn--sm" type="button" data-modal-close>Cancel</button>
    <button class="btn btn--primary btn--sm" type="button" data-save-dish>${dish ? 'Save changes' : 'Add dish'}</button>`;

  const root = openModal(dish ? `Edit ${dish.name}` : 'New dish', body, foot);
  root.querySelectorAll('[data-modal-close]').forEach((btn) => btn.addEventListener('click', closeModal));

  root.querySelector('[data-save-dish]').addEventListener('click', async () => {
    const form = root.querySelector('[data-dish-form]');
    const btn = root.querySelector('[data-save-dish]');
    btn.disabled = true;
    try {
      let imageKey = form.elements.imageKey.value;
      const file = form.elements.image.files[0];
      if (file) {
        if (file.size > 4 * 1024 * 1024) throw new Error('The image must be 4 MB or smaller.');
        const fd = new FormData();
        fd.append('file', file);
        const uploaded = await api('/api/uploads', { method: 'POST', form: fd });
        imageKey = uploaded.key;
      }
      const payload = {
        name: form.elements.name.value.trim(),
        categoryId: form.elements.categoryId.value,
        diet: form.elements.diet.value || null,
        price: form.elements.price.value === '' ? null : Number(form.elements.price.value),
        description: form.elements.description.value.trim(),
        ingredients: form.elements.ingredients.value.trim(),
        allergens: form.elements.allergens.value.trim(),
        available: form.elements.available.checked,
        featured: form.elements.featured.checked,
        imageKey,
        placeholder: false,
      };
      if (dish) await api(`/api/admin/menu/dishes/${dish.id}`, { method: 'PATCH', body: payload });
      else await api('/api/admin/menu/dishes', { method: 'POST', body: payload });
      toast(dish ? 'Dish updated — publish to make it live' : 'Dish added — publish to make it live', 'ok');
      closeModal();
      renderMenu();
    } catch (err) {
      toast(err.message, 'bad');
      btn.disabled = false;
    }
  });
}

/* ------------------------------ gallery ------------------------------ */

async function renderGalleryAdmin() {
  loading();
  const { items } = await api('/api/admin/gallery');
  main().innerHTML = `
    <div class="admin-head"><h1>Gallery</h1><span class="tag">${items.length}</span></div>
    <div class="card card--flat mb-2">
      <h3 style="font-size:1rem">Add a photo</h3>
      <form data-gallery-form class="form-grid form-grid--2 mt-2">
        <div class="field"><label for="g-title">Title</label><input id="g-title" name="title" maxlength="100" placeholder="Wedding buffet"></div>
        <div class="field"><label for="g-cat">Category</label>
          <select id="g-cat" name="category">${GALLERY_CATEGORIES.map(
            (c) => `<option value="${esc(c)}">${esc(c)}</option>`,
          ).join('')}</select>
        </div>
        <div class="field"><label for="g-caption">Caption</label><input id="g-caption" name="caption" maxlength="300"></div>
        <div class="field"><label for="g-file">Image *</label><input id="g-file" name="file" type="file" accept="image/jpeg,image/png,image/webp" required></div>
        <div class="span-2"><button class="btn btn--primary btn--sm" type="submit">Upload photo</button></div>
      </form>
    </div>
    <div class="grid grid--4">
      ${
        items.length
          ? items
              .map(
                (item) => `<figure class="card card--flat" style="padding:12px;margin:0">
          <img src="/api/image/${esc(item.imageKey)}" alt="${esc(item.title)}" style="border-radius:10px;aspect-ratio:4/3;object-fit:cover;width:100%" loading="lazy">
          <figcaption class="small mt-2"><strong>${esc(item.title)}</strong><div class="muted">${esc(item.category)}</div>
          <button class="btn btn--quiet btn--sm mt-2" type="button" data-del-gallery="${esc(item.id)}">Delete</button></figcaption>
        </figure>`,
              )
              .join('')
          : '<p class="muted">No photos yet. Upload your own photographs — the site never uses stock images as if they were yours.</p>'
      }
    </div>`;

  main().querySelector('[data-gallery-form]').addEventListener('submit', async (event) => {
    event.preventDefault();
    const form = event.currentTarget;
    const btn = form.querySelector('button[type="submit"]');
    btn.disabled = true;
    try {
      const file = form.elements.file.files[0];
      if (!file) throw new Error('Choose an image.');
      const fd = new FormData();
      fd.append('file', file);
      const uploaded = await api('/api/uploads', { method: 'POST', form: fd });
      await api('/api/admin/gallery', {
        method: 'POST',
        body: {
          title: form.elements.title.value.trim(),
          caption: form.elements.caption.value.trim(),
          category: form.elements.category.value,
          imageKey: uploaded.key,
        },
      });
      toast('Photo added', 'ok');
      renderGalleryAdmin();
    } catch (err) {
      toast(err.message, 'bad');
      btn.disabled = false;
    }
  });

  main().querySelectorAll('[data-del-gallery]').forEach((btn) => {
    btn.addEventListener('click', async () => {
      if (!window.confirm('Remove this photo?')) return;
      try {
        await api(`/api/admin/gallery/${btn.getAttribute('data-del-gallery')}`, { method: 'DELETE' });
        toast('Photo removed', 'ok');
        renderGalleryAdmin();
      } catch (err) {
        toast(err.message, 'bad');
      }
    });
  });
}

/* ------------------------------ notifications ------------------------------ */

async function renderNotifications() {
  loading();
  const data = await api('/api/admin/notifications');
  main().innerHTML = `
    <div class="admin-head">
      <h1>Notifications</h1>
      <div class="row">
        <span class="tag">${data.unread} unread</span>
        <button class="btn btn--quiet btn--sm" type="button" data-mark-read>Mark all as read</button>
      </div>
    </div>
    <div class="alert alert--warn small">
      Email delivery runs only when RESEND_API_KEY is configured. WhatsApp is a free click-to-chat link — the message is sent by
      you, not automatically. Every notification is stored here regardless.
    </div>
    <div class="stack">
      ${
        data.notifications.length
          ? data.notifications
              .map(
                (n) => `<article class="card card--flat" style="${n.read ? '' : 'border-left:4px solid var(--gold)'}">
          <div class="spread"><strong>${esc(n.title)}</strong><span class="small muted">${esc(fmtDateTime(n.createdAt))}</span></div>
          <p class="small" style="margin:8px 0 4px">${esc(n.body)}</p>
          <div class="small muted">Type: ${esc(n.type)} · Email: ${esc(
            n.email?.sent ? 'sent' : n.email?.reason || 'not configured',
          )}${n.bookingId ? ' · <a href="#" data-open-booking="' + esc(n.bookingId) + '">Open booking</a>' : ''}</div>
        </article>`,
              )
              .join('')
          : '<p class="muted">No notifications yet.</p>'
      }
    </div>`;

  main().querySelector('[data-mark-read]').addEventListener('click', async () => {
    try {
      await api('/api/admin/notifications/read', { method: 'POST', body: {} });
      toast('Marked as read', 'ok');
      renderNotifications();
      refreshCounts();
    } catch (err) {
      toast(err.message, 'bad');
    }
  });

  main().querySelectorAll('[data-open-booking]').forEach((btn) => {
    btn.addEventListener('click', (event) => {
      event.preventDefault();
      openBooking(btn.getAttribute('data-open-booking'));
    });
  });
}

/* ------------------------------ settings ------------------------------ */

async function renderSettings() {
  loading();
  const { settings } = await api('/api/admin/settings');
  state.settings = settings;

  main().innerHTML = `
    <div class="admin-head"><h1>Website settings</h1></div>
    <form data-settings-form class="stack">
      <section class="card card--flat">
        <h3 style="font-size:1rem">Business</h3>
        <div class="form-grid form-grid--2 mt-2">
          <div class="field span-2"><label for="s-name">Business name</label><input id="s-name" name="businessName" maxlength="120" value="${esc(
            settings.businessName,
          )}"></div>
          <div class="field span-2"><label for="s-tagline">Tagline</label><input id="s-tagline" name="tagline" maxlength="240" value="${esc(
            settings.tagline,
          )}"></div>
          <div class="field"><label for="s-phone">Primary phone</label><input id="s-phone" name="phonePrimary" maxlength="20" value="${esc(
            settings.phonePrimary,
          )}"></div>
          <div class="field"><label for="s-phone2">Secondary phone</label><input id="s-phone2" name="phoneSecondary" maxlength="20" value="${esc(
            settings.phoneSecondary || '',
          )}"></div>
          <div class="field"><label for="s-phone-card">Number printed on the menu card</label><input id="s-phone-card" name="phoneCard" maxlength="20" value="${esc(
            settings.phoneCard || '',
          )}"></div>
          <div class="field"><label for="s-whatsapp">WhatsApp number (with country code)</label><input id="s-whatsapp" name="whatsapp" maxlength="15" value="${esc(
            settings.whatsapp || '',
          )}"></div>
          <div class="field"><label for="s-email">Contact email</label><input id="s-email" name="email" type="email" value="${esc(
            settings.email || '',
          )}"></div>
          <div class="field span-2"><label for="s-areas">Service areas (comma separated)</label><input id="s-areas" name="areas" value="${esc(
            (settings.serviceAreas || []).join(', '),
          )}"></div>
          <div class="field span-2"><label for="s-announcement">Announcement bar (leave empty to hide)</label><input id="s-announcement" name="announcement" maxlength="200" value="${esc(
            settings.announcement || '',
          )}"></div>
        </div>
      </section>

      <section class="card card--flat">
        <h3 style="font-size:1rem">Payments</h3>
        <p class="small muted">These details are shown to customers after they accept a quotation. Never enter your UPI PIN, OTP, password or net-banking credentials here.</p>
        <div class="form-grid form-grid--2 mt-2">
          <div class="field"><label for="s-advance">Advance percentage</label><input id="s-advance" name="advancePercent" type="number" min="0" max="100" value="${esc(
            settings.advancePercent,
          )}"></div>
          <div class="field"><label for="s-upi">UPI ID</label><input id="s-upi" name="upiId" maxlength="80" value="${esc(
            settings.upiId || '',
          )}"></div>
          <div class="field span-2"><label for="s-instructions">Payment instructions</label><textarea id="s-instructions" name="paymentInstructions" maxlength="1200">${esc(
            settings.paymentInstructions || '',
          )}</textarea></div>
          <div class="field"><label for="s-bank-name">Bank name</label><input id="s-bank-name" name="bankName" value="${esc(
            settings.bank?.bankName || '',
          )}"></div>
          <div class="field"><label for="s-bank-acc">Account name</label><input id="s-bank-acc" name="accountName" value="${esc(
            settings.bank?.accountName || '',
          )}"></div>
          <div class="field"><label for="s-bank-num">Account number</label><input id="s-bank-num" name="accountNumber" value="${esc(
            settings.bank?.accountNumber || '',
          )}"></div>
          <div class="field"><label for="s-bank-ifsc">IFSC</label><input id="s-bank-ifsc" name="ifsc" value="${esc(
            settings.bank?.ifsc || '',
          )}"></div>
          <div class="field span-2"><label for="s-bank-branch">Branch</label><input id="s-bank-branch" name="branch" value="${esc(
            settings.bank?.branch || '',
          )}"></div>
        </div>
      </section>

      <section class="card card--flat">
        <h3 style="font-size:1rem">Testimonials</h3>
        <p class="small muted">Only add reviews you actually received. The site shows nothing until you add one — we never invent reviews.</p>
        <div class="field mt-2"><label for="s-testimonials">One per line: Name | Event | Review</label>
          <textarea id="s-testimonials" name="testimonials" rows="4">${esc(
            (settings.testimonials || []).map((t) => `${t.name} | ${t.event || ''} | ${t.text}`).join('\n'),
          )}</textarea>
        </div>
      </section>

      <div class="row"><button class="btn btn--primary" type="submit">Save settings</button></div>
    </form>`;

  main().querySelector('[data-settings-form]').addEventListener('submit', async (event) => {
    event.preventDefault();
    const form = event.currentTarget;
    const btn = form.querySelector('button[type="submit"]');
    btn.disabled = true;
    const testimonials = form.elements.testimonials.value
      .split('\n')
      .map((line) => line.trim())
      .filter(Boolean)
      .map((line) => {
        const [name, event2, ...text] = line.split('|');
        return { name: (name || '').trim(), event: (event2 || '').trim(), text: text.join('|').trim() };
      })
      .filter((t) => t.name && t.text);

    try {
      await api('/api/admin/settings', {
        method: 'PUT',
        body: {
          businessName: form.elements.businessName.value.trim(),
          tagline: form.elements.tagline.value.trim(),
          phonePrimary: form.elements.phonePrimary.value.trim(),
          phoneSecondary: form.elements.phoneSecondary.value.trim(),
          phoneCard: form.elements.phoneCard.value.trim(),
          whatsapp: form.elements.whatsapp.value.trim(),
          email: form.elements.email.value.trim(),
          serviceAreas: form.elements.areas.value
            .split(',')
            .map((v) => v.trim())
            .filter(Boolean),
          announcement: form.elements.announcement.value.trim(),
          advancePercent: Number(form.elements.advancePercent.value || 50),
          upiId: form.elements.upiId.value.trim(),
          paymentInstructions: form.elements.paymentInstructions.value.trim(),
          bank: {
            bankName: form.elements.bankName.value.trim(),
            accountName: form.elements.accountName.value.trim(),
            accountNumber: form.elements.accountNumber.value.trim(),
            ifsc: form.elements.ifsc.value.trim(),
            branch: form.elements.branch.value.trim(),
          },
          testimonials,
        },
      });
      toast('Settings saved', 'ok');
    } catch (err) {
      toast(err.message, 'bad');
    } finally {
      btn.disabled = false;
    }
  });
}

/* ------------------------------ reports ------------------------------ */

async function renderReports(from = '', to = '') {
  loading();
  const query = new URLSearchParams();
  if (from) query.set('from', from);
  if (to) query.set('to', to);
  const data = await api(`/api/admin/reports?${query.toString()}`);

  main().innerHTML = `
    <div class="admin-head">
      <h1>Reports</h1>
      <a class="btn btn--quiet btn--sm" href="/api/admin/reports/export">Export all bookings (CSV)</a>
    </div>
    <div class="card card--flat mb-2">
      <div class="inline-form">
        <div class="field"><label for="r-from">Event date from</label><input id="r-from" type="date" value="${esc(from)}"></div>
        <div class="field"><label for="r-to">to</label><input id="r-to" type="date" value="${esc(to)}"></div>
        <button class="btn btn--primary btn--sm" type="button" data-run-report>Run</button>
      </div>
    </div>
    <div class="grid grid--4">
      <div class="stat"><div class="stat__label">Bookings</div><div class="stat__value">${data.totals.bookings}</div></div>
      <div class="stat"><div class="stat__label">Guests served</div><div class="stat__value">${data.totals.guests}</div></div>
      <div class="stat"><div class="stat__label">Quoted value</div><div class="stat__value">${money(data.totals.quotedValue)}</div></div>
      <div class="stat"><div class="stat__label">Advance verified</div><div class="stat__value">${money(data.totals.advanceVerified)}</div></div>
    </div>
    <div class="grid grid--2 mt-3">
      <section class="card card--flat">
        <h3 style="font-size:1rem">By month</h3>
        <div class="table-wrap mt-2"><table class="data"><thead><tr><th>Month</th><th>Bookings</th><th>Quoted</th></tr></thead>
          <tbody>${
            data.byMonth.length
              ? data.byMonth
                  .map(
                    (row) =>
                      `<tr><td>${esc(row.month)}</td><td>${esc(row.bookings)}</td><td>${money(row.quoted)}</td></tr>`,
                  )
                  .join('')
              : '<tr><td colspan="3" class="muted center">No data</td></tr>'
          }</tbody></table></div>
      </section>
      <section class="card card--flat">
        <h3 style="font-size:1rem">Most requested dishes</h3>
        <div class="table-wrap mt-2"><table class="data"><thead><tr><th>Dish</th><th>Portions requested</th></tr></thead>
          <tbody>${
            data.topDishes.length
              ? data.topDishes.map((d) => `<tr><td>${esc(d.name)}</td><td>${esc(d.qty)}</td></tr>`).join('')
              : '<tr><td colspan="2" class="muted center">No data</td></tr>'
          }</tbody></table></div>
      </section>
    </div>
    <section class="card card--flat mt-3">
      <h3 style="font-size:1rem">By status</h3>
      <div class="chip-row mt-2">${Object.entries(data.byStatus)
        .map(([status, count]) => `<span class="tag">${esc(STATUS_LABELS[status] || status)}: ${esc(count)}</span>`)
        .join('')}</div>
    </section>`;

  main().querySelector('[data-run-report]').addEventListener('click', () => {
    renderReports(main().querySelector('#r-from').value, main().querySelector('#r-to').value);
  });
}

/* ------------------------------ router ------------------------------ */

async function renderSection() {
  try {
    switch (state.section) {
      case 'overview':
        await renderOverview();
        break;
      case 'bookings':
        await renderBookings();
        break;
      case 'quotations':
        await renderQuotations();
        break;
      case 'payments':
        await renderPayments();
        break;
      case 'customers':
        await renderCustomers();
        break;
      case 'menu':
        await renderMenu();
        break;
      case 'gallery':
        await renderGalleryAdmin();
        break;
      case 'notifications':
        await renderNotifications();
        break;
      case 'settings':
        await renderSettings();
        break;
      case 'reports':
        await renderReports();
        break;
      default:
        await renderOverview();
    }
  } catch (err) {
    main().innerHTML = `<div class="alert alert--bad">${esc(err.message)}</div>`;
    if (err.status === 401) window.location.href = '/login.html?next=%2Fadmin.html';
    if (err.status === 403) {
      main().innerHTML = `<div class="alert alert--bad">This account is not an owner account. <a href="/login.html?next=%2Fadmin.html">Sign in as the owner</a>.</div>`;
    }
  }
}

async function boot() {
  await initSite();
  let user = null;
  try {
    user = (await api('/api/auth/me')).user;
  } catch {
    user = null;
  }
  if (!user) {
    window.location.href = '/login.html?next=%2Fadmin.html';
    return;
  }
  if (user.role !== 'owner') {
    document.querySelector('#admin-main').innerHTML =
      '<div class="alert alert--bad">This area is for the owner only. <a href="/login.html?next=%2Fadmin.html">Sign in as the owner</a>.</div>';
    return;
  }
  state.user = user;
  document.querySelectorAll('[data-bind="userName"]').forEach((el) => {
    el.textContent = user.name;
  });
  document.querySelector('[data-logout]')?.addEventListener('click', async () => {
    try {
      await api('/api/auth/logout', { method: 'POST' });
    } catch {
      /* ignore */
    }
    window.location.href = '/';
  });

  renderNav();
  await refreshCounts();
  await renderSection();
}

boot();
