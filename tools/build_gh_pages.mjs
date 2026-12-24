#!/usr/bin/env node
/**
 * Builds a static copy of the site for a host without a backend (GitHub Pages).
 * Paths are rewritten to be relative, so it works under /<repo>/ too.
 *
 *   node tools/build_gh_pages.mjs
 */
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.dirname(path.dirname(fileURLToPath(import.meta.url)));
const SRC = path.join(ROOT, 'public');
const OUT = path.join(ROOT, 'dist');

await fs.rm(OUT, { recursive: true, force: true });
await fs.cp(SRC, OUT, { recursive: true });

const PAGES = [
  'index.html', 'menu.html', 'booking.html', 'gallery.html', 'about.html', 'contact.html',
  'faq.html', 'privacy.html', 'terms.html', 'login.html', 'portal.html', 'track.html',
  'admin.html', '404.html',
];

const pagePattern = PAGES.map((p) => p.replace('.', '\\.')).join('|');
const jsPattern = new RegExp(
  `(['"\`])/(api/|assets/|${pagePattern})`,
  'g',
);

async function walk(dir) {
  const entries = await fs.readdir(dir, { withFileTypes: true });
  const files = [];
  for (const entry of entries) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) files.push(...(await walk(full)));
    else files.push(full);
  }
  return files;
}

const files = await walk(OUT);
let changed = 0;

for (const file of files) {
  const ext = path.extname(file);
  if (!['.html', '.js'].includes(ext)) continue;
  let text = await fs.readFile(file, 'utf8');
  const before = text;

  if (ext === '.html') {
    text = text
      .replace(/(href|src)="\/(?!\/)([^"]*)"/g, (m, attr, rest) => `${attr}="${rest || 'index.html'}"`)
      .replace(/<link rel="canonical" href="[^"]*"/g, (m) => m.replace(/href="[^"]*"/, 'href=""'))
      .replace(/\s+href=""\s*>/g, '>');
  }

  text = text.replace(jsPattern, (m, quote, rest) => `${quote}${rest}`);

  if (text !== before) {
    await fs.writeFile(file, text, 'utf8');
    changed += 1;
  }
}

// Dish photos live only on the static host (they are not inlined into the
// Cloudflare Worker bundle, which has a size limit).
const PHOTOS = '/scratch/work/photos_small';
try {
  const names = (await fs.readdir(PHOTOS)).filter((f) => f.endsWith('.jpg'));
  if (names.length) {
    const target = path.join(OUT, 'assets', 'img', 'dishes');
    await fs.mkdir(target, { recursive: true });
    for (const name of names) await fs.copyFile(path.join(PHOTOS, name), path.join(target, name));
    console.log(`copied ${names.length} dish photos`);
  }
} catch {
  console.log('no dish photos folder found, skipping');
}

await fs.writeFile(path.join(OUT, '.nojekyll'), '', 'utf8');
console.log(`static build ready in dist/ (${files.length} files, ${changed} rewritten)`);
