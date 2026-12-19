import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { createMockApiServer } from './mock-api-server.mjs';
import { createWebAndProxyServer } from './serve-web.mjs';

test('serve-web serves SPA files and reverse-proxies /api/v1/* and /actuator/health cleanly', async () => {
  const tmpWeb = fs.mkdtempSync(path.join(os.tmpdir(), 'aman-web-test-'));
  fs.writeFileSync(path.join(tmpWeb, 'index.html'), '<!doctype html><title>Aman Senior</title>', 'utf8');

  const apiServer = createMockApiServer();
  await new Promise((resolve) => apiServer.listen(0, '127.0.0.1', resolve));
  const apiPort = apiServer.address().port;

  const webServer = createWebAndProxyServer({
    webRoot: tmpWeb,
    apiHost: '127.0.0.1',
    apiPort,
    mode: 'mock-test',
  });
  await new Promise((resolve) => webServer.listen(0, '127.0.0.1', resolve));
  const webPort = webServer.address().port;

  try {
    const htmlRes = await fetch(`http://127.0.0.1:${webPort}/`);
    assert.equal(htmlRes.status, 200);
    const html = await htmlRes.text();
    assert.match(html, /Aman Senior/);

    const simRes = await fetch(`http://127.0.0.1:${webPort}/sim`);
    assert.equal(simRes.status, 200);
    const simHtml = await simRes.text();
    assert.match(simHtml, /Simulateur Téléphone/);
    assert.match(simHtml, /iframe/);

    const healthRes = await fetch(`http://127.0.0.1:${webPort}/actuator/health`);
    assert.equal(healthRes.status, 200);
    const health = await healthRes.json();
    assert.equal(health.status, 'UP');

    const loginRes = await fetch(`http://127.0.0.1:${webPort}/api/v1/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ identifier: '+212600000001', secret: '١٢٣٤' }),
    });
    assert.equal(loginRes.status, 200);
    const login = await loginRes.json();
    assert.equal(login.user.fullName, 'Hajj Ahmed Bennani');
  } finally {
    await new Promise((resolve) => webServer.close(resolve));
    await new Promise((resolve) => apiServer.close(resolve));
    fs.rmSync(tmpWeb, { recursive: true, force: true });
  }
});
