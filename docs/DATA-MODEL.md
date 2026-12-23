# Data model

This build stores everything in **Netlify Blobs** — two stores, JSON documents keyed by type. It is
not a relational database, so there are no joins; the API composes documents where needed.

If you ever move to Postgres/Supabase, `docs/schema.sql` contains an equivalent relational schema
that this code's shapes map onto one-to-one. Nothing in this build reads it.

---

## Stores

| Store | Contents |
| --- | --- |
| `rmc-data` | All JSON documents: users, sessions, menu, bookings, settings, gallery, notifications, rate-limit counters |
| `rmc-uploads` | Binary images. `img/…` = public (menu, gallery), `proof/…` = private payment proofs |

Reads and writes use **strong consistency**, because a session or a menu edit is read back
immediately after it is written.

---

## Keys in `rmc-data`

| Key | Shape | Notes |
| --- | --- | --- |
| `menu` | `{ categories[], dishes[], publishedAt, publishedBy }` | **Live** menu — what customers see |
| `menu_draft` | same shape | Owner's working copy; `POST /api/admin/menu/publish` copies draft → live |
| `settings` | see below | Single document |
| `user/<userId>` | `{ id, email, name, mobile, role, passwordHash, createdAt, updatedAt }` | `role` is `owner` or `customer`; password is `scrypt$salt$hash` |
| `useremail/<sha256(email)>` | `{ id }` | Email → user index (the email itself is never used as a key) |
| `session/<sha256(token)>` | `{ userId, role, createdAt, expiresAt }` | Raw token lives only in the cookie |
| `booking/<bookingId>` | see below | One document per booking, including quotation, payments and timeline |
| `gallery/<itemId>` | `{ id, title, caption, category, imageKey, order, createdAt }` | `category` ∈ food, events, breakfast, lunch, dinner, decoration |
| `notif/<notificationId>` | `{ id, type, title, body, audience, customerId, bookingId, read, createdAt, email{} }` | `audience` is `owner` or `customer` |
| `authfail/<sha256(ip:email)>` | `{ count, start }` | Login throttle window |
| `ratelimit/<bucket>/<sha256(key)>` | `{ start, count }` | Best-effort fixed-window counters |

### `settings`

```js
{
  businessName, tagline,
  phonePrimary, phoneSecondary, whatsapp, email,
  serviceAreas: [String],
  advancePercent: Number,            // default 50
  upiId, bank: { accountName, accountNumber, ifsc, bankName, branch },
  paymentInstructions: String,
  announcement: String,              // empty = announcement bar hidden
  testimonials: [{ name, event, text }],   // owner-entered only
  updatedAt
}
```

Only a public subset is exposed at `GET /api/settings`: no bank account number is hidden, because the
owner explicitly publishes it for customers to pay — but nothing secret (no keys, no hashes) is ever
included.

### `booking/<id>`

```js
{
  id, ref,                            // ref = RMC-YYMMDD-XXXX
  customerId | null,                  // set when booked while signed in
  name, mobile, email,
  eventDate, eventType, location, guests,
  items: [{ dishId, name, categoryId, qty, unitPrice|null, quotationOnly }],
  itemsTotal, hasQuotationOnly,
  specialRequirements, message,
  status,                             // new | under_review | quoted | quote_accepted |
                                      // quote_declined | confirmed | completed | cancelled
  quote: {
    perPlate, guests, extras[{label,amount}], discounts[{label,amount}],
    subtotal, extrasTotal, discountsTotal, total,
    notes, validUntil, advancePercent,
    status,                           // draft | sent | accepted | rejected
    sentAt, respondedAt, createdBy, updatedAt
  } | null,
  advance: {
    amount, percent, verifiedTotal,
    payments: [{ id, utr, note, proofKey, amount, status, submittedAt, submittedBy,
                 verifiedAt, verifiedBy, verificationNotes }]
  } | null,
  paymentStatus,                      // not_due | due | pending_verification |
                                      // partially_received | advance_received
  timeline: [{ at, event, by }],
  createdAt, updatedAt
}
```

**Money maths** (all server-side, never trusted from the browser):

```
subtotal        = perPlate × guests
total           = max(0, subtotal + Σextras − Σdiscounts)
advance.amount  = round(total × advancePercent / 100)
verifiedTotal   = Σ payments where status = 'verified'
paymentStatus   = advance_received  when verifiedTotal ≥ advance.amount
                = partially_received when 0 < verifiedTotal < advance.amount
```

---

## Access rules

Enforced in `netlify/functions/api.mjs` on every request — not by hiding things in the page.

| Data | Public | Customer (own) | Customer (other) | Owner |
| --- | --- | --- | --- | --- |
| Live menu, settings, gallery | read | read | read | read |
| Draft menu | — | — | — | read/write |
| Bookings | create only | read own, respond to own quote, submit own payment | — | read all, update status, quote, verify |
| Payment proofs (`proof/…`) | — | read own upload | — | read all |
| Menu/gallery images (`img/…`) | read | read | read | upload/delete |
| Users | — | own profile | — | aggregate view only |
| Reports / CSV | — | — | — | read |

Bookings are matched to a customer by `booking.customerId` **or** by a matching email on the
signed-in account, so a guest booking can be claimed by registering with the same email.

---

## Retention

Nothing expires automatically. Sessions expire (default 7 days) and are deleted on logout; rate-limit
keys are overwritten as windows roll. Bookings, payments and notifications are kept until the owner
deletes them — see the privacy policy for the customer-facing statement.
