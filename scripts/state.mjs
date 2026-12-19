#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import {
  computeEffectiveStatuses,
  claimTicket,
  completeTicket,
  requestHumanReview,
  blockTicket,
  renderStateMarkdown,
  saveSingleTicket,
} from './state-lib.mjs';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(__dirname, '..');

const INITIAL_TICKETS = [
  { order: 1, id: 'DOCS-00', phase: 'Phase 1', stack: 'Docs/API', title: 'Supervisor UML, MCD/MLD, OpenAPI 3.1 Contract & :8081 Mock Server', blockedBy: [], specReading: ['docs/specs/02-data-model-security-and-sync.md', 'docs/specs/03-domain-identity-and-schedule.md', 'docs/specs/04-domain-wellbeing-assistance-and-ops.md'], uiReferences: [] },
  { order: 2, id: 'INFRA-00', phase: 'Phase 1', stack: 'Infra', title: 'Conflict-Free State CLI, Zero-Secret Docker Stack & CI Gate', blockedBy: [], specReading: ['docs/specs/01-architecture-and-deep-modules.md', 'docs/specs/06-testing-demo-and-pfa-deliverables.md'], uiReferences: [] },
  { order: 3, id: 'BE-00', phase: 'Phase 1', stack: 'Backend', title: 'Spring Boot 3.4 Modulith, ArchUnit, Prod Crypto Guard & Ramadan Clock', blockedBy: ['INFRA-00'], specReading: ['docs/specs/01-architecture-and-deep-modules.md', 'docs/specs/02-data-model-security-and-sync.md'], uiReferences: [] },
  { order: 4, id: 'FE-00', phase: 'Phase 1', stack: 'Frontend', title: 'Unified Flutter App, Theme Tokens, 4 Deep Engines & Slot Shells', blockedBy: [], specReading: ['docs/specs/01-architecture-and-deep-modules.md', 'docs/specs/05-ui-design-system-and-a11y.md'], uiReferences: ['docs/design/inspiration/01-gentle-adherence-ring-and-pill-icons.png', 'docs/design/inspiration/02-soft-rounded-header-card-style.png'] },
  { order: 5, id: 'UI-00a', phase: 'Phase 1', stack: 'Design', title: 'Batch A Reference PNGs (01, 02, 05) — Unblocks FE-01 & FE-02 (24h SLA)', blockedBy: [], specReading: ['docs/specs/05-ui-design-system-and-a11y.md'], uiReferences: ['docs/design/inspiration/01-gentle-adherence-ring-and-pill-icons.png', 'docs/design/inspiration/02-soft-rounded-header-card-style.png'] },
  { order: 6, id: 'UI-00b', phase: 'Phase 2', stack: 'Design', title: 'Batch B Senior Core Reference PNGs (03, 04, 06..11) (24h SLA)', blockedBy: ['UI-00a'], specReading: ['docs/specs/05-ui-design-system-and-a11y.md'], uiReferences: ['docs/design/references/01-onboarding-consent-disclaimer-fr.png'] },
  { order: 7, id: 'UI-00c', phase: 'Phase 2', stack: 'Design', title: 'Batch C Caregiver & Admin Reference PNGs (12..16) (24h SLA)', blockedBy: ['UI-00a'], specReading: ['docs/specs/05-ui-design-system-and-a11y.md'], uiReferences: ['docs/design/references/01-onboarding-consent-disclaimer-fr.png'] },
  { order: 8, id: 'BE-01', phase: 'Phase 2', stack: 'Backend', title: 'Identity, Auth, Lockout, Disclaimer, CNDP & IdentityAccessDeniedTest', blockedBy: ['BE-00', 'DOCS-00'], specReading: ['docs/specs/02-data-model-security-and-sync.md', 'docs/specs/03-domain-identity-and-schedule.md', 'docs/api/openapi.yaml'], uiReferences: [] },
  { order: 9, id: 'BE-02', phase: 'Phase 2', stack: 'Backend', title: 'Bidirectional Pairing, 7-Toggle+Rank Permissions, Audit & PairingAccessDeniedTest', blockedBy: ['BE-01'], specReading: ['docs/specs/02-data-model-security-and-sync.md', 'docs/specs/03-domain-identity-and-schedule.md', 'docs/api/openapi.yaml'], uiReferences: [] },
  { order: 10, id: 'BE-03', phase: 'Phase 2', stack: 'Backend', title: 'Encrypted Meds (V301), Ramadan Dose State Machine, Appointments & ScheduleAccessDeniedTest', blockedBy: ['BE-02'], specReading: ['docs/specs/02-data-model-security-and-sync.md', 'docs/specs/03-domain-identity-and-schedule.md', 'docs/api/openapi.yaml'], uiReferences: [] },
  { order: 11, id: 'BE-04', phase: 'Phase 2', stack: 'Backend', title: '1-Tap Check-in + 60s Undo (V401), Ramadan Absence Escalation & WellbeingAccessDeniedTest', blockedBy: ['BE-02'], specReading: ['docs/specs/02-data-model-security-and-sync.md', 'docs/specs/04-domain-wellbeing-assistance-and-ops.md', 'docs/api/openapi.yaml'], uiReferences: [] },
  { order: 12, id: 'BE-05', phase: 'Phase 2', stack: 'Backend', title: 'Visual Contacts, Help Lifecycle, Urgent SOS (V501) & AssistanceAccessDeniedTest', blockedBy: ['BE-02'], specReading: ['docs/specs/02-data-model-security-and-sync.md', 'docs/specs/04-domain-wellbeing-assistance-and-ops.md', 'docs/api/openapi.yaml'], uiReferences: [] },
  { order: 13, id: 'BE-06', phase: 'Phase 2', stack: 'Backend', title: 'Real FCM + SSE + WhatsApp/SMS/Email Alerts, Sole MISSED_DOSE Owner & Masked Overview', blockedBy: ['BE-03', 'BE-04', 'BE-05'], specReading: ['docs/specs/01-architecture-and-deep-modules.md', 'docs/specs/04-domain-wellbeing-assistance-and-ops.md', 'docs/api/openapi.yaml'], uiReferences: [] },
  { order: 14, id: 'FE-01', phase: 'Phase 2', stack: 'Frontend', title: 'Onboarding, Consent/Disclaimer, Senior PIN Auth & CNDP Settings UI', blockedBy: ['FE-00', 'DOCS-00', 'UI-00a'], specReading: ['docs/specs/03-domain-identity-and-schedule.md', 'docs/specs/05-ui-design-system-and-a11y.md', 'docs/api/openapi.yaml'], uiReferences: ['docs/design/references/01-onboarding-consent-disclaimer-fr.png', 'docs/design/references/02-senior-pin-qr-login-ar.png'] },
  { order: 15, id: 'FE-02', phase: 'Phase 2', stack: 'Frontend', title: 'Bidirectional Pairing, 4-Step QR Onboard & 7-Toggle Permissions UI', blockedBy: ['FE-01', 'DOCS-00', 'UI-00a'], specReading: ['docs/specs/03-domain-identity-and-schedule.md', 'docs/specs/05-ui-design-system-and-a11y.md', 'docs/api/openapi.yaml'], uiReferences: ['docs/design/references/02-senior-pin-qr-login-ar.png', 'docs/design/references/05-senior-pairing-permissions-fr.png'] },
  { order: 16, id: 'FE-03', phase: 'Phase 2', stack: 'Frontend', title: 'Offline Meds Slot, Ramadan 64-Slot Local Alarms, Pill Icons & OEM Device Log', blockedBy: ['FE-01', 'DOCS-00', 'UI-00b'], specReading: ['docs/specs/03-domain-identity-and-schedule.md', 'docs/specs/05-ui-design-system-and-a11y.md', 'docs/specs/06-testing-demo-and-pfa-deliverables.md'], uiReferences: ['docs/design/references/03-senior-home-dashboard-fr.png', 'docs/design/references/04-senior-home-dashboard-ar-rtl.png', 'docs/design/references/06-senior-dose-notification-modal-fr.png', 'docs/design/references/07-senior-medications-appointments-fr.png'] },
  { order: 17, id: 'FE-04', phase: 'Phase 2', stack: 'Frontend', title: 'Snug-Style 1-Tap Check-in Slot + 10s Non-Blocking Undo & Calendar UI', blockedBy: ['FE-01', 'DOCS-00', 'UI-00b'], specReading: ['docs/specs/04-domain-wellbeing-assistance-and-ops.md', 'docs/specs/05-ui-design-system-and-a11y.md'], uiReferences: ['docs/design/references/03-senior-home-dashboard-fr.png', 'docs/design/references/08-senior-checkin-mood-calendar-fr.png'] },
  { order: 18, id: 'FE-05', phase: 'Phase 2', stack: 'Frontend', title: 'Quick Contacts (tel:/wa.me) & Help/SOS Slots UI', blockedBy: ['FE-01', 'DOCS-00', 'UI-00b'], specReading: ['docs/specs/04-domain-wellbeing-assistance-and-ops.md', 'docs/specs/05-ui-design-system-and-a11y.md'], uiReferences: ['docs/design/references/09-senior-contacts-help-request-fr.png', 'docs/design/references/10-senior-sos-urgent-fr.png'] },
  { order: 19, id: 'FE-06', phase: 'Phase 2', stack: 'Frontend', title: 'Caregiver Masked Dashboard, Live FCM+SSE Alerts & Real-Phone Closed-App Log (MVP GATE)', blockedBy: ['FE-02', 'FE-03', 'FE-04', 'FE-05', 'BE-06', 'UI-00c'], specReading: ['docs/specs/04-domain-wellbeing-assistance-and-ops.md', 'docs/specs/05-ui-design-system-and-a11y.md', 'docs/specs/06-testing-demo-and-pfa-deliverables.md'], uiReferences: ['docs/design/references/12-caregiver-multi-senior-overview-fr.png', 'docs/design/references/13-caregiver-schedule-editor-conflict-fr.png', 'docs/design/references/14-caregiver-alerts-notification-center-fr.png'] },
  { order: 20, id: 'REL-01', phase: 'Phase 3', stack: 'Release', title: 'Prod TLS + Daily Backups, CNDP Privacy Policy, Signed AAB & 14-Day Play Closed Test', blockedBy: ['BE-06', 'FE-06'], specReading: ['docs/specs/01-architecture-and-deep-modules.md', 'docs/specs/02-data-model-security-and-sync.md', 'docs/specs/06-testing-demo-and-pfa-deliverables.md'], uiReferences: [] },
  { order: 21, id: 'BE-07', phase: 'Phase 3', stack: 'Backend', title: 'Caregiver PIN Reset, Pause Mode & LWW Conflict Revisions (+5m Skew Clamp)', blockedBy: ['BE-06'], specReading: ['docs/specs/02-data-model-security-and-sync.md', 'docs/specs/03-domain-identity-and-schedule.md', 'docs/specs/04-domain-wellbeing-assistance-and-ops.md'], uiReferences: [] },
  { order: 22, id: 'BE-08', phase: 'Phase 3', stack: 'Backend', title: '7/30d Stats, Mood, Retries, 365-Day Retention Purge & Privacy-Blind Admin API', blockedBy: ['BE-06'], specReading: ['docs/specs/02-data-model-security-and-sync.md', 'docs/specs/03-domain-identity-and-schedule.md', 'docs/specs/04-domain-wellbeing-assistance-and-ops.md'], uiReferences: [] },
  { order: 23, id: 'FE-07', phase: 'Phase 3', stack: 'Frontend', title: 'Offline FR/AR/Darija Voice Assistant, Non-Blocking Mood, Themes & PIN Reset UI', blockedBy: ['FE-06', 'BE-07', 'BE-08', 'UI-00b'], specReading: ['docs/specs/04-domain-wellbeing-assistance-and-ops.md', 'docs/specs/05-ui-design-system-and-a11y.md'], uiReferences: ['docs/design/references/04-senior-home-dashboard-ar-rtl.png', 'docs/design/references/08-senior-checkin-mood-calendar-fr.png', 'docs/design/references/11-senior-voice-assistant-sheet-ar.png'] },
  { order: 24, id: 'FE-08', phase: 'Phase 3', stack: 'Frontend', title: 'Multi-Senior, Pause, Conflict Drawer, 98%-Ring Reports & Web/Mobile Admin UI', blockedBy: ['FE-06', 'BE-07', 'BE-08', 'UI-00c'], specReading: ['docs/specs/03-domain-identity-and-schedule.md', 'docs/specs/04-domain-wellbeing-assistance-and-ops.md', 'docs/specs/05-ui-design-system-and-a11y.md'], uiReferences: ['docs/design/references/12-caregiver-multi-senior-overview-fr.png', 'docs/design/references/15-caregiver-stats-adherence-dark-fr.png', 'docs/design/references/16-admin-console-web-fr.png'] },
  { order: 25, id: 'QA-01', phase: 'Phase 4', stack: 'QA / BE', title: 'Aggregated Cross-Module Zero-Leak Suite, Newman CI & Dockerized k6 (p95 < 500ms)', blockedBy: ['BE-07', 'BE-08'], specReading: ['docs/specs/06-testing-demo-and-pfa-deliverables.md'], uiReferences: [] },
  { order: 26, id: 'QA-02', phase: 'Phase 4', stack: 'QA / FE', title: 'Full-App WCAG 2.2 AA (200% Scale, Tap Targets, Contrast), RTL & Offline Sync Suite', blockedBy: ['FE-07', 'FE-08'], specReading: ['docs/specs/05-ui-design-system-and-a11y.md', 'docs/specs/06-testing-demo-and-pfa-deliverables.md'], uiReferences: [] },
  { order: 27, id: 'DOCS-01', phase: 'Phase 4', stack: 'Docs', title: 'Final EMSI PFA Test Report, Verified Traceability Matrix, Manual & Soutenance Playbook', blockedBy: ['DOCS-00', 'REL-01', 'QA-01', 'QA-02'], specReading: ['docs/superpowers/specs/2026-12-19-aman-senior-design.md', 'docs/specs/06-testing-demo-and-pfa-deliverables.md'], uiReferences: [] },
];

