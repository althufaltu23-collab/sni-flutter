# Deployment guide

The project is a static site plus one Netlify Function. There is no build step and no separate
database. Total deployment time: about five minutes once the code is on Netlify.

---

## 1. Set the environment variables first

In Netlify: **Project configuration → Environment variables** (or `npx netlify env:set`).

| Variable | Required | Purpose |
| --- | --- | --- |
| `OWNER_EMAIL` | yes | Owner login email. The owner account is created on first login. |
| `OWNER_PASSWORD` | yes | Owner password, at least 16 characters. Stored only as a scrypt hash. |
| `PUBLIC_WHATSAPP_NUMBER` | no | Default WhatsApp number for click-to-chat links, digits only with country code (e.g. `919620795869`). |
| `SESSION_DAYS` | no | Session lifetime in days (default `7`). |
| `RESEND_API_KEY` | no | Enables email notifications. Without it, notifications are still stored and visible in the dashboard. |
| `NOTIFY_FROM_EMAIL` | no | From address for those emails (must be a verified sender at Resend). |
| `OWNER_NOTIFY_EMAIL` | no | Where owner notifications are emailed. Defaults to `OWNER_EMAIL`. |
| `EXTRA_ALLOWED_ORIGINS` | no | Comma-separated extra origins allowed to POST, e.g. a custom domain during a transition. |

Set them **before** the first deploy so the owner can sign in immediately. Never commit real values;
`.env.example` is the template and `.env` is git-ignored.

---

## 1b. Deploying on Cloudflare Workers instead of Netlify

This project can also run on Cloudflare's free plan, with Cloudflare KV as the store.

1. **Connect the repository** (one time, in the Cloudflare dashboard): Workers & Pages →
   Create → Worker → **Connect to Git** → choose the repository and branch `ranjith-modi-catering`.
2. Build command: `npm run build:worker`. Deploy command: `npx wrangler deploy`.
3. Add the owner password as an encrypted secret (not a plain variable):
   `npx wrangler secret put OWNER_PASSWORD` — or Project → Settings → Variables → Encrypt.
   `OWNER_EMAIL` and `PUBLIC_WHATSAPP_NUMBER` are already in `wrangler.toml`.
4. The KV namespace `RMC_KV` is bound in `wrangler.toml` (id `1952260b21454fcf9348820e6f6bada1`).
5. The site is served at `https://<worker-name>.<your-subdomain>.workers.dev`.

`wrangler.toml` is only used for this route; Netlify ignores it and uses `netlify.toml`.

---

## 2. Deploy the code

### Option A — Netlify CLI (fastest, works from this folder)

```bash
npm install -g netlify-cli      # once
netlify login                   # opens a browser once
netlify link                    # choose the project: ranjith-modi-catering-goio
netlify deploy --prod --dir=public
```

`netlify.toml` already points Netlify at `public/` and `netlify/functions/`, so no extra flags are
needed beyond `--prod`.

### Option B — Drag and drop

Netlify's UI deploys a folder, but functions need the repo. Use Option A or C for a complete deploy.

### Option C — Git continuous deployment (recommended for ongoing work)

1. Push this folder to a GitHub repository (see below).
2. Netlify → **Add new site → Import an existing project → GitHub** → pick the repository.
3. Build command: leave **empty**. Publish directory: `public`. Functions directory: `netlify/functions`.
4. Deploy. Every push to `main` now redeploys automatically.

```bash
git init
git add .
git commit -m "Ranjith Modi Catering website"
git branch -M main
git remote add origin https://github.com/<your-account>/<repo-name>.git
git push -u origin main
```

---

## 3. Make the site publicly viewable

If the project has **team login (SSO) protection** enabled, visitors see a Netlify login wall instead
of the site. Turn it off in **Project configuration → Access & security → Visitor access** (or the
team-level setting that currently applies to all projects).

---

## 4. First-run checklist

1. Open `https://<site>.netlify.app/login.html?next=%2Fadmin.html`.
2. Sign in with `OWNER_EMAIL` / `OWNER_PASSWORD`. The owner account is created at this moment.
3. **Menu management** → replace the sample dishes, set real prices (or leave "quotation only"),
   upload photos → **Publish changes**.
