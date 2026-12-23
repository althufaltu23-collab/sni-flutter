/* Site chrome: mobile nav, settings binding, cart drawer, reveal animations. */
import { api, esc, money, toast } from './api.js';

const CART_KEY = 'rmc_cart_v1';

/* --------------------------------- art --------------------------------- */

// Illustrated placeholders shipped with the site (one per category). They are
// drawings, not photographs — a dish shows its real photo as soon as the owner
// uploads one.
const ART_CATEGORIES = new Set([
  'breakfast',
  'snacks',
  'starters',
  'chaat',
  'main-course',
  'rice-biryani',
  'indian-breads',
  'desserts',
  'beverages',
  'live-counters',
  'packages',
  'custom-menu',
]);

export function dishArt(dish) {
  const category = dish && dish.categoryId ? String(dish.categoryId) : '';
  return `/assets/img/dishes/${ART_CATEGORIES.has(category) ? category : 'default'}.svg`;
}

export function dishImage(dish) {
  if (dish && dish.image) return dish.image;
  return dishArt(dish);
}

function dietBadge(diet) {
  if (diet === 'veg') return '<span class="badge badge--veg">Veg</span>';
  if (diet === 'nonveg') return '<span class="badge badge--nonveg">Non-veg</span>';
  return '';
}

function priceLabel(item) {
  if (typeof item.price === 'number') return `${money(item.price)} / plate`;
  return 'Price on quotation';
}

function lineTotal(item) {
  if (typeof item.price !== 'number') return 'On quotation';
  return money(item.price * item.qty);
}

/** One full-detail cart row, used by the drawer and the booking page. */
export function cartLineHTML(item, { context = 'cart' } = {}) {
  return `
    <div class="cart-line" data-line="${esc(item.dishId)}">
      <img class="cart-line__img" src="${esc(
        dishImage(item),
      )}" alt="" width="64" height="64" loading="lazy">
      <div class="cart-line__body">
        <div class="cart-line__name">${esc(item.name)} ${dietBadge(item.diet)}</div>
        ${
          item.description
            ? `<p class="cart-line__desc">${esc(item.description)}</p>`
            : '<p class="cart-line__desc muted">Details will be confirmed in your quotation.</p>'
        }
        <div class="cart-line__meta">${priceLabel(item)}</div>
        <div class="cart-line__controls">
          <div class="qty" role="group" aria-label="Quantity for ${esc(item.name)}">
            <button type="button" data-qty="-1" data-id="${esc(item.dishId)}" aria-label="Decrease quantity of ${esc(
              item.name,
            )}">−</button>
            <span>${item.qty}</span>
            <button type="button" data-qty="1" data-id="${esc(item.dishId)}" aria-label="Increase quantity of ${esc(
              item.name,
            )}">+</button>
          </div>
          <span class="cart-line__total">${lineTotal(item)}</span>
          <button class="link-btn" type="button" data-remove="${esc(item.dishId)}" aria-label="Remove ${esc(
            item.name,
          )} from your selection">Remove</button>
        </div>
      </div>
    </div>`;
}

/* --------------------------------- cart --------------------------------- */

export function getCart() {
  try {
    const raw = JSON.parse(localStorage.getItem(CART_KEY) || '[]');
    return Array.isArray(raw) ? raw.filter((i) => i && i.dishId && i.qty > 0) : [];
  } catch {
    return [];
  }
}

export function setCart(cart) {
  localStorage.setItem(CART_KEY, JSON.stringify(cart));
  renderCart();
  updateCartCount();
  window.dispatchEvent(new CustomEvent('rmc:cart', { detail: cart }));
}

export function addToCart(dish, qty = 1) {
  const cart = getCart();
  const existing = cart.find((i) => i.dishId === dish.id);
  if (existing) existing.qty = Math.min(500, existing.qty + qty);
  else
    cart.push({
      dishId: dish.id,
      name: dish.name,
      price: typeof dish.price === 'number' ? dish.price : null,
      categoryId: dish.categoryId,
      description: dish.description || '',
      diet: dish.diet || null,
      image: dish.image || '',
      qty,
    });
  setCart(cart);
  toast(`${dish.name} added to your selection`, 'ok');
}

