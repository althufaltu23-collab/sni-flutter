import { api, esc, money, debounce } from './api.js';
import { initSite, addToCart, getCart, updateQty, dishImage } from './site.js';

const state = { menu: null, category: 'all', query: '' };

function dishCard(dish) {
  const inCart = getCart().find((i) => i.dishId === dish.id);
  return `
    <article class="dish" data-dish="${esc(dish.id)}">
      <div class="dish__media">
        <img src="${esc(dishImage(dish))}" alt="${esc(dish.name)}" loading="lazy" width="480" height="300">
      </div>
      <div class="dish__body">
        <div class="dish__title">
          <h3>${esc(dish.name)}</h3>
          <div class="dish__meta">
            ${dish.diet === 'veg' ? '<span class="badge badge--veg">Veg</span>' : ''}
            ${dish.diet === 'nonveg' ? '<span class="badge badge--nonveg">Non-veg</span>' : ''}
          </div>
        </div>
        ${dish.description ? `<p class="dish__desc">${esc(dish.description)}</p>` : ''}
        ${dish.ingredients ? `<p class="dish__desc"><strong>Ingredients:</strong> ${esc(dish.ingredients)}</p>` : ''}
        ${dish.allergens ? `<p class="dish__desc"><strong>Allergen note:</strong> ${esc(dish.allergens)}</p>` : ''}
        <div class="dish__foot">
          <span class="${typeof dish.price === 'number' ? 'price' : 'price--quote'}">${
            typeof dish.price === 'number' ? `${money(dish.price)} / plate` : 'Price on quotation'
          }</span>
          ${
            inCart
              ? `<div class="qty" role="group" aria-label="Quantity for ${esc(dish.name)}">
                   <button type="button" data-qty="-1" aria-label="Decrease">−</button>
                   <span>${inCart.qty}</span>
                   <button type="button" data-qty="1" aria-label="Increase">+</button>
                 </div>`
              : `<button class="btn btn--ghost btn--sm" type="button" data-add>Add to selection</button>`
          }
        </div>
      </div>
    </article>`;
}

function render() {
  const grid = document.querySelector('[data-dish-grid]');
  const empty = document.querySelector('[data-empty]');
  if (!grid || !state.menu) return;

  const query = state.query.trim().toLowerCase();
  const dishes = state.menu.dishes.filter((dish) => {
    if (state.category !== 'all' && dish.categoryId !== state.category) return false;
    if (!query) return true;
    return [dish.name, dish.description, dish.ingredients].filter(Boolean).some((v) => v.toLowerCase().includes(query));
  });

  grid.innerHTML = dishes.map(dishCard).join('');
  if (empty) empty.hidden = dishes.length > 0;

  grid.querySelectorAll('[data-add]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const id = btn.closest('[data-dish]').getAttribute('data-dish');
      const dish = state.menu.dishes.find((d) => d.id === id);
      if (dish) {
        addToCart(dish, 1);
        render();
      }
    });
  });

  grid.querySelectorAll('[data-qty]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const id = btn.closest('[data-dish]').getAttribute('data-dish');
      const item = getCart().find((i) => i.dishId === id);
      if (!item) return;
      updateQty(id, item.qty + Number(btn.getAttribute('data-qty')));
      render();
    });
  });
}

function renderChips() {
  const host = document.querySelector('[data-chips]');
  if (!host || !state.menu) return;
  const chips = [{ id: 'all', name: 'All dishes' }, ...state.menu.categories];
  host.innerHTML = chips
    .map(
      (category) =>
        `<button class="chip" type="button" data-chip="${esc(category.id)}" aria-pressed="${
          state.category === category.id
        }">${esc(category.name)}</button>`,
    )
    .join('');
  host.querySelectorAll('[data-chip]').forEach((chip) => {
    chip.addEventListener('click', () => {
      state.category = chip.getAttribute('data-chip');
      renderChips();
      render();
      const heading = document.querySelector('[data-category-title]');
      if (heading) {
        const found = state.menu.categories.find((c) => c.id === state.category);
        heading.textContent = found ? found.name : 'The full menu';
      }
    });
  });
}

async function main() {
  await initSite();
  const grid = document.querySelector('[data-dish-grid]');
  const isPreview = new URLSearchParams(window.location.search).get('preview') === '1';

  if (grid) {
    grid.innerHTML = Array.from({ length: 6 })
      .map(() => '<div class="dish"><div class="dish__media skeleton"></div><div class="dish__body"><div class="skeleton" style="height:18px;width:60%"></div><div class="skeleton mt-2" style="height:12px"></div></div></div>')
      .join('');
  }

  try {
    state.menu = isPreview ? await api('/api/admin/menu/preview') : await api('/api/menu');
  } catch (err) {
    if (!isPreview) {
      try {
        state.menu = await (await fetch('/assets/data/menu.json')).json();
      } catch {
        state.menu = null;
      }
    }
  }
  if (!state.menu) {
    if (grid) {
      grid.innerHTML = `<div class="empty-state"><h3>${isPreview ? 'Preview unavailable' : 'Menu unavailable'}</h3><p>${esc(
        isPreview ? 'Sign in as the owner in this browser to preview unpublished changes.' : 'Please call us and we will share the menu.',
      )}</p><a class="btn btn--primary btn--sm" href="tel:+919620795869">Call 9620795869</a></div>`;
    }
    return;
  }

  if (isPreview) {
    const banner = document.createElement('div');
    banner.className = 'alert alert--warn';
    banner.style.marginTop = '16px';
    banner.textContent = 'Preview — this is the draft menu. Customers cannot see these changes until you press Publish.';
    document.querySelector('.section .wrap')?.prepend(banner);
  }

  const hash = window.location.hash.replace('#', '');
  if (hash && state.menu.categories.some((c) => c.id === hash)) state.category = hash;

  renderChips();
  render();

  if (hash) {
    const heading = document.querySelector('[data-category-title]');
    const found = state.menu.categories.find((c) => c.id === state.category);
    if (heading && found) heading.textContent = found.name;
  }

  const search = document.querySelector('[data-search]');
  if (search) {
    search.addEventListener(
      'input',
      debounce((event) => {
        state.query = event.target.value;
        render();
      }, 180),
    );
  }

  window.addEventListener('rmc:cart', render);
}

main();
