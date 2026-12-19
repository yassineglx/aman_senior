import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {
  computeEffectiveStatuses,
  claimTicket,
  completeTicket,
  requestHumanReview,
  blockTicket,
} from './state-lib.mjs';

function makeTempStateDir() {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'aman-state-test-'));
  fs.mkdirSync(path.join(root, 'state', 'tickets'), { recursive: true });
  fs.writeFileSync(path.join(root, 'state', 'log.md'), '# Log\n');
  fs.writeFileSync(path.join(root, 'state', 'blockers.md'), '# Blockers\n');
  return root;
}

function writeTicket(root, ticket) {
  fs.writeFileSync(
    path.join(root, 'state', 'tickets', `${ticket.id}.json`),
    JSON.stringify(ticket, null, 2) + '\n'
  );
}

test('computes READY dynamically and completeTicket never touches downstream files', () => {
  const root = makeTempStateDir();
  writeTicket(root, {
    id: 'INFRA-00',
    phase: 'Phase 1',
    stack: 'Infra',
    title: 'Infra scaffold',
    intrinsicStatus: 'UNCLAIMED',
    blockedBy: [],
  });
  writeTicket(root, {
    id: 'BE-00',
    phase: 'Phase 1',
    stack: 'Backend',
    title: 'Backend scaffold',
    intrinsicStatus: 'UNCLAIMED',
    blockedBy: ['INFRA-00'],
  });

  const now = new Date('2026-12-19T15:00:00Z');
  let view = computeEffectiveStatuses(root, now);
  assert.equal(view.get('INFRA-00').effectiveStatus, 'READY');
  assert.equal(view.get('BE-00').effectiveStatus, 'BLOCKED');

  claimTicket(root, 'INFRA-00', 'yassine', { now });
  const be00Before = fs.readFileSync(path.join(root, 'state', 'tickets', 'BE-00.json'), 'utf8');
  completeTicket(root, 'INFRA-00', 'Infra done', { now });
  const be00After = fs.readFileSync(path.join(root, 'state', 'tickets', 'BE-00.json'), 'utf8');

  // Zero mutation on downstream ticket file -> zero git merge conflicts!
  assert.equal(be00Before, be00After);

  view = computeEffectiveStatuses(root, now);
  assert.equal(view.get('INFRA-00').effectiveStatus, 'DONE');
  assert.equal(view.get('BE-00').effectiveStatus, 'READY');
});

test('enforces atomic active claims and allows reclaiming >48h stale claims', () => {
  const root = makeTempStateDir();
  writeTicket(root, {
    id: 'FE-00',
    phase: 'Phase 1',
    stack: 'Frontend',
    title: 'Flutter scaffold',
    intrinsicStatus: 'UNCLAIMED',
    blockedBy: [],
  });

  const t0 = new Date('2026-12-19T10:00:00Z');
  claimTicket(root, 'FE-00', 'dev-a', { now: t0 });

  // Second claim within 48h must fail
  const t1 = new Date('2026-12-20T10:00:00Z');
  assert.throws(() => claimTicket(root, 'FE-00', 'dev-b', { now: t1 }), /already IN_PROGRESS/);

  // After 49h, status flags STALE and --reclaim-stale succeeds
  const tStale = new Date('2026-12-21T11:30:00Z');
  const view = computeEffectiveStatuses(root, tStale);
  assert.equal(view.get('FE-00').isStale, true);

  claimTicket(root, 'FE-00', 'dev-b', { now: tStale, reclaimStale: true });
  const updated = JSON.parse(fs.readFileSync(path.join(root, 'state', 'tickets', 'FE-00.json'), 'utf8'));
  assert.equal(updated.owner, 'dev-b');
});

test('enforces WAITING_HUMAN_REVIEW gate and unlocks PROVISIONAL_UI after 24h SLA', () => {
  const root = makeTempStateDir();
  writeTicket(root, {
    id: 'UI-00a',
    phase: 'Phase 1',
    stack: 'Design',
    title: 'Batch A PNGs',
    intrinsicStatus: 'IN_PROGRESS',
    blockedBy: [],
    owner: 'dev-b',
  });
  writeTicket(root, {
    id: 'FE-01',
    phase: 'Phase 2',
    stack: 'Frontend',
    title: 'Onboarding UI',
    intrinsicStatus: 'UNCLAIMED',
    blockedBy: ['UI-00a'],
  });

  const tReview = new Date('2026-12-19T12:00:00Z');
  requestHumanReview(root, 'UI-00a', '3 PNGs generated', { now: tReview });

  // Within 24h, FE-01 stays BLOCKED
  let view = computeEffectiveStatuses(root, new Date('2026-12-19T20:00:00Z'));
  assert.equal(view.get('UI-00a').effectiveStatus, 'WAITING_HUMAN_REVIEW');
  assert.equal(view.get('FE-01').effectiveStatus, 'BLOCKED');

  // After 25h unreviewed, FE-01 becomes READY (PROVISIONAL_UI)
  view = computeEffectiveStatuses(root, new Date('2026-12-20T13:05:00Z'));
  assert.equal(view.get('FE-01').effectiveStatus, 'READY_PROVISIONAL_UI');
});

test('records cross-stack contract mismatch in state/blockers.md', () => {
  const root = makeTempStateDir();
  writeTicket(root, {
    id: 'FE-02',
    phase: 'Phase 2',
    stack: 'Frontend',
    title: 'Pairing UI',
    intrinsicStatus: 'IN_PROGRESS',
    blockedBy: [],
    owner: 'dev-b',
  });

  blockTicket(root, 'FE-02', 'POST /invitations missing prefillSenior in backend', {
    now: new Date('2026-12-19T16:00:00Z'),
  });
  const blockers = fs.readFileSync(path.join(root, 'state', 'blockers.md'), 'utf8');
  assert.match(blockers, /FE-02/);
  assert.match(blockers, /prefillSenior/);
});
