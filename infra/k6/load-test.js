import http from 'k6/http';
import { check, sleep } from 'k6';

/**
 * QA-01: Aman Senior k6 Performance & Latency Suite (Section 7 & 12)
 * Run on any OS with Docker:
 *   docker run --rm -i --network host grafana/k6 run - <infra/k6/load-test.js
 *
 * Pass Thresholds:
 *   - http_req_duration p(95) < 500ms
 *   - http_req_failed rate < 1%
 */
export const options = {
  stages: [
    { duration: '10s', target: 20 },
    { duration: '25s', target: 50 },
    { duration: '10s', target: 0 },
  ],
  thresholds: {
    http_req_duration: ['p(95)<500'],
    http_req_failed: ['rate<0.01'],
  },
};

const BASE_URL = __ENV.BASE_URL || 'http://localhost:8080';
const JSON_HEADERS = { 'Content-Type': 'application/json' };

export function setup() {
  const seniorLogin = http.post(
    `${BASE_URL}/api/v1/auth/login`,
    JSON.stringify({ identifier: '+212600000001', secret: '1234' }),
    { headers: JSON_HEADERS }
  );
  const caregiverLogin = http.post(
    `${BASE_URL}/api/v1/auth/login`,
    JSON.stringify({ identifier: 'youssef.demo@amansenior.ma', secret: 'DemoPass123!' }),
    { headers: JSON_HEADERS }
  );

  const seniorBody = seniorLogin.json();
  const caregiverBody = caregiverLogin.json();

  const medsRes = http.get(
    `${BASE_URL}/api/v1/seniors/${seniorBody.user.id}/medications`,
    { headers: { Authorization: `Bearer ${seniorBody.accessToken}` } }
  );
  const meds = medsRes.json();

  return {
    seniorId: seniorBody.user.id,
    seniorToken: seniorBody.accessToken,
    caregiverToken: caregiverBody.accessToken,
    firstMedId: Array.isArray(meds) && meds.length > 0 ? meds[0].id : null,
  };
}

export default function (data) {
  const seniorAuth = {
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${data.seniorToken}`,
    },
  };
  const caregiverAuth = {
    headers: { Authorization: `Bearer ${data.caregiverToken}` },
  };

  // 1. Senior 1-tap check-in (idempotent per day)
  const checkinRes = http.post(
    `${BASE_URL}/api/v1/seniors/${data.seniorId}/checkins`,
    JSON.stringify({ source: 'BUTTON', mood: 'GOOD' }),
    seniorAuth
  );
  check(checkinRes, { 'check-in 200': (r) => r.status === 200 });

  // 2. Senior idempotent dose confirmation
  if (data.firstMedId) {
    const doseRes = http.post(
      `${BASE_URL}/api/v1/doses/taken`,
      JSON.stringify({
        medicationId: data.firstMedId,
        scheduledAt: '2026-12-19T08:00:00Z',
      }),
      seniorAuth
    );
    check(doseRes, { 'dose taken 200': (r) => r.status === 200 });
  }

  // 3. Caregiver masked overview
  const overviewRes = http.get(
    `${BASE_URL}/api/v1/caregiver/seniors/${data.seniorId}/overview`,
    caregiverAuth
  );
  check(overviewRes, { 'overview 200': (r) => r.status === 200 });

  sleep(0.3);
}
