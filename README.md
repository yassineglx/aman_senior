# Aman Senior (أمان سينيور)

> **Rassurer vos proches, sans surveillance.**  
> *طمأنينة لعائلتك، بدون مراقبة — طمأنينة لعائلتك بلا مراقبة*

**Aman Senior** is an accessible, offline-first daily assistance and consent-driven family reassurance platform for elderly people in Morocco. Designed as an **EMSI 5IIR (DDSI) Projet de Fin d'Année (PFA)** under the supervision of **Dr Samiya Qanoune**, it unites gentle medication & appointment reminders, a single one-tap daily check-in, structured family help requests, and urgent SOS inside one trilingual (**French, Standard Arabic RTL, and Moroccan Darija RTL**) platform where the senior always controls what each relative can see.

---

## Table of Contents

1. [Why Aman Senior? (Problem, Benchmark & Value Proposition)](#1-why-aman-senior-problem-benchmark--value-proposition)
2. [System Architecture & Deep Modules](#2-system-architecture--deep-modules)
3. [Tech Stack](#3-tech-stack)
4. [Quickstart — Run on Any Computer in 2 Minutes (Zero Secrets!)](#4-quickstart--run-on-any-computer-in-2-minutes-zero-secrets)
5. [Synthetic Moroccan Demo Accounts & Live Jury Time-Travel Mode](#5-synthetic-moroccan-demo-accounts--live-jury-time-travel-mode)
6. [Repository Structure & Documentation Suite](#6-repository-structure--documentation-suite)
7. [Two-Developer & Multi-Agent Workflow (`state.md` + `AGENTS.md`)](#7-two-developer--multi-agent-workflow-statemd--agentsmd)
8. [Security, Privacy (CNDP Law 09-08) & Functional Limitations](#8-security-privacy-cndp-law-09-08--functional-limitations)

---

## 1. Why Aman Senior? (Problem, Benchmark & Value Proposition)

Existing digital apps for seniors and families each solve **only one isolated fragment** of daily life:

| Capability | 1-Tap Check-in Apps (*Snug*, *OneTap Safe*, *KinStatus*, *AllsOK*) | Pill Trackers (*Medisafe*) | Family GPS Apps | **Aman Senior** |
|---|---|---|---|---|
| **Single 1-Tap Daily Check-in + Escalation** | Yes | No | No | **Yes** (`Rank 1 → Rank 2 → All`) |
| **Offline Medication & Appointment Reminders** | No | Yes (with clinical clutter) | No | **Yes** (Gentle pill icons + `<30s` offline SLA) |
| **Structured Family Help Requests & SOS** | Partial (paid dispatch) | No | SOS only | **Yes** (`"Je m'en occupe"` anti-duplicate flow) |
| **Granular Per-Relative Permissions (*"Reassurance, not surveillance"*)** | Yes (check-in only) | No | No (intrusive tracking) | **Yes** (7 independent toggles, all OFF by default) |
| **Arabic (RTL), Moroccan Darija & Offline Voice** | No | Partial AR, no Darija | No | **Yes** (`fr`, `ar`, `ar_MA` + offline TTS/STT) |
| **Morocco-Suited Alert Fallbacks** | WhatsApp/Email (*AllsOK*) | Push only | Push only | **Push + Email + WhatsApp/SMS Fallback** |

### Three Core Commitments
1. **Never miss a reminder, even offline:** Reminders are materialized locally in SQLite/Drift with Android exact-alarm guidance and an iOS 64-notification 7-day rolling window.
2. **Fast, coordinated family alerts:** If a senior misses their daily `"Je vais bien"` window + grace period, alerts escalate cleanly across family ranks (`Rank 1 → +20m Rank 2 → All`), with 1-tap `"Je l'appelle"` acknowledgment and WhatsApp/SMS/Email fallback.
3. **Senior-controlled dignity & privacy:** Every caregiver link starts with **zero** data permissions. Unauthorized fields are omitted **server-side**, sensitive strings are encrypted at rest (`AES-256-GCM`), and push notifications never display medication names on lock screens.

*(Business Model Context for PFA Report: Following the proven freemium model of apps like Snug—free core check-in with an optional `$12.50/mo` paid Dispatch tier—Aman Senior offers a 100% free core family app with an optional `49–99 MAD/month` **Aman Plus** tier covering carrier WhatsApp/SMS gateway alerts, printable 30-day adherence reports, and tele-assistance call dispatch.)*

---

## 2. System Architecture & Deep Modules

```mermaid
flowchart LR
    subgraph Client["Unified Flutter App (Android · iOS · Web)"]
        SS["SeniorShell\n(1-Tap Check-in · Pill Icons · Voice)"]
        CS["CaregiverShell\n(Multi-Senior · Alerts · 98% Ring)"]
        AS["AdminConsoleShell\n(Privacy-Blind Health & Audit)"]
        ENG["4 Deep Core Engines\nSessionAndApi · SyncAndStorage (Drift)\nLocalAlarm (64-slot/Exact) · VoiceAndA11y"]
        SS & CS & AS --> ENG
    end

    subgraph Backend["Spring Boot 3.4 Modular Monolith (Java 21 · Spring Modulith)"]
        ID["identity\nAuth · PIN/QR · CareLinks · CNDP"]
        SC["schedule\nEncrypted Meds · Doses · Conflicts · Stats"]
        WB["wellbeing\n1-Tap Check-in · Pause · Escalation"]
        AT["assistance\nContacts · Help Lifecycle · SOS"]
        PF["platform\nFCM/SSE · WhatsApp/SMS/Email · Audit · Admin · Demo Clock"]
    end

    DB[("PostgreSQL 16\n+ Flyway + ShedLock")]
    MP["Mailpit (:8025)\nLocal Email Inbox"]

    ENG <-->|"HTTPS REST /api/v1\n+ SSE Live Stream"| Backend
    Backend --> DB
    PF -->|"Email / Push / WhatsApp-SMS"| MP
```

Both backend and frontend enforce **John Ousterhout's Deep Module principle** (few modules hiding rich domain complexity behind small public facades, mechanically verified by `ModulithArchitectureTest` / ArchUnit).

---

## 3. Tech Stack

- **Mobile & Web Client (`app/`):** Flutter 3.x (Dart 3), Riverpod, Drift (SQLite on Android/iOS, WASM on Web), Dio, `flutter_secure_storage`, `flutter_local_notifications`, `firebase_messaging` (optional, automatic SSE fallback), `flutter_tts`, `speech_to_text`, `intl` (`fr`, `ar`, `ar_MA`).
- **Backend API (`backend/`):** Java 21, Spring Boot 3.4, Spring Modulith, Spring Security (15m JWT + rotating refresh tokens + custom `@careAuth` permission evaluator), Argon2id, AES-256-GCM JPA `AttributeConverter`, Spring Data JPA, `@Scheduled` + PostgreSQL ShedLock, `springdoc-openapi`.
- **Database & Local Infra:** PostgreSQL 16, Flyway migrations (`V1..V9`), Docker Compose, Mailpit (zero-config local SMTP & Web Inbox), Nginx, Dockerized `k6` (`p95 < 500ms`), Testcontainers, GitHub Actions CI.

---

## 4. Quickstart — Run on Any Computer in 2 Minutes (Zero Secrets!)

The project is engineered to run out-of-the-box on **Windows, macOS, and Linux** with **zero external cloud accounts, zero Firebase keys, and zero `.env` setup required**.

### Prerequisites
- **Docker Desktop** (or Docker Engine + Compose v2)
- **Flutter SDK** (`>= 3.24` / Dart `>= 3.5`)
- *(Optional)* **JDK 21** — only needed if you want native backend hot-reload outside Docker (`mvnw` / `mvnw.cmd` is included, so Maven installation is never required).

### Fastest Way — 1-Click Universal Launcher (Works on Windows, macOS & Linux!)

A single cross-OS launcher automatically detects your environment (**Java 21 local Spring Boot** → **Docker Compose** → **zero-dependency OpenAPI Mock**), skips occupied ports (e.g. if `:8080` is busy), builds Flutter Web with a same-origin API proxy (zero CORS issues), starts both backend and web UI, verifies health, and opens your browser:

- **Windows (double-click):** `start-aman.bat`
- **Windows (PowerShell):** `.\start-aman.ps1` *(stop: `.\stop-aman.ps1`)*
- **macOS / Linux:** `chmod +x start-aman.sh stop-aman.sh && ./start-aman.sh` *(stop: `./stop-aman.sh`)*
- **Any OS (Node.js directly):** `node scripts/start-aman.mjs` *(stop: `node scripts/stop-aman.mjs`)*

Optional flags: `--mode=auto|local|docker|mock`, `--api-port=8085`, `--web-port=3000`, `--rebuild`, `--no-open`, `--detach`.

### Option A — 1-Command Docker Stack (Postgres 16 + Mailpit + `:8081` OpenAPI Mock + `:8080` Backend)

```bash
# 1. Clone the repository
git clone https://github.com/yassineglx/aman_senior.git
cd aman_senior

# 2. Check live computed READY tickets
node scripts/state.mjs status

# 3. Start PostgreSQL 16 + Mailpit + OpenAPI Mock (:8081) + Spring Boot API (:8080)
docker compose up -d
```

> **No Docker installed yet on a laptop?**
> - Run the OpenAPI Mock Server directly with Node.js: `node scripts/mock-api-server.mjs` (`http://localhost:8081/api/v1`) so Flutter development works immediately!
> - Run Backend tests & ArchUnit directly with Java 21 (uses PostgreSQL-compatible in-memory H2 under `test` profile when Docker isn't required): `cd backend && ./mvnw test` (or `.\mvnw.cmd test` on Windows).

Once running:
- **REST API & Health:** `http://localhost:8080/actuator/health`
- **Swagger / OpenAPI UI:** `http://localhost:8080/swagger-ui.html`
- **Mailpit Web Inbox (Email verification & alert emails):** `http://localhost:8025`

Now launch the unified Flutter app (Web, Android Emulator, iOS Simulator, or Physical Phone):

```bash
cd app
flutter pub get

# Run in Chrome (great for Caregiver, Admin Console, or quick Senior UI preview)
flutter run -d chrome

# Or run on Android Emulator / iOS Simulator
flutter run

# Or run on a Physical Phone connected over USB (auto-detected by the launcher!):
node scripts/start-aman.mjs                 # Auto-builds & launches on connected Android phone via USB
node scripts/start-aman.mjs --phone=wifi    # Builds APK targeting your PC's Wi-Fi LAN IP (unplugged testing)
node scripts/start-aman.mjs --no-phone      # Starts Web + Backend only

# Or run Flutter directly against your PC LAN IP:
flutter run --dart-define=API_BASE_URL=http://<YOUR_COMPUTER_LAN_IP>:3000
```

> **Caregiver Medication & Appointment Management:** Authorized relatives (`canEditReminders = true`) can open **Médicaments & RDV** from the Caregiver overview to describe medications in full (dosage, encrypted usage instructions `optionalNote`, all 7 visual pill/device icons, multi-time & weekday schedules, start/end dates, grace/snooze settings, edit/archive, and LWW conflict history) as well as schedule medical appointments with Casablanca local wall-clock pickers. Seniors can tap any medication to read or listen (`TTS`) to their caregiver's instructions.

### Option B — Backend Native Hot-Reload Mode (For Backend Development)

```bash
# Start only PostgreSQL and Mailpit in Docker
docker compose up -d postgres mailpit

# macOS / Linux:
cd backend && ./mvnw spring-boot:run

# Windows PowerShell:
cd backend; .\mvnw.cmd spring-boot:run
```

### Optional: Connecting Real Firebase FCM or Cloud WhatsApp/SMS
By default, `FIREBASE_ENABLED=false` streams instant notifications over **Server-Sent Events (`/api/v1/notifications/stream`)**, and `MESSAGING_FALLBACK_PROVIDER=mock` logs simulated WhatsApp/SMS alerts to `/api/v1/dev/outbound-messages`. To test real carrier/FCM delivery on physical devices, copy `.env.example` to `.env` and supply your Firebase or Meta WhatsApp/Twilio keys.

---

## 5. Synthetic Moroccan Demo Accounts & Live Jury Time-Travel Mode

In `dev,demo` mode, the database automatically seeds fictional Moroccan personas (`RG-8` — zero real medical PII):

| Persona | Role | Login Identifier | Secret / PIN | Purpose in PFA Demo |
|---|---|---|---|---|
| **Hajj Ahmed Bennani** | `SENIOR` | `+212600000001` | PIN `1234` | Darija/Arabic RTL senior with medications, appointments & 1-tap check-in |
| **Lalla Fatima Alaoui** | `SENIOR` | `+212600000002` | PIN `5678` | French senior demonstrating caregiver multi-senior switching (`RF-5.5`) |
| **Youssef Bennani** | `PROCHE` (Rank 1) | `youssef.demo@amansenior.ma` | `DemoPass123!` | Full permissions authorized by Hajj Ahmed |
| **Khadija Bennani** | `PROCHE` (Rank 2) | `khadija.demo@amansenior.ma` | `DemoPass123!` | Check-ins allowed, **medications masked (`RF-5.4` zero-leak proof!)** |
| **Admin Technique** | `ADMIN` | `admin.demo@amansenior.ma` | `AdminPass123!` | Privacy-blind system health, delivery stats, account moderation & audit log |

### Fast-Forwarding Escalation Timers During Your PFA Defense
During a 15-minute jury defense, you don't wait 30 + 20 minutes for absence escalation! Use the built-in **Dev/Demo Time-Travel Drawer** (in `AdminConsoleShell`) or curl:

```bash
# Advance virtual server clock by 35 minutes and run escalation + missed-dose evaluation immediately
curl -X POST http://localhost:8080/api/v1/dev/clock/advance -H "Content-Type: application/json" -d '{"minutes": 35}'

# Reset virtual clock back to real UTC time
curl -X POST http://localhost:8080/api/v1/dev/clock/reset
```

---

## 6. Repository Structure & Documentation Suite

```text
aman_senior/
├── state.md                                 # Generated human-readable snapshot (run `node scripts/state.mjs`)
├── state/
│   ├── tickets/*.json                       # Conflict-free 1-file-per-ticket state manifests (27 tickets)
│   ├── log.md                               # Append-only session log (git merge=union)
│   └── blockers.md                          # Cross-stack contract-mismatch inbox (git merge=union)
├── scripts/
│   ├── state.mjs                            # Zero-dep CLI computing READY/BLOCKED/STALE & atomic claims
│   └── mock-api-server.mjs                  # Zero-dep :8081 OpenAPI mock server decoupling FE-* from BE-*
├── AGENTS.md                                # AI agent & 2-person atomic workflow rules
├── CLAUDE.md                                # Agent entrypoint pointer
├── docs/
│   ├── superpowers/
│   │   ├── specs/2026-12-19-aman-senior-design.md              # Master Design Specification
│   │   └── plans/2026-12-19-aman-senior-implementation-plan.md # 4-Phase (27-Ticket) Implementation Plan
│   ├── specs/01..06-*.md                    # Modular domain specs & M/S/C priority matrix
│   ├── uml/                                 # Supervisor UML (Use Case, Class, Sequence, State) & MCD/MLD
│   ├── api/openapi.yaml                     # Authoritative OpenAPI 3.1 contract
│   ├── evidence/                            # Physical phone OEM alarm, closed-app FCM & Play 14d logs
│   └── design/
│       ├── inspiration/                     # Visual simplicity & gentle card/ring benchmark screenshots
│       └── references/                      # Partial-batch UI-00a/b/c reference PNGs for FE-* tickets
├── backend/                                 # Spring Boot 3.4 (Java 21) Modular Monolith
├── app/                                     # Unified Flutter App (Android, iOS, Web)
└── infra/                                   # Nginx TLS config & Dockerized k6 load tests
```

---

## 7. Two-Developer & Multi-Agent Workflow (`scripts/state.mjs` + `AGENTS.md`)

We develop Aman Senior across two computers using conflict-free per-ticket state manifests (`state/tickets/<ID>.json`) queried via **`node scripts/state.mjs`** and governed by **[`AGENTS.md`](./AGENTS.md)**:
1. **Compute `READY` dynamically:** Run `node scripts/state.mjs status` (`READY` is never hand-edited, eliminating merge conflicts when closing tickets).
2. **Atomic claim on `main`:** Run `node scripts/state.mjs claim <ID> <owner>`, immediately commit, and `git push origin main` *before* creating `ticket/<ID>-<slug>`. A rejected push means your teammate claimed first (claims idle `> 48h` can be reclaimed with `--reclaim-stale`).
3. **Parallel FE / BE tracks:** Because `DOCS-00` ships `docs/api/openapi.yaml` and `scripts/mock-api-server.mjs` (`:8081`) in Phase 1, `FE-01..FE-05` build in parallel without waiting for `BE-01..BE-05`. Disjoint Flyway prefixes (`V100__..V600__`) and isolated `SeniorShell` Riverpod slots prevent parallel merge collisions.
4. **Shift-left security & green CI gate:** Every `BE-*` ticket ships its own `*AccessDeniedTest`, and a ticket is marked `DONE` only after GitHub Actions CI passes on `main`.

*Cross-OS safety:* [`.gitattributes`](./.gitattributes) enforces `LF` line endings on all SQL, Java, Dart, and shell files so Windows and macOS/Linux machines never collide on Flyway migration checksums or `mvnw`.

---

## 8. Security, Privacy (CNDP Law 09-08) & Functional Limitations

- **CNDP Law 09-08 Alignment:** Explicit registration consent, purpose minimization, encrypted clinical-adjacent fields at rest (`AES-256-GCM`), 1-click JSON data export (`GET /api/v1/users/me/export`), 1-click account erasure/anonymization (`DELETE /api/v1/users/me`), and automatic 12-month historical retention cleanup.
- **Functional Limitation Disclaimer (`Section 3.4`):** *Aman Senior is exclusively a daily organisation and family reassurance tool. It is neither a medical device, nor a clinical diagnostic system, nor a guaranteed emergency dispatch service. The SOS button alerts chosen family caregivers and does not contact public emergency services (SAMU / Police / Protection Civile).*

---

**Academic Project — EMSI (École Marocaine des Sciences de l'Ingénieur)**  
Filière : *5IIR — Développement Digital & Systèmes d'Information (DDSI)* · Encadrante : *Dr Samiya Qanoune*
