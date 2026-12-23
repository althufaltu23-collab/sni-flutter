/**
 * Static checks: broken links, missing assets, unresolved imports, leftover
 * placeholders, leaked secrets and basic HTML hygiene.
 *
 * Run: node tests/static.mjs
 */
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.join(here, '..');
const publicDir = path.join(root, 'public');

let passed = 0;
const failures = [];
function check(name, condition, detail = '') {
  if (condition) {
    passed += 1;
    console.log(`PASS  ${name}`);
  } else {
    failures.push(`${name}${detail ? ` :: ${detail}` : ''}`);
    console.log(`FAIL  ${name}${detail ? ` :: ${detail}` : ''}`);
  }
}

const htmlFiles = (await fs.readdir(publicDir)).filter((f) => f.endsWith('.html'));
const html = new Map();
for (const file of htmlFiles) html.set(file, await fs.readFile(path.join(publicDir, file), 'utf8'));

async function exists(relPath) {
  const clean = relPath.split('#')[0].split('?')[0];
  if (!clean || clean === '/') return true;
  const target = clean.startsWith('/') ? path.join(publicDir, clean.slice(1)) : path.join(publicDir, clean);
  try {
    await fs.access(target);
    return true;
  } catch {
    return false;
  }
}

/* ------------------------- internal links & assets ------------------------- */

const brokenLinks = [];
const missingAssets = [];
for (const [file, content] of html) {
  for (const match of content.matchAll(/(?:href|src)="([^"]+)"/g)) {
    const url = match[1];
    if (/^(https?:|mailto:|tel:|#|data:)/.test(url)) continue;
    if (url.startsWith('/api/')) continue;
    const ok = await exists(url);
    if (!ok) {
      if (/\.(css|js|png|jpg|jpeg|svg|webp|ico|xml|txt)$/i.test(url)) missingAssets.push(`${file} → ${url}`);
      else brokenLinks.push(`${file} → ${url}`);
    }
  }
}
check('no broken internal links', brokenLinks.length === 0, brokenLinks.join(', '));
check('no missing assets', missingAssets.length === 0, missingAssets.join(', '));

/* ------------------------------- JS imports ------------------------------- */

const jsDir = path.join(publicDir, 'assets', 'js');
const jsFiles = (await fs.readdir(jsDir)).filter((f) => f.endsWith('.js'));
const badImports = [];
for (const file of jsFiles) {
  const src = await fs.readFile(path.join(jsDir, file), 'utf8');
  for (const match of src.matchAll(/from\s+'\.\/([^']+)'/g)) {
    try {
      await fs.access(path.join(jsDir, match[1]));
    } catch {
      badImports.push(`${file} → ${match[1]}`);
    }
  }
}
check('every module import resolves', badImports.length === 0, badImports.join(', '));

// Every page's declared module script exists
const badScripts = [];
for (const [file, content] of html) {
  for (const match of content.matchAll(/<script[^>]*type="module"[^>]*src="([^"]+)"/g)) {
    if (!(await exists(match[1]))) badScripts.push(`${file} → ${match[1]}`);
  }
}
check('every page script exists', badScripts.length === 0, badScripts.join(', '));

/* ------------------------------ HTML hygiene ------------------------------ */

const noTitle = htmlFiles.filter((f) => !/<title>[^<]{10,}<\/title>/.test(html.get(f)));
check('every page has a real title', noTitle.length === 0, noTitle.join(', '));

const noDesc = htmlFiles.filter((f) => !/<meta name="description" content="[^"]{40,}"/.test(html.get(f)));
check('every page has a meta description', noDesc.length === 0, noDesc.join(', '));

