/* For pages that need only the shared chrome (header, footer, cart, settings). */
import { initSite } from './site.js';

async function main() {
  await initSite();
  const today = new Date().toLocaleDateString('en-IN', { day: '2-digit', month: 'long', year: 'numeric' });
  document.querySelectorAll('[data-today]').forEach((el) => {
    el.textContent = today;
  });
}

main();
