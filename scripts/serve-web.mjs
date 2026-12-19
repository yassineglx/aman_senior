#!/usr/bin/env node
import http from 'node:http';
import fs from 'node:fs';
import os from 'node:os';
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

export function getLanIpv4Addresses() {
  const nets = os.networkInterfaces();
  const out = [];
  for (const name of Object.keys(nets)) {
    for (const info of nets[name] || []) {
      if (info.family === 'IPv4' && !info.internal) {
        out.push(info.address);
      }
    }
  }
  return out;
}

function buildSimulatorHtml({ webPort, apiPort, mode }) {
  const ips = getLanIpv4Addresses();
  const primaryIp = ips[0] || 'localhost';
  const phoneUrl = `http://${primaryIp}:${webPort}/`;
  const localUrl = `http://localhost:${webPort}/`;

  return `<!doctype html>
<html lang="fr">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>Aman Senior — Simulateur Téléphone (Senior &amp; Proche)</title>
  <style>
    :root { --bg: #0f171a; --card: #182328; --teal: #0f6b63; --teal-light: #38b2a6; --text: #f3f6f8; --muted: #a9bac4; }
    * { box-sizing: border-box; }
    body { margin: 0; font-family: system-ui, -apple-system, 'Segoe UI', sans-serif; background: var(--bg); color: var(--text); }
    header { padding: 14px 20px; background: var(--card); border-bottom: 1px solid #26363d; display: flex; flex-wrap: wrap; gap: 12px; align-items: center; justify-content: space-between; }
    h1 { margin: 0; font-size: 18px; display: flex; align-items: center; gap: 8px; }
    .badge { background: rgba(56,178,166,.18); color: var(--teal-light); padding: 4px 10px; border-radius: 999px; font-size: 12px; font-weight: 700; }
    .bar { display: flex; flex-wrap: wrap; gap: 8px; align-items: center; font-size: 13px; color: var(--muted); }
    .bar code { background: #0c1215; color: #7ef2e6; padding: 4px 8px; border-radius: 8px; user-select: all; }
    button, a.btn { background: var(--teal); color: #fff; border: 0; border-radius: 10px; padding: 7px 12px; font-weight: 700; cursor: pointer; text-decoration: none; font-size: 13px; }
    button.sec { background: #26363d; }
    main { padding: 20px; display: flex; flex-wrap: wrap; gap: 28px; justify-content: center; align-items: flex-start; }
    .phone-wrap { display: flex; flex-direction: column; align-items: center; gap: 10px; }
    .phone-label { font-size: 14px; font-weight: 700; color: var(--text); text-align: center; }
    .phone-label small { display: block; font-weight: 400; color: var(--muted); margin-top: 2px; }
    .phone { width: 390px; height: 800px; background: #000; border-radius: 44px; padding: 12px; box-shadow: 0 24px 60px rgba(0,0,0,.55), 0 0 0 2px #2c3d45; position: relative; }
    .notch { width: 120px; height: 22px; background: #000; border-radius: 0 0 14px 14px; position: absolute; top: 12px; left: 50%; transform: translateX(-50%); z-index: 2; }
    iframe { width: 100%; height: 100%; border: 0; border-radius: 34px; background: #faf8f5; }
    .info { max-width: 820px; margin: 0 auto 24px; padding: 14px 18px; background: var(--card); border-radius: 16px; border: 1px solid #26363d; font-size: 13px; line-height: 1.55; color: var(--muted); }
    .info strong { color: var(--text); }
    .hidden { display: none; }
  </style>
</head>
<body>
  <header>
    <h1>Aman Senior — Simulateur Téléphone <span class="badge">${mode} • API :${apiPort}</span></h1>
    <div class="bar">
      <span>Téléphone (Wi-Fi LAN) :</span>
      <code id="lanUrl">${phoneUrl}</code>
      <button onclick="navigator.clipboard?.writeText('${phoneUrl}')">Copier</button>
      <button class="sec" onclick="toggleDual()">1 ou 2 téléphones</button>
      <a class="btn sec" href="${localUrl}" target="_blank">Plein écran</a>
    </div>
  </header>

  <main>
    <div class="phone-wrap">
      <div class="phone-label">Téléphone 1 — Senior (Hajj Ahmed)
        <small>+212600000001 • PIN 1234 (ou ١٢٣٤)</small>
      </div>
      <div class="phone"><div class="notch"></div><iframe src="/?role=senior" title="Senior Phone Simulator"></iframe></div>
    </div>

    <div class="phone-wrap" id="phone2">
      <div class="phone-label">Téléphone 2 — Proche Aidant (Youssef / Khadija)
        <small>youssef.demo@amansenior.ma / khadija.demo@amansenior.ma • DemoPass123!</small>
      </div>
      <div class="phone"><div class="notch"></div><iframe src="/?role=caregiver" title="Caregiver Phone Simulator"></iframe></div>
    </div>
  </main>

  <div class="info">
    <strong>Tester sur un vrai téléphone (même Wi-Fi) :</strong> ouvrez <code>${phoneUrl}</code> dans Chrome (Android) ou Safari (iPhone).<br/>
    <strong>Toutes les adresses réseau détectées :</strong> ${ips.length ? ips.map((ip) => `<code>http://${ip}:${webPort}</code>`).join(' · ') : '<code>http://localhost:' + webPort + '</code>'}.<br/>
    <strong>Tester en APK Android natif (alarmes locales &amp; micro) :</strong> <code>cd app && flutter run --dart-define=API_BASE_URL=http://${primaryIp}:${apiPort}</code><br/>
    <em>Astuce :</em> déclenchez un <strong>SOS</strong> sur le Téléphone 1 pour voir l'alerte arriver en direct (SSE) sur le Téléphone 2 !
  </div>

  <script>
    function toggleDual() {
      document.getElementById('phone2').classList.toggle('hidden');
    }
  </script>
</body>
</html>`;
}

export function createWebAndProxyServer({
  webRoot = defaultWebRoot,
  apiHost = '127.0.0.1',
  apiPort = Number(process.env.AMAN_API_PORT || 8080),
  webPort = Number(process.env.AMAN_WEB_PORT || 3000),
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
          webPort,
          lanIps: getLanIpv4Addresses(),
          mode,
          webRoot,
        })
      );
      return;
    }

    if (pathname === '/sim' || pathname === '/phone') {
      const actualPort = req.headers.host?.includes(':')
        ? Number(req.headers.host.split(':').pop()) || webPort
        : webPort;
      res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'no-cache' });
      res.end(buildSimulatorHtml({ webPort: actualPort, apiPort, mode }));
      return;
    }

    if (PROXY_PREFIXES.some((prefix) => pathname === prefix || pathname.startsWith(prefix))) {
      const isSse = pathname === '/api/v1/notifications/stream';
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
          const outHeaders = { ...proxyRes.headers };
          if (isSse) {
            outHeaders['x-accel-buffering'] = 'no';
            outHeaders['cache-control'] = 'no-cache, no-transform';
          }
          res.writeHead(proxyRes.statusCode || 502, outHeaders);
          if (isSse && typeof res.flushHeaders === 'function') {
            res.flushHeaders();
          }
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

  const server = createWebAndProxyServer({ webRoot, apiHost, apiPort, webPort, mode });
  server.listen(webPort, '0.0.0.0', () => {
    const ips = getLanIpv4Addresses();
    console.log(
      `[Aman Senior Web] Local: http://localhost:${webPort} | Phone Sim: http://localhost:${webPort}/sim`
    );
    if (ips.length) {
      console.log(`[Aman Senior Web] Real Phone (Wi-Fi LAN): http://${ips[0]}:${webPort}`);
    }
  });
}
