#!/usr/bin/env node
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(__dirname, '..');

export function normalizeDigits(input) {
  if (typeof input !== 'string') return input;
  return input
    .replace(/[\u0660-\u0669]/g, (c) => String(c.charCodeAt(0) - 0x0660))
    .replace(/[\u06F0-\u06F9]/g, (c) => String(c.charCodeAt(0) - 0x06f0));
}

const SENIOR_AHMED_ID = '01950000-0000-7000-8000-000000000001';
const SENIOR_FATIMA_ID = '01950000-0000-7000-8000-000000000002';
const CAREGIVER_YOUSSEF_ID = '01950000-0000-7000-8000-000000000011';
const CAREGIVER_KHADIJA_ID = '01950000-0000-7000-8000-000000000012';
const ADMIN_ID = '01950000-0000-7000-8000-000000000099';

export function createMockApiServer() {
  const state = {
    todayCheckins: new Map(),
    medications: [
      {
        id: '01950000-0000-7000-8000-000000000101',
        seniorId: SENIOR_AHMED_ID,
        name: 'Simvastatine',
        dosageNote: '5 mg — 1 comprimé',
        optionalNote: 'Après le repas',
        formIconKey: 'TABLET_ROUND',
        frequencyType: 'DAILY',
        daysOfWeek: [1, 2, 3, 4, 5, 6, 7],
        intervalHours: null,
        timesOfDay: ['08:00', '20:00'],
        startDate: '2026-12-01',
        endDate: null,
        graceMinutes: 60,
        snoozeMinutes: 10,
        ringtoneKey: 'classic_bell',
        notifyCaregiversOnMissed: true,
        lastModifiedByCaregiver: false,
        version: 1,
      },
    ],
  };

  const usersByToken = new Map([
    [
      'mock-ahmed-token',
      {
        id: SENIOR_AHMED_ID,
        role: 'SENIOR',
        fullName: 'Hajj Ahmed Bennani',
        phone: '+212600000001',
        email: null,
        preferredLocale: 'ar_MA',
        fontScale: 1.25,
        themeMode: 'LIGHT',
        timezone: 'Africa/Casablanca',
        disclaimerAccepted: true,
      },
    ],
    [
      'mock-youssef-token',
      {
        id: CAREGIVER_YOUSSEF_ID,
        role: 'PROCHE',
        fullName: 'Youssef Bennani',
        phone: '+212600000011',
        email: 'youssef.demo@amansenior.ma',
        preferredLocale: 'fr',
        fontScale: 1.0,
        themeMode: 'LIGHT',
        timezone: 'Africa/Casablanca',
        disclaimerAccepted: true,
      },
    ],
    [
      'mock-khadija-token',
      {
        id: CAREGIVER_KHADIJA_ID,
        role: 'PROCHE',
        fullName: 'Khadija Bennani',
        phone: '+212600000012',
        email: 'khadija.demo@amansenior.ma',
        preferredLocale: 'fr',
        fontScale: 1.0,
        themeMode: 'LIGHT',
        timezone: 'Africa/Casablanca',
        disclaimerAccepted: true,
      },
    ],
    [
      'mock-admin-token',
      {
        id: ADMIN_ID,
        role: 'ADMIN',
        fullName: 'Admin Technique',
        phone: null,
        email: 'admin.demo@amansenior.ma',
        preferredLocale: 'fr',
        fontScale: 1.0,
        themeMode: 'LIGHT',
        timezone: 'Africa/Casablanca',
        disclaimerAccepted: true,
      },
    ],
  ]);

  function sendJson(res, status, payload) {
    res.writeHead(status, {
      'Content-Type': 'application/json; charset=utf-8',
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Methods': 'GET,POST,PUT,DELETE,OPTIONS',
      'Access-Control-Allow-Headers': 'Content-Type,Authorization,X-Idempotency-Key',
    });
    res.end(payload === undefined ? '' : JSON.stringify(payload));
  }

  function getActor(req) {
    const auth = req.headers.authorization || '';
    const token = auth.startsWith('Bearer ') ? auth.slice(7).trim() : '';
    return usersByToken.get(token) || null;
  }

  function readJson(req) {
    return new Promise((resolve) => {
      let body = '';
      req.on('data', (chunk) => (body += chunk));
      req.on('end', () => {
        try {
          resolve(body ? JSON.parse(body) : {});
        } catch {
          resolve({});
        }
      });
    });
  }

  return http.createServer(async (req, res) => {
    if (req.method === 'OPTIONS') {
      return sendJson(res, 204);
    }

    const url = new URL(req.url, 'http://localhost');
    const pathname = url.pathname;

    if (req.method === 'GET' && pathname === '/actuator/health') {
      return sendJson(res, 200, { status: 'UP', mode: 'openapi-mock' });
    }

    if (req.method === 'GET' && pathname === '/v3/api-docs') {
      const yaml = fs.readFileSync(path.join(repoRoot, 'docs', 'api', 'openapi.yaml'), 'utf8');
      res.writeHead(200, { 'Content-Type': 'application/yaml; charset=utf-8', 'Access-Control-Allow-Origin': '*' });
      return res.end(yaml);
    }

    if (req.method === 'POST' && pathname === '/api/v1/auth/login') {
      const body = await readJson(req);
      const id = normalizeDigits(body.identifier || '');
      const secret = normalizeDigits(body.secret || '');

      if (id === '+212600000001' && secret === '1234') {
        return sendJson(res, 200, {
          accessToken: 'mock-ahmed-token',
          refreshToken: 'mock-refresh-ahmed',
          user: usersByToken.get('mock-ahmed-token'),
        });
      }
      if (id === 'youssef.demo@amansenior.ma' && secret === 'DemoPass123!') {
        return sendJson(res, 200, {
          accessToken: 'mock-youssef-token',
          refreshToken: 'mock-refresh-youssef',
          user: usersByToken.get('mock-youssef-token'),
        });
      }
      if (id === 'khadija.demo@amansenior.ma' && secret === 'DemoPass123!') {
        return sendJson(res, 200, {
          accessToken: 'mock-khadija-token',
          refreshToken: 'mock-refresh-khadija',
          user: usersByToken.get('mock-khadija-token'),
        });
      }
      if (id === 'admin.demo@amansenior.ma' && secret === 'AdminPass123!') {
        return sendJson(res, 200, {
          accessToken: 'mock-admin-token',
          refreshToken: 'mock-refresh-admin',
          user: usersByToken.get('mock-admin-token'),
        });
      }
      return sendJson(res, 401, { title: 'Unauthorized', status: 401, errorCode: 'INVALID_CREDENTIALS' });
    }

    if (req.method === 'GET' && pathname === '/api/v1/notifications/stream') {
      res.writeHead(200, {
        'Content-Type': 'text/event-stream',
        'Cache-Control': 'no-cache',
        Connection: 'keep-alive',
        'Access-Control-Allow-Origin': '*',
      });
      res.write('event: connected\ndata: {"mode":"openapi-mock"}\n\n');
      req.on('close', () => res.end());
      return;
    }

    const actor = getActor(req);
    if (!actor) {
      return sendJson(res, 401, { title: 'Unauthorized', status: 401, errorCode: 'AUTH_REQUIRED' });
    }

    if (pathname === '/api/v1/users/me' && req.method === 'GET') {
      return sendJson(res, 200, actor);
    }

    // Strict ADMIN blindness on personal senior data (RF-6.1)
    if (pathname.startsWith('/api/v1/seniors/') && actor.role === 'ADMIN') {
      return sendJson(res, 403, {
        title: 'Forbidden',
        status: 403,
        errorCode: 'ADMIN_PERSONAL_DATA_BLINDNESS',
        detail: 'ADMIN has zero access to personal schedules or check-ins (RF-6.1).',
      });
    }

    const checkinMatch = pathname.match(/^\/api\/v1\/seniors\/([^/]+)\/checkins$/);
    if (checkinMatch && req.method === 'POST') {
      const seniorId = checkinMatch[1];
      const body = await readJson(req);
      const now = new Date();
      const record = {
        id: '01950000-0000-7000-8000-000000000301',
        seniorId,
        localDate: now.toISOString().slice(0, 10),
        confirmedAtUtc: now.toISOString(),
        mood: body.mood || null,
        source: body.source || 'BUTTON',
        undoAllowedSeconds: 60,
      };
      state.todayCheckins.set(seniorId, { record, ts: now.getTime() });
      return sendJson(res, 200, record);
    }

    const undoMatch = pathname.match(/^\/api\/v1\/seniors\/([^/]+)\/checkins\/today$/);
    if (undoMatch && req.method === 'DELETE') {
      const seniorId = undoMatch[1];
      const existing = state.todayCheckins.get(seniorId);
      if (!existing || Date.now() - existing.ts > 60_000) {
        return sendJson(res, 409, { title: 'Conflict', status: 409, errorCode: 'UNDO_WINDOW_EXPIRED' });
      }
      state.todayCheckins.delete(seniorId);
      return sendJson(res, 204);
    }

    const medsMatch = pathname.match(/^\/api\/v1\/seniors\/([^/]+)\/medications$/);
    if (medsMatch && req.method === 'GET') {
      if (actor.id === CAREGIVER_KHADIJA_ID) {
        return sendJson(res, 403, { title: 'Forbidden', status: 403, errorCode: 'PERMISSION_DENIED' });
      }
      return sendJson(res, 200, state.medications);
    }

    if (pathname === '/api/v1/caregiver/seniors' && req.method === 'GET') {
      return sendJson(res, 200, [
        { seniorId: SENIOR_AHMED_ID, seniorName: 'Hajj Ahmed Bennani', linkStatus: 'ACTIF' },
        { seniorId: SENIOR_FATIMA_ID, seniorName: 'Lalla Fatima Alaoui', linkStatus: 'ACTIF' },
      ]);
    }

    const overviewMatch = pathname.match(/^\/api\/v1\/caregiver\/seniors\/([^/]+)\/overview$/);
    if (overviewMatch && req.method === 'GET') {
      const seniorId = overviewMatch[1];
      const isKhadija = actor.id === CAREGIVER_KHADIJA_ID;
      const perms = {
        canViewCheckins: true,
        canViewMedications: !isKhadija,
        canViewAppointments: !isKhadija,
        canEditReminders: !isKhadija,
        receivesAbsenceAlerts: true,
        receivesMissedDoseAlerts: !isKhadija,
        receivesHelpRequests: true,
        escalationRank: isKhadija ? 2 : 1,
      };
      const allAlerts = [
        { id: 'alert-abs-1', alertType: 'ABSENCE', status: 'OPEN', currentEscalationLevel: 1 },
        { id: 'alert-dose-1', alertType: 'MISSED_DOSE', status: 'OPEN', currentEscalationLevel: 1 },
      ];
      const checkin = state.todayCheckins.get(seniorId)?.record || null;
      return sendJson(res, 200, {
        seniorId,
        seniorName: 'Hajj Ahmed Bennani',
        grantedPermissions: perms,
        todayCheckin: perms.canViewCheckins ? checkin : null,
        todayDosesSummary: perms.canViewMedications ? { taken: 1, total: 2, adherencePercent: 98 } : null,
        upcomingMedications: perms.canViewMedications ? state.medications : null,
        upcomingAppointments: perms.canViewAppointments ? [] : null,
        openAlerts: allAlerts.filter(
          (a) =>
            (a.alertType === 'ABSENCE' && perms.receivesAbsenceAlerts) ||
            (a.alertType === 'MISSED_DOSE' && perms.receivesMissedDoseAlerts)
        ),
        openAssistanceRequests: [],
        pauseStatus: null,
      });
    }

    if (pathname === '/api/v1/admin/system-health' && req.method === 'GET') {
      if (actor.role !== 'ADMIN') {
        return sendJson(res, 403, { title: 'Forbidden', status: 403, errorCode: 'FORBIDDEN' });
      }
      return sendJson(res, 200, {
        status: 'UP',
        pushMode: 'MOCK_SSE',
        notificationsDelivered24h: 42,
        notificationsFailed24h: 0,
      });
    }

    return sendJson(res, 200, { mock: true, path: pathname, method: req.method });
  });
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const port = Number(process.env.MOCK_API_PORT || 8081);
  const server = createMockApiServer();
  server.listen(port, '0.0.0.0', () => {
    console.log(`Aman Senior OpenAPI Mock Server listening on http://localhost:${port}`);
  });
}