export function updateQty(dishId, qty) {
  const cart = getCart()
    .map((item) => (item.dishId === dishId ? { ...item, qty } : item))
    .filter((item) => item.qty > 0);
  setCart(cart);
}

export function removeFromCart(dishId) {
  setCart(getCart().filter((item) => item.dishId !== dishId));
}

export function clearCart() {
  setCart([]);
}

export function cartTotals(cart = getCart()) {
  const priced = cart.filter((i) => typeof i.price === 'number');
  const total = priced.reduce((sum, i) => sum + i.price * i.qty, 0);
  return {
    count: cart.reduce((sum, i) => sum + i.qty, 0),
    lines: cart.length,
    pricedTotal: total,
    hasPriced: priced.length > 0,
    hasQuotationOnly: cart.some((i) => typeof i.price !== 'number'),
  };
}

export function updateCartCount() {
  const { count } = cartTotals();
  document.querySelectorAll('[data-cart-count]').forEach((el) => {
    el.textContent = String(count);
    el.hidden = count === 0;
  });
}

/* ------------------------------ cart drawer ------------------------------ */

function buildDrawer() {
  if (document.getElementById('cart-drawer')) return;
  const drawer = document.createElement('div');
  drawer.className = 'drawer';
  drawer.id = 'cart-drawer';
  drawer.innerHTML = `
    <div class="drawer__backdrop" data-cart-close></div>
    <aside class="drawer__panel" role="dialog" aria-modal="true" aria-label="Your selection">
      <div class="drawer__head">
        <h2 class="drawer__title">Your selection</h2>
        <button class="icon-btn" type="button" data-cart-close aria-label="Close">×</button>
      </div>
      <div class="drawer__body" data-cart-body></div>
      <div class="drawer__foot">
        <div class="spread">
          <span class="small muted" data-cart-summary-count></span>
        </div>
        <div class="totals"><span data-cart-summary-label>Items</span><strong data-cart-total>₹0</strong></div>
        <p class="small muted" data-cart-note hidden style="margin:0"></p>
        <a class="btn btn--primary btn--block" href="/booking.html">Continue to booking</a>
      </div>
    </aside>`;
  document.body.appendChild(drawer);
  drawer.addEventListener('click', (event) => {
    if (event.target.closest('[data-cart-close]')) closeCart();
  });
  drawer.addEventListener('click', (event) => {
    const btn = event.target.closest('[data-qty]');
    if (!btn) return;
    const id = btn.getAttribute('data-id');
    const delta = Number(btn.getAttribute('data-qty'));
    const item = getCart().find((i) => i.dishId === id);
    if (item) updateQty(id, item.qty + delta);
  });
  drawer.addEventListener('click', (event) => {
    const btn = event.target.closest('[data-remove]');
    if (!btn) return;
    removeFromCart(btn.getAttribute('data-remove'));
  });
}

export function renderCart() {
  const body = document.querySelector('[data-cart-body]');
  if (!body) return;
  const cart = getCart();
  if (!cart.length) {
    body.innerHTML = `
      <div class="empty-state">
        <h3>Nothing selected yet</h3>
        <p>Browse the menu and add the dishes you would like us to quote for.</p>
        <a class="btn btn--ghost btn--sm" href="/menu.html">Open the menu</a>
      </div>`;
  } else {
    body.innerHTML = cart.map((item) => cartLineHTML(item)).join('');
  }

  const totals = cartTotals(cart);
  const totalEl = document.querySelector('[data-cart-total]');
  const labelEl = document.querySelector('[data-cart-summary-label]');
  const noteEl = document.querySelector('[data-cart-note]');
  const countEl = document.querySelector('[data-cart-summary-count]');
  if (totalEl) totalEl.textContent = totals.hasPriced ? money(totals.pricedTotal) : 'On quotation';
  if (labelEl) labelEl.textContent = totals.hasPriced ? 'Estimated subtotal' : 'Dishes selected';
  if (countEl) {
    countEl.textContent = `${totals.count} ${totals.count === 1 ? 'portion' : 'portions'} · ${totals.lines} ${
      totals.lines === 1 ? 'dish' : 'dishes'
    }`;
  }
  if (noteEl) {
    if (totals.hasQuotationOnly) {
      noteEl.hidden = false;
      noteEl.textContent =
        'Some dishes are quotation-only. We send a per-plate quotation for your guest count — nothing is charged online.';
    } else {
      noteEl.hidden = true;
    }
  }
}

