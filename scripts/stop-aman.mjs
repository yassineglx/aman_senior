#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(__dirname, '..');
const sessionFile = path.join(repoRoot, '.aman-runtime', 'session.json');
const isWindows = process.platform === 'win32';

function killPidTree(pid) {
  if (!pid) return;
  try {
    if (isWindows) {
      spawnSync('taskkill', ['/PID', String(pid), '/T', '/F'], { stdio: 'ignore' });
    } else {
      process.kill(pid, 'SIGTERM');
    }
  } catch {
    // Already stopped
  }
}

if (!fs.existsSync(sessionFile)) {
  console.log('[Aman Senior] No active launcher session found.');
  process.exit(0);
}

const session = JSON.parse(fs.readFileSync(sessionFile, 'utf8'));
killPidTree(session.webPid);
killPidTree(session.backendPid);

if (session.mode === 'docker') {
  spawnSync('docker', ['compose', 'stop', 'backend', 'mailpit', 'postgres'], {
    cwd: repoRoot,
    stdio: 'inherit',
    shell: isWindows,
  });
}

fs.unlinkSync(sessionFile);
console.log(`[Aman Senior] Stopped (${session.mode}, was ${session.webUrl}).`);