4. **Website settings** → confirm the phone numbers, service areas, announcement, UPI ID and bank
   details (these are shown to customers after they accept a quotation).
5. **Gallery** → upload your own photographs.
6. Send yourself a test booking from `/booking.html`, then quote it, accept it as the customer and
   submit a dummy UTR to walk the whole flow.

---

## 5. Custom domain

1. Netlify → **Domain management → Add a domain** → enter e.g. `ranjithmodicatering.com`.
2. At your registrar, point the domain at Netlify (Netlify DNS, or an `A`/`CNAME` record as shown).
3. Netlify issues the TLS certificate automatically once DNS resolves.
4. Update the absolute URLs: `SITE_URL` in `tools/build_pages.py` (used for canonicals, Open Graph
   URLs and the sitemap), then run `python3 tools/build_pages.py` and redeploy.

---

## 6. Google Search Console

1. Go to search.google.com/search-console → **Add property → URL prefix** → your live URL.
2. Verify with the HTML tag method: paste the meta tag Google gives you into `tools/layout.html`
   inside `<head>`, rebuild the pages, redeploy, then click Verify.
3. **Sitemaps** → submit `https://<your-domain>/sitemap.xml`.
4. Use **URL inspection** on the home page and request indexing.

No ranking is promised or implied — indexing simply makes the site eligible.

---

## 7. Google Business Profile

1. business.google.com → **Add business**.
2. Name exactly as it appears on the site: *Ranjith Modi Catering & Food Service*.
3. Category: *Caterer*. Add Bengaluru as the service area.
4. Add the phone numbers, the website URL and your own photographs.
5. Google will verify the listing (postcard, phone or video depending on the category). Verification
   is Google's process — nobody can shortcut it.
6. Do **not** invent a street address: if you serve customers at their venue, set up a service-area
   business and hide the address.

---

## 8. Email notifications (optional)

1. Create a free account at resend.com and verify a sending domain (or use their test sender while
   trialling).
2. Create an API key.
3. In Netlify set `RESEND_API_KEY`, `NOTIFY_FROM_EMAIL` (a verified sender) and `OWNER_NOTIFY_EMAIL`.
4. Redeploy so the function picks up the variables.

Without a key, every notification is still recorded in **Admin → Notifications**, and the WhatsApp
buttons open a pre-filled chat that *you* send. Automated WhatsApp messaging requires a paid
WhatsApp Business API provider — it is not free and is deliberately not faked here.

---

## 9. Backups

Bookings, menu, settings, gallery metadata and uploaded images live in Netlify Blobs
(**Project → Data & Storage → Blobs**, stores `rmc-data` and `rmc-uploads`). Netlify's UI lets you
inspect and download them. For a real backup, use the CSV export in **Admin → Reports** regularly
and keep a copy of your original photographs.

---

## 10. Troubleshooting

| Symptom | Cause and fix |
| --- | --- |
| `/api/...` returns 404 | The redirect in `netlify.toml` is missing, or the functions directory was changed in the UI. |
| Owner login says "Email or password is incorrect" | `OWNER_EMAIL`/`OWNER_PASSWORD` are not set on the deployed site, or were changed after the account was created — set them and redeploy. |
| Changes in the dashboard do not appear on the site | Menu edits are drafts. Press **Publish changes**. |
| Uploads fail with 413 | The image is larger than 4 MB. Resize it. |
| API returns 500 "Something went wrong" on the live site but works locally | The function is falling back to the local filesystem store. It must run with `SITE_ID` present (Netlify sets it automatically) so it uses Netlify Blobs. Redeploy after any change to `netlify/functions/_lib/store.mjs`. |
| Emails never arrive | `RESEND_API_KEY` is unset, or the from-address is not a verified sender. |
| Everyone sees a Netlify login page | Team SSO protection is on (step 3). |
| Customers cannot see their booking | They must sign in with the same email used on the booking, or use `/track.html` with reference + mobile. |
