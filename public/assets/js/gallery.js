import { api, esc, toast } from './api.js';
import { initSite } from './site.js';

const LABELS = {
  food: 'Food',
  events: 'Events',
  breakfast: 'Breakfast',
  lunch: 'Lunch',
  dinner: 'Dinner',
  decoration: 'Decoration & buffet',
};

const state = { items: [], filter: 'all' };

function render() {
  const host = document.querySelector('[data-gallery]');
  if (!host) return;
  const items = state.items.filter((i) => state.filter === 'all' || i.category === state.filter);
  if (!items.length) {
    host.innerHTML = `
      <div class="empty-state" style="grid-column:1/-1">
        <h3>Photos coming soon</h3>
        <p>Our own photographs will be published here as soon as the owner uploads them from the dashboard.
        We do not use stock images to represent real events.</p>
        <a class="btn btn--primary btn--sm" href="/contact.html">Ask us for photos on WhatsApp</a>
      </div>`;
    return;
  }
  host.innerHTML = items
    .map(
      (item) => `
    <figure class="gallery-item reveal in" style="margin:0">
      ${
        item.image
          ? `<img src="${esc(item.image)}" alt="${esc(item.title || 'Catering photograph')}" loading="lazy" width="480" height="360">`
          : `<div class="gallery-item--placeholder">${esc(LABELS[item.category] || 'Gallery')}</div>`
      }
      <figcaption class="gallery-item__cap">${esc(item.title || LABELS[item.category] || '')}${
        item.caption ? `<br><span class="small">${esc(item.caption)}</span>` : ''
      }</figcaption>
    </figure>`,
    )
    .join('');
}

function renderChips() {
  const host = document.querySelector('[data-gallery-chips]');
  if (!host) return;
  const categories = ['all', ...new Set(state.items.map((i) => i.category))];
  host.innerHTML = categories
    .map(
      (cat) =>
        `<button class="chip" type="button" data-chip="${esc(cat)}" aria-pressed="${state.filter === cat}">${
          cat === 'all' ? 'All photos' : esc(LABELS[cat] || cat)
        }</button>`,
    )
    .join('');
  host.querySelectorAll('[data-chip]').forEach((chip) => {
    chip.addEventListener('click', () => {
      state.filter = chip.getAttribute('data-chip');
      renderChips();
      render();
    });
  });
}

async function main() {
  await initSite();
  try {
    state.items = (await api('/api/gallery')).items;
  } catch {
    state.items = [];
  }
  renderChips();
  render();
}

main();
