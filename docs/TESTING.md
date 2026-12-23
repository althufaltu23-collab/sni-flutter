# Test report

Two automated suites run the real code — the actual Netlify Function handler and the actual page
modules — against a filesystem store that behaves like Netlify Blobs. No test is marked as passed
unless it was executed; the output below is from the final run in this package.

```bash
npm test           # runs all three suites
```

| Suite | File | Assertions | Result |
| --- | --- | --- | --- |
| API / business logic | `tests/e2e.mjs` | 134 | **134 passed, 0 failed** |
| Frontend rendering | `tests/frontend.mjs` | 77 | **77 passed, 0 failed** |
| Static links, assets, SEO, secrets | `tests/static.mjs` | 25 | **25 passed, 0 failed** |
| **Total** | | **236** | **all passing** |

---

## What the API suite covers (122 assertions)

**Public site**
- `/api/health`, `/api/menu`, `/api/settings`, `/api/gallery` respond and are shaped correctly
- The 12 requested categories are seeded; 41 placeholder dishes exist
- No prices, ingredients or allergen claims are invented (all prices `null`, all ingredients empty)
- Settings never leak the owner password or environment secrets

**Accounts**
- Customer registration (201), duplicate email (409), short password (422), wrong password (401)
- Session cookie is `HttpOnly`; the password hash is never returned
- Owner account is provisioned from environment variables on first login; wrong owner password → 401
- Logout invalidates the session (subsequent call → 401)
- Ten failed logins in a row are throttled (429)

**Access control**
- Anonymous → `/api/admin/overview` = 401; customer → 403
- Customer cannot read the menu draft, change settings, export reports or verify payments
- One customer cannot read another customer's booking (403)
- Cross-origin `POST` (foreign `Origin`) is rejected (403)
- Payment proof images are unreadable anonymously (401) and readable by the owner (200)

**Menu management**
- Create dish (201) → still invisible publicly until **Publish**
- `hasUnpublishedChanges` flips correctly; preview endpoint returns the draft
- Publish → dish appears publicly; edit price/availability → hidden when unavailable after publish
- Delete dish → gone publicly after publish
- Add / rename / delete category; deleting a category that still holds dishes is refused (409)
- Reorder categories changes their order
- Validation: dish needs a name and a valid category

**Bookings**
- Invalid submission → 422 with per-field errors; past date → 422
- Guest booking without an account works; unknown dish ids are ignored
- Booking reference matches `RMC-YYMMDD-XXXX`; WhatsApp click-to-chat link returned
- Admin list, status filter and search by reference work

**Quotations**
- Total maths: 150 guests × ₹450 + ₹5,000 extras − ₹1,500 discount = **₹71,000** (asserted exactly)
- Zero per-plate price is refused (422)
- Customer sees the quotation, accepts it → status `quote_accepted`, advance = **₹35,500** (50%)
- Declining is supported; the customer can only respond to a quotation actually sent

**Advance payments**
- Customer cannot submit a payment before accepting a quotation (403/409)
- UTR shorter than 6 characters → 422
- Submission → `pending_verification`; owner verification → `advance_received` and booking `confirmed`
- Customer sees the verified status; owner notification created for submission and acceptance

**Uploads**
- Owner image upload (201), served publicly with the right content type
- Non-image rejected by magic-byte check (415); oversized files rejected (413 path exists)
- Customer cannot upload public menu images (403) but can upload a payment proof (201)

**Other**
- Booking tracking by reference + mobile works; wrong mobile → 404
- Gallery create → visible publicly → delete
- Settings update reflected publicly; testimonials start empty (no fabricated reviews)
- Reports totals, CSV export header and contents; customer cannot export
- Customers view aggregates bookings and flags portal accounts
- Notifications list, unread count, mark-all-read
- Unknown API route → 404

**Bulk menu import**
- Owner imports several dishes at once → 200, counts reported
- A category name that does not exist is created automatically
- Imported dishes stay in the draft and are invisible publicly until Publish
- Importing the same dish again updates it in place (no duplicate, price changed)
- A dish with no resolvable category is skipped and the reason is reported
- Customers cannot import (403); an empty payload is rejected (422)

## What the frontend suite covers (66 assertions)

Each page is loaded into a real DOM (jsdom), its own ES module is executed against the live API
handler, and the rendered result is asserted.

