#!/usr/bin/env node
/**
 * Exports the seeded menu and settings as static JSON, so the site still shows
 * its menu on a host without a backend (e.g. GitHub Pages).
 *
 *   node tools/export_static.mjs
 */
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { defaultCategories, defaultDishes, defaultSettings } from '../netlify/functions/_lib/seed.mjs';

const ROOT = path.dirname(path.dirname(fileURLToPath(import.meta.url)));
const OUT = path.join(ROOT, 'public', 'assets', 'data');

await fs.mkdir(OUT, { recursive: true });

const dishes = defaultDishes().filter((d) => d.available !== false);
const menu = {
  ok: true,
  categories: defaultCategories(),
  dishes: dishes.map((d) => ({
    id: d.id,
    name: d.name,
    categoryId: d.categoryId,
    description: d.description || '',
    ingredients: d.ingredients || '',
    allergens: d.allergens || '',
    diet: d.diet || null,
    price: typeof d.price === 'number' ? d.price : null,
    available: true,
    featured: Boolean(d.featured),
    image: d.image || '',
    order: d.order || 0,
  })),
  publishedAt: null,
};

const s = defaultSettings();
const settings = {
  ok: true,
  settings: {
    businessName: s.businessName,
    tagline: s.tagline,
    phonePrimary: s.phonePrimary,
    phoneSecondary: s.phoneSecondary,
    phoneCard: s.phoneCard,
    whatsapp: s.whatsapp,
    whatsappLink: `https://wa.me/${s.whatsapp}?text=${encodeURIComponent(`Hello ${s.businessName}, I would like to enquire about catering.`)}`,
    email: s.email,
    serviceAreas: s.serviceAreas,
    announcement: '',
    advancePercent: s.advancePercent,
    paymentInstructions: s.paymentInstructions,
    upiId: '',
    bank: s.bank,
    testimonials: [],
    googleAuth: false,
  },
};

await fs.writeFile(path.join(OUT, 'menu.json'), JSON.stringify(menu), 'utf8');
await fs.writeFile(path.join(OUT, 'settings.json'), JSON.stringify(settings), 'utf8');
console.log(`exported ${menu.dishes.length} dishes and settings to public/assets/data/`);
