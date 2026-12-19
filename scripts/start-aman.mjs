#!/usr/bin/env node
import fs from 'node:fs';
import net from 'node:net';
import os from 'node:os';
import path from 'node:path';
import { spawn, spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(__dirname, '..');
const runtimeDir = path.join(repoRoot, '.aman-runtime');
const sessionFile = path.join(runtimeDir, 'session.json');
const webStampFile = path.join(runtimeDir, 'web-build.stamp');
const webRoot = path.join(repoRoot, 'app', 'build', 'web');
const webIndex = path.join(webRoot, 'index.html');
const backendDir = path.join(repoRoot, 'backend');
const appDir = path.join(repoRoot, 'app');

const isWindows = process.platform === 'win32';
const DEFAULT_MODE = 'auto';

function parseArgs(argv) {
  const opts = {
    mode: DEFAULT_MODE,
    rebuild: false,
    detach: false,
    openBrowser: true,
    apiPort: null,
    webPort: null,
  };
  for (const arg of argv) {
    if (arg.startsWith('--mode=')) opts.mode = arg.slice(7).toLowerCase();
    else if (arg === '--rebuild') opts.rebuild = true;
    else if (arg === '--detach') opts.detach = true;
    else if (arg === '--no-open') opts.openBrowser = false;
    else if (arg === '--open') opts.openBrowser = true;
    else if (arg.startsWith('--api-port=')) opts.apiPort = Number(arg.slice(11));
    else if (arg.startsWith('--web-port=')) opts.webPort = Number(arg.slice(11));
    else if (arg === '--help' || arg === '-h') {
      printHelp();
      process.exit(0);
    } else {
      console.error(`Unknown option: ${arg}`);
      printHelp();
      process.exit(1);
    }
  }
  if (!['auto', 'local', 'docker', 'mock'].includes(opts.mode)) {
    console.error(`Invalid --mode=${opts.mode}. Choose auto | local | docker | mock.`);
    process.exit(1);
  }
  return opts;
}

function printHelp() {
  console.log(`
Aman Senior — Universal Cross-OS Launcher

Usage:
  node scripts/start-aman.mjs [options]

Options:
  --mode=auto|local|docker|mock   Backend mode (default: auto)
                                  auto: prefers Java 21 local Spring Boot (no Docker needed),
                                        then Docker Compose, then zero-dep :8081 OpenAPI mock.
  --api-port=<port>               Preferred backend port (auto-picks free port if busy)
  --web-port=<port>               Preferred web UI port (auto-picks free port if busy)
  --rebuild                       Force rebuilding app/build/web even if up to date
  --detach                        Start in background and exit once healthy
  --no-open                       Do not open browser automatically
  -h, --help                      Show this help
`.trim());
}

function ensureDir(dir) {
  fs.mkdirSync(dir, { recursive: true });
}

function canBindPort(port, host) {
  return new Promise((resolve) => {
    const tester = net.createServer();
    tester.unref();
    tester.once('error', () => resolve(false));
    tester.once('listening', () => {
      tester.close(() => resolve(true));
    });
    if (host) tester.listen(port, host);
    else tester.listen(port);
  });
}

async function findFreePort(startPort, maxTries = 30) {
  for (let port = startPort; port < startPort + maxTries; port += 1) {
    const okAny = await canBindPort(port);
    const okIpv4 = okAny && (await canBindPort(port, '127.0.0.1'));
    if (okIpv4) return port;
  }
  throw new Error(`No free port found in range ${startPort}-${startPort + maxTries - 1}`);
}

function runCmdSync(cmd, args, opts = {}) {
  if (isWindows) {
    const safeCmd = cmd.includes(' ') ? `"${cmd}"` : cmd;
    const safeArgs = args.map((a) => (a.includes(' ') ? `"${a}"` : a)).join(' ');
    return spawnSync('cmd.exe', ['/d', '/s', '/c', `${safeCmd} ${safeArgs}`.trim()], opts);
  }
  return spawnSync(cmd, args, opts);
}

function isCommandAvailable(cmd, args = ['--version']) {
  const res = runCmdSync(cmd, args, { stdio: 'pipe', encoding: 'utf8' });
  return res.status === 0;
}

function getJavaMajorVersion() {
  const res = runCmdSync('java', ['-version'], { stdio: 'pipe', encoding: 'utf8' });
  if (res.status !== 0) return 0;
  const output = `${res.stdout || ''}\n${res.stderr || ''}`;
  const m = output.match(/version\s+"(\d+)(?:\.(\d+))?/i);
  if (!m) return 0;
  const major = Number(m[1]);
  return major === 1 ? Number(m[2] || 0) : major;
}

function isDockerRunning() {
  const res = runCmdSync('docker', ['info'], { stdio: 'ignore' });
  return res.status === 0;
}

function resolveFlutterBinary() {
  if (isCommandAvailable(isWindows ? 'flutter.bat' : 'flutter', ['--version'])) {
    return isWindows ? 'flutter.bat' : 'flutter';
  }
  const candidates = isWindows
    ? [
        'D:\\flutter\\bin\\flutter.bat',
        'C:\\flutter\\bin\\flutter.bat',
        'C:\\src\\flutter\\bin\\flutter.bat',
        path.join(os.homedir(), 'flutter', 'bin', 'flutter.bat'),
      ]
    : [
        path.join(os.homedir(), 'flutter', 'bin', 'flutter'),
        path.join(os.homedir(), 'development', 'flutter', 'bin', 'flutter'),
        '/opt/flutter/bin/flutter',
        '/usr/local/bin/flutter',
      ];
  for (const c of candidates) {
    if (fs.existsSync(c)) return c;
  }
  return null;
}

function pickTempDir() {
  const repoTmp = path.join(runtimeDir, 'tmp');
  ensureDir(repoTmp);
  return repoTmp;
}

function buildChildEnv(extra = {}) {
  const tmpDir = pickTempDir();
  const env = { ...process.env, ...extra };
  env.TEMP = tmpDir;
  env.TMP = tmpDir;
  env.TMPDIR = tmpDir;
  const existingJavaOpts = env.JAVA_TOOL_OPTIONS || '';
  if (!existingJavaOpts.includes('java.io.tmpdir')) {
    env.JAVA_TOOL_OPTIONS = `${existingJavaOpts} -Djava.io.tmpdir=${tmpDir}`.trim();
  }
  const flutterBin = resolveFlutterBinary();
  if (flutterBin && path.isAbsolute(flutterBin)) {
    const dir = path.dirname(flutterBin);
    const sep = path.delimiter;
    env.PATH = `${dir}${sep}${env.PATH || ''}`;
  }
  return env;
}

function latestMtimeMs(targetPath) {
  if (!fs.existsSync(targetPath)) return 0;
  const stat = fs.statSync(targetPath);
  if (!stat.isDirectory()) return stat.mtimeMs;
  let newest = stat.mtimeMs;
  for (const entry of fs.readdirSync(targetPath, { withFileTypes: true })) {
    if (entry.name.startsWith('.') || entry.name === 'build') continue;
    const child = latestMtimeMs(path.join(targetPath, entry.name));
    if (child > newest) newest = child;
  }
  return newest;
}

function needsWebBuild(forceRebuild) {
  if (forceRebuild || !fs.existsSync(webIndex)) return true;
  if (!fs.existsSync(webStampFile)) return true;
  const stamp = fs.readFileSync(webStampFile, 'utf8').trim();
  if (!stamp.startsWith('SAME_ORIGIN|')) return true;
  const builtAt = Number(stamp.split('|')[1] || 0);
  const newestSource = Math.max(
    latestMtimeMs(path.join(appDir, 'lib')),
    latestMtimeMs(path.join(appDir, 'pubspec.yaml')),
    latestMtimeMs(path.join(appDir, 'l10n.yaml'))
  );
  return newestSource > builtAt;
}

function buildFlutterWeb(env) {
  const flutterBin = resolveFlutterBinary();
  if (!flutterBin) {
    if (fs.existsSync(webIndex)) {
      console.warn('[Aman Launcher] Flutter SDK not found; serving existing app/build/web bundle.');
      return;
    }
    throw new Error(
      'Flutter SDK not found and app/build/web does not exist yet. Install Flutter (https://flutter.dev) or add it to PATH.'
    );
  }
  console.log('[Aman Launcher] Building Flutter Web (API_BASE_URL=SAME_ORIGIN)...');
  const buildArgs = ['build', 'web', '--no-wasm-dry-run', '--dart-define=API_BASE_URL=SAME_ORIGIN'];
  const pubGet = runCmdSync(flutterBin, ['pub', 'get'], { cwd: appDir, env, stdio: 'inherit' });
  if (pubGet.status !== 0) throw new Error('flutter pub get failed');
  const res = runCmdSync(flutterBin, buildArgs, { cwd: appDir, env, stdio: 'inherit' });
  if (res.status !== 0) throw new Error('flutter build web failed');
  ensureDir(runtimeDir);
  fs.writeFileSync(webStampFile, `SAME_ORIGIN|${Date.now()}\n`, 'utf8');
}

async function waitForHttp(url, timeoutMs, isExited = () => false) {
  const deadline = Date.now() + timeoutMs;
  while (Date.now() < deadline) {
    if (isExited()) {
      throw new Error(`Process exited early while waiting for ${url}`);
    }
    try {
      const res = await fetch(url, { signal: AbortSignal.timeout(2500) });
      if (res.ok) return true;
    } catch {
      // keep polling until deadline
    }
    await new Promise((r) => setTimeout(r, 1000));
  }
  throw new Error(`Timed out waiting for ${url} after ${Math.round(timeoutMs / 1000)}s`);
}

function chooseMode(requested) {
  if (requested !== 'auto') return requested;
  if (getJavaMajorVersion() >= 21) return 'local';
  if (isDockerRunning()) return 'docker';
  return 'mock';
}

function openUrlInBrowser(url) {
  try {
    if (isWindows) {
      spawn('cmd.exe', ['/c', 'start', '', url], { detached: true, stdio: 'ignore' }).unref();
    } else if (process.platform === 'darwin') {
      spawn('open', [url], { detached: true, stdio: 'ignore' }).unref();
    } else {
      spawn('xdg-open', [url], { detached: true, stdio: 'ignore' }).unref();
    }
  } catch {
    // Non-fatal on headless environments
  }
}

function killPidTree(pid) {
  if (!pid) return;
  try {
    if (isWindows) {
      spawnSync('taskkill', ['/PID', String(pid), '/T', '/F'], { stdio: 'ignore' });
    } else {
      process.kill(pid, 'SIGTERM');
    }
  } catch {
    // Already exited
  }
}

function getLanIpv4() {
  const nets = os.networkInterfaces();
  for (const name of Object.keys(nets)) {
    for (const info of nets[name] || []) {
      if (info.family === 'IPv4' && !info.internal) return info.address;
    }
  }
  return null;
}

function printBanner({ mode, apiPort, webPort, webUrl, apiUrl, backendLog, webLog }) {
  const lanIp = getLanIpv4();
  console.log('');
  console.log('====================================================================');
  console.log('  Aman Senior is RUNNING and ready for every user!');
  console.log('====================================================================');
  console.log(`  App Web URL    : ${webUrl}`);
  console.log(`  Phone Simulator: ${webUrl}/sim   (Senior + Caregiver side-by-side)`);
  if (lanIp) {
    console.log(`  Real Phone LAN : http://${lanIp}:${webPort}   (open on same Wi-Fi!)`);
  }
  console.log(`  Backend API    : ${apiUrl}   (mode: ${mode})`);
  console.log(`  Health Check   : ${webUrl}/actuator/health`);
  if (mode === 'local' || mode === 'docker') {
    console.log(`  Swagger UI     : ${webUrl}/swagger-ui.html`);
  }
  if (mode === 'docker') {
    console.log('  Mailpit Inbox  : http://localhost:8025');
  }
  if (backendLog) console.log(`  Backend Log    : ${backendLog}`);
  if (webLog) console.log(`  Web Proxy Log  : ${webLog}`);
  console.log('');
  console.log('  Demo Accounts (synthetic Moroccan family — RG-8):');
  console.log('    Senior 1  : +212600000001  |  PIN: 1234  (or ١٢٣٤)  — Hajj Ahmed');
  console.log('    Senior 2  : +212600000002  |  PIN: 5678             — Lalla Fatima');
  console.log('    Caregiver : youssef.demo@amansenior.ma  |  DemoPass123!  (Full)');
  console.log('    Caregiver : khadija.demo@amansenior.ma  |  DemoPass123!  (Masked meds)');
  console.log('    Admin     : admin.demo@amansenior.ma    |  AdminPass123! (Privacy-blind)');
  console.log('');
  console.log('  Stop anytime with: node scripts/stop-aman.mjs  (or ./stop-aman.ps1 / ./stop-aman.sh)');
  console.log('====================================================================');
  console.log('');
  void apiPort;
  void webPort;
}

async function stopPreviousIfRunning() {
  if (!fs.existsSync(sessionFile)) return;
  try {
    const prev = JSON.parse(fs.readFileSync(sessionFile, 'utf8'));
    if (prev.webPid) killPidTree(prev.webPid);
    if (prev.backendPid) killPidTree(prev.backendPid);
    if (prev.mode === 'docker') {
      runCmdSync('docker', ['compose', 'stop', 'backend', 'mailpit', 'postgres'], {
        cwd: repoRoot,
        stdio: 'ignore',
      });
    }
  } catch {
    // Ignore stale session metadata
  }
  try {
    fs.unlinkSync(sessionFile);
  } catch {
    // Ignore
  }
}

async function main() {
  const opts = parseArgs(process.argv.slice(2));
  ensureDir(runtimeDir);
  await stopPreviousIfRunning();

  const mode = chooseMode(opts.mode);
  const env = buildChildEnv();
  const preferredApiPort = opts.apiPort || (mode === 'mock' ? 8081 : 8080);
  const apiPort = await findFreePort(preferredApiPort);
  const webPort = await findFreePort(opts.webPort || 3000);

  if (mode === 'local' && getJavaMajorVersion() < 21) {
    throw new Error('Java 21+ is required for --mode=local. Use --mode=docker or --mode=mock instead.');
  }
  if (mode === 'docker' && !isDockerRunning()) {
    throw new Error('Docker daemon is not running. Start Docker Desktop or use --mode=local / --mode=mock.');
  }

  console.log(`[Aman Launcher] Selected mode: ${mode} (API :${apiPort}, Web :${webPort})`);

  if (needsWebBuild(opts.rebuild)) {
    buildFlutterWeb(env);
  } else {
    console.log('[Aman Launcher] Reusing up-to-date app/build/web bundle (use --rebuild to force).');
  }

  const backendLogPath = path.join(runtimeDir, 'backend.log');
  const webLogPath = path.join(runtimeDir, 'web.log');
  const backendLogFd = fs.openSync(backendLogPath, 'w');
  const webLogFd = fs.openSync(webLogPath, 'w');

  let backendChild = null;
  let backendExited = false;

  if (mode === 'docker') {
    console.log('[Aman Launcher] Starting Docker Compose (postgres + mailpit + backend)...');
    const dcEnv = buildChildEnv({ BACKEND_PORT: String(apiPort) });
    const up = runCmdSync('docker', ['compose', 'up', '-d', 'postgres', 'mailpit', 'backend'], {
      cwd: repoRoot,
      env: dcEnv,
      stdio: 'inherit',
    });
    if (up.status !== 0) {
      fs.closeSync(backendLogFd);
      fs.closeSync(webLogFd);
      throw new Error('docker compose up failed');
    }
  } else if (mode === 'local') {
    console.log(`[Aman Launcher] Starting Spring Boot (local,demo) on :${apiPort}...`);
  const mvnCmd = isWindows ? path.join(backendDir, 'mvnw.cmd') : path.join(backendDir, 'mvnw');
    if (!isWindows) {
      try {
        fs.chmodSync(mvnCmd, 0o755);
      } catch {
        // Ignore
      }
    }
    const mvnArgs = [
      'spring-boot:run',
      '-Dspring-boot.run.profiles=local,demo',
      `-Dspring-boot.run.arguments=--server.port=${apiPort}`,
    ];
    backendChild = isWindows
      ? spawn('cmd.exe', ['/d', '/s', '/c', `${mvnCmd.includes(' ') ? `"${mvnCmd}"` : mvnCmd} ${mvnArgs.join(' ')}`], {
          cwd: backendDir,
          env,
          detached: opts.detach,
          stdio: ['ignore', backendLogFd, backendLogFd],
        })
      : spawn(mvnCmd, mvnArgs, {
          cwd: backendDir,
          env,
          detached: opts.detach,
          stdio: ['ignore', backendLogFd, backendLogFd],
        });
    backendChild.once('exit', () => {
      backendExited = true;
    });
    if (opts.detach) backendChild.unref();
  } else {
    console.log(`[Aman Launcher] Starting zero-dependency OpenAPI Mock API on :${apiPort}...`);
    backendChild = spawn(process.execPath, [path.join(repoRoot, 'scripts', 'mock-api-server.mjs')], {
      cwd: repoRoot,
      env: buildChildEnv({ MOCK_API_PORT: String(apiPort) }),
      detached: opts.detach,
      stdio: ['ignore', backendLogFd, backendLogFd],
    });
    backendChild.once('exit', () => {
      backendExited = true;
    });
    if (opts.detach) backendChild.unref();
  }

  console.log(`[Aman Launcher] Starting Web UI & same-origin API proxy on :${webPort}...`);
  const webChild = spawn(process.execPath, [path.join(repoRoot, 'scripts', 'serve-web.mjs')], {
    cwd: repoRoot,
    env: buildChildEnv({
      AMAN_WEB_PORT: String(webPort),
      AMAN_API_PORT: String(apiPort),
      AMAN_API_HOST: '127.0.0.1',
      AMAN_BACKEND_MODE: mode,
    }),
    detached: opts.detach,
    stdio: ['ignore', webLogFd, webLogFd],
  });
  let webExited = false;
  webChild.once('exit', () => {
    webExited = true;
  });
  if (opts.detach) webChild.unref();

  const apiUrl = `http://localhost:${apiPort}`;
  const webUrl = `http://localhost:${webPort}`;

  const cleanupOnError = () => {
    killPidTree(webChild.pid);
    if (backendChild) killPidTree(backendChild.pid);
  };

  try {
    console.log(`[Aman Launcher] Waiting for backend health at ${apiUrl}/actuator/health ...`);
    await waitForHttp(`${apiUrl}/actuator/health`, mode === 'mock' ? 15_000 : 120_000, () => backendExited);
    await waitForHttp(`${webUrl}/__aman_launcher_status`, 15_000, () => webExited);
  } catch (err) {
    cleanupOnError();
    const tail = fs.existsSync(backendLogPath)
      ? fs.readFileSync(backendLogPath, 'utf8').split(/\r?\n/).slice(-25).join('\n')
      : '';
    throw new Error(`${err.message}\n--- Backend log tail ---\n${tail}`);
  }

  const session = {
    startedAt: new Date().toISOString(),
    mode,
    apiPort,
    webPort,
    apiUrl,
    webUrl,
    backendPid: backendChild?.pid ?? null,
    webPid: webChild.pid ?? null,
    backendLog: backendLogPath,
    webLog: webLogPath,
  };
  fs.writeFileSync(sessionFile, JSON.stringify(session, null, 2) + '\n', 'utf8');

  printBanner(session);

  if (opts.openBrowser) {
    openUrlInBrowser(webUrl);
  }

  if (opts.detach) {
    fs.closeSync(backendLogFd);
    fs.closeSync(webLogFd);
    return;
  }

  const shutdown = () => {
    console.log('\n[Aman Launcher] Stopping Aman Senior...');
    cleanupOnError();
    if (mode === 'docker') {
      try {
        runCmdSync('docker', ['compose', 'stop', 'backend', 'mailpit', 'postgres'], {
          cwd: repoRoot,
          stdio: 'inherit',
        });
      } catch {
        // Ignore
      }
    }
    try {
      fs.unlinkSync(sessionFile);
    } catch {
      // Ignore
    }
    process.exit(0);
  };

  process.on('SIGINT', shutdown);
  process.on('SIGTERM', shutdown);
  await new Promise(() => {});
}

main().catch((err) => {
  console.error(`\n[Aman Launcher] ERROR: ${err.message}`);
  process.exit(1);
});
