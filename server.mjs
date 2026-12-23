/**
 * Plain Node server for running this site outside Netlify (local preview, or a
 * host like Replit). It serves public/ as static files and forwards /api/* to
 * the same Netlify Function handler used in production.
 *
 * Netlify itself does NOT use this file — there, netlify.toml routes /api/* to
 * the function. Data is stored on disk in ./.data instead of Netlify Blobs.
 *
 *   node server.mjs            # http://localhost:3000
 */
import http from 'node:http';
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.dirname(fileURLToPath(import.meta.url));
const PUBLIC_DIR = path.join(ROOT, 'public');
const PORT = Number(process.env.PORT || 3000);

// Keep data inside the project so it survives restarts on a normal host.
process.env.LOCAL_STORE_DIR = process.env.LOCAL_STORE_DIR || path.join(ROOT, '.data');
delete process.env.NETLIFY;
delete process.env.SITE_ID;

const { default: apiHandler } = await import('./netlify/functions/api.mjs');

const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.webp': 'image/webp',
  '.ico': 'image/x-icon',
  '.txt': 'text/plain; charset=utf-8',
  '.xml': 'application/xml; charset=utf-8',
};

function headersFromNode(req) {
  const headers = new Headers();
  for (let i = 0; i < req.rawHeaders.length; i += 2) {
    headers.append(req.rawHeaders[i], req.rawHeaders[i + 1]);
  }
  return headers;
}

async function readBody(req) {
  const chunks = [];
  for await (const chunk of req) chunks.push(chunk);
  return chunks.length ? Buffer.concat(chunks) : undefined;
}

function safePath(pathname) {
  const decoded = decodeURIComponent(pathname.split('?')[0]);
  const target = path.join(PUBLIC_DIR, decoded);
  const resolved = path.resolve(target);
  if (!resolved.startsWith(path.resolve(PUBLIC_DIR))) return null;
  return resolved;
}

async function serveStatic(req, res, pathname) {
  let file = safePath(pathname === '/' ? '/index.html' : pathname);
  if (!file) {
    res.writeHead(403).end('Forbidden');
    return;
  }

  let stat = await fs.stat(file).catch(() => null);
  if (stat && stat.isDirectory()) {
    file = path.join(file, 'index.html');
    stat = await fs.stat(file).catch(() => null);
  }
  if (!stat) {
    const notFound = path.join(PUBLIC_DIR, '404.html');
    const body = await fs.readFile(notFound).catch(() => Buffer.from('Not found'));
    res.writeHead(404, { 'content-type': 'text/html; charset=utf-8' }).end(body);
    return;
  }

  const ext = path.extname(file).toLowerCase();
  const body = await fs.readFile(file);
  const cache = ext === '.html' ? 'no-cache' : 'public, max-age=3600';
  res.writeHead(200, { 'content-type': MIME[ext] || 'application/octet-stream', 'cache-control': cache }).end(body);
}

const server = http.createServer(async (req, res) => {
  const url = new URL(req.url, `http://${req.headers.host || 'localhost'}`);

  if (url.pathname.startsWith('/api/')) {
    try {
      const body = ['GET', 'HEAD'].includes(req.method) ? undefined : await readBody(req);
      const request = new Request(`http://${req.headers.host || 'localhost'}${url.pathname}${url.search}`, {
        method: req.method,
        headers: headersFromNode(req),
        body,
      });
      const response = await apiHandler(request, { ip: req.socket.remoteAddress || 'local' });
      const outHeaders = {};
      response.headers.forEach((value, key) => {
        if (key === 'set-cookie') return;
        outHeaders[key] = value;
      });
      const cookies = response.headers.getSetCookie ? response.headers.getSetCookie() : [];
      if (cookies.length) outHeaders['set-cookie'] = cookies;
      const buffer = Buffer.from(await response.arrayBuffer());
      res.writeHead(response.status, outHeaders).end(buffer);
    } catch (err) {
      console.error('API error', err);
      res.writeHead(500, { 'content-type': 'application/json' }).end(JSON.stringify({ ok: false, error: 'Server error' }));
    }
    return;
  }

  await serveStatic(req, res, url.pathname);
});

server.listen(PORT, () => {
  console.log(`Ranjith Modi Catering running on http://localhost:${PORT}`);
  console.log(`Owner login: ${process.env.OWNER_EMAIL || '(set OWNER_EMAIL)'}`);
});
