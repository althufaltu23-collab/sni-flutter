import { api, esc, money, fmtDate, fmtDateTime, STATUS_LABELS, PAYMENT_LABELS, toast } from './api.js';
import { initSite } from './site.js';

let settings = null;

function statusPill(status) {
  return `<span class="status-pill status-pill--${esc(status)}">${esc(STATUS_LABELS[status] || status)}</span>`;
}

function itemsList(items) {
  if (!items || !items.length) return '<p class="small muted">No specific dishes selected — we will propose a menu.</p>';
  return `<ul class="small" style="margin:6px 0 0;padding-left:18px">${items
    .map(
      (item) =>
        `<li>${esc(item.name)} × ${esc(item.qty)}${
          typeof item.unitPrice === 'number' ? ` <span class="muted">(${money(item.unitPrice)}/plate)</span>` : ''
        }</li>`,
    )
    .join('')}</ul>`;
}

function quotePanel(booking) {
  const quote = booking.quote;
  if (!quote) {
    return `<div class="alert alert--warn" style="margin:14px 0 0">We are preparing your quotation. You will see it here as soon as it is ready.</div>`;
  }
  const lines = `
    <div class="kv">
      <div><dt>Per plate</dt><dd>${money(quote.perPlate)}</dd></div>
      <div><dt>Guests</dt><dd>${esc(quote.guests)}</dd></div>
      <div><dt>Subtotal</dt><dd>${money(quote.subtotal)}</dd></div>
      <div><dt>Extras</dt><dd>${money(quote.extrasTotal)}</dd></div>
      <div><dt>Discounts</dt><dd>− ${money(quote.discountsTotal)}</dd></div>
      <div><dt>Total</dt><dd><strong>${money(quote.total)}</strong></dd></div>
      ${quote.validUntil ? `<div><dt>Valid until</dt><dd>${esc(fmtDate(quote.validUntil))}</dd></div>` : ''}
    </div>
    ${quote.notes ? `<p class="small">${esc(quote.notes)}</p>` : ''}
    ${
      quote.extras && quote.extras.length
        ? `<p class="small muted">Extras: ${quote.extras.map((e) => `${esc(e.label)} (${money(e.amount)})`).join(', ')}</p>`
        : ''
    }
    ${
      quote.discounts && quote.discounts.length
        ? `<p class="small muted">Discounts: ${quote.discounts
            .map((d) => `${esc(d.label)} (${money(d.amount)})`)
            .join(', ')}</p>`
        : ''
    }`;

  if (quote.status === 'sent') {
    return `
      <div class="card card--flat" style="margin-top:14px;background:#fdf9f2">
        <p class="eyebrow">Quotation awaiting your response</p>
        ${lines}
        <div class="row mt-2">
          <button class="btn btn--primary btn--sm" type="button" data-accept="${esc(booking.id)}">Accept quotation</button>
          <button class="btn btn--quiet btn--sm" type="button" data-decline="${esc(booking.id)}">Decline</button>
        </div>
      </div>`;
  }
  if (quote.status === 'accepted') {
    return `
      <div class="card card--flat" style="margin-top:14px;background:#f2f8f4">
        <p class="eyebrow">Quotation accepted</p>
        ${lines}
      </div>`;
  }
  if (quote.status === 'rejected') {
    return `<div class="card card--flat" style="margin-top:14px"><p class="eyebrow">Quotation declined</p>${lines}</div>`;
  }
  return `<div class="card card--flat" style="margin-top:14px"><p class="eyebrow">Quotation (not yet sent)</p>${lines}</div>`;
}

