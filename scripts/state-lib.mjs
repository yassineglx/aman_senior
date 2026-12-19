import fs from 'node:fs';
import path from 'node:path';

const STALE_HOURS = 48;
const UI_REVIEW_SLA_HOURS = 24;

export function loadTickets(repoRoot) {
  const dir = path.join(repoRoot, 'state', 'tickets');
  if (!fs.existsSync(dir)) return [];
  const files = fs.readdirSync(dir).filter((f) => f.endsWith('.json')).sort();
  return files
    .map((f) => JSON.parse(fs.readFileSync(path.join(dir, f), 'utf8')))
    .sort((a, b) => (a.order ?? 999) - (b.order ?? 999) || a.id.localeCompare(b.id));
}

export function saveSingleTicket(repoRoot, ticket) {
  const file = path.join(repoRoot, 'state', 'tickets', `${ticket.id}.json`);
  fs.writeFileSync(file, JSON.stringify(ticket, null, 2) + '\n', 'utf8');
}

export function appendUnionLine(filePath, line) {
  fs.mkdirSync(path.dirname(filePath), { recursive: true });
  if (!fs.existsSync(filePath)) {
    fs.writeFileSync(filePath, '', 'utf8');
  }
  fs.appendFileSync(filePath, line.trimEnd() + '\n', 'utf8');
}

export function computeEffectiveStatuses(repoRoot, now = new Date()) {
  const tickets = loadTickets(repoRoot);
  const byId = new Map(tickets.map((t) => [t.id, t]));
  const result = new Map();

  for (const t of tickets) {
    const intrinsic = t.intrinsicStatus || 'UNCLAIMED';
    let isStale = false;
    let isReviewSlaExpired = false;

    if (intrinsic === 'IN_PROGRESS' && t.claimedAt) {
      const elapsedHrs = (now.getTime() - new Date(t.claimedAt).getTime()) / 3_600_000;
      if (elapsedHrs > STALE_HOURS) isStale = true;
    }

    if (intrinsic === 'WAITING_HUMAN_REVIEW' && t.reviewRequestedAt) {
      const elapsedHrs = (now.getTime() - new Date(t.reviewRequestedAt).getTime()) / 3_600_000;
      if (elapsedHrs > UI_REVIEW_SLA_HOURS) isReviewSlaExpired = true;
    }

    let effectiveStatus = intrinsic;
    if (intrinsic === 'UNCLAIMED') {
      const blockers = t.blockedBy || [];
      let allDone = true;
      let reliesOnProvisionalUi = false;

      for (const bId of blockers) {
        const b = byId.get(bId);
        if (!b) {
          allDone = false;
          break;
        }
        if (b.intrinsicStatus === 'DONE') {
          continue;
        }
        if (
          bId.startsWith('UI-00') &&
          b.intrinsicStatus === 'WAITING_HUMAN_REVIEW' &&
          b.reviewRequestedAt &&
          (now.getTime() - new Date(b.reviewRequestedAt).getTime()) / 3_600_000 > UI_REVIEW_SLA_HOURS
        ) {
          reliesOnProvisionalUi = true;
          continue;
        }
        allDone = false;
        break;
      }

      if (!allDone) {
        effectiveStatus = 'BLOCKED';
      } else if (reliesOnProvisionalUi) {
        effectiveStatus = 'READY_PROVISIONAL_UI';
      } else {
        effectiveStatus = 'READY';
      }
    }

    result.set(t.id, {
      ...t,
      effectiveStatus,
      isStale,
      isReviewSlaExpired,
    });
  }
  return result;
}

export function claimTicket(repoRoot, ticketId, owner, opts = {}) {
  const now = opts.now || new Date();
  const view = computeEffectiveStatuses(repoRoot, now);
  const t = view.get(ticketId);
  if (!t) throw new Error(`Unknown ticket: ${ticketId}`);

  if (t.intrinsicStatus === 'IN_PROGRESS') {
    if (!(t.isStale && opts.reclaimStale)) {
      throw new Error(
        `Ticket ${ticketId} is already IN_PROGRESS by ${t.owner} (claimedAt=${t.claimedAt}). Wait 48h or pass --reclaim-stale if >48h idle.`
      );
    }
  } else if (t.effectiveStatus !== 'READY' && t.effectiveStatus !== 'READY_PROVISIONAL_UI') {
    throw new Error(
      `Ticket ${ticketId} is not READY (current effective status: ${t.effectiveStatus}, blockedBy: ${(t.blockedBy || []).join(', ')})`
    );
  }

  const raw = JSON.parse(
    fs.readFileSync(path.join(repoRoot, 'state', 'tickets', `${ticketId}.json`), 'utf8')
  );
  raw.intrinsicStatus = 'IN_PROGRESS';
  raw.owner = owner;
  raw.branch = opts.branch || `ticket/${ticketId.toLowerCase()}`;
  raw.claimedAt = now.toISOString();
  saveSingleTicket(repoRoot, raw);

  appendUnionLine(
    path.join(repoRoot, 'state', 'log.md'),
    `- \`${now.toISOString()}\` — \`CLAIM\` — \`${ticketId}\` claimed by **${owner}** on \`${raw.branch}\``
  );
  return raw;
}