export function openCart() {
  buildDrawer();
  renderCart();
  document.getElementById('cart-drawer').classList.add('open');
  document.body.classList.add('no-scroll');
}

export function closeCart() {
  const drawer = document.getElementById('cart-drawer');
  if (drawer) drawer.classList.remove('open');
  document.body.classList.remove('no-scroll');
}

/* ------------------------------- chrome ------------------------------- */

function bindChrome() {
  const toggle = document.querySelector('.menu-toggle');
  const mobileNav = document.querySelector('.mobile-nav');
  if (toggle && mobileNav) {
    toggle.addEventListener('click', () => {
      const open = mobileNav.classList.toggle('open');
      toggle.setAttribute('aria-expanded', String(open));
    });
  }

  document.addEventListener('click', (event) => {
    if (event.target.closest('[data-open-cart]')) {
      event.preventDefault();
      openCart();
    }
    if (event.target.closest('[data-close-cart]')) closeCart();
  });

  document.addEventListener('keydown', (event) => {
    if (event.key === 'Escape') closeCart();
  });

  const reveal = document.querySelectorAll('.reveal');
  if (reveal.length && 'IntersectionObserver' in window) {
    const observer = new IntersectionObserver(
      (entries) => {
        entries.forEach((entry) => {
          if (entry.isIntersecting) {
            entry.target.classList.add('in');
            observer.unobserve(entry.target);
          }
        });
      },
      { rootMargin: '0px 0px -8% 0px', threshold: 0.06 },
    );
    reveal.forEach((el) => observer.observe(el));
  } else {
    reveal.forEach((el) => el.classList.add('in'));
  }

  document.querySelectorAll('[data-year]').forEach((el) => {
    el.textContent = String(new Date().getFullYear());
  });
}