function paymentPanel(booking) {
  if (!booking.quote || booking.quote.status !== 'accepted') return '';
  const advance = booking.advance || { amount: 0, payments: [] };
  const payments = advance.payments || [];
  const verified = payments.filter((p) => p.status === 'verified').reduce((sum, p) => sum + (p.amount || 0), 0);

  const paymentRows = payments
    .map(
      (p) => `
      <tr>
        <td class="mono">${esc(p.utr)}</td>
        <td>${money(p.amount)}</td>
        <td>${esc(fmtDateTime(p.submittedAt))}</td>
        <td><span class="status-pill status-pill--${p.status === 'verified' ? 'confirmed' : p.status === 'rejected' ? 'cancelled' : 'quoted'}">${esc(
          p.status,
        )}</span></td>
      </tr>`,
    )
    .join('');

  return `
    <div class="divider"></div>
    <h4 class="mt-0">Advance payment</h4>
    <div class="kv">
      <div><dt>Advance due</dt><dd><strong>${money(advance.amount)}</strong> (${esc(advance.percent || 50)}% of quotation)</dd></div>
      <div><dt>Verified so far</dt><dd>${money(verified)}</dd></div>
      <div><dt>Status</dt><dd>${esc(PAYMENT_LABELS[booking.paymentStatus] || booking.paymentStatus || '')}</dd></div>
    </div>
    <div class="alert alert--warn">
      <strong>Pay only to the owner's confirmed details.</strong>
      <div class="small mt-2">${esc(settings?.paymentInstructions || '')}</div>
      ${settings?.upiId ? `<div class="small mt-2">UPI ID: <strong>${esc(settings.upiId)}</strong></div>` : ''}
      ${
        settings?.bank && settings.bank.accountNumber
          ? `<div class="small mt-2">Bank: ${esc(settings.bank.bankName || '')} · A/c ${esc(
              settings.bank.accountNumber,
            )} · IFSC ${esc(settings.bank.ifsc || '')} · ${esc(settings.bank.accountName || '')}</div>`
          : ''
      }
    </div>
    <form data-payment-form="${esc(booking.id)}" class="form-grid form-grid--2">
      <div class="field" data-field="utr">
        <label for="utr-${esc(booking.id)}">UTR / transaction reference</label>
        <input id="utr-${esc(booking.id)}" name="utr" required minlength="6" maxlength="60" autocomplete="off" placeholder="e.g. 425117894321">
        <span class="error"></span>
      </div>
      <div class="field" data-field="note">
        <label for="note-${esc(booking.id)}">Note (optional)</label>
        <input id="note-${esc(booking.id)}" name="note" maxlength="300" placeholder="Paid from HDFC, 14 Feb">
        <span class="error"></span>
      </div>
      <div class="field span-2" data-field="proof">
        <label for="proof-${esc(booking.id)}">Payment proof (optional, image up to 4 MB)</label>
        <input id="proof-${esc(booking.id)}" name="proof" type="file" accept="image/jpeg,image/png,image/webp">
        <span class="error"></span>
      </div>
      <div class="span-2">
        <button class="btn btn--primary btn--sm" type="submit">Submit payment reference</button>
      </div>
    </form>
    ${
      payments.length
        ? `<div class="table-wrap mt-2"><table class="data"><thead><tr><th>Reference</th><th>Amount</th><th>Submitted</th><th>Status</th></tr></thead><tbody>${paymentRows}</tbody></table></div>`
        : ''
    }`;
}

function bookingCard(booking) {
  return `
    <article class="booking-card">
      <div class="booking-card__head">
        <div>
          <h3>${esc(booking.eventType)} · ${esc(fmtDate(booking.eventDate))}</h3>
          <div class="small muted mono">${esc(booking.ref)}</div>
        </div>
        ${statusPill(booking.status)}
      </div>
      <div class="kv">
        <div><dt>Guests</dt><dd>${esc(booking.guests)}</dd></div>
        <div><dt>Location</dt><dd>${esc(booking.location)}</dd></div>
        <div><dt>Requested</dt><dd>${esc(fmtDate(booking.createdAt))}</dd></div>
        <div><dt>Payment</dt><dd>${esc(PAYMENT_LABELS[booking.paymentStatus] || booking.paymentStatus || '—')}</dd></div>
      </div>
      <details>
        <summary class="small" style="cursor:pointer">Selected dishes (${(booking.items || []).length})</summary>
        ${itemsList(booking.items)}
      </details>
      ${booking.specialRequirements ? `<p class="small muted">Special requirements: ${esc(booking.specialRequirements)}</p>` : ''}
      ${quotePanel(booking)}
      ${paymentPanel(booking)}
      ${
        booking.timeline && booking.timeline.length
          ? `<details class="mt-2"><summary class="small" style="cursor:pointer">Booking activity</summary>
             <ul class="timeline">${booking.timeline
               .slice()
               .reverse()
               .map((t) => `<li><strong>${esc(t.event)}</strong><br><span>${esc(fmtDateTime(t.at))}</span></li>`)
               .join('')}</ul></details>`
          : ''
      }
    </article>`;
}

