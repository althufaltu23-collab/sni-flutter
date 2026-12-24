import { api, esc, qs, toast } from './api.js';
import { initSite } from './site.js';

function showTab(name) {
  document.querySelectorAll('[data-tab]').forEach((tab) => {
    tab.setAttribute('aria-selected', String(tab.getAttribute('data-tab') === name));
  });
  document.querySelectorAll('[data-panel]').forEach((panel) => {
    panel.hidden = panel.getAttribute('data-panel') !== name;
  });
}

function setError(form, message) {
  const box = form.querySelector('[data-form-error]');
  if (!box) return;
  box.hidden = !message;
  box.textContent = message || '';
}

function fieldError(form, name, message) {
  const field = form.querySelector(`[data-field="${name}"]`);
  if (!field) return;
  const error = field.querySelector('.error');
  if (error) error.textContent = message || '';
}

async function afterLogin(user) {
  const next = qs('next');
  if (next && next.startsWith('/')) {
    window.location.href = next;
    return;
  }
  window.location.href = user.role === 'owner' ? '/admin.html' : '/portal.html';
}

async function handleLogin(event) {
  event.preventDefault();
  const form = event.currentTarget;
  const btn = form.querySelector('button[type="submit"]');
  setError(form, '');
  fieldError(form, 'email', '');
  fieldError(form, 'password', '');
  btn.disabled = true;
  btn.textContent = 'Signing in…';
  try {
    const { user } = await api('/api/auth/login', {
      method: 'POST',
      body: { email: form.elements.email.value.trim(), password: form.elements.password.value },
    });
    toast(`Welcome back, ${user.name}`, 'ok');
    await afterLogin(user);
  } catch (err) {
    setError(form, err.message);
    btn.disabled = false;
    btn.textContent = 'Sign in';
  }
}

async function handleRegister(event) {
  event.preventDefault();
  const form = event.currentTarget;
  const btn = form.querySelector('button[type="submit"]');
  setError(form, '');
  ['name', 'email', 'password', 'mobile'].forEach((f) => fieldError(form, f, ''));
  btn.disabled = true;
  btn.textContent = 'Creating account…';
  try {
    const { user } = await api('/api/auth/register', {
      method: 'POST',
      body: {
        name: form.elements.name.value.trim(),
        email: form.elements.email.value.trim(),
        mobile: form.elements.mobile.value.trim(),
        password: form.elements.password.value,
      },
    });
    toast('Account created', 'ok');
    await afterLogin(user);
  } catch (err) {
    if (err.details && Object.keys(err.details).length) {
      Object.entries(err.details).forEach(([field, message]) => fieldError(form, field, message));
      setError(form, 'Please check the highlighted fields.');
    } else {
      setError(form, err.message);
    }
    btn.disabled = false;
    btn.textContent = 'Create account';
  }
}

async function main() {
  await initSite();

  // Google sign-in (shown only when the site has Google OAuth configured).
  const googleBox = document.querySelector('[data-google-auth]');
  if (googleBox && window.RMC_SETTINGS && window.RMC_SETTINGS.googleAuth) {
    const link = googleBox.querySelector('[data-google-link]');
    if (link) {
      const next = qs('next');
      link.href = `/api/auth/google/start${next ? `?next=${encodeURIComponent(next)}` : ''}`;
    }
    googleBox.hidden = false;
  }
  document.querySelectorAll('[data-tab]').forEach((tab) => {
    tab.addEventListener('click', () => showTab(tab.getAttribute('data-tab')));
  });

  const wanted = qs('tab');
  showTab(wanted === 'register' ? 'register' : 'login');

  const loginForm = document.querySelector('[data-login-form]');
  const registerForm = document.querySelector('[data-register-form]');
  if (loginForm) loginForm.addEventListener('submit', handleLogin);
  if (registerForm) registerForm.addEventListener('submit', handleRegister);

  const switchToRegister = document.querySelector('[data-switch-register]');
  const switchToLogin = document.querySelector('[data-switch-login]');
  if (switchToRegister) switchToRegister.addEventListener('click', () => showTab('register'));
  if (switchToLogin) switchToLogin.addEventListener('click', () => showTab('login'));

  try {
    const { user } = await api('/api/auth/me');
    if (user) {
      const box = document.querySelector('[data-already-signed-in]');
      if (box) {
        box.hidden = false;
        box.innerHTML = `You are signed in as <strong>${esc(user.name)}</strong>. <a href="${
          user.role === 'owner' ? '/admin.html' : '/portal.html'
        }">Continue to your ${user.role === 'owner' ? 'dashboard' : 'portal'}</a>.`;
      }
    }
  } catch {
    /* not signed in */
  }
}

main();