export function requestHumanReview(repoRoot, ticketId, summary, opts = {}) {
  const now = opts.now || new Date();
  const file = path.join(repoRoot, 'state', 'tickets', `${ticketId}.json`);
  if (!fs.existsSync(file)) throw new Error(`Unknown ticket: ${ticketId}`);
  const raw = JSON.parse(fs.readFileSync(file, 'utf8'));
  raw.intrinsicStatus = 'WAITING_HUMAN_REVIEW';
  raw.reviewRequestedAt = now.toISOString();
  saveSingleTicket(repoRoot, raw);

  appendUnionLine(
    path.join(repoRoot, 'state', 'log.md'),
    `- \`${now.toISOString()}\` — \`WAITING_HUMAN_REVIEW\` — \`${ticketId}\` — ${summary}`
  );
  return raw;
}

export function completeTicket(repoRoot, ticketId, summary, opts = {}) {
  const now = opts.now || new Date();
  const file = path.join(repoRoot, 'state', 'tickets', `${ticketId}.json`);
  if (!fs.existsSync(file)) throw new Error(`Unknown ticket: ${ticketId}`);
  const raw = JSON.parse(fs.readFileSync(file, 'utf8'));
  raw.intrinsicStatus = 'DONE';
  raw.completedAt = now.toISOString();
  saveSingleTicket(repoRoot, raw);

  appendUnionLine(
    path.join(repoRoot, 'state', 'log.md'),
    `- \`${now.toISOString()}\` — \`DONE\` — \`${ticketId}\` — ${summary}`
  );
  return raw;
}

export function blockTicket(repoRoot, ticketId, reason, opts = {}) {
  const now = opts.now || new Date();
  const file = path.join(repoRoot, 'state', 'tickets', `${ticketId}.json`);
  if (!fs.existsSync(file)) throw new Error(`Unknown ticket: ${ticketId}`);
  const raw = JSON.parse(fs.readFileSync(file, 'utf8'));
  raw.intrinsicStatus = 'CONTRACT_BLOCKED';
  raw.blockedReason = reason;
  saveSingleTicket(repoRoot, raw);

  appendUnionLine(
    path.join(repoRoot, 'state', 'blockers.md'),
    `- \`${now.toISOString()}\` — **\`${ticketId}\`** (\`${raw.owner || 'unassigned'}\`): ${reason}`
  );
  appendUnionLine(
    path.join(repoRoot, 'state', 'log.md'),
    `- \`${now.toISOString()}\` — \`BLOCKED\` — \`${ticketId}\` — ${reason}`
  );
  return raw;
}

export function renderStateMarkdown(repoRoot, now = new Date()) {
  const view = computeEffectiveStatuses(repoRoot, now);
  const rows = [...view.values()];
  const readyIds = rows
    .filter((r) => r.effectiveStatus === 'READY' || r.effectiveStatus === 'READY_PROVISIONAL_UI')
    .map((r) => `\`${r.id}\``);

  const lines = [
    '# Aman Senior — Live Multi-Agent State Snapshot (`state.md`)',
    '',
    '> **AUTO-COMPUTED VIEW — DO NOT HAND-EDIT `READY` OR `BLOCKED` IN THIS FILE!**',
    '> Authoritative ticket state lives in isolated per-ticket files under [`state/tickets/<ID>.json`](./state/tickets/) to guarantee **zero Git merge conflicts** across parallel branches.',
    '> Always run **`node scripts/state.mjs status`** for live computed `READY` / `STALE (>48h)` / `PROVISIONAL_UI (>24h)` state, and see [`state/blockers.md`](./state/blockers.md) for any cross-stack contract issues.',
    '',
    `- **Currently Claimable (\`READY\`):** ${readyIds.length ? readyIds.join(', ') : '_None_'}`,
    '',
    '| ID | Phase | Stack | Vertical Slice Title | Computed Status | Blocked By | Owner | Branch |',
    '|---|---|---|---|---|---|---|---|',
  ];

  for (const r of rows) {
    const badge = r.isStale
      ? `${r.effectiveStatus} [STALE >48h]`
      : r.isReviewSlaExpired
        ? `${r.effectiveStatus} [>24h SLA]`
        : r.effectiveStatus;
    const deps = (r.blockedBy || []).length ? r.blockedBy.map((d) => `\`${d}\``).join(', ') : '—';
    lines.push(
      `| \`${r.id}\` | ${r.phase} | ${r.stack} | ${r.title} | \`${badge}\` | ${deps} | ${r.owner || '—'} | ${r.branch ? `\`${r.branch}\`` : '—'} |`
    );
  }

  lines.push('', '---', '', 'See [`state/log.md`](./state/log.md) for append-only session history and [`AGENTS.md`](./AGENTS.md) for the atomic claim-and-push protocol.', '');
  const content = lines.join('\n');
  fs.writeFileSync(path.join(repoRoot, 'state.md'), content, 'utf8');
  return content;
}