function ensureInitialized() {
  const dir = path.join(repoRoot, 'state', 'tickets');
  fs.mkdirSync(dir, { recursive: true });
  for (const t of INITIAL_TICKETS) {
    const f = path.join(dir, `${t.id}.json`);
    if (!fs.existsSync(f)) {
      saveSingleTicket(repoRoot, { ...t, intrinsicStatus: 'UNCLAIMED', owner: null, branch: null });
    }
  }
  const logFile = path.join(repoRoot, 'state', 'log.md');
  if (!fs.existsSync(logFile)) {
    fs.writeFileSync(logFile, '# Aman Senior — Append-Only Ticket Activity Log (`merge=union`)\n\n', 'utf8');
  }
  const blockersFile = path.join(repoRoot, 'state', 'blockers.md');
  if (!fs.existsSync(blockersFile)) {
    fs.writeFileSync(blockersFile, '# Aman Senior — Cross-Stack Contract Mismatch & Escalation Inbox (`merge=union`)\n\n', 'utf8');
  }
}

const [, , cmd = 'status', ...args] = process.argv;
ensureInitialized();

if (cmd === 'init') {
  renderStateMarkdown(repoRoot);
  console.log('Initialized 27 conflict-free ticket manifests in state/tickets/ and rendered state.md.');
} else if (cmd === 'status' || cmd === 'ready') {
  const view = computeEffectiveStatuses(repoRoot);
  for (const r of view.values()) {
    if (cmd === 'ready' && !r.effectiveStatus.startsWith('READY')) continue;
    const tag = r.isStale ? `${r.effectiveStatus} [STALE >48h]` : r.effectiveStatus;
    console.log(`${r.id.padEnd(9)} | ${r.phase.padEnd(7)} | ${tag.padEnd(23)} | ${(r.owner || '-').padEnd(12)} | ${r.title}`);
  }
} else if (cmd === 'claim') {
  const [ticketId, owner, flag] = args;
  if (!ticketId || !owner) {
    console.error('Usage: node scripts/state.mjs claim <TICKET-ID> <owner> [--reclaim-stale]');
    process.exit(1);
  }
  claimTicket(repoRoot, ticketId, owner, { reclaimStale: flag === '--reclaim-stale' });
  console.log(`Claimed ${ticketId} for ${owner}. NEXT: immediately commit state/tickets/${ticketId}.json + state/log.md and git push origin main!`);
} else if (cmd === 'review') {
  const [ticketId, ...summaryParts] = args;
  requestHumanReview(repoRoot, ticketId, summaryParts.join(' ') || 'Ready for human review');
  renderStateMarkdown(repoRoot);
  console.log(`Marked ${ticketId} as WAITING_HUMAN_REVIEW (24h review SLA started).`);
} else if (cmd === 'complete') {
  const [ticketId, ...summaryParts] = args;
  if (!ticketId) {
    console.error('Usage: node scripts/state.mjs complete <TICKET-ID> "<1-line summary>"');
    process.exit(1);
  }
  completeTicket(repoRoot, ticketId, summaryParts.join(' ') || 'Completed and verified');
  renderStateMarkdown(repoRoot);
  console.log(`Completed ${ticketId} (downstream READY tickets resolve dynamically with zero cross-file edits).`);
} else if (cmd === 'block') {
  const [ticketId, ...reasonParts] = args;
  if (!ticketId || !reasonParts.length) {
    console.error('Usage: node scripts/state.mjs block <TICKET-ID> "<contract mismatch reason>"');
    process.exit(1);
  }
  blockTicket(repoRoot, ticketId, reasonParts.join(' '));
  console.log(`Logged contract blocker for ${ticketId} in state/blockers.md.`);
} else if (cmd === 'render') {
  renderStateMarkdown(repoRoot);
  console.log('Rendered state.md snapshot.');
} else {
  console.error(`Unknown command: ${cmd}. Expected: status | ready | claim | review | complete | block | render | init`);
  process.exit(1);
}