async function loadSettings() {
  let settings;
  try {
    settings = (await api('/api/settings')).settings;
  } catch {
    // Host without a backend (e.g. GitHub Pages): use the exported JSON.
    try {
      settings = (await (await fetch('/assets/data/settings.json')).json()).settings;
      document.documentElement.dataset.staticSite = 'true';
    } catch {
      return;
    }
  }
  window.RMC_SETTINGS = settings;

  document.querySelectorAll('[data-bind="businessName"]').forEach((el) => {
    el.textContent = settings.businessName;
  });
  document.querySelectorAll('[data-bind="tagline"]').forEach((el) => {
    el.textContent = settings.tagline;
  });
  document.querySelectorAll('[data-bind="phone"]').forEach((el) => {
    el.textContent = settings.phonePrimary;
    if (el.tagName === 'A') el.href = `tel:+91${settings.phonePrimary}`;
  });
  document.querySelectorAll('[data-bind="phone2"]').forEach((el) => {
    if (!settings.phoneSecondary) {
      el.hidden = true;
      return;
    }
    el.textContent = settings.phoneSecondary;
    if (el.tagName === 'A') el.href = `tel:+91${settings.phoneSecondary}`;
  });
  document.querySelectorAll('[data-bind="phoneCard"]').forEach((el) => {
    if (!settings.phoneCard) {
      el.closest('li')?.setAttribute('hidden', '');
      return;
    }
    el.textContent = settings.phoneCard;
    if (el.tagName === 'A') el.href = `tel:+91${settings.phoneCard}`;
  });
  document.querySelectorAll('[data-bind="email"]').forEach((el) => {
    if (!settings.email) {
      el.hidden = true;
      return;
    }
    el.textContent = settings.email;
    if (el.tagName === 'A') el.href = `mailto:${settings.email}`;
  });
  document.querySelectorAll('[data-bind="whatsapp"]').forEach((el) => {
    if (settings.whatsappLink) el.href = settings.whatsappLink;
  });
  document.querySelectorAll('[data-bind="areas"]').forEach((el) => {
    el.textContent = (settings.serviceAreas || []).join(' · ');
  });
  document.querySelectorAll('[data-bind="advancePercent"]').forEach((el) => {
    el.textContent = `${settings.advancePercent ?? 50}%`;
  });
  document.querySelectorAll('[data-bind="paymentInstructions"]').forEach((el) => {
    el.textContent = settings.paymentInstructions || '';
  });

  const banner = document.querySelector('[data-announcement]');
  if (banner && settings.announcement) {
    banner.textContent = settings.announcement;
    banner.hidden = false;
  }

  const testimonials = document.querySelector('[data-testimonials]');
  if (testimonials && Array.isArray(settings.testimonials) && settings.testimonials.length) {
    testimonials.innerHTML = settings.testimonials
      .map(
        (t) => `
      <figure class="quote-card reveal">
        <p>${esc(t.text)}</p>
        <cite>${esc(t.name)}${t.event ? ` · ${esc(t.event)}` : ''}</cite>
      </figure>`,
      )
      .join('');
    testimonials.closest('[data-testimonials-section]')?.removeAttribute('hidden');
  }

  document.querySelectorAll('[data-featured]').forEach((host) => {
    loadFeatured(host);
  });
}

async function loadFeatured(host) {
  try {
    let dishes;
    try {
      dishes = (await api('/api/menu')).dishes;
    } catch {
      dishes = (await (await fetch('/assets/data/menu.json')).json()).dishes;
    }
    const featured = dishes.filter((d) => d.featured).slice(0, 3);
    const list = featured.length ? featured : dishes.slice(0, 3);
    host.innerHTML = list
      .map(
        (dish) => `
      <article class="dish reveal">
        <div class="dish__media">
          <img src="${esc(dishImage(dish))}" alt="${esc(dish.name)}" loading="lazy" width="480" height="300">
        </div>
        <div class="dish__body">
          <div class="dish__title"><h3>${esc(dish.name)}</h3>${
            dish.diet === 'veg' ? '<span class="badge badge--veg">Veg</span>' : ''
          }${dish.diet === 'nonveg' ? '<span class="badge badge--nonveg">Non-veg</span>' : ''}</div>
          <p class="dish__desc">${esc(dish.description || 'Ask us about this dish — we will include it in your quotation.')}</p>
          <div class="dish__foot">
            <span class="${typeof dish.price === 'number' ? 'price' : 'price--quote'}">${
              typeof dish.price === 'number' ? `${money(dish.price)} / plate` : 'Price on quotation'
            }</span>
            <button class="btn btn--ghost btn--sm" type="button" data-add-dish="${esc(dish.id)}">Add</button>
          </div>
        </div>
      </article>`,
      )
      .join('');

    host.querySelectorAll('[data-add-dish]').forEach((btn) => {
      btn.addEventListener('click', async () => {
        const dish = list.find((d) => d.id === btn.getAttribute('data-add-dish'));
        if (dish) addToCart(dish, 1);
      });
    });
    host.querySelectorAll('.reveal').forEach((el) => el.classList.add('in'));
  } catch {
    /* featured section is optional */
  }
}

export async function initSite() {
  bindChrome();
  buildDrawer();
  renderCart();
  updateCartCount();
  await loadSettings();
}