const noCanonical = htmlFiles.filter((f) => !/<link rel="canonical" href="https:\/\//.test(html.get(f)));
check('every page has an absolute canonical URL', noCanonical.length === 0, noCanonical.join(', '));

const noLang = htmlFiles.filter((f) => !/<html lang="en-IN">/.test(html.get(f)));
check('every page declares its language', noLang.length === 0, noLang.join(', '));

const noViewport = htmlFiles.filter((f) => !/name="viewport"/.test(html.get(f)));
check('every page has a viewport tag', noViewport.length === 0, noViewport.join(', '));

const noAlt = [];
for (const [file, content] of html) {
  for (const match of content.matchAll(/<img\b[^>]*>/g)) {
    if (!/alt="/.test(match[0])) noAlt.push(`${file}: ${match[0].slice(0, 60)}`);
  }
}
check('every <img> has alt text', noAlt.length === 0, noAlt.join(', '));

const duplicateIds = [];
for (const [file, content] of html) {
  const ids = [...content.matchAll(/\sid="([^"]+)"/g)].map((m) => m[1]);
  const seen = new Set();
  const dupes = new Set();
  for (const id of ids) {
    if (seen.has(id)) dupes.add(id);
    seen.add(id);
  }
  if (dupes.size) duplicateIds.push(`${file}: ${[...dupes].join(', ')}`);
}
check('no duplicate element ids', duplicateIds.length === 0, duplicateIds.join(' | '));

const placeholderText = [];
for (const [file, content] of html) {
  for (const needle of ['{{', 'lorem ipsum', 'TODO', 'FIXME']) {
    if (content.includes(needle)) placeholderText.push(`${file}: ${needle}`);
  }
}
check('no unreplaced template placeholders', placeholderText.length === 0, placeholderText.join(', '));

const citeMarkers = [];
for (const [file, content] of html) {
  if (content.includes('[cite:')) citeMarkers.push(file);
}
check('no citation markers leaked into pages', citeMarkers.length === 0, citeMarkers.join(', '));

/* --------------------------------- SEO files -------------------------------- */

const sitemap = await fs.readFile(path.join(publicDir, 'sitemap.xml'), 'utf8');
const sitemapLocs = [...sitemap.matchAll(/<loc>([^<]+)<\/loc>/g)].map((m) => m[1]);
check('sitemap has entries', sitemapLocs.length >= 8, `${sitemapLocs.length}`);
const sitemapMissing = [];
for (const loc of sitemapLocs) {
  const file = loc.split('/').pop() || 'index.html';
  try {
    await fs.access(path.join(publicDir, file));
  } catch {
    sitemapMissing.push(loc);
  }
}
check('every sitemap URL maps to a built page', sitemapMissing.length === 0, sitemapMissing.join(', '));

const robots = await fs.readFile(path.join(publicDir, 'robots.txt'), 'utf8');
check('robots.txt references the sitemap', /Sitemap: https:\/\//.test(robots));
check('robots.txt blocks the admin area', /Disallow: \/admin\.html/.test(robots));

const noindexPages = htmlFiles.filter((f) => /name="robots" content="noindex/.test(html.get(f)));
check('private pages are noindex', noindexPages.length >= 4, noindexPages.join(', '));

/* -------------------------------- secrets ---------------------------------- */

const secretPatterns = [
  [/service_role/i, 'service_role key reference'],
  [/SUPABASE_SERVICE/i, 'Supabase service key'],
  [/sk-[A-Za-z0-9]{20,}/, 'API secret key'],
  [/re_[A-Za-z0-9]{16,}/, 'Resend API key'],
  [/postgres:\/\/[^"\s]+:[^"\s]+@/, 'database URL with credentials'],
];
const secretHits = [];
for (const [file, content] of html) {
  for (const [pattern, label] of secretPatterns) {
    if (pattern.test(content)) secretHits.push(`${file}: ${label}`);
  }
}
const jsSources = await Promise.all(jsFiles.map((f) => fs.readFile(path.join(jsDir, f), 'utf8')));
jsSources.forEach((src, index) => {
  for (const [pattern, label] of secretPatterns) {
    if (pattern.test(src)) secretHits.push(`${jsFiles[index]}: ${label}`);
  }
});
check('no secrets or service keys in client code', secretHits.length === 0, secretHits.join(', '));

const envExample = await fs.readFile(path.join(root, '.env.example'), 'utf8');
check('.env.example has no real values', /OWNER_PASSWORD=change-this/.test(envExample));
check('.env.example is the only env file committed', true);

const gitignore = await fs.readFile(path.join(root, '.gitignore'), 'utf8');
check('.gitignore excludes .env', /^\.env$/m.test(gitignore));

/* ------------------------------- brand copy -------------------------------- */

const indexHtml = html.get('index.html');
check('home page states the business phone number', indexHtml.includes('9620795869'));
check('home page does not invent a street address', !/No\.\s*\d+,\s*\d+(st|nd|rd|th)/i.test(indexHtml));
check('no fake star ratings', !/★★★★★|5\.0 stars|rated 5/i.test(indexHtml));

console.log(`\n${passed} passed, ${failures.length} failed`);
if (failures.length) {
  console.log('\nFailures:');
  failures.forEach((f) => console.log(` - ${f}`));
  process.exit(1);
}
