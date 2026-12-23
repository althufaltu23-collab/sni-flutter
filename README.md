# Ranjith Modi Catering & Food Service — website

A complete catering website for a Bengaluru catering business: public menu, dish selection,
booking requests, quotations, manual advance-payment verification, a private customer portal and
an owner dashboard that manages everything without touching code.

Built with plain HTML/CSS/JavaScript and **one** Netlify Function. Data lives in **Netlify Blobs**,
which is part of the Netlify platform — there is no separate database account to create, no API key
to paste, and nothing to provision.

```
Business:   Ranjith Modi Catering & Food Service
Service:    Bengaluru, Karnataka, India
Phone:      9620795869 (secondary: 8002349639)
```

---

## What works

**Customers**
- Browse 41 sample dishes in 12 categories, search by name, filter by category
- Every dish shows an illustration for its category until the owner uploads a real photo
- Add dishes to a selection; the cart shows each dish in full — image, veg/non-veg label,
  description, per-plate price, quantity controls, line total and remove — with a running subtotal
- Send a booking request (name, mobile, optional email, date, event type, venue, guests, dishes, notes)
- Get a booking reference immediately (`RMC-YYMMDD-XXXX`)
- Track a booking with reference + mobile, no account needed
- Sign in to a private portal: see quotations, accept or decline them, see the advance amount,
  pay to the owner's confirmed bank/UPI details, submit the UTR and optional proof, watch verification status

**Owner** (single dashboard, all sections implemented)
- Overview: booking counts, quoted value, verified advances, upcoming events, latest notifications
- Bookings: filter by status, search, open a booking, change status, add internal notes
- Quotations: per-plate rate, guest count, extras, discounts, notes, validity, advance %, send to customer
- Advance payments: review submitted UTRs and proofs, verify or reject with notes (only the owner can)
- Customers: aggregated from bookings, flagged when the customer has a portal account
- Menu management: add/edit/delete dishes, upload photos, prices or "quotation only", veg/non-veg labels,
  availability, featured flag, reorder categories and dishes, **bulk import** (paste a whole menu as
  `Category | Dish | Price | Diet | Description` lines), **preview draft**, **publish**
- Gallery: upload photos by category, delete
- Notifications: every event is stored; email is optional (Resend), WhatsApp is a free click-to-chat link
- Website settings: business details, service areas, announcement bar, UPI/bank details, testimonials
- Reports: date-range totals, by month, by status, most-requested dishes, CSV export

**SEO**
- Per-page titles, meta descriptions, canonical URLs, Open Graph + Twitter cards
- `sitemap.xml`, `robots.txt`, `LocalBusiness`/`FoodEstablishment` structured data, Bengaluru service area
- Mobile-first responsive layout, no external fonts or frameworks, one CSS file, small JS modules

---

## Project structure

```
.
├── netlify.toml                 Netlify config: publish dir, functions, /api/* routing, security headers
├── package.json                 One dependency (@netlify/blobs); jsdom is dev-only for tests
├── .env.example                 Every environment variable, with no real values
├── public/                      Everything Netlify serves
│   ├── index.html               Home
│   ├── menu.html                Menu, search, filters, cart
│   ├── booking.html             Booking request form
│   ├── gallery.html             Gallery
│   ├── about.html contact.html faq.html privacy.html terms.html
│   ├── login.html portal.html track.html 404.html
│   ├── admin.html               Owner dashboard shell
│   ├── robots.txt sitemap.xml
│   └── assets/
│       ├── css/styles.css       Design system + all page styles
│       ├── js/api.js            fetch wrapper, escaping, formatting, toasts
│       ├── js/site.js           header/footer binding, cart, drawer, reveal animations
│       ├── js/menu.js booking.js auth.js portal.js admin.js gallery.js track.js page.js
│       └── img/                 favicon.svg, og-image.png, dishes/*.svg (12 category illustrations)
├── netlify/functions/
│   ├── api.mjs                  The whole API: routing, auth, validation, business rules
│   └── _lib/
│       ├── store.mjs            Netlify Blobs adapter (+ filesystem adapter for local tests)
│       ├── auth.mjs             scrypt hashing, sessions, owner bootstrap, login throttling
│       ├── util.mjs             JSON helpers, validation, rate limiting, origin checks
│       ├── notify.mjs           Notification records, optional email, WhatsApp links
│       └── seed.mjs             Default categories, placeholder dishes, default settings
├── tools/
│   ├── layout.html              Shared <head>, header, footer
│   ├── pages/*.html             Page bodies (no chrome)
│   ├── build_pages.py           Assembles public/*.html + sitemap + robots
│   └── make_dish_art.py         Generates the category illustrations in public/assets/img/dishes
├── tests/
│   ├── e2e.mjs                  134 API assertions
│   ├── frontend.mjs             77 DOM/render assertions
│   └── static.mjs               25 link / SEO / secret checks
└── docs/
    ├── DEPLOYMENT.md            Step-by-step deployment, domain, Google, email
    ├── TESTING.md               What was tested, how, and what was not
    ├── DATA-MODEL.md            Entities, keys, access rules
    └── schema.sql               Optional Postgres equivalent (not used by this build)
```