- **Home**: featured dishes render, phone/WhatsApp bound from settings, testimonials stay hidden with no reviews, cart drawer present
- **Menu**: 41 dish cards, 13 filter chips, "price on quotation" label present, every card shows an illustrated placeholder (`/assets/img/dishes/…`) until a photo is uploaded, category filter narrows to 3 desserts, search for "biryani" returns 2, add-to-selection stores the dish and updates the header count
- **Cart drawer**: each row shows the dish image, name with veg/non-veg badge, description, per-plate price, quantity controls, line total and a remove link; the footer summarises portions and dishes; the drawer markup is intact
- **Booking page**: selection rows carry the same detail (image, quantity controls, line total)
- **Booking**: selection carried over from the cart, event types populated, date minimum set, invalid submit surfaces an error, valid submit shows a confirmation containing a booking reference and clears the cart
- **Gallery**: honest empty state
- **About / FAQ / Privacy / Terms / Contact / 404**: render with no runtime errors and bind the contact number
- **Login**: tab switching between sign-in and create-account
- **Portal (signed out)**: gate shown, bookings hidden
- **Portal (signed in)**: booking card, quotation displayed, accept button, accepting reveals the advance panel with ₹15,000 (50% of a ₹30,000 quote), payment form rendered
- **Admin**: dashboard loads for the owner, 4 stat cards, 10 sections in the nav, menu table lists 41 dishes, dish editor opens/closes and prefills, bookings table renders, booking detail shows the quotation form and the bank-verification warning

Every page assertion also checks for uncaught runtime errors, so a broken selector or a thrown
exception fails the suite rather than being silently ignored.

---

## What the static suite covers (25 assertions)

- No broken internal links, no missing CSS/JS/image assets, every module import resolves
- Every page has a real title, meta description, absolute canonical URL, `lang`, viewport
- Every `<img>` has `alt`; no duplicate element ids; no unreplaced `{{ }}` template placeholders
- Sitemap entries all map to built pages; `robots.txt` links the sitemap and blocks the admin area
- Private pages (login, portal, admin, track, 404) are `noindex`
- No service keys, API secrets or database URLs in client code; `.env` is git-ignored
- No invented street address or fake star ratings in the home page copy

## Bugs found and fixed during testing

These were real defects caught by the suites, not cosmetic changes:

1. **`form.name` shadowed the form's own `name` property.** `form.name.value` returned the form's
   name attribute (a string) instead of the input, so the booking, registration and dish-editor
   forms would throw on submit in a real browser. All form field access now uses `form.elements.*`.
2. **`/api/auth/me` always returned `user: null`.** The dispatcher only resolved the session for
   protected routes, so the portal and dashboard could never learn who was signed in.
3. **The cart drawer lost its panel markup** during the full-detail cart refactor — the frontend suite failed on "drawer markup is intact" before it could ship.
4. **Image and proof URLs 404'd.** Keys contain a slash (`img/…`, `proof/…`) and the router matched
   by segment count; both routes now match a trailing `/*` splat.

---

## Not tested (and why)

These are stated plainly rather than claimed:

- **Real browsers and devices.** No Android/iPhone/tablet/Safari/Firefox run was performed here; the
  sandbox has no browser. Layout is mobile-first CSS with fluid type and no fixed widths, and the DOM
  behaviour is verified in jsdom, but a visual pass on your own phone is still worth doing.
- **The live Netlify runtime.** Tests exercise the same handler code against the filesystem adapter.
  Netlify Blobs itself (strong consistency, real storage) was not exercised from this environment.
- **Email delivery.** No `RESEND_API_KEY` was configured, so only the "not configured" path is
  verified. The notification records themselves are verified.
- **WhatsApp.** Only the generated `https://wa.me/...` link is asserted. Nothing is sent automatically.
- **Lighthouse / Core Web Vitals.** Not measured; the site ships one CSS file, small modules, lazy
  images and no web fonts, but no numeric score is claimed.
- **Google indexing.** Search Console and Business Profile steps are documented in
  `docs/DEPLOYMENT.md`; nothing about rankings is claimed.
- **Payments.** There is no payment gateway by design, so no payment was made or verified against a
  real bank account. Verification is a manual owner action.
