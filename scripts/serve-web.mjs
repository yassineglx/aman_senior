#!/usr/bin/env node
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const defaultWebRoot = path.resolve(__dirname, '..', 'app', 'build', 'web');

const MIME_TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.mjs': 'application/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.wasm': 'application/wasm',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
  '.otf': 'font/otf',
  '.ttf': 'font/ttf',
  '.woff': 'font/woff',
  '.woff2': 'font/woff2',
  '.frag': 'application/octet-stream',
};

const PROXY_PREFIXES = ['/api/', '/actuator/', '/v3/api-docs', '/swagger-ui', '/h2-console'];

export function createWebAndProxyServer({
  webRoot = defaultWebRoot,
  apiHost = '127.0.0.1',
  apiPort = Number(process.env.AMAN_API_PORT || 8080),
  mode = process.env.AMAN_BACKEND_MODE || 'spring-boot-local',
} = {}) {
  return http.createServer((req, res) => {
    const rawUrl = req.url || '/';
    const pathname = decodeURIComponent(rawUrl.split('?')[0]);

    if (pathname === '/__aman_launcher_status') {
      res.writeHead(200, { 'Content-Type': 'application/json; charset=utf-8' });
      res.end(
        JSON.stringify({
          status: 'UP',
          apiTarget: `http://${apiHost}:${apiPort}`,
          apiPort,
          mode,
          webRoot,
        })
      );
      return;
    }

    if (PROXY_PREFIXES.some((prefix) => pathname === prefix || pathname.startsWith(prefix))) {
      const proxyReq = http.request(
        {
          hostname: apiHost,
          port: apiPort,
          path: rawUrl,
          method: req.method,
          headers: {
            ...req.headers,
            host: `${apiHost}:${apiPort}`,
          },
        },
        (proxyRes) => {
          res.writeHead(proxyRes.statusCode || 502, proxyRes.headers);
          proxyRes.pipe(res);
        }
      );

      proxyReq.on('error', (err) => {
        if (!res.headersSent) {
          res.writeHead(502, { 'Content-Type': 'application/json; charset=utf-8' });
        }
        res.end(
          JSON.stringify({
            title: 'Bad Gateway',
            status: 502,
            errorCode: 'BACKEND_UNAVAILABLE',
            detail: `Aman Senior backend at http://${apiHost}:${apiPort} is unreachable (${err.message}).`,
          })
        );
      });

      req.on('aborted', () => proxyReq.destroy());
      res.on('close', () => {
        if (!res.writableEnded) proxyReq.destroy();
      });

      req.pipe(proxyReq);
      return;
    }

    const safeRel = path.normalize(pathname).replace(/^(\.\.(\/|\\|$))+/, '');
    let filePath = path.join(webRoot, safeRel);

    if (fs.existsSync(filePath) && fs.statSync(filePath).isDirectory()) {
      filePath = path.join(filePath, 'index.html');
    }

    if (!fs.existsSync(filePath)) {
      // SPA fallback for client-side Flutter routes
      filePath = path.join(webRoot, 'index.html');
    }

    if (!fs.existsSync(filePath)) {
      res.writeHead(404, { 'Content-Type': 'text/plain; charset=utf-8' });
      res.end('Aman Senior web bundle not found. Run start-aman script to build app/build/web.');
      return;
    }

    const ext = path.extname(filePath).toLowerCase();
    const contentType = MIME_TYPES[ext] || 'application/octet-stream';
    res.writeHead(200, {
      'Content-Type': contentType,
      'Cache-Control': ext === '.html' ? 'no-cache' : 'public, max-age=300',
    });
    fs.createReadStream(filePath).pipe(res);
  });
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const webPort = Number(process.env.AMAN_WEB_PORT || 3000);
  const apiPort = Number(process.env.AMAN_API_PORT || 8080);
  const apiHost = process.env.AMAN_API_HOST || '127.0.0.1';
  const webRoot = process.env.AMAN_WEB_ROOT || defaultWebRoot;
  const mode = process.env.AMAN_BACKEND_MODE || 'spring-boot-local';

  const server = createWebAndProxyServer({ webRoot, apiHost, apiPort, mode });
  server.listen(webPort, '0.0.0.0', () => {
    console.log(
      `[Aman Senior Web] Serving ${webRoot} on http://localhost:${webPort} -> API http://${apiHost}:${apiPort} (${mode})`
    );
  });
}
