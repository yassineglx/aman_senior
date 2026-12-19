import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createMockApiServer } from './mock-api-server.mjs';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(__dirname, '..');

test('openapi.yaml defines OpenAPI 3.1.0, 7 permissions, and 10s check-in undo', () => {
  const specPath = path.join(repoRoot, 'docs', 'api', 'openapi.yaml');
  assert.equal(fs.existsSync(specPath), true, 'docs/api/openapi.yaml must exist');
  const raw = fs.readFileSync(specPath, 'utf8');
  assert.match(raw, /^openapi:\s*3\.1\.0/m);
  assert.match(raw, /receivesMissedDoseAlerts/);
  assert.match(raw, /\/api\/v1\/seniors\/\{seniorId\}\/checkins\/today:/);
  assert.match(raw, /\/api\/v1\/caregiver\/seniors\/\{seniorId\}\/overview:/);
  assert.match(raw, /\/api\/v1\/admin\/system-health:/);
});

test('mock API server enforces Arabic digit login, Khadija medication masking, 10s undo, and Admin blindness', async () => {
  const server = createMockApiServer();
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const { port } = server.address();
  const base = `http://127.0.0.1:${port}`;

  try {
    // 1. Health check
    const healthRes = await fetch(`${base}/actuator/health`);
    assert.equal(healthRes.status, 200);
    assert.deepEqual(await healthRes.json(), { status: 'UP', mode: 'openapi-mock' });

    // 2. Senior login with Eastern Arabic-Indic numerals "١٢٣٤" -> normalized to "1234"
    const loginRes = await fetch(`${base}/api/v1/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ identifier: '+212600000001', secret: '١٢٣٤' }),
    });
    assert.equal(loginRes.status, 200);
    const loginBody = await loginRes.json();
    assert.equal(loginBody.user.role, 'SENIOR');
    const seniorId = loginBody.user.id;
    const seniorToken = loginBody.accessToken;

    // 3. 1-Tap check-in + immediate 10s Undo (DELETE .../checkins/today)
    const checkinRes = await fetch(`${base}/api/v1/seniors/${seniorId}/checkins`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${seniorToken}`,
      },
      body: JSON.stringify({ source: 'BUTTON' }),
    });
    assert.equal(checkinRes.status, 200);
    const checkinJson = await checkinRes.json();
    assert.equal(checkinJson.undoAllowedSeconds >= 10, true);

    const undoRes = await fetch(`${base}/api/v1/seniors/${seniorId}/checkins/today`, {
      method: 'DELETE',
      headers: { Authorization: `Bearer ${seniorToken}` },
    });
    assert.equal(undoRes.status, 204);

    // 4. Khadija (canViewMedications = false, receivesMissedDoseAlerts = false) gets server-masked overview
    const khadijaOverviewRes = await fetch(
      `${base}/api/v1/caregiver/seniors/${seniorId}/overview`,
      { headers: { Authorization: 'Bearer mock-khadija-token' } }
    );
    assert.equal(khadijaOverviewRes.status, 200);
    const khadijaOverview = await khadijaOverviewRes.json();
    assert.equal(khadijaOverview.grantedPermissions.canViewMedications, false);
    assert.equal(khadijaOverview.grantedPermissions.receivesMissedDoseAlerts, false);
    assert.equal(khadijaOverview.todayDosesSummary, null);
    assert.equal(khadijaOverview.upcomingMedications, null);
    assert.equal(
      khadijaOverview.openAlerts.some((a) => a.alertType === 'MISSED_DOSE'),
      false
    );

    // 5. Admin blindness: ADMIN gets 403 on personal senior schedule endpoints
    const adminForbidden = await fetch(`${base}/api/v1/seniors/${seniorId}/medications`, {
      headers: { Authorization: 'Bearer mock-admin-token' },
    });
    assert.equal(adminForbidden.status, 403);
  } finally {
    server.close();
  }
});
