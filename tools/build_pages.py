#!/usr/bin/env python3
"""Assemble the static HTML pages from one layout + per-page body files.

Run:  python3 tools/build_pages.py
Output: public/*.html

Editing rules:
  * Global chrome (header, footer, meta tags) lives in tools/layout.html.
  * Page content lives in tools/pages/<slug>.html and contains no <html>/<head>.
  * Regenerate after editing either file. The generated public/*.html files are
    what Netlify serves, so commit them too.
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SITE_URL = "https://sni-flutter.aryansjha14.workers.dev"
LAYOUT = (ROOT / "tools" / "layout.html").read_text(encoding="utf-8")

NAV = [
    ("index", "Home", "/"),
    ("menu", "Menu", "/menu.html"),
    ("gallery", "Gallery", "/gallery.html"),
    ("about", "About", "/about.html"),
    ("faq", "FAQ", "/faq.html"),
    ("contact", "Contact", "/contact.html"),
]

LOCAL_BUSINESS = """{
  "@context": "https://schema.org",
  "@type": "FoodEstablishment",
  "name": "Ranjith Modi Catering & Food Service",
  "description": "Catering service in Bengaluru for weddings, receptions, housewarmings and corporate events.",
  "url": "%(site)s/",
  "telephone": "+919620795869",
  "servesCuisine": "Indian",
  "areaServed": { "@type": "City", "name": "Bengaluru" },
  "address": { "@type": "PostalAddress", "addressLocality": "Bengaluru", "addressRegion": "Karnataka", "addressCountry": "IN" }
}""" % {"site": SITE_URL}

PAGES = [
    {
        "slug": "index",
        "file": "index.html",
        "title": "Ranjith Modi Catering & Food Service | Premium Catering in Bengaluru",
        "desc": "Premium catering in Bengaluru for weddings, receptions, housewarmings and corporate events. Browse the menu, request a booking and get a per-plate quotation.",
        "scripts": ["page.js"],
        "jsonld": LOCAL_BUSINESS,
    },
    {
        "slug": "menu",
        "file": "menu.html",
        "title": "Catering Menu | Ranjith Modi Catering, Bengaluru",
        "desc": "Browse breakfast, snacks, starters, chaat, main course, biryani, breads, desserts, beverages, live counters and catering packages. Search and filter, then request a quotation.",
        "scripts": ["menu.js"],
    },
    {
        "slug": "booking",
        "file": "booking.html",
        "title": "Request a Catering Booking | Ranjith Modi Catering, Bengaluru",
        "desc": "Send a catering booking request with your event date, guest count, venue and chosen dishes. We reply with a per-plate quotation — nothing is charged online.",
        "scripts": ["booking.js"],
    },
    {
        "slug": "gallery",
        "file": "gallery.html",
        "title": "Food and Event Gallery | Ranjith Modi Catering, Bengaluru",
        "desc": "Photographs of our food, live counters, buffets and catering events in Bengaluru.",
        "scripts": ["gallery.js"],
    },
    {
        "slug": "about",
        "file": "about.html",
        "title": "About Us | Ranjith Modi Catering & Food Service, Bengaluru",
        "desc": "Ranjith Modi Catering & Food Service is a Bengaluru catering business serving weddings, family functions and corporate events across the city.",
        "scripts": ["page.js"],
    },
    {
        "slug": "contact",
        "file": "contact.html",
        "title": "Contact | Ranjith Modi Catering, Bengaluru",
        "desc": "Call or WhatsApp Ranjith Modi Catering & Food Service in Bengaluru on 9620795869 or 8002349639 to discuss your event.",
        "scripts": ["page.js"],
    },
    {
        "slug": "faq",
        "file": "faq.html",
        "title": "Frequently Asked Questions | Ranjith Modi Catering",
        "desc": "Answers about booking, quotations, advance payments, vegetarian menus, guest counts and service areas in Bengaluru.",
        "scripts": ["page.js"],
    },
    {
        "slug": "privacy",
        "file": "privacy.html",
        "title": "Privacy Policy | Ranjith Modi Catering & Food Service",
        "desc": "What information we collect when you request a catering booking, why we collect it, and how it is protected.",
        "scripts": ["page.js"],
    },
    {
        "slug": "terms",
        "file": "terms.html",
        "title": "Terms and Conditions | Ranjith Modi Catering & Food Service",
        "desc": "The terms that apply to catering booking requests, quotations, advance payments and cancellations.",
        "scripts": ["page.js"],
    },
    {
        "slug": "login",
        "file": "login.html",
        "title": "Sign in | Ranjith Modi Catering",
        "desc": "Sign in to your booking portal to view quotations, accept them and submit advance payment references.",
        "scripts": ["auth.js"],
        "noindex": True,
    },
    {
        "slug": "portal",
        "file": "portal.html",
        "title": "My Booking Portal | Ranjith Modi Catering",
        "desc": "Your private booking portal: quotations, advance payments and booking status.",
        "scripts": ["portal.js"],
        "noindex": True,
    },
    {
        "slug": "admin",
        "file": "admin.html",
        "title": "Owner Dashboard | Ranjith Modi Catering",
        "desc": "Owner-only dashboard for bookings, menu management, quotations, payments and reports.",
        "scripts": ["admin.js"],
        "noindex": True,
    },
    {
        "slug": "track",
        "file": "track.html",
        "title": "Track your booking | Ranjith Modi Catering",
        "desc": "Check the status of your catering booking with your reference and mobile number.",
        "scripts": ["track.js"],
        "noindex": True,
    },
    {
        "slug": "404",
        "file": "404.html",
        "title": "Page not found | Ranjith Modi Catering",
        "desc": "That page does not exist. Browse the menu or contact us in Bengaluru.",
        "scripts": ["page.js"],
        "noindex": True,
    },
]


def nav_html(slug):
    out = []
    for key, label, href in NAV:
        current = ' aria-current="page"' if key == slug else ""
        out.append(f'<a href="{href}"{current}>{label}</a>')
    return "\n          ".join(out)


def mobile_nav_html(slug):
    out = []
    for key, label, href in NAV:
        out.append(f'<a href="{href}">{label}</a>')
    out += [
        '<a href="/portal.html">My bookings</a>',
        '<a href="/booking.html">Request a booking</a>',
    ]
    return "\n        ".join(out)


def build():
    for page in PAGES:
        body_path = ROOT / "tools" / "pages" / f"{page['slug']}.html"
        body = body_path.read_text(encoding="utf-8")
        scripts = "\n".join(
            f'<script type="module" src="/assets/js/{name}"></script>' for name in page["scripts"]
        )
        canonical = f"{SITE_URL}/{'' if page['file'] == 'index.html' else page['file']}"
        html = (
            LAYOUT.replace("{{TITLE}}", page["title"])
            .replace("{{DESCRIPTION}}", page["desc"])
            .replace("{{CANONICAL}}", canonical)
            .replace("{{OG_IMAGE}}", f"{SITE_URL}/assets/img/og-image.png")
            .replace("{{NAV}}", nav_html(page["slug"]))
            .replace("{{MOBILE_NAV}}", mobile_nav_html(page["slug"]))
            .replace("{{BODY}}", body)
            .replace("{{SCRIPTS}}", scripts)
            .replace(
                "{{JSONLD}}",
                f'<script type="application/ld+json">\n{page["jsonld"]}\n</script>' if page.get("jsonld") else "",
            )
            .replace(
                "{{ROBOTS}}",
                '<meta name="robots" content="noindex, nofollow">'
                if page.get("noindex")
                else '<meta name="robots" content="index, follow">',
            )
        )
        (ROOT / "public" / page["file"]).write_text(html, encoding="utf-8")
        print(f"built public/{page['file']}")

    # sitemap + robots
    public_pages = [p for p in PAGES if not p.get("noindex")]
    urls = []
    for page in public_pages:
        loc = f"{SITE_URL}/" if page["file"] == "index.html" else f"{SITE_URL}/{page['file']}"
        priority = "1.0" if page["file"] == "index.html" else "0.8"
        urls.append(
            f"  <url>\n    <loc>{loc}</loc>\n    <changefreq>monthly</changefreq>\n"
            f"    <priority>{priority}</priority>\n  </url>"
        )
    sitemap = (
        '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'
        + "\n".join(urls)
        + "\n</urlset>\n"
    )
    (ROOT / "public" / "sitemap.xml").write_text(sitemap, encoding="utf-8")

    robots = (
        "User-agent: *\n"
        "Allow: /\n"
        "Disallow: /api/\n"
        "Disallow: /admin.html\n"
        "Disallow: /portal.html\n"
        "Disallow: /login.html\n"
        "Disallow: /track.html\n\n"
        f"Sitemap: {SITE_URL}/sitemap.xml\n"
    )
    (ROOT / "public" / "robots.txt").write_text(robots, encoding="utf-8")
    print("built public/sitemap.xml and public/robots.txt")


if __name__ == "__main__":
    build()
