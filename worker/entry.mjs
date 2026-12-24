/**
 * Cloudflare Worker entry: serves the same site (static files + /api/*) from a
 * single bundled script, with Cloudflare KV as the data store.
 *
 * Built by tools/build_worker.mjs. Netlify does not use this file.
 */
import api from '../netlify/functions/api.mjs';
import { setKvStore } from '../netlify/functions/_lib/store.mjs';
import ASSETS from './assets.generated.mjs';

function decode(base64) {
  const binary = atob(base64);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i += 1) bytes[i] = binary.charCodeAt(i);
  return bytes;
}

export default {
  async fetch(request, env) {
    // Cloudflare passes configuration on `env`; the app reads it through
    // _lib/env.mjs, which checks this object first.
    globalThis.__RMC_ENV = env;
    if (env && env.RMC_KV) setKvStore(env.RMC_KV);

    const url = new URL(request.url);

    if (url.pathname.startsWith('/api/')) {
      try {
        return await api(request, { ip: request.headers.get('cf-connecting-ip') || 'cf' });
      } catch (err) {
        return new Response(JSON.stringify({ ok: false, error: 'Server error' }), {
          status: 500,
          headers: { 'content-type': 'application/json; charset=utf-8' },
        });
      }
    }

    let pathname = url.pathname;
    if (pathname === '/') pathname = '/index.html';
    if (pathname.endsWith('/')) pathname += 'index.html';

    const asset = ASSETS[pathname];
    if (asset) {
      return new Response(decode(asset.b), {
        headers: {
          'content-type': asset.t,
          'cache-control': pathname.endsWith('.html') ? 'public, max-age=0, must-revalidate' : 'public, max-age=86400',
          'x-content-type-options': 'nosniff',
        },
      });
    }

    const notFound = ASSETS['/404.html'];
    return new Response(notFound ? decode(notFound.b) : 'Not found', {
      status: 404,
      headers: { 'content-type': 'text/html; charset=utf-8' },
    });
  },
};
