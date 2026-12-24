import { id, nowISO, clean } from './util.mjs';
import { env } from './env.mjs';

/**
 * Notifications are always recorded in the database so the owner sees them in
 * the dashboard and customers see them in their portal.
 *
 * Email is sent only when RESEND_API_KEY is configured (Resend has a free
 * tier). Without a key, notifications are still stored and the UI offers
 * WhatsApp click-to-chat links, which are free but require the user to press
 * send themselves. No automated WhatsApp API is used or claimed.
 */
export async function notify(s, data) {
  const record = {
    id: id('ntf_'),
    type: data.type || 'general',
    title: clean(data.title, 140),
    body: clean(data.body, 900),
    audience: data.audience || 'owner', // 'owner' | 'customer'
    customerId: data.customerId || null,
    bookingId: data.bookingId || null,
    read: false,
    createdAt: nowISO(),
    email: { attempted: false, sent: false, skipped: true, reason: 'not_configured' },
  };

  if (data.emailTo && env('RESEND_API_KEY')) {
    record.email.attempted = true;
    record.email.skipped = false;
    try {
      const res = await fetch('https://api.resend.com/emails', {
        method: 'POST',
        headers: {
          authorization: `Bearer ${env('RESEND_API_KEY')}`,
          'content-type': 'application/json',
        },
        body: JSON.stringify({
          from: env('NOTIFY_FROM_EMAIL') || 'bookings@example.com',
          to: [data.emailTo],
          subject: record.title,
          text: record.body,
        }),
      });
      record.email.sent = res.ok;
      if (!res.ok) record.email.reason = `provider_${res.status}`;
    } catch (err) {
      record.email.sent = false;
      record.email.reason = 'network_error';
    }
  }

  await s.setJSON(`notif/${record.id}`, record);
  return record;
}

export function ownerEmail() {
  return env('OWNER_NOTIFY_EMAIL') || env('OWNER_EMAIL') || '';
}

export function whatsappLink(number, message) {
  const digits = String(number || '').replace(/[^\d]/g, '');
  if (!digits) return '';
  return `https://wa.me/${digits}?text=${encodeURIComponent(message || '')}`;
}