async function loadBookings() {
  const host = document.querySelector('[data-bookings]');
  if (!host) return;
  host.innerHTML = '<div class="skeleton" style="height:120px"></div>';
  try {
    const { bookings } = await api('/api/me/bookings');
    if (!bookings.length) {
      host.innerHTML = `
        <div class="card center">
          <h3>No bookings yet</h3>
          <p class="muted">Choose dishes from the menu and send a catering request — it takes a minute.</p>
          <a class="btn btn--primary" href="/menu.html">Browse the menu</a>
        </div>`;
      return;
    }
    host.innerHTML = bookings.map(bookingCard).join('');
    bindBookingActions(host);
  } catch (err) {
    host.innerHTML = `<div class="alert alert--bad">${esc(err.message)}</div>`;
  }
}

function bindBookingActions(host) {
  host.querySelectorAll('[data-accept]').forEach((btn) => {
    btn.addEventListener('click', () => respond(btn.getAttribute('data-accept'), 'accept'));
  });
  host.querySelectorAll('[data-decline]').forEach((btn) => {
    btn.addEventListener('click', () => respond(btn.getAttribute('data-decline'), 'reject'));
  });
  host.querySelectorAll('[data-payment-form]').forEach((form) => {
    form.addEventListener('submit', async (event) => {
      event.preventDefault();
      const bookingId = form.getAttribute('data-payment-form');
      const submit = form.querySelector('button[type="submit"]');
      const errorBox = form.querySelector('.error');
      submit.disabled = true;
      submit.textContent = 'Submitting…';
      try {
        let proofKey = '';
        const file = form.elements.proof.files[0];
        if (file) {
          if (file.size > 4 * 1024 * 1024) throw new Error('The proof image must be 4 MB or smaller.');
          const fd = new FormData();
          fd.append('file', file);
          const uploaded = await api('/api/uploads?purpose=proof', { method: 'POST', form: fd });
          proofKey = uploaded.key;
        }
        await api(`/api/me/bookings/${bookingId}/payments`, {
          method: 'POST',
          body: { utr: form.elements.utr.value.trim(), note: form.elements.note.value.trim(), proofKey },
        });
        toast('Payment reference submitted for verification', 'ok');
        await loadBookings();
      } catch (err) {
        if (errorBox) errorBox.textContent = err.message;
        toast(err.message, 'bad');
        submit.disabled = false;
        submit.textContent = 'Submit payment reference';
      }
    });
  });
}

async function respond(bookingId, action) {
  if (action === 'reject' && !window.confirm('Decline this quotation? You can contact us any time to renegotiate.')) return;
  try {
    await api(`/api/me/bookings/${bookingId}/quote`, { method: 'POST', body: { action } });
    toast(action === 'accept' ? 'Quotation accepted — advance payment details are below' : 'Quotation declined', 'ok');
    await loadBookings();
  } catch (err) {
    toast(err.message, 'bad');
  }
}

async function main() {
  await initSite();
  settings = window.RMC_SETTINGS || null;

  let user = null;
  try {
    user = (await api('/api/auth/me')).user;
  } catch {
    user = null;
  }

  const gate = document.querySelector('[data-auth-gate]');
  const content = document.querySelector('[data-portal-content]');

  if (!user) {
    if (gate) gate.hidden = false;
    if (content) content.hidden = true;
    return;
  }

  if (gate) gate.hidden = true;
  if (content) content.hidden = false;

  document.querySelectorAll('[data-bind="userName"]').forEach((el) => {
    el.textContent = user.name;
  });
  document.querySelectorAll('[data-bind="userEmail"]').forEach((el) => {
    el.textContent = user.email;
  });

  const logout = document.querySelector('[data-logout]');
  if (logout) {
    logout.addEventListener('click', async () => {
      try {
        await api('/api/auth/logout', { method: 'POST' });
      } catch {
        /* ignore */
      }
      window.location.href = '/';
    });
  }

  await loadBookings();
}

main();