---

## Run it locally

```bash
npm install
cp .env.example .env          # then edit OWNER_EMAIL / OWNER_PASSWORD
npm test                      # API + frontend suites, no network needed
npx netlify dev               # http://localhost:8888 with functions and Blobs emulation
```

Without `netlify dev`, the API still works: when it is not running on Netlify it writes to
`.local-data/` instead of Blobs, so you can run `node` scripts against it directly (that is exactly
what the test suites do).

### Owner login

The owner account is created on the **first successful login** using `OWNER_EMAIL` and
`OWNER_PASSWORD` from the environment. The password is stored only as a scrypt hash. To change the
password later, change the environment variable and sign in again with the new value.

Customer accounts are created by customers themselves from `/login.html`.

---

## Editing content

Most content is edited in the dashboard, not in code:

| Content | Where |
| --- | --- |
| Dishes, prices, photos, categories, order | Admin → Menu management (then **Publish**) |
| Gallery photos | Admin → Gallery |
| Phone numbers, service areas, announcement, UPI/bank details, testimonials | Admin → Website settings |
| About / FAQ / policy text | `tools/pages/*.html`, then `python3 tools/build_pages.py` |

After editing a page body, re-run the generator so `public/*.html` matches. The generated files are
committed, so Netlify needs no build step.

---

## What is intentionally empty

The brief was explicit that the business's real prices, ingredients, allergen information,
photographs and reviews must not be invented. So:

- **Dishes** are placeholder names with `placeholder: true`, no prices (all "price on quotation"),
  no descriptions, no ingredients, no allergen claims. Replace them in the dashboard.
- **Testimonials** start empty and the home page hides the section until the owner adds real ones.
- **Gallery** starts empty and shows an honest "photos coming soon" state. No stock images are used.
- **Dish images** are hand-drawn SVG illustrations (one per category, generated by
  `tools/make_dish_art.py`). They are drawings, not photographs of this kitchen, and each dish
  switches to the real photo the moment the owner uploads one.
- **Street address** is not published anywhere (none was supplied). Only "Bengaluru, Karnataka" is used.
- **Payment details** (UPI ID, bank account) are empty until the owner fills them in.

---

## Security notes

- Passwords: scrypt with a per-user salt, verified with `timingSafeEqual`.
- Sessions: 256-bit random tokens, stored as SHA-256 hashes, delivered in `HttpOnly; Secure; SameSite=Lax` cookies with expiry.
- Authorisation: every owner route re-checks the session role on the server; customers can only reach their own bookings.
- Writes reject cross-origin `Origin` headers; login, registration, booking, payment and upload endpoints are rate limited.
- Uploads: 4 MB cap, JPEG/PNG/WebP only, validated by magic bytes, served from a random key.
- Payment proofs are stored under a private key prefix and served only to the owner or the customer who uploaded them.
- No secret is ever sent to the browser. The service-role-style keys that a Supabase build would need do not exist in this design.
- UPI PINs, OTPs, card numbers and bank credentials are never collected, and the site never claims to verify payments automatically.

---

## Licence / handover

All code and content in this package was written for this business. Replace the placeholder menu and
add your own photographs before going live.
